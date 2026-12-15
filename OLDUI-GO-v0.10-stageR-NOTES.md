# Stage R notes - built-in environments, Store installs, clean Library

Install: copy this zip over the project, open it in Godot and wait for the import (the .scn files are big), **re-export the APK** (the Java plugin changed), `adb install -r`. Settings > System > About must say `0.10-stageR`.

## What to look at on the Go
1. Settings > Personalization > "Built into OldUI-Go": 8 cards with thumbnails. Tap each; the background should switch within a second or two (Classic Home takes longest).
2. Library: no Gallery/Browser/Settings/Files/Store etc. Settings > Apps lists them under "OldUI-Go system applications"; hidden Android apps are listed below with the reason.
3. Store > any app that is installed shows "Installed".

## Tested (PC rig only)
Environment load for all 8 bundled scenes, selector, async failure path, Store env installer (local server), Store installed badge (mock), Library roles (mock). Nothing on a real Go.

## Needs a real Go
Java fields (`system`, `game`, `version`), environment frame rate on Adreno 530 (Classic Home 148k triangles is the one to watch), storage use (+~30 MB APK).

## Licensing
Six environments are original. Classic Home and Bubbles come from files supplied by the developer; the app makes no licence claim for them.
