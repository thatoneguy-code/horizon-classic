# Stage YX.2 - Store rebuild, downloader rewrite, window height, Events

Version string `0.10-stageYX2`. **Not packaged** (waiting for you). **Needs an APK re-export**: new Java (`StoreDownloader.java`, edits to `AppManagerPlugin.java`). I cannot build the APK here (no export templates or your keystore).

Test labels used everywhere: **PC rig** = the Godot 3.2.2 project run on this build machine (software GL, scripted input); **PC JVM** = the Java download engine run on a normal Java VM; **Android compile** = `javac` against the API 25 jar only; **Go** = a real Oculus Go. **Nothing has been tested on a Go.**

YX.1 work (dock hover, pointer colours, environments, flat/curved windows) was not touched; its dock audit, window-ray and drop tests give the same results as before.

## 1. Store downloader (item 1)

What happens when you tap Get on an app with a download link:

1. Compatibility check from the catalog (Android API vs the Go's 25, CPU type). A "no" is shown on the page and nothing is downloaded.
2. Native engine (Java, `StoreDownloader.java`, called through the plugin) downloads over HTTPS to `/sdcard/OldUI-Go/store/<id>.apk.part`. On the PC, or with an old plugin build, a GDScript engine does the same (`StoreDlHttp.gd`).
3. Redirects are followed (up to 8, never https to http; plain http only for your own network / this device). Resume uses a Range request guarded by If-Range (ETag / Last-Modified), so a changed file restarts instead of being stitched together.
4. Interrupted or failing connections retry with backoff (4 tries without progress; progress resets the count). Pause keeps the `.part` and Resume continues from the saved bytes; Start over deletes it.
5. When complete it is verified: exact size (if the catalog has one), SHA-256 (compared when the catalog has one, always recorded), a real zip with `AndroidManifest.xml`, and on the Java engine every entry's CRC. Only then is the file renamed into place. A bad file is deleted and never offered to the installer.
6. "Install" needs a second tap, then hands the file to Android's own installer (pre-flight check + PackageInstaller session, unchanged from YX). Android asks you again. Nothing is installed silently.
7. Duplicate protection: a second Get while it runs does nothing; a good file already on disk is reused; one download at a time.
8. Errors are specific: HTTP code (404 says the link may be out of date), no network, certificate problem (`tls`), not enough space, storage permission, wrong checksum, not an APK, truncated, etc.

Tested: Java engine 25/25 and GDScript engine 20/20 against `tools/dl_test_server.py` (a local server that cuts connections, ignores Range, changes the file, redirects in loops, serves HTML or damaged files, etc.). Real internet: Firefox Reality 12.2 (79,651,901 bytes) was downloaded through the Java engine on a PC JVM across a cross-host redirect, passed the zip/CRC check and its manifest was read (package org.mozilla.vrbrowser, API 24, arm64-v8a). **Not tested: the Java engine on Android, the GD engine on the real internet (Godot 3.2.2 can't use this machine's proxy), any install.**

## 2. Store as its own application (item 2)

`StoreWindow.gd` is a window like Camera and Browser (own viewport, registered with the WindowManager as `store`, so it has slots, snapping, resize, curve, minimise/restore and counts toward the three-window limit). It opens from the dock Store button, the Library's Store shortcut and Settings > Apps > System applications. Own logic: `StoreCore.gd` (catalog, categories, search, wishlist, filters), `StoreActions.gd` (downloads, install, launch, uninstall, compatibility), `StoreStatus.gd` (the progress card), `StoreSource.gd` (source info and link check), `StoreLayout.gd` (the Quest v47 look, unchanged). `SettingsStore.gd` and the Settings Store pages were removed; a Store download keeps running while the Store window is minimised (tested).

## 3. Vertical window adjustment (item 3)

One shared offset for the whole row of windows, -10 cm to +60 cm, default 0. Change it by dragging a window's bar up or down (a sideways drag never changes it; you must move 4 cm vertically first; within 3 cm of standard it snaps back when Snap is on; Menu / cancel puts it back) or in Settings > Windows > Window height (Lower / Higher / Standard height). It is saved. Because every slot window uses the same bottom line, Left / Middle / Right, the three-window layout, snap/swap, resizing (bottom line fixed, grows upward), flat and curved modes, and pointer rays all keep working (all rig-tested, including rays after raising 30 cm in flat and curved modes).
**This is an adjustable setting, not a verified recreation**: how the real Quest handles window height is not something I could confirm. Known limit: at -10 cm the bar under the windows can meet the dock when it appears.

## 4. Events (item 4)

Researched first: on a Quest, Events lists events developers publish through Meta (with friends' Interested and deep links); that needs Meta's servers and an account, and a launcher cannot read it. So the app says so (plain card on the empty page and an About page) and invents nothing. What works offline (rig-tested): add your own event (title, date, time, length, place, details, optional installed app), import a calendar (.ics from `/sdcard/OldUI-Go/events` or Download, or a web address; repeats are skipped, unreadable events are counted and reported), Upcoming / Going / Interested / Past, event pages with Interested / Going / Reminder / Delete / Open link, **Join now** opens the chosen installed app, reminders post once to Notifications (10 minutes before, while OldUI-Go is running). Stored in `user://events.json`. Not done: repeating events, time-zone names, exporting.

## 5. Store links (item 5)

Audit result (full list in `res/store_catalog.json` `source_check` fields; shown on each product's More Info):
- Firefox Reality: **old link was broken** (tag `v12.2` does not exist; the tag is `12.2`). Fixed; verified by a real download; sha256 `3fd2f7b9...66e8`.
- Wolvic, Moonlight, GearboyVR, VirtualBoyGo, QuakeGVR, ALVR (early versions): project and tags exist (checked with git), but I could not list release file names, so they open the release page and have **no Get button** (no guessed file names). VirtualBoyGo's current code targets Quest; its Go versions are old tags.
- F-Droid, VLC, Kodi, itch.io: sites are blocked from this machine, so they are "not verified"; run `python tools/store_link_audit.py` on your PC to check them (add `--sha` to download and compare, `--write` to record results in the catalog, then `python tools/gen_store_catalog.py`).
- Zombie Donuts 2 uses the APK you already have; Orbit Mail is bundled but needs Android 10 so it is blocked on the Go.
In the Store, "Check the download link now" (More Info > Source) asks the server from the headset and reports what it served.

## 6. Files changed / added

New: `StoreWindow, StoreCore, StoreActions, StoreStatus, StoreSource, StoreDownloader, StoreDlHttp, StoreDlVerify, StoreLedger, EventsWindow, EventsUI, EventsForm, EventsData` (.gd), `StoreDownloader.java`, `tools/dl_test_server.py`, `tools/dl_test_gd.gd`, `tools/store_link_audit.py`.
Changed: `AppManagerPlugin.java` (dlStart/dlStatus/dlCancel/dlPartial/probeStart/probeResult), `WindowManager.gd` (extra app windows, lift), `WindowSlots.gd`, `MainLauncher.gd`, `DockController.gd`, `AppManager.gd` (Events shortcut), `SystemApps.gd`, `SettingsSysApps.gd`, `SettingsSystem.gd` (Window height), `SettingsPages.gd` (Store removed, version), `Notifications.gd` (Events kind), `StoreBundled.gd`, `StoreInstall.gd`, `StoreLayout.gd`, `PerfRecorder.gd`, `res/store_catalog.json` + `StoreCatalogData.gd`.
Removed: `SettingsStore.gd`.

## 7. Not done / open
See `OLDUI-GO-KNOWN-BUGS.md` #63-74. Room is left for your next ideas.
