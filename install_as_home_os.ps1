# Thin wrapper — prefer dist\install_oculus_go.ps1
#
#   .\install_as_home_os.ps1
#   .\install_as_home_os.ps1 -Action disable
#   .\install_as_home_os.ps1 -Action status

param(
    [ValidateSet("enable", "disable", "status")]
    [string]$Action = "enable",
    [switch]$SkipInstall,
    [switch]$Reboot
)

$dist = Join-Path $PSScriptRoot "dist\install_oculus_go.ps1"
if (-not (Test-Path $dist)) {
    Write-Error "Missing $dist"
    exit 1
}

$map = @{
    enable  = "home"
    disable = "restore-home"
    status  = "status"
}
$mapped = $map[$Action]
if ($SkipInstall -and $Action -eq "enable") {
    Write-Warning "SkipInstall is ignored by the new installer; place the APK in dist\ or use a Release."
}

if ($Reboot) {
    & $dist -Action $mapped -Reboot
} else {
    & $dist -Action $mapped
}
