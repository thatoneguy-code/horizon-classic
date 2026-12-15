# OldUI-Go v0.9 — STAGE 1: pointer architecture + input debug overlay

This build is for **diagnosis**. It is NOT a polish or feature build.
Nothing in it has been tested on a headset by me — only in a PC simulation.
Please test on the real Go and send me the results (a photo of the overlay, or the log file).

## What changed
1. **PointerHub** (new, scripts/PointerHub.gd) — watches the real controller every physics frame:
   raw buttons 0-15, axes, trigger down/up with hold time, which pointer is active (controller or gaze),
   what the ray hits, hover enter/exit, clicks. Writes everything to a log file.
2. **Input debug overlay** (new, scripts/DebugOverlay.gd) — a small panel locked to your head showing the above live.
   Turn on: Settings > System > Developer > "Input debug overlay". Off by default.
3. **Input Test page** (new): Settings > System > Input Test. One real control per kind
   (button, toggle, two sliders, 3-way selection, dropdown, hover tiles, scroll list), each with a counter.
4. **Guaranteed-release window grabs.** A grabbed window now always ends on: second trigger press,
   Menu button, switching tab, window hidden, or 6 s timeout. Cancel puts the window back where it was.
5. **BUG FOUND + FIXED: all toggle switches.** `get_meta(name, default)` does not exist in Godot 3.2.2,
   so every switch in System pages / Experimental errored on click and never flipped.
   This is very likely part of "settings controls don't work". (My v0.8 PC tests never clicked a toggle.)
6. Also fixed: re-grabbing a window could leave a dangling capture.

## NOT in this build (on purpose, later stages)
- Hover/focus colour fix (stage 2). Cause is known: a clicked button keeps keyboard focus and the shared focus style is the hover colour.
- Window drag ray math (stage 3). The grab can no longer get stuck, but the drag may still feel off / land in the wrong place.
- Slider dragging, dropdown rework (stage 4).
- Browser, Store, Experimental Lab — not started.

## What to test on the Go
1. Developer > Input debug overlay ON. Look at it while you press every button: Trigger, Touchpad, Back, Menu, Volume. Note the raw numbers shown.
2. Settings > System > Input Test. Operate each control ONE at a time and tell me which counters move:
   button, toggle, slider A, slider B, selection A/B/C, dropdown (does choosing an item work?),
   hover tiles (do enter/exit counters go up and does any tile stay lit?), scroll list, Back.
3. Grab a window handle. Try: second trigger press (drops), Menu (cancels), change tab, wait 6 s.
   Does it ever stay stuck?
4. Pull the log: `adb pull /sdcard/OldUI-Go/input_log.txt` (or photo of the overlay).

## Known unresolved (PC sim)
- Dropdown (OptionButton): popup opens but picking an item did not register in my simulation. Unknown if it is the rig or a real limit. The Go test will tell.
