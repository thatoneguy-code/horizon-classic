# Stage YZ.5 feasibility: universal OldUI-Go menu over other apps (research only, nothing implemented)

Status: research report, written 2026-12-13. No code was written. Nothing here was tested on a Go.

## Short answer
- The Oculus/Home button is reserved by the system. Meta's Mobile SDK docs (Go/Gear VR) say a Home press always opens the system dialog and that no Android events reach the app. So OldUI-Go cannot detect, intercept or replace it while another app is in front. This needs no testing; it is documented.
- A custom launcher cannot override Meta's system menu without the unlocked/rooted OS or an Oculus for Business device (both excluded by the rules for this stage).
- Open questions that need on-headset tests: (1) whether a background service can see volume-rocker broadcasts while another VR app runs (the existing VolumeKeyPlugin already relies on android.media.VOLUME_CHANGED_ACTION); (2) whether OldUI-Go can be brought to the front over a running VR app cleanly, and whether the other app resumes afterwards; (3) whether a 2D Android overlay window is visible inside a VR app at all; (4) whether killBackgroundProcesses can end an app once OldUI-Go is in front.
- Best realistic design: keep Meta's menu (Oculus button > Quit) and make OldUI-Go the place you land and the place that holds Resume / Quit / Restart / App Info for the running app, reached from OldUI-Go itself or from an explicit trigger that needs testing.

## Existing OldUI-Go pieces that matter
- ReturnWatchService polls UsageStats once a second and brings OldUI-Go back when ReturnPolicy says the app ended (AppManagerPlugin.bringLauncherToFront uses moveTaskToFront with REORDER_TASKS).
- OldUI-Go's main activity already carries the HOME category.
- VolumeKeyPlugin: activity KeyEvents are swallowed by VrApi on the Go; the volume broadcast is the reliable signal.
- AGENTS.md: never call _disable_vrshell() (black screen).
- Android has no overlay permission switch that can be pressed on the Go settings screen (user's earlier finding with the unknown-sources switch; an old Qiita post reports the same for SYSTEM_ALERT_WINDOW).

## Sources (URLs from the search)
- https://developers.meta.com/horizon/documentation/native/android/mobile-umenu-intro (reserved Home/Back/Volume; no Android events for Home)
- https://communityforums.atmeta.com/discussions/dev-unity/disable-the-default-gearvr-hardware-input-unity/497066 (back long press opens universal menu)
- https://kiwix.lema.org/stackoverflow.com_en_all_2023-11/questions/74389889/android-oculus-quest-2-kiosk-mode (Quest 2: Oculus button -> broadcast systemux://dialog/exit, custom home app had no effect)
- https://communityforums.atmeta.com/discussions/dev-unity/completely-disable-oculus-ui-/876090 (cannot override Oculus system functionality)
- https://uploadvr.com/oculus-go-unlocked-os-available/ (unlocked OS with root can replace the launcher)
- https://qiita.com/guignol/items/ed176a6402dc58135abb (Go overlay via SYSTEM_ALERT_WINDOW; switch couldn't be pressed)
- https://communityforums.atmeta.com/discussions/dev-quest/draw-over-other-apps-quest-2/1059444 (Quest 2: display over other apps does not work)

Update 2026-12-13: the user approved the stage. Lab and session card implemented as 0.10-stageYZ5a, see OLDUI-GO-v0.10-stageYZ5-NOTES.md. Hypotheses are still untested on a Go.
