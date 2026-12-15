# Stage T notes - environment manager and system apps shown

Install: copy over the project, open in Godot and wait for the import, **re-export the APK**, `adb install -r`. Settings > System > About must say `0.10-stageT`. (T includes everything from R.)

## Try on the Go
1. Settings > Personalization > Manage environments. Copy any .scn (with an optional .json/.jpg) to Downloads from a PC or the browser, tap Look for files > Check and install.
2. Install one with the id of a bundled environment, see it replace it, then Remove my copy and see the bundled one return. Check a backup row appears.
3. Star an environment: it shows under Favorites.
4. Library > All now lists system apps and OldUI-Go's own apps; Settings > Apps has the switch.

## Tested on the PC rig only
All of the above with synthetic files (including a script-carrying .scn and a junk file, both rejected). Nothing on a real Go.

## Not done / open
glb import on the headset (Godot 3.2.2 can't), remote catalog hosting for environments, thumbnails for Store environment entries (only the manifest/local thumb path).
