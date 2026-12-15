# Stage V notes - small features, clean startup

**Install:** copy the zip over your project, open it in Godot and wait for the import, **re-export the APK** (Java + `file_provider_paths.xml` changed), `adb install -r bin\oculusgodotlauncher.apk`. Settings > System > About should say `0.10-stageV`. Your `export_presets.cfg` is not in the zip.

## What changed
| Item | Where |
|---|---|
| Screenshot pill | Quick Settings. `scripts/Screenshot.gd`. Saves to `/sdcard/Pictures/OldUI-Go/screenshot-<time>.png` (PC: `user://screenshots`) and posts a notification. Launcher 2D UI only. |
| App info / Uninstall | Library app menu (`AppManager.gd`). Uninstall: user/VR/game apps only, arm with one tap, confirm with a second tap within 6 s; silent attempt first, Android dialog fallback. |
| Videos | Files: tapping mp4/mkv/avi/webm/ogv/mov/m4v opens a player app (`openFileWithSystem`). |
| Startup environment | Personalization > Environment on startup: keep / random favorite / cycle favorites (needs favorites starred). |
| Export pack | Manage environments > item > Export as a pack. |
| Update checker | Disabled (empty `VERSION_URL`) and its parse error fixed. |
| WebView | `scripts/WebViewBridge.gd` + `spikes/webview/INTEGRATION.md`. **Not active.** |

## What was tested (PC rig only)
Screenshot file saved and viewed (upright, correct content); app menu screenshots; video message; export of classic-home and bubbles; startup cycle across 4 launches; WebViewBridge against a fake plugin; 3-window / side layouts rendered and the 4th window evicts the oldest (max 3 holds); startup log has 0 script errors. The Java was compiled with javac against API 25 and never run.

## What needs the Go
App info, uninstall (both routes), video hand-off, screenshot write permission, startup modes, plus the earlier Stage Q/R/T/U items and the **Smoothness test** (Settings > Recovery and Diagnostics) - please send me `/sdcard/OldUI-Go/perf-report.txt`.

## Why WebView is not on
Enabling it needs `plugins/WebViewPlugin=true` in your `export_presets.cfg` (a file I never overwrite) and could not be checked on a device. Steps and risks are in `spikes/webview/INTEGRATION.md`.
