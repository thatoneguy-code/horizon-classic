# Known bugs and limits (honest list)

Legend: [Go] = could only be confirmed on the headset, which I can't do. [PC] = seen in the PC simulation.

## Open
0. Corner roundness applies to everything built with UIKit (Settings, Store, Files, dialogs). The five dock icon tiles (Files, Gallery, Browser, Settings, Apps) and the window title bars still use fixed radii.
1. [Go] Environment cards: stage J added the storage permission request and diagnostics. Whether the prompt appears and the files load on the Go is **not yet confirmed**. Use Personalization > Environment diagnostics.
2. [Go] Silent APK install through `AppManagerPlugin.installApkFromPath` (Store, Files) is untested on the Go.
3. [Go] HTTPS in the reader browser and Store is untested on the Go. The CA bundle (`res/ca-bundle.crt`, set in project.godot) **is** written into an exported pack with the export preset's current settings (tested with `--export-pack` on PC), so it should be in your APK; Recovery > Compatibility shows whether it is.
4. The *reader* (Browser menu > Switch to reader, or Lab switch off) has no JavaScript, CSS layout, forms, video or downloads. Since YZ.4 the default is the real WebView browser (see 82-93); `spikes/webview/` is the old, superseded spike.
5. Files, Gallery and Browser use their own Hide / Close buttons in the window header instead of the launcher's bar.
6. Settings and Library share the single launcher window.
7. Folder copy is capped at 3000 items; non-empty folders can't be deleted from the launcher (on purpose). Video files can't be played: Godot 3.2.2 only plays .ogv, and there is no safe way to hand a file to a system player without new Java.
8. Dragging a slider off the edge of its window ends the drag (no pointer capture outside the panel).
9. The stock dropdown (OptionButton) has only been used in the Input Test page; its selection on the Go is unconfirmed. Nothing else in the UI uses it.
10. MainLauncher.gd is ~1,650 lines (upstream rule says ~200).
11. One startup script error from upstream (`UpdateChecker.gd:108 remote` is a reserved word in Godot 3.2.2). Intentionally left alone; the update checker is optional.
17. New in T: importing needs the file to be a packed Godot **3.2.2** .scn. .glb/.gltf can't be converted on the headset (Godot 3.2.2 can't read them at runtime); convert on a PC with tools/convert_environment.gd.
18. New in T: the validator checks structure and counts, not whether the model looks right (scale, orientation, missing textures). Texture size is estimated from the textures' pixel sizes.
19. New in T: Library "All" now lists system apps again (by request); entries for OldUI-Go's own apps have no icon art (letter tiles). The Stage R text saying they are hidden is superseded.
20. [Go] New in T: reading `/sdcard/Download` needs the storage permission (same as the other /sdcard folders); `user://import` works without it.
13. [Go] New in R: the Java plugin's `system`/`game`/`version` fields have never run on a device. If they're missing, the Library falls back to the old name-based hiding (shown as such in Settings > Apps).
14. New in R: bundled Classic Home and Bubbles are Meta-origin artwork supplied by the developer; their redistribution status is not asserted by the app. Check before a public release. The APK grows by about 30 MB.
15. New in R: the Store's remote catalog does not exist, so no downloadable environment is listed by default (the installer is tested against a local server only).
16. [Go] New in R: environments load asynchronously on the PC rig; frame times on the Go while loading are unmeasured. Classic Home (148k triangles) is the heaviest and is still unmeasured on the Go.
12. Store: Entertainment, Media, Productivity categories have few entries. Only apps with a verifiable public source are listed; none are hosted by OldUI-Go.
21. [Go] New in V: the Java methods `launchAppInfo`, `uninstallViaSystem`, `openFileWithSystem` compile (javac vs API 25) but have never run on a device. The FileProvider path file gained a shared-storage entry, so the APK must be re-exported.
22. [Go] New in V: silent uninstall only works with a rooted adbd; otherwise Android shows its own confirm dialog (that is the intended fallback).
23. New in V: videos need a player app installed (for example VLC); there is no built-in video player yet.
24. New in V: the update checker is disabled until OldUI-Go publishes its own version file.
25. [Go] New in V: Screenshot captures only the launcher's 2D UI, and writing to `/sdcard/Pictures` needs the storage permission.
26. New in W: the built-in player only decodes Ogg Theora (.ogv). No seeking, no length, no volume control of its own (the headset volume applies). Performance of Theora decoding on the Go's CPU is unmeasured; a large video may stutter.
27. New in W: the Media page scans only a few folders, 2 levels deep, up to 600 entries.
28. [Go] New in X: the scroll-to-bottom fix, the window bar/pill positions and drag, minimise/restore and the tray were checked on the PC rig only.
29. [Go] New in X: Desert Trance sky alignment and the far-object pull-in were measured on the PC rig; whether the Go's real camera (far = 100 m) shows the same needs a headset look.
30. New in X: **Orbit Mail needs Android 10 (API 29); the Go is API 25**, so Android refuses it. The Store says so instead of installing. It must be rebuilt with minSdkVersion <= 25.
31. (Replaced in YZ.4, see 82-93.) The old software-drawn WebView mode is gone. The plugin is enabled through the manifest `plugins` value (see 94).
32. [Go] New in X: Store "Install" now always uses Android's installer screen (you confirm). `getApkInfo`, `getDeviceSdk`, `installViaSystem` compile (javac vs API 25) but never ran on a device.
33. [Go] New in X: Zombie Donuts 2 (com.virtro.zombiedonuts2, minSdk 21, armeabi-v7a) installs by Android's rules, but whether it runs from OldUI-Go (it expects the Oculus home) is untested. Hashing 205 MB on the Go's CPU takes a while (progress is shown).
34. [Go] New in X: frame rate of the three new environments is unmeasured. Abstraction uses many soft alpha-blended fog layers (overdraw); Winter Lodge has 140k triangles. If one stutters, tell me which.
35. New in X: an old `/sdcard/OldUI-Go/environments/classic-home.scn` of exactly 27,512,942 bytes is the OLD Desert Trance and is read as Desert Trance. Any other classic-home.scn is the real Classic Home.
36. New in X: the APK grows by about 33 MB (three environments) plus the 19 MB Orbit Mail package.
37. [Go] Stage Y: the whole redesign was checked on the PC rig only. Text sizes, curvature and colours on the Go's lenses may differ.
38. Stage Y: still open from your Stage X test (planned for Stage Z): Zombie Donuts APK not found by the Store, Winter Lodge spawns under the floor, scrolling stops short of the bottom on the Go.
39. Stage Y: windows are flat, the Quest's are slightly curved.
40. Stage Y: Store home has no "featured" page (no reference yet); it opens on Games.
41. Stage Y: Gallery's big buttons are your picture folders (OldUI-Go can't cast or record).

## Fixed this line
- Env cards: never asked for storage permission (J). Environment folder was only scanned once (J). `user://` paths were mangled in Files (K).
35. [Go] New in YX: ApkInstaller (pre-flight + PackageInstaller session) compiles against API 25 but never ran on a device. Whether Zombie Donuts 2 installs is unknown; the cause of the earlier "App not installed" is probably on the headset (old copy with another key, or storage).
36. [Go] New in YX: scroll-to-bottom and the pointer-sticking fix are rig-verified only.
37. [Go] New in YX: curved windows are rig-verified only (render + physics rays); the Go's pointer path (ControllerPointer) is unchanged.
38. New in YX: the Classic Home icon may still be the wrong picture (a later fix).
39. New in YX: no Events app (needs Meta's servers; see notes).
40. New in YX: the Meta profile picture cannot be read by a launcher; the picture is chosen by hand.
41. New in YX: Files "Recents" only knows files opened from OldUI-Go's Files window.

42. New in YX: the 11 new environments' icons are my own stand-ins cut from PC renders (none were supplied).
43. [Go] New in YX: the new environments were only run on the PC rig. Memory and frame rate on the Go are unknown; Cascadia, Polar Village, Blue Hill Gold Mine and Oceanarium use 110-175 MB of textures.
44. FIXED in YX.1 (PC rig): environments showed dark or shard triangles. Causes: far scenery shrunk into the room, and texture-tearing decimation. See the YX.1 notes.
45. New in YX: Oceanarium has no fish, jellyfish, coral, seaweed or bubbles (Meta vertex-animation data that cannot be shown here).
46. New in YX: the APK is not built here; the build is about 400-450 MB (estimate).

47. [Go] New in YZ: pointer look (white / blue), slots, resize brackets and curved sizing are rig-verified only; the thresholds and fade are my measurements of your video.
48. FIXED in YX.1 (PC rig): the dock blue-on-hover was the grab pill under the dock turning light blue (not the gaze tint removed in YZ).
49. New in YZ: window growth keeps the bottom edge fixed (my assumption); the original's vertical adjustment is not implemented because it can't be identified from the references.
50. [Go] New in YZ: changing app permissions needs the headset's local adb port (127.0.0.1:5555). Without it the switches revert and explain. Java compiles against API 25, never ran on a device.
51. New in YZ: the app lock only guards launching from OldUI-Go; another launcher or adb can still start a locked app. A forgotten PIN needs Clear data on OldUI-Go.
52. New in YZ: no star ratings in App Locks (no rating data for sideloaded apps).
53. New in YZ: System apps can't be uninstalled by an app; the menu entry is greyed.

54. [Go] New in YX.1: every fix (dock hover, pointer colour, flat/curved windows, 12 rebuilt environments) is verified on the PC rig only. Nothing is tested on a Go; the APK is not built here.
55. [Go] New in YX.1: Cyber City (403k triangles), Polar Village (373k), Storybook (341k), Oceanarium (757k) and Blue Hill Gold Mine (505k) are heavy; Futurescape (256k) is just over the 250k guide. Seam-safe reduction cannot shrink their baked-lighting meshes further, and the older reducer tore textures. Frame rate and memory on the Go are unknown.
56. New in YX.1: Blue Hill Gold Mine shows blue banded stripes in the sky and is very dark; I could not compare it with the original look, so I do not know if that is correct.
57. New in YX.1: Cascadia has a dark rectangular card left of the big rock; it also appears when the environment is not reduced at all, so it is probably original, but unconfirmed. Cascadia's ring platform is clean only with the older UV-locked conversion (186k) used now.
58. New in YX.1: Storybook's jagged paper-cut leaves look like the papercraft style but I have no reference to confirm; its small textures are 256 px.
59. New in YX.1: the pointer counts anything under about 3 deg/s as "still" (white ray, dot shown). The thresholds (3 / 1.2 deg/s, 0.15 s) are my choice, not Meta's.
60. New in YX.1: the dock's flat status buttons (time, battery, Wi-Fi, avatar, bell) have never drawn a hover highlight (Godot flat buttons). Not blue, not changed.
61. New in YX.1: windows are flat at size 0.75 and below, fully curved from 1.0 up; where the Quest stops curving is not in the references, so those limits are a guess.
62. New in YX.1: the three-window layout makes the two side windows (size 0.55 to 0.72) flat, so they no longer wrap around you like the middle one; if you prefer them slightly bent, the limits are `FLAT_BELOW` / `FULL_FROM` in WindowCurve.gd.

63. [Go] New in YX.2: the Store downloader's Java engine was unit-tested on a PC JVM (25/25) and compiled against API 25, but never ran on Android. Old Oculus Go firmware may not trust a modern site's certificate; if so the Store shows the error code `tls` and the download fails cleanly.
64. [Go] New in YX.2: the hand-off to Android's installer (preflight + PackageInstaller session, unchanged since YX) cannot run on the PC; on the PC rig the Store stops at "Installing only works on the headset". The Store flow was tested up to that point.
65. New in YX.2: on the PC (and on an old plugin build without the native engine) the GDScript download engine is used. It checks size, SHA-256, zip structure and the manifest, but not every entry's CRC (the Java engine on the headset does).
66. New in YX.2: only Firefox Reality (real download tested), Zombie Donuts 2 (your own APK) and Orbit Mail (bundled, but needs Android 10, so blocked on the Go) have a working Get. Wolvic, Moonlight, GearboyVR, VirtualBoyGo, QuakeGVR and ALVR show their developer's release page only: release asset file names could not be listed from here and I did not guess any. F-Droid, VLC and Kodi are marked "not verified" because those sites are blocked from the build machine; run `tools/store_link_audit.py` on your PC.
67. New in YX.2: Firefox Reality 12.2 is marked "Reported to work", not "Works on Go": its manifest says Android 7.0 and arm64 (compatible on paper) but nobody has run it on a Go here.
68. New in YX.2: one download at a time; a download stops when OldUI-Go is closed and resumes (from the saved bytes) next time; there is no background download service.
69. New in YX.2: vertical window height is one shared offset for the whole row (-10 to +60 cm), not a per-window height, and the original Quest's behaviour is not verified. At -10 cm the windows' bottom bar can overlap the dock when you look down and the dock appears.
70. [Go] New in YX.2: window height drag, the Settings buttons and persistence are PC-rig verified only (drag simulated with scripted rays).
71. New in YX.2: Events cannot show Meta's event listings (they need Meta's servers and an account). Everything in Events is local: events you add or import. Reminders appear only while OldUI-Go is running (no background service). Imported calendars: repeating events (RRULE) are not expanded, and an event with a named time zone is read as this headset's time.
72. New in YX.2: the Store ledger (`user://store_ledger.cfg`) records what was downloaded and when, but there is no page that lists it; "Your apps" lists what Android reports as installed.
73. New in YX.2: files over the ~200 line guide: StoreActions.gd (430), StoreDlHttp.gd (415), EventsUI.gd (320), StoreCore.gd (260), EventsForm.gd (240), EventsWindow.gd (240). StoreLayout.gd (690) was already over. A split is planned, not done.
74. New in YX.2: the three old environment entries in the Store catalog (Classic Home, Winter Lodge, Abstraction) are still hidden from the Store as before; environments are chosen in Settings > Personalization.
75. [Go] New in YX.3: none of the Java (boot helper, watch service, usage-access reading, `/proc` scan) has run on Android. The decision logic passed 27 scripted tests on a PC JVM and everything compiles against API 25. Which package the Go's stock home reports (assumed `com.oculus.vrshell`, `com.oculus.vrshell.home`, `com.oculus.home`) is from code and package lists, not from watching a real Go. If the home reports another name, returning will not happen; the Return log shows which package was in front.
76. [Go] New in YX.3: returning needs Usage access. Without it the switch does nothing (the page says so). The Allow button tries the local debug service first (same one silent install uses), then Android's Usage access screen (may not exist on the Go's firmware), otherwise shows `adb shell appops set <package> GET_USAGE_STATS allow`. Not tested on a Go.
77. [Go] New in YX.3: the Oculus-button universal menu may look like "the app closed" to the watcher, because the stock home is in front while the app is only paused. The wait setting is the only protection (default 5 s; the menu stays usable if you answer faster). If the menu keeps getting interrupted, raise the wait or turn the option off. A crash or force-close is detected through `/proc` and returns in about a second; if the Go hides other apps' processes (newer Android does), only the wait applies.
78. New in YX.3: boot start depends on Android delivering BOOT_COMPLETED to OldUI-Go. That is not sent to an app that has never been opened since install or update ("stopped state"), so after installing a new build, open OldUI-Go once by hand. The Settings page shows whether a boot signal was ever received. Whether the Go sends QUICKBOOT_POWERON or only BOOT_COMPLETED is not known.
79. New in YX.3: the helper service is never restarted by Android; if the system kills it during a long app session, OldUI-Go simply does not come back for that launch. There is no persistent notification or foreground service (the Go's Android 7.1.1 does not require one for this).
80. New in YX.3: apps started some other way (the Oculus home, adb, another app) are never watched or returned from; only apps launched through OldUI-Go. Apps that quit by opening the Oculus home on purpose and then relaunch themselves can end up with at most 2 returns per launch.
81. New in YX.3: the options default to "start at boot: on" (as before) and "return: on, but inert until Usage access is allowed". `ReturnWatchService.java` is 213 lines, a little over the ~200 line guide; every other YX.3 file is under it.

82. [Go] New in YZ.4: the whole real-browser path has never run on Android. Java compiles against API 25 and the tab logic passed 51 JVM tests; the Godot side was tested with a stand-in plugin; the test page passed in desktop Chrome only.
83. [Go] New in YZ.4: the Go's WebView package and Chromium version are unknown. Modern sites depend on it. Browser menu shows it; Recovery > Compatibility too. Below Chromium 80 many sites will fail and the GeckoView spike (`spikes/gecko/`, not built) becomes the next step.
84. [Go] New in YZ.4: the hardware path (VirtualDisplay + Presentation + ImageReader) is Chromium's documented way to snapshot a WebView with video/WebGL, but it is unproven inside the Go's VR-mode activity. If no picture arrives within 6 s the browser switches to software drawing (no video, no WebGL) and says so.
85. [Go] New in YZ.4: the cost of copying 1-3 MB frames to Godot, the real pictures per second, CPU and RAM per live tab are unmeasured. The 2-live-tab default and 15 pictures/s cap are estimates, not measurements.
86. New in YZ.4: no DRM (Netflix, Disney+, most paid streaming will not play); no `blob:`/`data:` downloads; no file uploads; camera, microphone and location are always denied.
87. New in YZ.4: pop-ups open as a tab only on a user tap; JS `confirm`/`prompt` are cancelled; `alert` text only appears in the status line.
88. New in YZ.4: the on-screen keyboard opens only after you tap a text field (a page can't pop it up by itself); a field focused by script alone won't open it. Keys that have no hardware key (emoji, some accents) are inserted by script and may not work in every editor.
89. New in YZ.4: on API 25 the WebView runs in one process: a hung page can freeze the whole browser. Close the tab or the Browser window; the launcher itself is separate Godot code, but a WebView crash can still take the app down.
90. New in YZ.4: an `OldUIGo` JavaScript object (focus/blur reporting only) is exposed to every page and frame.
91. New in YZ.4: minimising the Browser window pauses the page, so audio and downloads' page scripts stop; Android's DownloadManager downloads continue.
92. New in YZ.4: the Lab switch "Real web browser" now defaults to on (it is still switched off by Recovery safe mode). If the Java plugin is not loaded the browser falls back to the reader by itself and says why.
93. New in YZ.4: files over the ~200 line guide: `WebViewPlugin.java`, `BrowserWeb.gd`, `BrowserWindow.gd` (already over before). The browser test page files are plain ES5 so old WebViews can run them.
94. New in YZ.4 (found on first install, fixed in YZ.4b): the browser plugin did not load because the manifest's `plugins` value (`AppManagerPlugin|VolumeKeyPlugin`) did not name it, and Godot 3.2.2's plugin registry skips any `org.godotengine.plugin.v1.*` entry that isn't named there. Checked against the Godot library bytecode and the 3.2.2 editor binary (the exporter only rewrites the literal placeholder `plugins_value`, so this hard-coded value is never replaced and your `export_presets.cfg` plugin lines don't matter). Earlier YZ.4 notes, and my first answer to your report, wrongly blamed the preset file. Fix: the value is now `AppManagerPlugin|VolumeKeyPlugin|WebViewPlugin`.
95. [Go] New in YZ.4c: on the first install the browser window stayed empty ("0 pictures/s") although a page loaded. Cause unknown (candidates: byte[] return not supported by Godot's plugin bridge, or the page not drawn on the virtual display). YZ.4c adds Browser menu > Diagnostics, `OldUIGoWeb` logs, blank-picture detection with software fallback, and a file hand-over fallback. None of this has run on a Go.
96. [Go] New in YZ.4d: **no sound from videos** (reported on a Go with 4c). Cause unknown. Browser menu > Sound test and the Diagnostics sound lines are meant to tell whether Android's output, the page's audio, or the video itself is silent. Nothing in the code mutes the WebView. Not fixed.
97. [Go] New in YZ.4d: speed and sharpness changes (no picture-rate cap, Sharp by default, bigger page) are untested on a Go; a bigger Sharp picture costs more per frame, so it may be slower, not faster, on some pages. Menu > Picture (Fast/Balanced/Sharp) and Diagnostics (ms per picture copy) are there to tune it.
98. New in YZ.4d: with the side buttons hidden, the Reader/Type buttons are reached through the Browser menu ("..." in the toolbar) and by tapping a text field.
99. [Go] New in YZ.4e: which Android page opens for "Unknown sources" on the Go is untested. On Android 7 the code opens Security settings (the switch is there); if the Go's build moves it, the fallback opens the main Settings app. The detection of the switch (Settings.Global/Secure `install_non_market_apps`) is also untested on a Go; if it can't read it, it says nothing and lets Android show its own pop-up.
100. [Go] New in YZ.4f: "Allow installing apps" needs the headset's local debug bridge (adbd on localhost TCP) to be reachable; the Files app install uses the same bridge, so if Files installs work this should too. Not run on a Go. Known 4e problem it replaces: the Go has no Security settings page, so the settings-page button in 4e did nothing useful (99 is superseded).
101. [Go] New in YZ.4g: whether the Go's own settings app has the per-app "Install unknown apps" page, and whether it can be pressed in VR, is untested (the pop-up's Settings button could not be pressed). If neither the page nor the debug bridge works on a headset, the only route left is Android's own pop-up or a PC command (`adb shell settings put secure install_non_market_apps 1`). 100 is still true for the debug-bridge button.
102. [Go, workaround] Installing from the Store needs a one-time PC command per headset (`adb shell settings put secure install_non_market_apps 1`). No in-headset route was found. 4h results about why the in-app buttons said the method was missing were never reported; cause unknown.
103. [Go, untested] Menu Lab / session menu (YZ.5a): whether the probe receives volume broadcasts while another VR app is in front, whether OldUI-Go can come forward over a running VR app without a black screen, whether Quit really ends the other app, and whether Resume keeps its place are all unknown until tested on the headset (hypotheses H1-H7 in the YZ.5 notes).
104. [Design limit] The Oculus button itself cannot be detected or replaced (documented by Meta). Triggers are volume pattern, optional system-log exit-dialog sighting (needs READ_LOGS from a PC) and optional accessibility keys (needs the probe switched on from a PC).
105. [Go, untested] An app that Meta's shell keeps alive may survive killBackgroundProcesses; the menu says so instead of claiming it closed.

106. [Go, untested] v49 look (dock, library, window bar) was matched by eye from six small screenshots; sizes, colours and tile art are approximations, and the dock tiles are 48 px (smaller than v47's 64 px) so pointing at them on the Go may feel different.
107. [Missing] v49 library tile hover caption ("Open", name, date) is not built.
108. [Design] Profile: no Meta account or 3D avatar on the Go; Switch Account and Edit Avatar are local alternatives and say so. v47 uses the same layout as v49 (only v49 was shown in the references).
109. [Minor] After "Choose a picture" the Settings > Profile Picture page is shown, not the Profile page.
110. [Found, not changed] `has_method()` on the Android plugin always returns false in Godot 3.2.2 (source: JNISingleton only overrides call). Scripts that gate on it: StoreInstall.supported() (so Store installs use the older Bundled.install path, not the session installer), StoreDownloader (native downloader never used; GDScript downloader runs), StoreSource probeStart (GDScript probe). That is very probably the real cause of bug 102. NOT changed because switching those paths on would activate untested native code on a flow that currently works; PluginHas.gd is ready if the user wants them switched on.
111. [Go, untested] Recents from Android usage statistics: needs Usage access allowed and the APK re-exported; system packages are left out on purpose.


112. [Open] Dock recent apps still empty on the headset after YZ.6b (user report). Not reproducible on the PC (the dock shows recents there, checked with a screenshot). Code path read end to end: every launch goes through AppManager._launch_unlocked which records last_launched and rebuilds the dock. Not found by reading. YZ.6c adds the "Where recent apps come from" counts to find the step that loses the apps on the headset. Needs a screenshot of that page from the Go.
113. [Go, untested] The session card (YZ.6c look) and the Menu Lab trigger bringing OldUI-Go forward: the trigger was reported to bring OldUI-Go forward on the Go; whether the card then shows in the right window has not been confirmed.

114. [Open] The session card did not open on the Go after the Meta-button trigger (YZ.6c). YZ.6d adds log lines and a timer; still needs a Menu Lab log from the Go to find the real cause.

115. [Go, untested] YZ.6e: the card should now open when Meta's menu comes up or when the return watcher brings OldUI-Go back with the app still running. This is a hypothesis from reading the return-watcher code (user: after the Meta button, about 3 s later he is back in OldUI-Go on the page he left, no card).
\n
116. [Go, user-confirmed 2026-12-13] YZ.6e: the session card now opens after the Meta button ("IT WORKS GREAT"). Bugs 113, 114 and 115 are resolved on the Go. Which of the two new triggers fired was not reported.
117. [Go, untested] Everything in Stage Z (v50) is PC-rig only. Tooltip quad above the dock, gradient window texture and Library tiles need a headset check (readability at Go resolution, performance of the blurred-icon tiles).
118. [Open, Stage Z still to do] v50 parts not built yet: Notifications filter as a popup, Profile v50 details (round dots button, layout spacing), Files Grid/List layout, App Library full-page search (v50 uses a page with back arrow; ours is the keyboard overlay), dock glyph hover animation (frames unclear in footage), Settings masonry tile heights. Until then those areas use the v50 colours and corners on the existing layout.

119. [Go, untested] Camera: recording (MediaCodec encoder), Send to PC on real Wi-Fi, and the screenshot of all windows have only been run on the PC rig (fake recorder, curl against the web server). Large-file chunking untested. Recording covers OldUI-Go windows only, no audio, not the Browser page.
120. [Go, untested] Scrolling changes (sub-pixel scroll, proportional touchpad scroll, glide). The reported problem was not specific; bug 38 (stops short of the bottom) is still unverified.
121. [Go, untested] Dock transparency, battery %, hover effects, library tiles in v47/v49 are PC-rig verified only.
122. [Go, untested] Meta-button card timing (smaller waits) and browser speed (Balanced default, HTTP cache): no measurement on a Go yet.
123. [Go, untested] Environments re-converted in Stage Z.c (cascadia, oceanarium, polar-village, storybook) and the EnvStrip/render_priority fixes. PC rig renders look right; whether they still glitch on the Go is unknown. Cascadia still has some black panels at the window openings in the rig (unknown whether they are the original's dark interior). Oceanarium (433k triangles) is still the heaviest map. Space Station still has a dark wedge with thin legs on the floor under the spawn point: it is part of the room mesh, not a separate object, so it was not removed.
124. [Go, untested] Controller model and hand detection: ARVRController.get_hand() / controller id may not report the Go's handedness; use Settings > Hands and Controllers > Controller hand to override.
125. [Open] Library list view rows (v47/v49) still use letter placeholders (only the grid uses the v50 tiles).
126. [Open] Store: the gates for native install/uninstall still use has_method (bug 110).

127. New hover/click sounds (Stage Z.c) are untested on a Go. The hover tick is a quiet ~490 Hz tone (peak 0.10 vs the click's 0.35) and the Go's small speaker may make it hard to hear; the level is one number in the build step, easy to raise. Uses the existing Sfx volume setting.
128. [Go, untested] Scrolling rewrite (ScrollFix): fixes the bottom bounce on the rig; the "snaps to top when you scroll" report was not reproduced, so unverified.
129. [Open, cause unknown] Keyboard lag spike (search in Settings, Library, Browser, Store): not reproducible on the PC rig. Library search is debounced now; the rest is a hypothesis until a Go test.
130. [Go, untested] Session card window: its placement (0.95 m in front of the head, a little low), pointer hits and the "running" bar logic are rig-only. The bar only knows apps it saw open; an app closed through Meta's own menu keeps the bar until you Quit it from the card.
131. [Go, untested] Controller: new model, held hand and body-yaw anchor. If the pointer now feels too fixed when you turn, the 25-degree dead zone is one constant (BODY_DEADZONE).
132. [Open] Storybook failing on the Go: root cause not found (rig loads it). The fix assumes a stale copy on the headset; if it still falls back, the notification text now holds the load error: send it.
133. [Open] Cascadia "random objects" and Mountain Study "glitched textures": not reproduced in the rig; a guess was applied to Cascadia only. Screenshots needed.
134. [Go, untested] Grab/release sounds (41 ms / 25 ms), Paradiso (new map, 175k triangles), YouTube VR Store page (APK not bundled; install from a file you copy to the headset). Packaging note: the full zip would now be about 413 MiB, over the 400 MiB upload limit, so the next package will be an overlay zip with only changed files (it expands over the previous build the same way).
135. [Go, untested] Repeat flag fix (EnvRepeat.gd): rig-verified on Mountain Study and Cascadia only. Paradiso's water and the other 6 maps in the list were not looked at one by one. If a map still shows smeared stripes, send a picture and the map name.
136. [Go, untested] Pointer arm model (ARM_LEN 0.30 in ControllerPointer.gd). If the remote swings too far or too little it is one number. The controller model itself is still the Z.d one; a reference picture of the real remote was promised.
137. [Go, untested] TouchScroll.gd glide rules. If scrolling is still wrong, pull /sdcard/OldUI-Go/trackpad-diag.txt and scroll-diag.txt (adb pull) and send them.
138. [Fixed in source, Go untested] YouTube VR not listed in the Store: stale script copy of the catalog. The APK is still not bundled; the Install button needs the file on the headset.
139. [Go, untested] Dock: Profile pin, divider, running bar position, 7 pins (dock gets wider), one-tap Quit that closes the card.
140. [Go, untested] Browser New Tab page (BrowserHome.gd). The tiles are plain coloured shortcuts; the "From the web" links are ordinary websites (not tested on the Go's WebView, WebXR pages may not run there).
141. Storybook removed (bug 132 closed by removal).

142. [Fixed in source, Go untested] YouTube VR had only a placeholder "YV" tile in the Store; cover art added.
143. [Go, untested] Touchpad scrolling threw the page to the top. Suspected cause: the Go does not report the finger lifting, so a new touch elsewhere on the pad counted as one huge swipe the other way. TouchScroll.gd now treats a sudden jump in position as a new touch. CONFIRMED by the user on the Go with stageZf ("scrolling is great now").
144. [Go, untested] Profile tile removed from the Library (not a bug: your request); still on the dock and in Settings.
145. [Go, untested] Dock Profile pin removed; Store shows Oculus Go: Tested / Gear VR: Not tested.
146. [Go, untested] Window push/pull by touchpad and lock-to-dock (Stage Z.1 part 1). Direction of 'forward' on the pad is a guess (reverse option in Experimental). Open questions: what happens when a locked window's app is closed/reopened (it stays locked), and several windows locked at once.
147. [Go, untested] Window step 2: app clicks replace a window (middle for the dock, the clicked window for in-window clicks); the replaced window is minimised to the tray, not closed (a choice of mine: it keeps Browser tabs / Files folder). Quick Settings still adds a window.
148. [Go, untested] Locking a window to the dock hides the other windows; unlocking brings them back. If you lock a window, close it with X, the hidden windows come back at once (apply_visibility). Open: dragging a new app out while locked is not defined yet.
149. [Go, untested] The dock carries the windows (slots are measured from the dock yaw; dock height moves the shared row height). The dock used to be independent, so a saved layout with a turned dock now puts the windows round the dock.
150. [Go, untested] Dragging an app out of the dock / Library to a window spot (DockDragOut.gd): hold time 0.45 s, "out" = pointer 0.28 m above the dock. Spots are far apart with big windows (up to 72 degrees). Installed (non-window) apps cannot be dragged. Gaze / mouse have no trigger so they cannot drag. The carried icon is billboarded at the pointer.
151. [Go, untested] Window size limit lowered to 1.5 (was 2.0), estimated from the user's resize video. Saved bigger windows are clamped on load.
152. [Go, untested] Bigger windows now stand further back (DEPTH_GAIN 0.8). Windows replaced by another app are hidden without a tray button.
153. [Go, untested] Window stuck locked to the dock / would not grow (Z.2 test). Fix: push direction flipped by default (thumb back = bigger), unlock by either swipe direction or by raising the pointer, lock needs more pull, pad guard 0.9 s. Cause is a hypothesis; window-push-diag.txt will show the real pad numbers.
154. [Go, untested] Back button toggles the dock; quit_on_go_back is off while that is enabled. If Back does nothing or quits on the Go, send /sdcard/OldUI-Go/input_log.txt.
155. [Fixed in source, Go untested] The pad resized windows (huge) instead of moving them forward / back. It now only changes the distance (WindowPush.NEAR/FAR/GAIN); size is for the corners.
156. [Fixed in source] Experimental page lacked the reverse-push and Back-dock switches. Back button number for the Go is unknown: learn it in-app (Find the Back button).
157. [Closed, no change] Dock pill carries all windows: that is what the user wants (he retracted his complaint after testing).
158. [Fixed in source, Go untested] Long-press on dock icons / tiles did nothing: the Go injects press+release at once. Click is held back and replayed on a tap.
159. [Open question] Can the Go's microphone be read by this app at all? Settings > Experimental > Microphone test answers it (Stage Z.4, untested on a Go). No voice typing / mic key until it passes.
160. [Open, Go untested] New keyboard, auto-correct and Explore are only checked in the PC rig. First Go checks: keyboard placement under the window, typing with the pointer, emoji page speed (64 px images), Back key restores text.
161. [Known limit] Auto-correct covers 9 languages from word lists of the most common words only (names and rare words are left alone; 2-edit typos not fixed); Korean and Japanese layouts are not built yet (greyed in the language list). Non-English lists only checked in the rig.
162. [Known limit] Explore has only 3 Store listings to show (Firefox Reality, YouTube VR, QuakeGVR); 'Recent apps' icons come from Android and show only for installed apps.
163. [Known limit] Sleep timer only works while Horizon Classic is in front; it cannot power off the headset or close other apps (Android does not allow an ordinary app to do either). A real "stop the video in YouTube VR" would need a foreground service plus a permission and is NOT built.
164. [Open, Go untested] Copy / paste: no cursor or selection in our text boxes (whole-line copy, paste at end); whether Android's clipboard accepts the text on a Go is unknown.
165. [Open, Go untested] Wi-Fi Transfer: tested only against the PC rig (curl and headless Chromium). Unknown on the Go: whether the Go's Wi-Fi address is found and shown, whether another computer can reach the port through the Go's network, and whether Android lets the app write to /sdcard/OldUI-Go. If the page shows "no Wi-Fi address found", use the address in the router's device list.
166. [Known limit] Wi-Fi Transfer is plain http (not encrypted) and protected by a PIN and the private-network check only; use it on a home network. It stops when Horizon Classic goes to the background, so a transfer in progress ends if you open another app.
167. [Known limit] Reading list keeps the link and title, not the page text; no offline reading. Moving the list between devices is not built.
168. [Known limit] Controller battery in Quick Settings is not possible for an app: the Go controller reports 0 to apps (developer reports, not tested here), and only Meta's system menu shows it.
169. [Resolved: user confirmed on the Go in Z.5 that Back works] Back button default: button 1 is assumed to be Back on the Go (from the Oculus Remote layout, not confirmed). If wrong, use Settings > Experimental > Find the Back button and send input_log.txt.
170. [Resolved: user confirmed on the Go in Z.5 that the mic test works; which rate/source worked was not reported] Microphone test failed on the Go in Z.4 (exact error not seen). Z.5 tries more rates and sources and writes /sdcard/OldUI-Go/mic-test-log.txt; if it still fails, that file says why. Possible: the headset blocks the mic for third-party apps.
171. [Known limit] QuakeGVR is bundled (11.6 MB larger app and zip) because no download link could be verified; it is the file the user supplied. Other Store apps with a verified link still download.
172. [Open] Choppiness reported with the keyboard CLOSED was not reproduced: the rig shows idle frame time equal to Z.3. Needs the user to say where (which window, which action) on the Go.
173. [Fixed in source, Go untested] The emoji page was empty and autocorrect never ran on the Go: the export preset is "export all resources" with no include filter, which does not carry plain .json files into the APK (res/emoji/emoji.json and res/words_*.json were missing there; the PC rig always had them). They now travel as base64 inside scripts (scripts/kbdata/*.gd, made by tools/gen_kb_data.py; run it after editing the json). Verified in the rig with the .json files removed. Other plain files read by path may have the same problem (res/ca-bundle.crt is only checked with file_exists in Recovery.gd; not looked into).
174. [Fixed in source, Go untested] Keyboard stalls found by measuring: first Space loaded the word list on the main thread (86 ms in the rig, a guess of far more on the Go, but on the Go the list was missing, see 173, so this would only have appeared after 173 was fixed); Backspace rebuilt every key (2.2 ms in the rig). The word list is now read and indexed on a background thread 8 s after start (or when the layout changes), Backspace relabels in place. Still NOT confirmed to be the cause of the lag the user feels on the Go.
175. [Open, cause unknown] Keyboard still lags on the Go (user, Z.5: "maybe 20% better"). Z.6 reduces what runs while typing (other windows refresh 1x/s instead of 4x/s while the keyboard is open, the input log is not written to the SD card meanwhile, the typed-in window is redrawn on each key) and adds a flight recorder: after typing, /sdcard/OldUI-Go/keyboard-perf.txt lists every frame slower than 45 ms with engine-measured script/physics time, draw calls and which windows were redrawing. Please send that file.
176. [Untested on a Go, never run on a device] Voice typing (mic key): VoiceDictation.java uses the Vosk offline recognizer through reflection; build.gradle pulls com.alphacephei:vosk-android:0.3.47 and net.java.dev.jna:jna:5.13.0@aar when gradle.properties has oldui_voice=true (default); minSdk raised 18 -> 21 (the Go is API 25). The versions and the English model URL (alphacephei.com/vosk/models/vosk-model-small-en-us-0.15.zip, with a fallback to /kaldi/models/) come from web search results; this sandbox cannot reach Maven Central or alphacephei.com, so none of them was downloaded or checked. If the Gradle export fails, set oldui_voice=false. English only for now. Only the GDScript side was run (with a stand-in plugin); Java compiled against the API 25 stubs.
177. [Done in source] Suggestion bar in the keyboard strip (3 slots: typed word, then up to 2 suggestions; blue = what Space would swap in). Tap to apply; Backspace right after puts the typed word back. Uses a delete-index lookup (no scanning of the word list).

## 178. Notifications panel, pop-up banner, app-update notices and sideloaded Store page are untested on the Go
Built and rig-checked on the PC only. Android's version/installer info (`getAppDetailsJson`) and the real icon path are exercised only on the headset.

## 179. Z.7 fixes are untested on the Go
Notifications in the middle window, real close, dock dashes, Library search X, emoji in search fields, mic next to .com, the further lag cut (render_once / max_active), nine voice languages and the sideloaded-app name: PC rig only. Voice model names for it/nl/ru and the Hugging Face mirror URL are unverified.
## 180. Emoji in fields only covers the keyboard's own 616 emoji
Emoji pasted from elsewhere that the keyboard has no picture for still show as nothing in the app's own text fields (Godot labels have no colour emoji). Web pages show them normally.
