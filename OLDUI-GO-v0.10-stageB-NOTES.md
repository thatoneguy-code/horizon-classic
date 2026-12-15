# OldUI-Go v0.10 — STAGE B: notifications, recovery & diagnostics, workspaces

Adds to Stage A2. **Tested in a PC simulation only (every control clicked individually there); not tested on a headset.**

## New (Settings home has three new tiles)
- **Notifications** - one OldUI-Go notice centre: storage warnings, errors, environment load failures, updates, system notices
  (downloads/installs will use it when the Store exists). Mark all read / clear read / clear all; tap a notice to open the page it points at.
  Not Meta/phone notifications (those need Meta's servers).
- **Recovery and Diagnostics**
  - Safe mode (switches off saved window positions, transitions, hover sounds and 3D environments). It also turns itself on after 3 unclean closes in a row.
  - Restart OldUI-Go (reloads the launcher).
  - Reset window positions / experimental / interface / everything (risky ones need a second tap within 6 s).
  - Back up / restore settings to /sdcard/OldUI-Go/backup (needs storage permission on the Go).
  - Live performance monitor (fps, draw calls, memory, video/texture memory, objects, nodes).
  - Storage monitor, last environment load result, diagnostic log path, link to Input Test.
  - Compatibility checker: platform, graphics driver, VR, plugin, window manager, storage read/write, **WebView package present?**, controller.
- **Workspaces** - built-ins (Media, Settings, Single) plus save / load / rename / delete your own: which windows are open, where, how big.

## Honest limits
- The "didn't close cleanly" detection can false-alarm if Android kills the app while it is in the background.
- The WebView check only says whether a WebView package is installed. It can't say that it works inside OldUI-Go.
- Dock bell badge not added (the dock is hand-positioned); the unread count shows on the Notifications tile.
- Workspaces cannot include the Browser yet (it isn't a window).

## Test on the Go
Open each of the three new tiles and use every row. Run the compatibility check and send me the results.
