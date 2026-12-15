# OldUI-Go v0.10 stage I: regression pass + WebView spike

## Regression pass (PC rig)
One scripted run opened all 19 Settings pages (system, timezone, wifi, personalization, storage, apps, hands, accessibility,
experimental, guardian, notifications, accounts, store, store detail, privacy, security, recovery, workspaces, windows),
opened Files / Gallery / Browser / Apps / Settings through the dock path, cycled layouts single / side / three / free,
switched environments (dome, Bubbles, Classic Home), and closed everything. Result: **no new script errors.**
The only error in the log is the old UpdateChecker.gd `remote` one (left alone on purpose).
The three-window limit held (opening the Browser with three windows already open minimised the oldest).
This proves nothing about the Go.

## WebView spike (spikes/webview/, NOT part of the build)
Starting code and design for a real WebView plugin. Never compiled or run (no Android SDK here). Read spikes/webview/README.md.
It does not affect the build: it sits outside `android/build/src`.

## Still open
Store entries for Games / Community / Classic VR, video playback, Files copy/move/rename, corner radius and hover customisation,
interface scaling, dock bell badge, per-app artwork, everything on-device.
