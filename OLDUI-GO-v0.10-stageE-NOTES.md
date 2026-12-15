# OldUI-Go v0.10 stage E: 3D environments (Bubbles)

## What is new
* **Bubbles is a real, optimized environment** that loads from the selector. It is *not* in the zip (it is Meta's artwork);
  you get it as the separate personal-use pack `OldUI-Go-Bubbles-personal.zip`.
* `tools/optimize_environment.gd`: turns an editor-imported .glb into one Go-friendly packed .scn
  (drops junk geometry parked at +-100000 units, merges duplicate textures, shrinks textures, unlit + double sided).
* Environment brightness slider and "Floating motion" switch (Settings > Personalization). Both are saved.
* Selector cards show a thumbnail when `<id>.jpg` or `<id>.png` sits next to the environment file.
* Bubbles' bubbles drift gently (about 45 transforms per frame). Off in Performance mode, and switchable on the page.

## Bubbles numbers
| | original .glb | optimized .scn |
|---|---|---|
| file | 3.6 MB | 1.07 MB |
| textures | 45 x 2048x2048 (identical copies, about 720 MB decoded) | 2 x 512x512 (about 2 MB) |
| triangles | 55,776 (6 junk triangles per mesh at +-100,000 units) | 55,512 |
| scale | AABB +-100,000 units | about +-25 units, bubbles 3-4 units wide |

## Tested (PC simulation only)
* Convert, load through the selector card click, 45 meshes, 31 ms load on PC. Camera renders from several angles. Brightness slider click, motion switch click, thumbnail.
* NOT tested: anything on the Oculus Go (frame rate with 55k tris and 2 textures, GPU memory, load time). It should be light but that is unproven.
* No ambient audio is included (no audio asset; none invented).

## Install on the headset (personal use)
    adb push bubbles.scn /sdcard/OldUI-Go/environments/bubbles.scn
    adb push bubbles.jpg /sdcard/OldUI-Go/environments/bubbles.jpg
Then Settings > Personalization > Bubbles. If the folder is missing, `adb shell mkdir -p /sdcard/OldUI-Go/environments` first.

## Also in this build (unfinished, listed honestly)
The Experimental Lab page (Settings > Experimental Lab) and the accent data layer were written before the priority change.
Verified by simulated click: window snapping, lock windows (hides handles, refuses grabs), dock height Middle, library columns 5.
**Not verified / failed in my click test:** window transparency slider (value did not change), clock seconds and clock date,
animation speed Off, performance mode, "Reset the Lab". They may be test mistakes, but treat them as unconfirmed until you try them.
The accent colour picker UI is not built yet.
