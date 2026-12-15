# Continuation report (written at stage M)

## State
- Newest complete build: `oldui-go-v0.10-stageM.zip` (includes A to L). H and earlier builds are untouched in the outputs folder.
- Open question: do Bubbles / Classic Home cards show on the real Go after J+? Use Settings > Personalization > Environment diagnostics.

## Next tasks, in order
1. Whatever the headset report says about the environment cards (highest priority; everything else is blind without it).
2. Gallery: keyboard-less swipe navigation, zoom; video playback needs a Java plugin method (not written: can't test).
3. Store: more verified entries for Entertainment / Media / Productivity (only with a public source and evidence for Go compatibility).
4. Files: folder copy, multi-select.
5. Rounded tiles for the Library (currently fixed radii), window open/close animations review.
6. Real WebView only if the user wants to test the spike (`spikes/webview`, compiles against API 25; needs manifest meta-data + GDScript texture loop).
7. MainLauncher.gd split (1,650 lines).

## How to resume work (sandbox)
- Project: /home/claude/oldui-go-v0.10. Rig scripts: scratchpad `tools/rt.sh <abs steps file> [timeout] [lines]`, `tools/pkg.sh <tag>`.
- First rig step each run: `eval recovery.set_safe_mode(false)`.
- Expression can't assign: use `set("prop", value)`; singletons (Performance, OS) aren't reachable: use `recovery.perf_lines()`.
- Always: version string in SettingsPages.gd (`OLDUI_VERSION`), a NOTES file, changelog entry, then `pkg.sh`.
- Never touch the user's export_presets.cfg (excluded from zips). No Java edits that can't be compiled; compile-check with
  `javac -cp andsdk/android25.jar:andsdk/gl/classes.jar` (jar downloaded from raw.githubusercontent.com/Sable/android-platforms).
- YZ.4 (real browser): see `OLDUI-GO-v0.10-stageYZ4-NOTES.md`. Rig tool `tools/perf/rt.gd` has the new-API `FakeWeb`, `fakeevent`, `fakejs`, `fileinfo`. Known-bugs numbering continues from 94. Nothing of the real browser has run on a Go; first Go step is Browser menu > Run browser tests > Save test report.
- YZ.5 (Menu Lab + session menu): see `OLDUI-GO-v0.10-stageYZ5-NOTES.md` and `OLDUI-GO-YZ5-FEASIBILITY.md`. Known-bugs numbering continues from 105. Version `0.10-stageYZ5a`, NOT packaged (waiting for "package!"). First Go step: System > Menu Lab > Start the probe, open YouTube VR, press volume down-up-down-up, run "Bring OldUI-Go forward", read the log. Install blocks for the next package must be copy-paste PowerShell as usual.
- YZ.6 (UI Style v49 + Profile): see `OLDUI-GO-v0.10-stageYZ6-NOTES.md`. Known-bugs numbering continues from 109. Version `0.10-stageYZ6a`, NOT packaged (waiting for "package!"; it also carries YZ.4i and YZ.5a). Store stays unchanged by user decision. Next: Go feedback on v49 look; hover captions; v50 hooks via UIStyle.

## Stage Z.c (last patches before the launch; NOT PACKAGED)
State: source only. Newest delivered zip is still `oldui-go-stageZb.zip`. `OLDUI_VERSION` (scripts/SettingsPages.gd) is `0.10-stageZb`; bump it (e.g. `0.10-stageZc`) when the user says "package!". JAVA CHANGED, so the APK has to be re-exported. Full list of what changed: OLDUI-GO-CHANGELOG.md "Stage Z.c". Open items: OLDUI-GO-KNOWN-BUGS.md 119-126.
New files: FrameRecorder.java, CameraCapture.gd, CameraRecorder.gd, CameraPanel.gd, PcShare.gd, DockHoverFx.gd, EnvStrip.gd, ControllerHand.gd, ControllerModel.gd, res/env_icons/README.txt, tools/perf/fake_rec_api.gd.
Things only the user can do / decide: test everything on the Go; supply the environment icons (res/env_icons/<id>.png); supply Store APKs (res/store_catalog.json, then tools/gen_store_catalog.py).
Environment pipeline: tools/glb_prep.py (LADDER_X env var for extra decimation rungs) -> Godot editor import -> tools/optimize_environment.gd (last argument = far limit; use 60000, the old 5000 deleted sky domes). The run scripts used are in /home/claude/work/tools (envbatch4.sh, envq8.sh); copy them into tools/ if a later session needs them.


## Stage Z.d (source only, not packaged; version string still 0.10-stageZc until "package!")
- 05:00 round: see the changelog. New files: scripts/EnvRepeat.gd (list of meshes whose pictures must repeat, regenerate with a UV scan if a map is added: any surface with coordinates outside -0.05..1.05), TouchScroll.gd, BrowserHome.gd, DockProfilePin.gd. Packaging: pkg.sh now runs tools/gen_store_catalog.py first (the Store reads a script copy of the catalog). Waiting on the user: a picture of the real controller for the model.
New files: scripts/SessionCardWindow.gd (the Meta-button card as its own window; hosts SettingsSession.gd), scripts/RunningApps.gd (apps seen open; dock bar), scripts/ControllerMesh.gd (lofted Go remote). Rewritten: ScrollFix.gd, ControllerModel.gd. Changed: MainLauncher (open_session_card / close_session_card, `running`), DockController (running bar, Events pin, max 6 pins), ControllerPointer (hand votes, body-yaw anchor), EnvManager (bundled maps and icons win), EnvStrip (REMOVE_SUB, env OLDUI_STRIP_SUB for rig experiments), Sfx (open/close/confirm = click), StoreCore/StoreLayout (installed icons, profile picture), AppManager (search debounce), AndroidManifest (label). Rig helpers added: `perf <label>` and `shot card` in tools/rt.gd. Regression c1, m1, s1, z9, v49_a, card_b: 0 script errors. Open items: see known bugs 128-134.


## Stage Z.1 (packaged as horizon-classic-stageZ.1.zip, version string 0.10-stageZ.1; NOT tested on a Go yet)
Newest delivered zip: horizon-classic-stageZf.zip (user confirmed scrolling fixed on the Go). Everything below is rig-tested only, NOT tested on a Go. See OLDUI-GO-CHANGELOG.md "Stage Z.1" and known bugs 142-150.
Window work, one part at a time (user's Quest 1 videos):
- Part 1 push / pull + lock to dock: WindowPush.gd, WindowDocked.gd (touchpad swipe while the window's bar is held; unlock swipe 0.1).
- Part 2 apps replace windows: WindowReplace.gd (dock click replaces the MIDDLE window, a click inside a window replaces that window; replaced window is minimised), WindowManager._strap_sync (a locked window hides the others, unlocking brings them back).
- Part 3 dock carries the windows: WindowSlots.base() = dock yaw; dragging the dock changes the shared row height (lift).
- Part 4 drag-out to add a window: DockDragOut.gd (hold 0.45 s), WindowGhosts.gd (3 boxes), WindowDrop.gd (rules). MainLauncher._on_Tab_pressed ignores tab changes until windows.suppress_tab_until.
Part 5: SIZE_MAX 1.5 (estimate from the resize video); carried icon follows the pointer; Quick Settings replaces a window like other apps. Open: with three windows a drop on Middle replaces the middle (not specified by the user). Resize corner is white, blue only while resizing.

## Stage Z.4 additions (source only; next zip is 0.10-stageZ.4, package only on "package!")
Keyboard: KeyboardWindow/UI/Layouts/Emoji/Lang/Autocorrect/Prefs + KeyIcon, res/emoji, res/words_en.json; OnScreenKeyboard.gd is a proxy. Explore: ExploreUI.gd inside EventsWindow (page ids explore, explore_apps, explore_envs, explore_results). Store: quakegvr entry in res/store_catalog.json (run tools/gen_store_catalog.py). Java changed (MicTest.java, RECORD_AUDIO): APK re-export needed. Later in Z.4: KeyboardClip.gd (copy/paste strip), NotifDnd.gd + Notifications.gd (Do Not Disturb), SleepTimer.gd, KeyboardAutocorrect.gd now 9 languages (res/words_<lang>.json, res/WORDLISTS-CREDITS.txt), reading list (BrowserData.gd reading[], BrowserWindow/BrowserMenu), Wi-Fi Transfer (TransferServer.gd node `main.transfer`, TransferWeb.gd page, TransferPage.gd settings rows, Settings > System > Wi-Fi Transfer). Controller battery was NOT built (Go reports 0 to apps). Known-bugs numbering continues from 169. Regression 13/13 clean after all of these (re-run at the end). After the release the user wants: version 70 UI, then "Horizon OS 2.10" and "the mirror" (to reach apps); none started.

## Stage Z.5 additions (source only; next zip is 0.10-stageZ.5, package only on "package!")
KeyboardWindow.gd registers its viewport with the ViewportGovernor (WindowManager._sync_viewports adds "keyboard"); KeyboardUI.gd relabels in place (`refresh_case`) and shares button styles; words_<lang>.json are now {"a","r"}; PointerHub has DEFAULT_BACK / click_button() / learn_skip, ControllerPointer._click_btn; Library "events" entry renamed Explore (SystemApps.OWN, AppManager QUICK, LibraryV50.BUILTIN, UIStyle.GLYPH, ui/v47/g_compass.png, "always" flag); MicTest.java rate x source matrix + mic-test-log.txt; QuakeGVR bundled (store_apps/quakegvr.res, made with tools/bundle_app.gd; res/store_art/quakegvr.png). Known-bugs numbering continues from 173. Java changed: APK re-export needed.

Stage Z.6 additions: scripts/kbdata/*.gd (generated; tools/gen_kb_data.py) hold emoji.json + words_<lang>.json because plain .json is not exported; KeyboardAutocorrect.gd (background thread build, _del/_pre indexes, suggest()), KeyboardClip.gd (suggestion bar + note label), KeyboardVoice.gd + android/build/src/com/godot/game/VoiceDictation.java (plugin methods voice*), KeyboardPerf.gd (flight recorder), ViewportGovernor.idle_period. Gradle: build.gradle conditional vosk dependencies, gradle.properties oldui_voice, config.gradle minSdk 21. Queued by the user after the keyboard: (1) Notifications as its own page from the bell + Settings > Notifications rework (Device switch for app-update notices) + real-time "launcher updated" pop-up notice that also lands in the page and obeys DND, for v47/v49/v50; (2) Store details for sideloaded apps (their real icon/name/details, with a "not on the store / not supported" notice, no text-picture icons). DONE in source (not packaged): NotifPanel.gd/NotifToast.gd/NotifSettings.gd/AppUpdates.gd, NotifPage header rework, StoreCore._unlisted_entry + StoreLayout 'unofficial' notice (all untested on the Go; known bug 178). Known-bugs numbering continues from 179. Stage Z.7 (in source, not packaged; known bugs 179-180): notifications = launcher page `notifs` in the middle window (NotifPanel.gd removed), real close (release()/release_library()), dock dashes (DockController.refresh_dashes; tray hidden), Library search X, EmojiLabel.gd, mic in URL mode, ViewportGovernor.max_active/render_once, VoiceDictation languages (voiceSetLang). Numbering continues from 181. Then v70, Horizon OS 2.10, the mirror.
