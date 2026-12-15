# Stage YX.1 - dock, pointer, window and environment corrections

Version string `0.10-stageYX1`. **Needs an APK re-export** (I cannot build the APK here: no export templates, no keystore).
Checkpoint taken first: `oldui-go-stageYZ-checkpoint` (the state of the packaged YZ build). Nothing from Stage Z was started.

**Testing labels used below:** *PC rig* = Godot 3.2.2 on my Linux box, software GL. *Android build* = nothing here can build the APK; Java was
not touched in this stage. *Go* = a real Oculus Go. **Nothing in this stage has been run on a Go.**

## 1. Dock turns blue on hover - fixed

**Cause found.** The dock's tiles, status buttons and pins already used neutral hover styles (audited button by button). The blue came from the
white **grab pill under the dock** (and under every window): `HandleBody._tint()` painted it light blue (0.45, 0.7, 1.0) whenever the pointer touched it
(its hit box is wide, so it lit up while you aimed at the dock's lower edge). In YZ I had removed the gaze-dwell tint, which was not the cause.
**Fix.** Hover on a move handle is now a brightness lift only: soft white (alpha 0.78) at rest, full white on hover. The blue corner brackets for
*resize* are unchanged (they are the Quest's real resize feedback).
**Tested (PC rig):** every one of the 12 dock buttons hovered through the real input path, plus the dock background, measuring the colour inside each
button before/while hovered: no blue shift anywhere (coloured tiles brighten x1.12 with the same hue, grey buttons stay grey, background unchanged);
the grab pill reads (1,1,1,0.78) -> (1,1,1,1) -> (1,1,1,0.78) for the dock and a window. Note: the flat status buttons (time, battery, Wi-Fi, avatar,
bell) draw no hover highlight at all (Godot flat buttons); that is old behaviour and I left it.

## 2. Pointer does not turn blue again - fixed

**Cause found (reproduced).** YZ measured the ray's speed per physics tick and needed 14 deg/s to count as "moving". Aiming slowly (5 to 12 deg/s,
which is normal) never crossed that, so the ray stayed white after the first stop. I ran the old script against a stop/move test: it failed on the
5 deg/s and 8 deg/s moves.
**Fix** (`PointerLook.gd`): speed is now the angle travelled over a sliding 0.1 s window of real time (immune to uneven frame times); moving above
3 deg/s, still below 1.2 deg/s for 0.15 s; blue fades in at 16/s and out at 9/s; the dot stays hidden while moving. A `[PTR] MOVING/STILL` line is
printed on every state change (shows in logcat) so the behaviour can be checked on the headset.
**Tested (PC rig, unit test `plook2`, uneven frame times 8-20 ms):** still, fast sweep, stop, slow 5 deg/s move, stop, 2 deg/s drift (stays white by
design), stop, 20 deg/s, 0.1 s pause then move again, stop, 8 deg/s, controller dropout (reset) then move: 13/13 pass (old logic: 2 fail).
**Not tested:** real controller on a Go; the thresholds are mine, not Meta's.

## 3. Environments - root causes found and fixed

Originals in `/mnt/user-data/uploads/*.glb` were never touched; every scene was rebuilt from them. Two separate bugs of mine caused almost everything:

**A. Far-distance shrinking dragged big scenery into the room (Quest Dome "black clouds", Winter Lodge "stretched thing").** The Go's camera draws nothing
past 100 m, so `EnvFix.far_fit` shrinks far meshes toward the viewer. It shrank each mesh as one piece. Quest Dome's mountain terrain runs from 53 m to
2,960 m away, so it needed a factor of 0.03 and its near edge ended up **1.6 m from the viewer, inside the dome**: the black clouds were mountain tops
poking through the floor (proved by hiding that mesh: clouds gone). Winter Lodge's ground mesh (5 m to 1,042 m) ended up 0.4 m away; Crystal Atrium and
Cyber City had the same (3 m, 0.2 m). **Fix:** for the 12 non-confirmed environments, a mesh that would be squeezed to under half its nearest distance is
instead compressed point by point along each line of sight (nothing within 60 m moves; farther points go onto a log curve up to 88 m). From the
viewer's spot it looks the same, nothing intrudes. Desert Trance, Classic Home, Abstraction and Bubbles use the old path unchanged.

**B. My decimator tore textures at UV seams (shards, black patches, stretched streaks: Space Station, Cyber City, Cascadia, Crystal Atrium, Oceanarium).**
The old reducer fell back to a position-only collapse that kept each surviving vertex's own UV, smearing textures across baked-lighting seams.
**Fix:** `tools/glb_prep.py` now uses meshoptimizer's attribute-aware simplifier (UV seams locked, weight 8), an absolute 1 cm error limit (2.5 cm for
Futurescape), and pruning of sub-centimetre fragments. It can no longer tear a texture, but it also cannot reduce baked-lighting meshes as far as the old
one, so some environments are heavier than before (see 'Weight' below). Cascadia uses an earlier UV-locked variant (186k) because its ring platform
rendered cleaner than with the final settings (black teeth on the ring edge; the undecimated conversion has none).

Also fixed in the converter: a stale-import race (a cached import ended the wait early and produced no scene), an empty-mesh crash after pruning.

### Environment status list (all results PC rig, software GL; **none tested on a Go**)

Checked in OldUI-Go from the spawn point in six directions (front, right, back, left, up-diagonal, down) after loading; validator run on all 16 (0 errors).

| environment | status | triangles | file MB | notes |
|---|---|---|---|---|
| Desert Trance | works (you confirmed; rig unchanged) | 147,703 | 26.2 | old far-fit path, unchanged |
| Classic Home | works (you confirmed; rig unchanged) | 104,882 | 13.4 | unchanged |
| Abstraction | works (you confirmed; rig unchanged) | 100,510 | 5.4 | black crescents are the original's "black hole" meshes |
| Bubbles | works (you confirmed; rig unchanged) | 55,512 | 1.1 | unchanged |
| Quest Dome | **fixed** (clouds + dome shards) | 188,280 | 9.3 | aurora sky, dome frame, library, lounge, fireplace all clean |
| Winter Lodge | **fixed** (stretched streak) | 213,329 | 15.3 | floor under spawn kept |
| Space Station | **fixed** (broken half) | 220,642 | 13.5 | clean interior, planet visible through windows |
| Cascadia | fixed; 1 open question | 186,384 | 32.2 | a dark rectangular card left of the big rock also appears in the undecimated conversion, so it is probably original |
| Crystal Atrium | **fixed** (bent / smeared walls) | 214,955 | 29.6 | matches the undecimated render (mean pixel diff 1.4 vs 4.3 before) |
| Mogu Hall | **fixed** | 156,364 | 24.7 | |
| Futurescape | fixed | 256,009 | 28.4 | slightly over the 250k guide |
| Cyber City | **fixed** (shards) | 403,315 | 23.6 | **heavy** |
| Polar Village | fixed (colour smears gone) | 373,329 | 35.4 | **heavy** |
| Storybook | renders; unverified | 340,575 | 19.3 | paper-cut jagged leaves look like the papercraft style but I have no reference; small textures 256 px; **heavy** |
| Oceanarium | fixed (shards, torn textures) | 756,933 | 26.9 | **very heavy**; animated sea life still left out |
| Blue Hill Gold Mine | renders; unverified | 504,637 | 39.5 | dark night town; blue banded sky pattern unverified against the original; **heavy** |

### Weight (important, untested on the Go)
Meta's originals are 250k to 990k triangles. Seam-safe reduction gets only some of them under the 250k the validator recommends. Cyber City, Polar Village,
Storybook, Oceanarium and Blue Hill Gold Mine stay above 330k (Oceanarium 757k) because their baked-lighting meshes cannot be reduced further without
tearing textures again. They are labelled "Heavy" in the environment list. I do not know how the Go copes. If one stutters, tell me and I will make a
lighter version of that one (it will cost some texture accuracy).

## 4. Small windows flat, big windows curved - done
YZ scaled depth by size squared, which kept even tiny windows bent. Now the bend is built into each window's mesh for its size
(`WindowCurve.local_radius`): size 0.75 and below is flat (a plain quad, cheaper too), 0.75 to 1.0 fades in, 1.0 and above has the full bend of the
chosen level (the default window is unchanged). The bar under the window and the corner brackets follow. Off / Subtle / Medium still work, three-window
slots, snapping, resizing, move handle and window buttons are untouched. The Settings text now says small windows stay flat.
**Tested (PC rig):** sag measured at sizes 0.55-2.0 (0 up to 0.75; 0.103 m at 1.0 for Subtle, 0.268 m at 1.6); layouts single / three with sizes 0.55,
0.72, 1.2; the chrome bar has the same sag as its window; pointer rays hit the flat 0.6 window at centre and +-0.45 m and the curved 1.5 window at +-1.2 m
(edge hits 0.14 m closer, i.e. on the curved surface); slot swap, 4th window, reset still behave as in YZ.
The 0.75 and 1.0 limits are my choice; nothing in the references says where the Quest stops curving.

## 5. Other tests (PC rig)
Startup check: no script errors. Dead-button scan: 43 pages, 0 dead. Combined run: Quest Dome + three windows (one curved, two flat) + dock hover
through the 3D ray + pointer test, all fine. Controllers, headset, APK build: **not tested**.

## Files changed
`HandleBody.gd`, `WindowManager.gd`, `PointerLook.gd`, `ControllerPointer.gd` (log line), `EnvFix.gd`, `EnvManager.gd` (far-fit mode per environment, table figures,
test hooks), `WindowCurve.gd`, `WindowChrome.gd`, `WindowCorners.gd`, `DockController.gd` (test hooks), `SettingsPages.gd` (version), `SettingsSystem.gd` (text),
`tools/glb_prep.py`, `tools/env_convert_yx1.sh`, `tools/env_queue_yx1.sh`, all 12 non-confirmed `environments/*.scn`.
