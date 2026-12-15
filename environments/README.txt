OldUI-Go 3D environments
========================
Bundled in the app (res://environments):
  desert-trance, bubbles, classic-home, winter-lodge, abstraction, quest-dome, space-station, cascadia, crystal-atrium,
  mogu-hall, cyber-city, polar-village, paradiso, futurescape, blue-hill-gold-mine, studio, mountain-study
      Supplied by the developer (Meta-origin artwork, converted for the Go: smaller textures, fewer triangles, no animation).
      Their redistribution status is NOT asserted by the app. Check before publishing.
  (the six original placeholders were removed in Stage X; see tools/legacy_environments/)

Making more: tools/glb_prep.py (.glb -> Go-friendly .glb), then import it once in the Godot 3.2.2 editor,
then tools/optimize_environment.gd (.glb -> .scn, use far_limit 5000 so sky domes survive; OldUI-Go pulls far objects
inside the headset's 100 m draw distance when it loads the scene).

More environments:
  - In-app: Store > Environments (catalog entries with kind "env" and an env_url, or "builtin": true).
  - By hand: copy a packed .scn named after the environment id into the headset folder
    /sdcard/OldUI-Go/environments.

The 22 Meta Home ids (desert-terrace, space-station, ...) show as "Not installed" until a file with that name exists.
A classic-home.scn of exactly 27,512,942 bytes in /sdcard/OldUI-Go/environments is the OLD Desert Trance file and is read as desert-trance.

glb_prep.py has DROP_MAT (regex on the material name) to leave out meshes that cannot work here, e.g. Oceanarium's "VAT" vertex-animation sea life.
