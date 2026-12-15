# Stage YX notes (version string `0.10-stageYX`)

**Needs an APK re-export** (AppManagerPlugin.java changed, ApkInstaller.java is new). Stage X and Stage Y zips are untouched.
Stage Z has NOT been started. "PC rig" = Godot 3.2.2 under xvfb with software GL. Nothing here has run on a real Oculus Go.

## What changed, in your priority order

### 1. Store installs ("App not installed on this device") - investigated, new installer, NOT verified on a Go
What I could check on the PC (your `zombie_donuts_2_EntitlementCheckRemoved.apk`):
- The zip is intact (53 entries, no corruption). Package `com.virtro.zombiedonuts2`, version 2.4.4 (code 9), minSdk 21 / targetSdk 28 (the Go is API 25, so the version is fine).
- Only `armeabi-v7a` native libraries (Unity/il2cpp). The Go is ARM so it can load them.
- Signed with the public AOSP test key. The v1 digests of all 50 files match, and I recomputed the APK Signature Scheme v2 digest and verified the RSA signature: valid.
- So the file itself looks installable. The most likely causes of Android's generic message are on the headset: an existing copy of the same package signed with a different key (Android refuses to replace it), too little free storage for a 205 MB install, or an interrupted earlier install. I cannot tell which from here.
What I built so Android's reason is shown instead of "App not installed":
- `ApkInstaller.java`: a pre-flight check (readable file, valid package, minSdk vs the headset, version downgrade, signature mismatch with an installed copy, CPU ABI, free space, unknown-sources) and the install itself through Android's `PackageInstaller` session. Android still shows its own confirmation screen; nothing is silent and no security is bypassed. Android's own failure text is passed on word for word.
- Store product page: new "Checking..." and "Android can't install this file" states, with the reason, "Nothing was changed on your headset", a "Try again" row and, when the cause is a signature clash, an "Uninstall the installed copy" row.
- Rig: the failure page renders correctly. The Java compiles against the API 25 jar. The pre-flight and install path has NOT run on a device.
Downloads of other games: the pipeline (download, SHA-256 check, pre-flight, installer) is ready, but the catalog only lists developer pages. From this sandbox I could not verify any third-party direct download URL or hash, so I did not invent any. A catalog entry needs `url` and `sha256`; extra entries can be merged from `user://store/catalog.json`.

### 2. Winter Lodge spawn
Cause: NOT a bad spawn height. In the original glb the floor is at y = 0.02 under the origin. My conversion's triangle reduction removed the floor triangles under the spawn (the converted file had no floor at (0,0), so you stood above a void). Fix: `tools/glb_prep.py` now keeps every near-horizontal triangle within 9 m of the origin untouched while reducing the rest as before. A re-converted `winter-lodge.scn` replaces the bundled one (see the environment section at the bottom). Manifests may also carry `"spawn": {x,y,z,yaw}` to move the viewer if a model's origin is a bad place to stand.

### 3. Scrolling to the bottom
Found: the old code wrote a log file on every scroll step at the end of a page (slow, and a plausible cause of the pointer "sticking"), the scroll range could be taller than the content (blank overscroll) and was never lowered. `ScrollFix` now uses the content's real size, re-checks against what is actually drawn, and logs rarely. Rig: the last item is fully visible on every long Settings page, the Library, the Store and Files; short pages don't scroll. Not verified on the Go.

### 4. Curved windows
Settings > System > Display > Window curve: Off / Subtle (default) / Medium. Windows with a bar (Library/Settings/Store, Files, Gallery, Browser) bend around you; the bar under each window bends with it; the dock stays flat. The pointer maps exactly onto the curved surface (checked with real physics rays at the edges). Move, resize, minimise, close and the three-window layouts still work on the rig. Cost: ~40 triangles per window.

### 5/6. Environments
See the bottom of this file.

### 7. Notifications
Rebuilt like the reference: gear (settings: per-kind switches, mark all read, clear all), Headset / Phone tabs, an "All" filter menu with the globe, rounded cards (icon tile, bold title, age, text, "..." menu with Open / Mark as read / Dismiss), empty states. The Phone tab says honestly that phone notifications need Meta's online services. Only OldUI-Go's own notices exist; none are invented.

### 8. Profile picture
Meta gives a launcher no supported way to read the linked Meta profile picture, so I did not try to scrape or fake it. New Settings > Personalization > Profile Picture: pick any picture on the headset (screenshots, Pictures, DCIM, Download, OldUI-Go); it is cropped to a square, kept inside the app and remembered between launches. "Use the colour avatar" removes it. A picture you chose always wins over the old avatar.png fallback.

### 9. Events app - research result, NOT built
Meta's own pages describe Events as scheduled activities created in the developer dashboard. On the Go and Gear VR they were shown in the phone app's Events tab, not in a headset app; the headset Events section belongs to later Horizon Home. All of it is served by Meta's online services, which the Go can no longer reach. A recreation could only show invented events or an empty list, so I did not add one. If you want a purely local "my reminders" page, say so.

### 10. Files
Card grid like your screenshot: Recents (really the files you opened from here), Media, Downloads, Locations; each card has a glyph (a small preview for pictures), the name, "N items" for folders (or the size), and the "..." menu (Rename, Copy, Move, Delete); icon-only Sort / Find / New folder buttons. Real folders only.

### 11. Camera app
The Gallery window IS the Camera app and is now named **Camera** everywhere (dock, Library, app list, window title, tooltip, Settings text). It is a rename, as you asked, and nothing else changed. Internal ids still say "gallery" so saved layouts keep working.

### Dock
Five built-in buttons are ordinary pins now: every app (system ones too) can be pinned and unpinned, at most 5 pins, and recents (up to 3 unpinned apps) sit after the divider. A pinned app can't also appear in recents. Dock polish: hovering the recents shows a small "Recent apps" label (pill with an underline) above them; Settings > Apps has "Show recent apps in the dock" (moved out of Experimental) and "Clear recent apps" (clears the list, never touches pins). Rig-checked: pins and the cleared list survive a restart, a pinned app never shows in recents (pinning one removes it from recents, unpinning a recent brings it back as a recent), the 6th pin is refused.

## Known gaps
- Everything above is rig-tested only (see the testing report).
- Environment icons for the 11 new environments: none supplied, so the icons are stand-ins cut from my own PC renders. Replace `res/thumbs/thumb_env_<id>.jpg` with the real ones.
- The APK cannot be built here (no Android export templates, and the keystore is yours): re-export from the zip as usual.

## Environments (all inside this build)
The 11 new environments and the corrected Winter Lodge are in the project's `environments/` folder, so they are in the zip and in the APK, listed in the selector next to the five that already shipped, and usable right away. No separate pack, no download. 16 bundled in total: desert-trance, bubbles, classic-home, winter-lodge, abstraction, quest-dome, space-station, cascadia, crystal-atrium, mogu-hall, cyber-city, oceanarium, polar-village, storybook, futurescape, blue-hill-gold-mine. Names and ids are the ones from your files.

Your ~2 GB of GLBs are NOT shipped as they were: each was converted to a Go-sized .scn (the GLBs are 75-880 MB each; the Go draws a few hundred thousand triangles at most and has 4 GB of shared RAM). The converted files total about 329 MB for all 16.

| environment | triangles | file MB | textures in RAM MB | note |
|---|---|---|---|---|
| winter-lodge | 133,894 | 14.3 | 49.7 | floor kept under the spawn |
| quest-dome | 141,888 | 8.4 | 39.4 | |
| space-station | 137,935 | 12.8 | 55.9 | |
| cascadia | 159,795 | 32.0 | 153.5 | |
| crystal-atrium | 170,718 | 28.9 | 90.3 | |
| mogu-hall | 143,436 | 24.4 | 75.2 | |
| cyber-city | 140,230 | 21.0 | 60.6 | |
| oceanarium | 205,409 | 22.1 | 129.5 | animated sea life removed, see below |
| polar-village | 156,206 | 33.3 | 159.2 | |
| storybook | 186,724 | 20.0 | 146.3 | heaviest reduction of the rest |
| futurescape | 151,987 | 27.2 | 113.2 | |
| blue-hill-gold-mine | 165,844 | 38.1 | 173.0 | dark scene |

What was given up, plainly:
- **Oceanarium's fish, jellyfish, coral, seaweed and bubbles are not in it.** In your GLB those 390 materials use Meta's vertex-animation shader: their "colour" texture holds animation data, so without that shader they draw as magenta shards and cannot move. I left them out (about 650,000 of its 1.64 M triangles). The room, floor, walls and set pieces remain. I did not find a way to show them correctly.
- Every environment is heavily reduced (triangle count roughly 10-25% of the source, textures capped). Where large flat surfaces were reduced you can see odd dark/shard triangles in some views (Quest Dome, Space Station, Cascadia, Storybook most). Walls and floor under the spawn point are protected so you stand on a floor. Quality is what fits a Go, not Quest quality.
- Nothing was moved to a separate pack or dropped to save size.

Checks (PC rig, software rendering, NOT a Go): all 12 new files pass the validator (no errors; the warnings are only "100+ MB of textures"); a floor exists under the spawn in all 12 (scan at several points around (0,0)); each loads and shows from eye height; load time on the rig 0.6-3.6 s (not Go numbers); A -> B -> A switching works. Memory use and frame rate on the Go are unmeasured. Biggest memory risk: Cascadia, Polar Village, Blue Hill Gold Mine, Oceanarium (110-175 MB of textures). If one is too heavy on your Go, tell me which.

Size: the project is about 460 MB, 329 MB of it environments (the .scn files barely compress), so expect a zip and an APK in the 400-450 MB range (Stage Y's zip was 72.6 MB). The Go has far more free storage than that, but check Settings > Storage before installing, and the first install/export will be slow. This is an estimate until you export the APK.
