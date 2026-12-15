# Stage W notes - built-in video, Media page

**Install:** copy the zip over the project, open it in Godot, wait for the import, re-export the APK, `adb install -r bin\oculusgodotlauncher.apk`. Settings > System > About says `0.10-stageW`. (No Java changed after Stage V.)

| Item | Where |
|---|---|
| Built-in video player | `scripts/VideoOverlay.gd`, opened by `FileExplorer._play_video` for `.ogv`. Other formats: system player. |
| Media page | `scripts/SettingsMedia.gd`, Settings > Storage > Media |
| Store thumbnails | `SettingsStore._art_for` falls back to the environment's own thumbnail |

## Tested (PC rig only)
A 30 s 320x180 Theora clip plays, pauses, restarts and closes; elapsed time updates; the picture keeps its shape; a missing file shows the error message; the Media page lists the clip and an mp4, plays the ogv in the overlay, and the mp4 gives the PC "player app" message; Store card shows the Sunny Meadow thumbnail.

## Not known until the Go
Whether Theora decoding keeps up on the Go (try a small 480p clip first), how the player looks in the headset, and everything from the earlier stages still waiting for a headset test. To make a test clip: `ffmpeg -i in.mp4 -vf scale=640:-2 -c:v libtheora -q:v 5 -c:a libvorbis out.ogv`.
