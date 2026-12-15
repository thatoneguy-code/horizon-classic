# OldUI-Go v0.10 — STAGE A2: Library redesign + stuck-highlight fix

Adds to Stage A (multi-window). v0.9 stage 1 and Stage A zips are untouched. **PC simulation only — not tested on a headset.**

## What changed
1. **Stuck hover/highlight fix, at the root (new scripts/FocusPolicy.gd).**
   Cause (reproduced on PC): a clicked button kept keyboard focus and the theme drew focus in the hover colour, so
   it stayed lit after you pointed away. Now every button and slider anywhere in the tree, existing or created later,
   is set to FOCUS_NONE in one place, and the shared button style no longer draws a focus look. In my simulation
   a clicked row now has no focus after the pointer leaves. **Needs confirming on the Go.**
2. **Library redesign** to match the Quest v47 Library window:
   - Title "Apps"; window bar title "Library".
   - Header: search button, "Recent" drop-down, "All (n)" drop-down.
   - The two cyclers are now real drop-down lists (Recent / A-Z; All / VR apps / Android apps). They are our own lists, not the stock OptionButton,
     because the stock popup didn't accept a pick in my stage 1 simulation.
   - Search: tap the magnifier, type on the new on-screen keyboard (scripts/OnScreenKeyboard.gd, reused later by the browser), the grid filters as you type.
3. Everything from Stage A (windows, layouts, snapping, press-hold drag) is included.

## Not done
- "Games page": there's no separate Games page yet. The VR apps filter uses the same tiles; a proper Games / Store page comes with the Store stage.
- Tile art is still the generated gradient tiles (no per-app artwork), dock styling unchanged.
- Slider dragging (sliders still jump to where you click).
- Settings/Apps as separate windows, Browser, Store, environments: not started in code.

## Test on the Go
1. Click any settings row or button, point away: does anything stay lit?
2. Library: search, both drop-downs (do the items actually select with the controller?).
3. Everything in the Stage A test list.
