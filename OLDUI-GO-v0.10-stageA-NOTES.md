# OldUI-Go v0.10 — STAGE A: multi-window manager

Built on v0.9 stage 1 (which is untouched). **Not tested on a headset.** Everything below was exercised in a PC simulation only.
Tell me what the overlay / Input Test pages show on the real Go so I can correct anything the controller does differently.

## What changed
- **Up to three windows open together**: Launcher, Files and Gallery stay open until you close or minimise them
  (Experimental > "Keep windows open", default ON; the old "Files beside the launcher" setting is replaced).
  The launcher's X / minus now close or minimise only the launcher.
- **Press-hold dragging.** Hold the trigger on the bar above a window, move, let go to drop.
  A quick tap picks it up instead (carry mode), and the next press drops it. Same for the corner resize handle.
  A grab can't stay stuck: second press, Menu, tab change, window hidden, or 6 s idle all end it (stage 1 safety, kept).
- **Correct ray maths.** The window now follows the real origin of the controller ray (not the head), hitting the
  cylinder the windows float on, and it no longer jumps when you pick it up. (This was the cause of the handle landing ~0.3 m away from the pointer.)
- **Snapping.** Dropping near the centre / left / right slot, or the default height, snaps.
- **Layouts** (Settings > System > Windows): Single window, Side by side, Three-panel (Files | Launcher | Gallery), Free (restores your own positions).
- **Open / minimise** each window from that page; Maximise or restore the front window; the front window floats slightly closer.
- **Hidden windows stop rendering** (their viewports switch to UPDATE_DISABLED). This is the one most likely to help Go performance.
- Layout positions are not saved as your own positions (only windows you dragged are remembered).

## Not done / known limits
- Settings and Apps still share the single Launcher window (separate Settings window needs its own viewport; planned).
- Browser is not a window yet (still launches the external browser).
- No automatic overlap prevention beyond snapping; layouts place windows without overlap.
- Hover/focus colour bug is NOT fixed in this build (stage 2 item).
- Window title bars for Files and Gallery have no X / minus yet; use Settings > System > Windows (Gallery has its own close).

## Test on the Go
1. Open Files and Gallery from the dock while the launcher is open: do all three appear side by side?
2. Hold the trigger on a window's bar, drag, release. Does it follow the pointer and stay put? Tap the bar: does it pick up and drop on the next press?
3. Settings > System > Windows: try each layout, minimise / show, maximise.
4. Anything that sticks, flickers or disappears: send the overlay photo or `adb pull /sdcard/OldUI-Go/input_log.txt`.
