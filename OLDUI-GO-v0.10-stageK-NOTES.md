# OldUI-Go v0.10 Stage K: dragging, Files actions, Gallery, Store

See OLDUI-GO-CHANGELOG.md, OLDUI-GO-KNOWN-BUGS.md and OLDUI-GO-TESTING-REPORT.md in this folder for the running lists.

Install: same as before (copy the zip contents over the project, open in Godot, wait for import, **re-export the APK**, `adb install -r`).
This build includes everything from stages A to J. If the environment cards were still empty in J, open Settings > Personalization >
Environment diagnostics and tell me what it says.

## What changed
1. Slider / scroll bar dragging with the laser (hold the trigger): `InteractivePanel3D.handle_gaze_input_hold`, `end_drag`;
   `ControllerPointer` calls it and ends the drag when the ray leaves or switches panel. Gaze mode is unchanged (clicks only).
2. Files: `FilesActions.gd` (More dialog, rename, copy, move, paste bar, storage line); `FilesTools.gd` hooks; `FileExplorer.gd` More button,
   `_join()` fix for `user://`.
3. Gallery: sort button, slideshow speed, confirm dialog for delete, date in the info line.
4. Store: 5 more catalog entries (GearboyVR, VirtualBoyGo, QuakeGVR, ALVR early versions, itch.io Oculus Go list). All page links only;
   sources are UploadVR/GamesBeat coverage and the projects' own GitHub pages. None are marked "Works on Go" because nobody here has checked.
   Progress bar, Cancel, friendly errors, untested-app warning.
5. Recovery > Compatibility: HTTPS certificate check.

## Not done / honest limits
See KNOWN-BUGS. Nothing in this build was run on a Go.
