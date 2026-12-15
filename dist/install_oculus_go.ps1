# Oculus Go Dot Launcher — installer (Windows)
#
# Usage:
#   .\install_oculus_go.ps1
#   .\install_oculus_go.ps1 -Action home
#   .\install_oculus_go.ps1 -Action status
#   .\install_oculus_go.ps1 -Action restore-home
#   .\install_oculus_go.ps1 -ApkPath C:\path\to\oculusgodotlauncher.apk
#   .\install_oculus_go.ps1 -Action home -Reboot

param(
    [ValidateSet("install", "home", "status", "restore-home")]
    [string]$Action = "install",
    [string]$ApkPath = "",
    [string]$ReleaseUrl = "",
    [switch]$Reboot
)

$ErrorActionPreference = "Stop"
$PackageName = "aaa.oculusgodotlauncher.app"
$ActivityName = "com.godot.game.GodotApp"
$Component = "$PackageName/$ActivityName"
$ApkFileName = "oculusgodotlauncher.apk"
$DefaultSlug = "jonathanhecl/OculusGo-dot-Launcher"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

function Write-Info($msg) { Write-Host "[INFO]  $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[OK]    $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "[WARN]  $msg" -ForegroundColor Yellow }
function Write-Err($msg)  { Write-Host "[ERROR] $msg" -ForegroundColor Red }

function Find-Adb {
    $candidates = @(
        (Get-Command adb -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source),
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"),
        (Join-Path $env:ANDROID_HOME "platform-tools\adb.exe"),
        (Join-Path $env:ANDROID_SDK_ROOT "platform-tools\adb.exe")
    ) | Where-Object { $_ -and (Test-Path $_) }
    if ($candidates.Count -gt 0) { return $candidates[0] }
    return $null
}

function Get-RepoSlug {
    try {
        $remote = git -C (Join-Path $ScriptDir "..") remote get-url origin 2>$null
        if ($remote -match "github\.com[:/](.+?)/(.+?)(?:\.git)?$") {
            return "$($Matches[1])/$($Matches[2])"
        }
    } catch {}
    return $DefaultSlug
}

function Resolve-ApkPath {
    if ($ApkPath -and (Test-Path $ApkPath)) { return (Resolve-Path $ApkPath).Path }
    $local = Join-Path $ScriptDir $ApkFileName
    if (Test-Path $local) { return $local }
    $fromBin = Join-Path $ScriptDir "..\bin\$ApkFileName"
    if (Test-Path $fromBin) { return (Resolve-Path $fromBin).Path }

    $slug = Get-RepoSlug
    $url = $ReleaseUrl
    if (-not $url -and $slug) {
        $url = "https://github.com/$slug/releases/latest/download/$ApkFileName"
    }
    if (-not $url) {
        Write-Err "Could not find $ApkFileName in:"
        Write-Host "  - $local"
        Write-Host "  - $fromBin"
        Write-Err "Options:"
        Write-Host "  1) Copy the APK into the dist\ folder and run again"
        Write-Host "  2) Publish the APK as a GitHub Release asset (auto-download)"
        Write-Host "  3) Run: .\install_oculus_go.ps1 -ApkPath C:\path\to\apk"
        exit 1
    }

    Write-Info "Local APK not found. Downloading from Release:"
    Write-Host "  $url"
    try {
        Invoke-WebRequest -Uri $url -OutFile $local -UseBasicParsing
    } catch {
        Write-Err "Failed to download the APK."
        Write-Host $_.Exception.Message
        Write-Host "Download it manually from the Releases page and place it in dist\"
        exit 1
    }
    if (-not (Test-Path $local) -or (Get-Item $local).Length -lt 1MB) {
        Write-Err "Download does not look like a valid APK."
        exit 1
    }
    Write-Ok "APK downloaded: $local"
    return $local
}

function Assert-Device($adb) {
    $out = & $adb devices 2>&1 | Out-String
    Write-Host $out
    if ($out -notmatch "`tdevice" -and $out -notmatch "device\s*$") {
        Write-Err "No Oculus Go found in 'device' state."
        Write-Host ""
        Write-Host "Checklist:"
        Write-Host "  1) Enable Developer Mode in the Oculus mobile app"
        Write-Host "  2) Connect USB and accept 'Allow USB debugging' on the headset"
        Write-Host "  3) Run: adb devices   (must say 'device', not 'unauthorized')"
        exit 1
    }
}

Write-Host ""
Write-Host "=== Oculus Go Dot Launcher — installer ===" -ForegroundColor White
Write-Host ""

$adb = Find-Adb
if (-not $adb) {
    Write-Err "Could not find 'adb' (Android Debug Bridge)."
    Write-Host ""
    Write-Host "Install it:"
    Write-Host "  - Android SDK Platform-Tools"
    Write-Host "    https://developer.android.com/tools/releases/platform-tools"
    Write-Host "  - Or add platform-tools to your PATH"
    Write-Host ""
    Write-Host "Then open a new terminal and run this script again."
    exit 1
}
Write-Ok "adb: $adb"
Assert-Device $adb

$OculusHomeCandidates = @(
    "com.oculus.vrshell/com.oculus.vrshell.MainActivity",
    "com.oculus.vrshell.home/com.oculus.vrshell.home.MainActivity",
    "com.oculus.vrshell.home/com.unity3d.player.UnityPlayerActivity"
)

if ($Action -eq "status") {
    Write-Info "Device / HOME status"
    & $adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
    & $adb shell pm path $PackageName 2>&1
    exit 0
}

if ($Action -eq "restore-home") {
    Write-Info "Restoring Oculus Home (VrShell stays enabled)..."
    & $adb shell pm enable com.oculus.vrshell 2>&1 | Out-Null
    & $adb shell pm enable com.oculus.vrshell.home 2>&1 | Out-Null
    $ok = $false
    foreach ($home in $OculusHomeCandidates) {
        & $adb shell cmd package set-home-activity $home 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Ok "HOME restored -> $home"
            $ok = $true
            break
        }
    }
    if (-not $ok) { Write-Warn "Could not set a known HOME component; reboot the headset." }
    if ($Reboot) { & $adb reboot }
    exit 0
}

$apk = Resolve-ApkPath
Write-Info "Installing: $apk ($([math]::Round((Get-Item $apk).Length/1MB,1)) MB)"
& $adb install -r $apk
if ($LASTEXITCODE -ne 0) {
    Write-Err "adb install failed (exit $LASTEXITCODE)."
    exit $LASTEXITCODE
}
Write-Ok "APK installed ($PackageName)"

& $adb shell pm grant $PackageName android.permission.READ_EXTERNAL_STORAGE 2>$null
& $adb shell pm grant $PackageName android.permission.WRITE_EXTERNAL_STORAGE 2>$null

if ($Action -eq "home") {
    Write-Info "Registering as HOME (VrShell is NOT disabled)..."
    # Competing HOME apps (e.g. QuestAppLauncher) steal the Oculus button → black screen
    $competitors = @(
        "aaa.QuestAppLauncher.App"
    )
    foreach ($c in $competitors) {
        $path = & $adb shell pm path $c 2>$null
        if ($path -and $path -match "package:") {
            Write-Warn "Disabling competing HOME app: $c (was causing Oculus-button conflicts)"
            & $adb shell pm disable-user --user 0 $c 2>&1 | Out-Null
        }
    }
    & $adb shell cmd package set-home-activity $Component
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "HOME -> $Component"
    } else {
        Write-Warn "set-home-activity returned $LASTEXITCODE (may vary by firmware)."
    }
    Write-Info "Current HOME resolver:"
    & $adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME
}

Write-Info "Launching the launcher..."
& $adb shell monkey -p $PackageName -c android.intent.category.LAUNCHER 1 | Out-Null
Write-Ok "Done. Put on the headset."
Write-Host ""
Write-Host "Without controller: look at a button ~1s (highlight) + ~3s (bar) = click." -ForegroundColor DarkGray
Write-Host "Optional HOME mode: .\install_oculus_go.ps1 -Action home" -ForegroundColor DarkGray
Write-Host ""

if ($Reboot) {
    Write-Info "Rebooting headset..."
    & $adb reboot
}
