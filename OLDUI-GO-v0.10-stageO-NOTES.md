# Stage O notes

Install: this zip supersedes J-N. Copy over the project, open in Godot and let it import, re-export the APK, `adb install -r`. Settings > System > About should say 0.10-stageO.

What changed: Library tiles, dock bar, window panel, menus and search box now follow Personalization > Corner roundness. Tile images are re-masked in memory (cached per setting) so Sharp really shows square-ish tiles.

Tested: PC rig screenshots for Sharp / Normal / Round (Library + dock). Not tested on the Go, so frame cost of the one-time re-mask when you change the setting is unmeasured (it touches only the four 40 px corners of each tile image).

Still the same as N: the environment cards on the real Go depend on the storage permission; open Settings > Personalization > Environment diagnostics and tell me what it says.
