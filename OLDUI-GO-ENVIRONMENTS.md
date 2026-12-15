# OldUI-Go environments: how to add, replace and back up

## What an environment is
A packed Godot **3.2.2** scene (`<id>.scn`): real 3D meshes and textures, drawn unlit around the head at y = 1.5 m (floor at y = 0). No scripts, no nested scenes, no lights needed. Optional files with the same name:
- `<id>.json` manifest: `{"format":1, "id":"desert-trance", "name":"...", "description":"...", "author":"...", "version":"1", "license":"...", "source":"..."}`
- `<id>.jpg` or `.png` thumbnail (about 512x288)

`tools/make_env_pack.py my.scn --name "..." --description "..." --thumb shot.png --id desert-trance` writes all three. Make the .scn with `tools/convert_environment.gd` (glb -> scn, Godot 3.2.2). `tools/optimize_environment.gd` and `tools/classic_prep.py` help shrink big models.

## Putting it on the headset (no ADB)
Copy the files into `/sdcard/Download` (anything that saves there works), or `/sdcard/OldUI-Go/import`. Then Settings > Personalization > Manage environments > Look for files > Check and install.

## Replacing one
Use the same id as the one you want to replace (the file name, or `"id"` in the manifest). The new one wins over the bundled one immediately. The old files go to `user://environments/_backups/<id>/<time>/` (5 newest kept). *Remove my copy* brings the bundled version back; *Restore <time>* brings back a backup.

## What the check refuses
Not a 3.2 scene / corrupt; any node with a script; nested scenes; node types other than 3D visuals; more than 4,000 nodes, 900,000 triangles or 160 MB; no mesh at all. Warnings (still installs): over 250,000 triangles, over 96 MB of textures, over 60 MB file, lights (ignored).

## Where things live
- Installed: `user://environments/` (inside the app, no permission needed)
- Also scanned: `/sdcard/OldUI-Go/environments`, `/sdcard/Android/data/<package>/files/environments`
- Bundled: `res://environments` (in the APK; lowest priority)
- Favorites and the selected environment: `user://settings.cfg`

## Bundled right now (Stage YX.1, status after the rebuild; all PC rig only, nothing tested on a Go)
| id | status | triangles | file MB |
|---|---|---|---|
| desert-trance | works (you confirmed) | 147,703 | 26.2 |
| classic-home | works (you confirmed) | 104,882 | 13.4 |
| abstraction | works (you confirmed) | 100,510 | 5.4 |
| bubbles | works (you confirmed) | 55,512 | 1.1 |
| quest-dome | fixed | 188,280 | 9.3 |
| winter-lodge | fixed | 213,329 | 15.3 |
| space-station | fixed | 220,642 | 13.5 |
| cascadia | re-converted Z.c: sky and far backdrops back (the old 5000-unit cut had deleted them); 1 open question (dark card, probably original) | 185,000 | 33.8 |
| crystal-atrium | fixed | 214,955 | 29.6 |
| mogu-hall | fixed | 156,364 | 24.7 |
| futurescape | fixed, slightly over 250k | 256,009 | 28.4 |
| cyber-city | fixed, heavy | 403,315 | 23.6 |
| polar-village | re-converted Z.c; aurora draws behind windows (render_priority) | 373,329 | 35.4 |
| paradiso | new in Z.d: converted from your treehouse glb (175,174 triangles, small textures 256 px), unverified on the Go | 175,174 | 20.5 |
| blue-hill-gold-mine | renders, unverified (sky banding), heavy | 504,637 | 39.5 |
| studio | NEW in Z.c (renders on the PC rig, unverified on the Go) | 228,260 | 23.9 |
| mountain-study | NEW in Z.c (renders on the PC rig, unverified on the Go) | 163,293 | 22.6 |

After the table (Stage Z.c):
- A map that cannot load falls back to Desert Trance; the plain dome panorama is only used if Desert Trance fails too.
- Icons: filled in for all 18 maps (Stage Z.c). To replace one, put `res/env_icons/<id>.png` (or .jpg) in the project, open it once in Godot 3.2.2, re-export. The ids are listed in `res/env_icons/README.txt`.
- EnvStrip.gd lists parts removed at load time (space-station: FatSpaceLowpoly, BAKE_0002_a002, BAKE_0002_a002 2).
- The old converter cut everything farther than 5000 units from the origin. That also affected quest-dome, winter-lodge, space-station, crystal-atrium, mogu-hall, futurescape, cyber-city and blue-hill-gold-mine (far backdrops/sky domes may be missing there too); they were not re-converted because you reported them as fine. `tools/glb_prep.py` now has LADDER_X for extra decimation rungs; the far limit is the last argument of `tools/optimize_environment.gd`.

Details and the causes of each fix: `OLDUI-GO-v0.10-stageYX1-NOTES.md`. Rebuild recipe for the 12 Meta environments: `tools/env_convert_yx1.sh <id> [budget] [small_px]`
(needs `pip install meshoptimizer`; run with `UV_WEIGHT=8 ERR_ABS=0.01 TRI_CAP=<cap>`; `tools/env_queue_yx1.sh` has the exact settings per environment).

### Making one from a Meta .glb (what Stage X did)
1. `python3 tools/glb_prep.py in.glb out.glb [triangle_budget]`: bakes transforms, drops normals, textures to 1024 (top 8) / 512, hard cut-outs become MASK, soft fog/glow stays BLEND, reduces triangles with meshoptimizer (UV seams locked, absolute error limit, tiny fragments pruned; env vars `UV_WEIGHT`, `ERR_ABS`, `TRI_CAP`, `SIMP_OPTS`).
2. Put `out.glb` alone in its own folder of a project, open it once in the Godot 3.2.2 editor (import). If you re-import a changed glb, delete its `.import` file and the extracted `m*.material` files first or Godot keeps the old materials.
3. `godot --path <project> -s tools/optimize_environment.gd -- res://folder/out.glb <id> 1024 5000` writes `user://environments/<id>.scn`. Use far limit **5000**: with 1000 the sky domes (900-2400 m out) were cut to a few triangles.

### What OldUI-Go fixes when it loads a scene (EnvFix.gd)
The headset camera only draws to 100 m. Meshes beyond ~95 m are pulled toward the eye (sky groups all by one factor, so the sky stays a sky; other far things compressed to <=88 m). Textured surfaces whose picture has see-through pixels become cut-outs. Desert Trance additionally gets a panorama sky from its own skirt texture. All of this is measured on the PC rig only.

## Stage YX.2 note
No environment was changed in YX.2. The status list above (YX.1) still applies: all PC rig only, nothing tested on a Go. The Store no longer has any environment download path; environments are chosen in Settings > Personalization > Virtual Environment.

## Stage YX.3 note
No environment was changed in YX.3. The YX.1 status list still applies: PC rig only, nothing tested on a Go.
