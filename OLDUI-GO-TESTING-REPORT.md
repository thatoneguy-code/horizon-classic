# Testing report

Three separate columns. "Not tested" means not tested, not "probably fine".

| Feature | PC simulation (Godot 3.2.2 under xvfb) | Android build | Real Oculus Go |
|---|---|---|---|
| Environment scan / diagnostics / report file | tested (J) | not tested | not tested |
| Storage permission request | cannot run on PC | not tested | not tested |
| Bubbles / Classic Home load | tested (25 ms / 0.6 s on PC) | not tested | not tested |
| Slider drag through the 3D panel (synthetic ray calls) | tested (K) | not tested | not tested |
| Files: info, rename, copy (6 MB chunked, md5 verified), move, paste, name validation | tested (K) | not tested | not tested |
| Gallery: sort modes, slideshow speed, confirm-delete | tested (K) | not tested | not tested |
| Store: catalog (11 entries), download via local http server, SHA-256 match/mismatch, 404 message, cancel, progress | tested (K, local server only) | not tested | not tested |
| Store: HTTPS download from a real site | cannot (sandbox) | not tested | not tested |
| Browser: local pages, links, history, tabs | tested (E2) | not tested | not tested |
| Settings pages (19) build without script errors | tested (I, re-run K) | not tested | not tested |
| Lab switches, themes, accent colours | tested (H) | not tested | not tested |
| Dead-button scan: every enabled button on all settings pages has a handler (24 pages) | tested (M) | not tested | not tested |
| Files: folder copy (nested folders, empty folder, 3 MB file, unique "proj 2" name, diff -r identical) | tested (P) | not tested | not tested |
| Built-in environments: 8 bundled scenes load async (22-921 ms, 2-31 slices), selection saved, failure message path | tested (R, software GL) | not tested | **NOT tested** |
| Store environment installer: download, SHA-256 ok/bad, 404, not-a-scene rejected, use now, remove (local http server) | tested (R) | not tested | not tested |
| Store "Installed" badge by package (mock list only) | tested (R, mock) | not tested | not tested |
| Library: system apps hidden, filters, search/recents/pins respect roles (mock list) | tested (R) | Java compile-checked only | **NOT tested** |
| Environment manager: import (valid / script-carrying / junk file), replace bundled id, backup, restore, remove, favorites, manifest + thumbnail override | tested (T, rig) | not tested | not tested |
| Environment load/unload memory: 3 cycles over 3 environments + dome | tested (T): nodes/objects/texture MB return to baseline | not tested | **NOT tested** |
| Library shows system apps by default; toggle; own-app entries open Files/Store | tested (T, mock list) | not tested | not tested |
| Smoothness test page: full run, report file written, state restored (tab/layout/background) | tested (U, software GL; the PC numbers are not Go numbers) | not tested | **NOT run - this is the tool to use on the Go** |
| Personalization page build time (lazy thumbnails) | 52 -> 28 ms first open, 14 -> 8 ms repeat (U) | not tested | not tested |
| Smoothness: ViewportGovernor (idle refresh, wake on pointer, hidden=off), A/B frame times, env background load + cancel + fallback | tested (Q, software GL) | not tested | **NOT tested - needs a Go** |
| Library tiles / dock follow Corner roundness (Sharp, Normal, Round screenshots) | tested (O) | not tested | not tested |
| Browser text size / hide / restored-tab reload, Gallery hide, dock unread badge, corner roundness | tested (L) | not tested | not tested |
| Android-only "storage unreadable" messages in Files / Gallery | cannot run on PC | not tested | not tested |
| Laser pointer / trigger / touchpad scroll | cannot (no controller) | not tested | not tested |
| Screenshot pill saves an upright PNG (v-flip handled) | tested (V) | not tested | not tested |
| App menu App info / Uninstall (menu layout, own/system apps excluded) | screenshots only (V) | not tested | not tested |
| Java: launchAppInfo / uninstallViaSystem / openFileWithSystem | javac compile only (V) | not tested | not tested |
| Video tap in Files | PC message tested (V) | not tested | not tested |
| Environment export, startup modes keep/random/cycle | tested (V) | not tested | not tested |
| WebViewBridge.gd with a fake plugin (frame -> texture, tap, scroll, state) | tested (V) | not wired in | not tested |
| Startup log script errors | 0 (V) | not tested | not tested |
| Built-in .ogv player (play, pause, restart, close, bad-file message, aspect ratio) | tested (W, 320x180 test clip) | not tested | not tested |
| Media page (scan, list, ogv plays, mp4 hands off) | tested (W) | not tested | not tested |
| Store env card thumbnail for installed env | tested (W, screenshot) | not tested | not tested |
| Stage X: window bar (close/minimise left), tray, dock restore for files/gallery/browser/launcher, close | tested (rig: open/minimised/min_order states, 0 script errors) | not tested | **NOT tested** |
| Stage X: bottom drag pill grab, move, drop (head-ray) | tested (yaw/y change, grab cleared, layout -> free) | not tested | **NOT tested** |
| Stage X: scroll to bottom: Settings Store and Personalization pages reach the exact end (scroll + view height = content height); Files/Library not separately measured | tested (synthetic wheel steps) | not tested | **NOT tested** |
| Stage X: side layout with Browser as the second window | script error found and fixed (rig) | not tested | not tested |
| Stage X: Desert Trance sky + far-object pull-in + alpha cut-outs | tested (renders from 5 angles, camera far=100 like the Go) | not tested | **NOT tested** |
| Stage X: Classic Home (real), Winter Lodge, Abstraction load and render | tested (5 angles each, load 0.4-0.6 s software GL) | not tested | **NOT tested** |
| Stage X: Abstraction fog kept as alpha blend (was grey blobs as cut-outs) | tested (before/after renders) | not tested | **NOT tested** |
| Stage X: picker / Store environments cards with thumbnails | tested (screenshots) | not tested | not tested |
| Stage X: Store bundled app copy, SHA-256 check, package check (Orbit Mail) | tested (copy identical, hash matches) | javac only for Java | **NOT tested** |
| Stage X: Orbit Mail "can't install, needs API 29" message | tested (rig, device API assumed 25) | not tested | **NOT tested** |
| Stage X: "use the file already on the headset" (Zombie Donuts 2, 205 MB): chunked SHA-256, file unchanged afterwards | tested (hash cad1deed... matched, source file hash identical after) | not tested | **NOT tested** |
| Stage X: Android installer hand-off, Open app, installed detection | cannot run on PC | javac only | **NOT tested** |
| Stage X: WebView browser with a fake plugin (enter, load, tap, scroll, type, reload, back, reader fallback) | tested | javac only | **NOT tested** |
| Stage X: dead-button scan, 24 settings pages | tested (0 dead) | not tested | not tested |
| Stage X: startup / regression scripts | 0 script errors apart from the known upstream UpdateChecker one | not tested | not tested |
| Stage Y: every redesigned page renders (Library, dock, Store home/filters/product/More Info/Wishlist, Settings home + 9 categories + new sections, Quick Settings, Notifications, Files, Gallery, Browser, Virtual Environment) | tested (screenshots, 0 script errors) | not tested | **NOT tested** |
| Stage Y: dead-button scan, window minimise/restore/close, pill drag | tested (0 dead, same results as Stage X) | not tested | **NOT tested** |
| Stage Y: smoothness bench | within Stage Q/X run-to-run range (software GL) | not tested | **NOT tested** |

Known test limits: the rig runs thousands of frames per second, so timing/animation/power behaviour says nothing about the Go.
| (YX) Dock: pin/unpin system apps, max 5, recents after divider, re-pin order | tested (rig) | not tested | not tested |
| (YX) ApkInstaller.java / AppManagerPlugin.java | javac vs API 25 + stubs | not tested | **NOT tested** |
| (YX) Store "can't install" page | rendered (rig) | not tested | not tested |
| (YX) Zombie Donuts 2 APK integrity + v1/v2 signature | verified on PC (python) | not tested | **install NOT tested** |
| (YX) ScrollFix: last item visible on 21 Settings pages, Library, Store, Files | tested (rig) | not tested | **NOT tested** |
| (YX) Curved windows: render, pointer rays at the edges, 3-window layouts | tested (rig) | not tested | not tested |
| (YX) Notifications page (tabs, filter, menu, mute, empty state) | tested (rig) | not tested | not tested |
| (YX) Profile Picture picker (scan, thumbnails, choose, clear) | tested (rig, fake /sdcard) | not tested | not tested |
| (YX) Files card grid, item counts, Recents, sort/find icons | tested (rig) | not tested | not tested |
| (YX) Dead-button scan, 36 settings pages | 0 dead (rig) | not tested | not tested |

| (YX) Dock: "Recent apps" label renders, clear recents, recents never contain pinned apps, 5-pin limit | tested (rig) | not tested | not tested |
| (YX) Dock pins and cleared recents survive an app restart | tested (rig, two runs) | not tested | not tested |
| (YX) Settings > Apps page dead-button scan | 0 dead (rig) | not tested | not tested |
| (YX) Gallery renamed Camera (dock, Library, title, tooltip, Settings text) | strings checked, rig starts clean | not tested | not tested |
| (YX) 12 new environments: validator, floor under spawn, eye-height render, load | tested (rig, software GL) | not tested | not tested |
| (YX) Oceanarium / Storybook load and A -> B -> A switching | tested (rig) | not tested | not tested |
| Stage YZ: pointer look state machine (still / sweep / stop / drift) | tested (unit, rig) | not tested | **NOT tested** |
| Stage YZ: three slots - drop, swap, 4th window, reset; resize rays; curved render | tested (rig) | not tested | **NOT tested** |
| Stage YZ: "..." menu (user / system / own app), Details, Permissions toggles (stand-in data) | tested (rig, screenshots) | Java javac-checked only | **NOT tested** |
| Stage YZ: PIN lock - create, wrong, right, dock launch with Library minimised, remove, uninstall gate | tested (rig) | not tested | **NOT tested** |
| Stage YZ: Settings > Apps pages (7 pages), dead-button scan 0 dead, bulk lock | tested (rig) | not tested | not tested |
| Stage YZ: real permission read / change through local adbd | cannot (no Android) | not tested | **NOT tested** |

| Stage YX.1: dock hover - all 12 buttons + background + grab pill, colour measured before/during hover | tested (rig): no blue anywhere | not tested | **NOT tested** |
| Stage YX.1: pointer blue/white state machine (13 stop/move steps, uneven frame times, dropout) | tested (unit, rig): 13/13; old logic 2 fail | not tested | **NOT tested** |
| Stage YX.1: 16 environments load and render from spawn in 6 directions (12 rebuilt + 4 confirmed unchanged) | tested (rig, software GL) | not tested | **NOT tested** |
| Stage YX.1: environment validator (all 16), 0 errors; heavy-triangle warnings on 6 | tested (rig) | not tested | **NOT tested** |
| Stage YX.1: floor under the spawn visible in all 16 | tested (rig, pitch -35 view) | not tested | **NOT tested** |
| Stage YX.1: flat small / curved large windows - sag at sizes 0.55-2.0, three layouts, chrome bar, rays at centre/edges | tested (rig) | not tested | **NOT tested** |
| Stage YX.1: slots (drop, swap, 4th window, reset) after the curve rewrite | tested (rig) | not tested | **NOT tested** |
| Stage YX.1: startup check, dead-button scan (43 pages, 0 dead), combined run (environment + 3 windows + dock hover + pointer) | tested (rig) | not tested | not tested |
| Stage YX.1: Go frame rate / memory with the heavy environments | cannot (no Go) | not tested | **NOT tested** |
| Stage YX.2: download engine (Java), 25 scenarios vs fault-injecting server: resume, cut connections, no-Range server, changing file, redirects, 404/503, wrong hash, corrupt, truncated, not an APK, cancel, duplicate Get | tested (PC JVM, 25/25) | javac against API 25 clean; never run on Android | **NOT tested** |
| Stage YX.2: download engine (GDScript), same 20 scenarios | tested (rig, 20/20) | n/a (PC engine) | n/a |
| Stage YX.2: real download of Firefox Reality 12.2 (79.65 MB) across a cross-host redirect, then manifest read (API 24, arm64) | downloaded OK through the Java engine on a JVM; not through the GD engine | not tested | **NOT tested** (not installed or run) |
| Stage YX.2: Store window - opens from dock/Library, home, categories, product pages (idle, downloading, paused, ready, armed, failed, 404, too-new Android, no download), More Info | tested (rig, screenshots) | not tested | **NOT tested** |
| Stage YX.2: Store flow Get -> progress -> pause -> resume -> verify -> "tap again to install" | tested (rig, local server) | not tested | **NOT tested** |
| Stage YX.2: hand-off to Android's installer | cannot (no Android) | not tested | **NOT tested** |
| Stage YX.2: vertical window height - API, clamp, three-window layout, resize bottom line, sideways drag (no change), vertical drag, cancel, snap to default, persistence, flat/curved, pointer rays | tested (rig, scripted rays) | not tested | **NOT tested** |
| Stage YX.2: Events - empty state, .ics import (4 ok / 1 skipped / bad file rejected / duplicates), list tabs, detail, Going / Interested / Reminder, add form, app picker, reminder notification posted once | tested (rig) | not tested | **NOT tested** |
| Stage YX.2: Store + Events + Files + Library together, minimise/restore with a download running, three-window limit | tested (rig) | not tested | **NOT tested** |
| Stage YX.2: dead-button scan - Store (all states), Events (7 pages), 42 Settings pages | 0 dead (rig) | not tested | not tested |
| Stage YX.2: YX.1 regression - dock style audit, window ray / drop tests, startup check | unchanged (rig) | not tested | **NOT tested** |
| Stage YX.2: catalog link audit script (`tools/store_link_audit.py`) | run on Firefox Reality only (file link OK); the other hosts are blocked from here | not tested | n/a |
| Stage YX.3: ReturnPolicy decision logic - normal exit, crash, universal menu (process alive), unknown state, menu opened and closed, navigation to another app, system dialog on top, launch that never shows, home flash during launch, manual return, loop limit (2), cooldown, own/home package refused, event bursts, delay clamp, second launch | tested (PC JVM, 27/27, `tools/ReturnPolicyTest.java`) | compiled vs API 25 | **NOT tested** |
| Stage YX.3: `/proc` process scan - sub-process alive, absent app dead, similar name not alive, nothing readable -> unknown, missing /proc -> unknown | tested (PC JVM, fake /proc and the JVM's real /proc) | not run | **NOT tested** |
| Stage YX.3: boot receiver + boot helper (3 tries), watch service, usage-stats polling, usage-access check, local-adbd grant, front intent | cannot run on PC | compiled vs API 25 (46 classes with stubs for the Godot classes) | **NOT tested** |
| Stage YX.3: Settings > Startup and Return - options saved and synced to the plugin, delay choices, usage-access status, Allow (grant / open screen / PC command), Test, log view and clear, PC "not on the headset" notice | tested (rig, stand-in plugin) | n/a | **NOT tested** |
| Stage YX.3: dead-button scan (43 Settings pages incl. the new one), Store and Events dead scan, three-window layout, window height, startup check | 0 dead / no script errors (rig) | not tested | not tested |
| Stage YZ.4: `BrowserTabPolicy` (LRU discard, frame size, density, desktop UA, URL filter, file names) | n/a | JVM 51/51 (`tools/BrowserTabPolicyTest.java`) | compiled vs API 25 | **NOT tested** |
| Stage YZ.4: six browser Java files compile vs API 25 + Godot library | n/a | javac clean (1 `this-escape` warning) | n/a | **NOT tested; never run on Android** |
| Stage YZ.4: Browser window with a stand-in plugin - start, navigate, tabs, keyboard rules, typing, fullscreen, menu choices, touch/mouse/hover/wheel, status messages, fallback message, minimise/restore pause, close = destroy, reader fallback, three-window layout | tested (rig) | n/a | **NOT tested** |
| Stage YZ.4: browser test server (echo, redirects, cookies, status, download, ranges, traversal, POST) and pack (17 files, bytes equal to source) | tested (rig + curl) | n/a | **NOT tested** |
| Stage YZ.4: compatibility suite in desktop Chrome 158 (JS, CSS, HTML5, H.264/VP8/VP9, audio, WebAudio, WebGL 1/2, WASM, IndexedDB, workers, fetch, redirects, cookies) | 84 pass / 0 fail / 18 info (PC desktop Chrome, software GL) | n/a | **NOT tested - this says nothing about the Go's WebView** |
| Stage YZ.4: real WebView, VirtualDisplay drawing, frame transport, DownloadManager, typing, fullscreen, engine version, fps, memory | cannot (no Android) | not run | **NOT tested** |
| Stage YZ.4: dead-button scan (43 Settings pages, 0 dead), window system regression | 0 dead / no errors (rig) | n/a | not tested |
