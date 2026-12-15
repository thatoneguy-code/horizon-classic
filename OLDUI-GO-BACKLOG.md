# OldUI-Go backlog (after Stage YX)

Status: **Items 1-6 worked in Stage YZ (unpackaged, see OLDUI-GO-v0.10-stageYZ-NOTES.md); vertical adjustment (item 6) built in YX.2 as an adjustable shared height (see OLDUI-GO-v0.10-stageYX2-NOTES.md).** Original text follows. Rule from the developer: wait for "ALL REFERENCES SENT"
and inspect every reference before writing any code. Do not begin Stage Z until Stage YX is tested on the Go and the next
stage is agreed. Goal: make OldUI-Go *behave* like a Quest v47-v50 system, not only look like one. No generic VR-launcher
interactions, no invented animations, no fake menu entries.

## Priority order (developer's)
1. Dock pointer and hover behaviour
2. Three-position window system (Left / Middle / Right)
3. Accurate window resizing
4. Complete application three-dot menus
5. Privacy settings (the "Apps" settings tab rebuilt)
6. Curved-window adjustment refinements

## 1. Dock hover and controller pointer
- Study the Quest 1 dock in its different pointer states (screenshots + showcase video, still to come).
- The dock must NOT turn blue on hover.
- The pointer (white ray + dot) changes or disappears while the controller moves and returns when it stops. Reproduce the exact
  transition between hovering, moving and stopping. No generic hover animation.

## 2. Three fixed window positions
- v47-v50 windows are not freely placed: three slots, Left / Middle / Right.
- User moves a window between slots with snapping; keep up to three windows at once.
- Needs study: how movement, snapping, spacing and positioning work (video).

## 3. Window resizing
- Match v47-v50: where the resize controls appear (reference shows blue corner brackets on a window corner while pointed at),
  how they are grabbed and dragged, how dimensions change, how resizing interacts with the three slots, how curved windows
  behave, how several windows keep their layout.

## 4. Complete three-dot app menus
- Reference menu (App Library): See Details, Lock, Permissions, Uninstall, Pin to Universal Menu (greyed in the reference).
- Required: App permissions, Uninstall, Pin/Unpin dock, Lock, whatever else the references show.
- Every entry must really work. Investigate what Android 7.1.1 / Go APIs allow (uninstall intent, app details, runtime
  permissions are not grantable by a launcher, locking would be OldUI-Go's own PIN gate on launch). Anything impossible is
  explained, not faked. Must work for ordinary and system apps where the OS allows.

## 5. Settings > Apps rebuilt as Privacy-style tab
- Current Apps tab is filled with Storage-style content; developer says it was wrong.
- Reference (3 screens, v47 Settings > Apps): left nav **Permissions / App Locks / Installed Apps**.
  - Permissions: info banner, rows Location / Microphone / Storage with "N of M apps allowed" and chevrons; drill-in shows a
    per-app list with toggles.
  - App Locks: "Select Apps to Lock", Select All button, "All" filter drop-down, list with checkbox, icon, name, rating text,
    toggle.
  - Installed Apps: scrolling list of apps with icon, name and chevron.
- Must be built on what the Go can really do (read permission state; open the system app-details page for changes).

## 6. Curved-window adjustments (revisits YX curved windows)
- Study how the original adjusts window size, vertical position and curvature; larger/more-curved vs smaller/normal
  configurations must fit with the existing curve system. Identify what the vertical controls do from the video first.

## 7. References received so far (inspected only, not yet "ALL REFERENCES SENT")
- 10 screenshots: App Library with three-dot menu; Settings > Apps (Permissions, Location detail, App Locks, Installed Apps);
  Camera app (Cast / Take Photo / Record Video, Recents grid with "Not Synced", View All, Settings), flat and curved versions
  with a blue pointer ray; three windows side by side (Camera left, People middle, Weather right) on a curve; a window corner
  with blue resize brackets.
- 1 video, 12 s, 1024x1024 (window movement).
- Note: the pointer ray is white at rest and blue when the pointer is on a window in some shots. Needs the dock video before
  concluding anything.

## 8. First look at the video (18 frames, 12 s; tentative, to be confirmed with more frames and your notes)
- The Camera window alternates between a LARGER, more curved, higher/closer state and a SMALLER, flatter, lower state while the
  dock stays put (matches item 6: "larger / more-curved vs smaller / normal" and the vertical adjustment).
- The pointer ray is WHITE while it points at nothing or at the dock, and BLUE during most of the movement frames (looks like
  the blue appears while a window is being grabbed / moved, or while a button is held). Not confirmed yet.
- When the ray is on a window button a tooltip appears ("Hold ... then press and hold right trigger to start and stop recording").
- The dock itself does not change colour in these frames when the ray passes over it.
