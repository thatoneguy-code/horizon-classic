# OldUI-Go v0.10 Stage J: environment cards fix + diagnostics

## The bug (cards missing on the real Go)
Reported: bubbles.scn / classic-home.scn / their .jpg files are in /sdcard/OldUI-Go/environments (confirmed with adb) but
Settings > Personalization shows no environment cards for them.

### Root causes found (by reading the code and the Android build files)
1. **The app never asked Android for storage access.** The manifest declares WRITE_EXTERNAL_STORAGE and the build targets
   API 29, so on Android 6+ (the Go runs 7.1.1) the permission must also be granted at run time. Nothing in OldUI-Go did that.
   Without it, `/sdcard/...` looks empty/unreadable from inside the app, so every environment stayed "Not installed".
2. **The folder was only scanned once, at startup.** Even if access was granted later (prompt, `adb shell pm grant`), the
   list never refreshed until the app was restarted.
3. **Failures were silent.** A folder that couldn't be opened was simply skipped (`continue`), with no message anywhere.
4. A dev test file (`environments/testroom.glb`) shipped in the project and showed up as a fake "custom environment". Removed.

I could not run on the Go, so cause 1 is the best-supported explanation, not a measured fact. The diagnostics below exist
so the real cause is visible on the headset in one tap if it is something else.

### What changed
- `EnvManager.gd`
  - asks for storage access at startup on Android (`OS.request_permissions()`, which requests the manifest's dangerous permissions)
    and re-scans every 1.5 s (up to a minute) until storage is readable; also re-scans when the app resumes
    (MainLoop.NOTIFICATION_APP_RESUMED, after the permission prompt closes) and whenever Personalization opens.
  - more search folders: `/storage/emulated/0/OldUI-Go/environments` and the app's own folder
    `/sdcard/Android/data/aaa.oculusgodotlauncher.app/files/environments` (needs no permission at all).
  - `scan_log`: per folder, whether it opened (with the real error), and per file why it was accepted/ignored.
  - thumbnail decode errors recorded; thumbnails cached; mipmaps off for thumbs.
  - load failures now say why (missing file / bad header / empty file).
  - writes `envdiag.txt` at startup and after each scan to `/sdcard/OldUI-Go/envdiag.txt` (and the app folder, and user://).
- `EnvDiag.gd` (new): the report builder and the **Environment diagnostics** page (Settings > Personalization > Environment diagnostics).
  Summary (storage access / folder / recognised / thumbnails), buttons: Allow storage access, Scan again, Test-load installed
  environments (real `load()` + instance, reports ms/meshes/triangles), Save report file; full report below.
- `EnvSelector.gd`: a banner row at the top of the environment grid when storage can't be read ("Allow") or when no files were
  found ("Tap for a file-by-file report"); a card that fails to build falls back to a plain card instead of hiding the whole row.
- `SettingsPages.gd`: page `envdiag` (title, Back goes to Personalization); version string `0.10-stageJ`.
- Removed `environments/testroom.glb`.

### If the Go still shows nothing
Open Settings > Personalization > Environment diagnostics (or the banner). If "Storage access" says Missing and the prompt
doesn't appear, run once: `adb shell pm grant aaa.oculusgodotlauncher.app android.permission.WRITE_EXTERNAL_STORAGE`
then reopen OldUI-Go. You can also read the report with `adb pull /sdcard/OldUI-Go/envdiag.txt`.
Delete `environments\testroom.glb` (and `testroom.glb.import`) from your project folder if they are still there (robocopy doesn't delete).

## Testing
| Area | PC rig (simulation) | Android build | Real Go |
|---|---|---|---|
| Scan/log/report text, header check, thumbs | yes | not tested | not tested |
| Bubbles/Classic Home load test (25 ms / 0.6 s on PC) | yes | not tested | not tested |
| Diagnostics page, buttons (test-load, save), Back target | yes | not tested | not tested |
| Permission request / resume rescan | **no** (Android only; code path guarded by OS.get_name()) | not tested | not tested |
