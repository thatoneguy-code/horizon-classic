# Helper script to deploy and launch the Custom VR Launcher on Oculus Go
$adbPath = "J:\Oculus\Oculus_Go_SW_Unlock_v1\platform-tools\adb.exe"
$apkPath = "bin\oculusgodotlauncher.apk"
$packageName = "aaa.oculusgodotlauncher.app"

Write-Host "Connecting to Oculus Go via ADB..."
& $adbPath devices

if (-not (Test-Path $apkPath)) {
    Write-Warning "APK not found: $apkPath"
    Write-Warning "Export the project from Godot first: Project -> Export -> Android Oculus Go"
    exit 1
}

Write-Host "`nInstalling APK ($apkPath) on device..."
& $adbPath install -r $apkPath

if ($LASTEXITCODE -eq 0) {
    Write-Host "`nSuccessfully installed! Launching the app on Oculus Go..."
    & $adbPath shell monkey -p $packageName -c android.intent.category.LAUNCHER 1
}
else {
    Write-Warning "`nFailed to install APK. Please check USB connection and developer mode."
}
