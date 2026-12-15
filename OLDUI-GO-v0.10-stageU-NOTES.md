# Stage U notes - smoothness test on the headset

Install: copy over the project, wait for the Godot import, re-export the APK, `adb install -r`. About must say `0.10-stageU`. Includes everything from R and T.

## The one thing to do on the Go
Settings > Recovery and Diagnostics > Smoothness test > Run. Leave the headset alone for about a minute. Then read the rows on that page, or `/sdcard/OldUI-Go/perf-report.txt` (if storage access is allowed), and send me the numbers. Go budget is 13.9 ms per frame (72 Hz).

## Tested (PC rig, software rendering)
Full run (12 steps), report file written, tab/layout/background restored. PC numbers are not Go numbers.
