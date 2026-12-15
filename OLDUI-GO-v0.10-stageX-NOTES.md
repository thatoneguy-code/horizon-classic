# Stage X notes - headset feedback overhaul

**Install:** copy the zip over the project, open it in Godot, wait for the import, **re-export the APK** (Java changed), `adb install -r bin\oculusgodotlauncher.apk`. Settings > System > About says `0.10-stageX`. `export_presets.cfg` is NOT in the zip.

Optional (WebView): add the line `plugins/WebViewPlugin=true` to the Android preset in `export_presets.cfg` (see `spikes/webview/INTEGRATION.md`), re-export, then turn on Settings > Lab > Real web browser.

| Your item | What changed | Where |
|---|---|---|
| 1 Window controls | one bar for every window (close + minimise on the left), bottom drag pill, minimise to tray, restore from dock/tray, close | WindowChrome.gd, WindowTray.gd, WindowManager.gd |
| 2 Scroll bottom | content size re-read after layout | ScrollFix.gd, InteractivePanel3D.gd |
| 3 Environments | Desert Trance rename + sky/far fixes, placeholders removed, Bubbles untouched; real Classic Home, Winter Lodge, Abstraction added | EnvManager.gd, EnvFix.gd, EnvSelector.gd, environments/ |
| 4 Web browser | WebView behind a Lab switch, reader fallback | WebViewPlugin.java, WebViewBridge.gd, BrowserWeb.gd, BrowserWindow.gd |
| 5 Store apps | bundled app flow, local-file flow, system installer, Orbit Mail, Zombie Donuts 2 | StoreBundled.gd, StoreLocal.gd, SettingsStore.gd, AppManagerPlugin.java |

## Zombie Donuts 2 (your test game)
`com.virtro.zombiedonuts2` v2.4.4, minSdk 21, target 28, armeabi-v7a, signed v1+v2, 214,651,323 bytes, SHA-256 `cad1deede5c13d34cef48c7c5693b873cd31f7efadc8f69217b479db616a3509`. It is not inside the app. Put it on the headset as `/sdcard/OldUI-Go/store/zombie-donuts-2.apk`, or leave it in `/sdcard/Download` under its own name (`zombie_donuts_2_EntitlementCheckRemoved.apk`). Store > Games > Zombie Donuts 2 > Find and check > Install (Android's installer asks you) > Open.

## Orbit Mail
Needs Android API 29; the Go is API 25. The Store tells you instead of failing silently. Rebuild with minSdkVersion 25 or lower and it will install.

## Tested on the PC rig only
See OLDUI-GO-TESTING-REPORT.md (Stage X rows). Nothing from this stage has been run on a Go.

## Please send back
`/sdcard/OldUI-Go/perf-report.txt` (Settings > Recovery and Diagnostics > Smoothness test), a note on whether scrolling now reaches the bottom, whether the bar/pill feel right, how each environment looks and runs, and what the Store says for Zombie Donuts 2.
