extends Reference

# Stage Z.1: "push and pull" for the Go. On the Quest 1 you hold a window's bar and move your hand forward or back to make
# it bigger or smaller. The Go cannot feel the hand move, so while the bar is held (trigger down, or carried after a tap) the
# touchpad does it: swipe moves the window further / nearer (Stage Z.4: it no longer changes its size; the corners do that), and pulling on past the
# nearest distance locks the window to the dock (WindowDocked.gd); pushing forward again unlocks it.
#
# The pad reading goes through TouchScroll, so lifting a finger and putting it down somewhere else is not a swipe.

const TouchS = preload("res://scripts/TouchScroll.gd")

const NEAR = 0.6           # nearest a window can be pushed (then pulling on locks it to the dock)
const FAR = 2.0            # furthest
const GAIN = 0.6            # change in ln(distance) per full unit of pad travel (a whole pad swipe is 2 units: about 3.3x)
const DOCK_PULL = 0.50      # pad travel past the smallest size that locks the window to the dock (it used to lock too easily)
const UNDOCK_PUSH = 0.10    # pad travel (EITHER way) that unlocks a locked window: the Go test showed a window that would not come off
const LIFT_OFF = 0.30       # or: raise the pointer this many radians (about 17 degrees) above where it was when you grabbed it

var touch = TouchS.new()
var touched = false

func reset():
	touched = false

# y: touchpad axis (0 = not touching). Returns true while it is being used (so the page must not scroll).
func feed(wm, y: float, now_ms: int, reverse: bool) -> bool:
	if abs(y) <= 0.01:
		touched = false
		return true
	if not touched:
		touched = true
		touch.start(y, now_ms)
		return true
	var d = touch.move(y, now_ms)
	if d != 0.0:
		wm.push_window(-d if reverse else d)
	return true
