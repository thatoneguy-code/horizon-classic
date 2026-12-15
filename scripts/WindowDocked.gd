extends Reference

# Stage Z.1: a window that is pulled all the way back is LOCKED TO THE DOCK: a small, flat window sitting just above it.
# It has no place of its own any more: its position is worked out from the dock every time, so when the dock moves it
# moves with it. Several locked windows stand side by side above the dock. Pushing the window's bar forward again unlocks it.

const ChromeS = preload("res://scripts/WindowChrome.gd")

const DOCK_SIZE = 0.5       # size factor of a locked window (flat: the bend fades out below 0.75)
const GAP_ABOVE = 0.05      # metres between the top of the dock and the window's bar
const ROW_GAP = 0.04        # radians between locked windows

static func is_docked(w) -> bool:
	return bool(w.get("docked", false))

static func ids(wm) -> Array:
	var out = []
	for id in wm.APP_WINS:
		if wm.wins.has(id) and is_docked(wm.wins[id]):
			out.append(id)
	return out

static func half(wm, id) -> float:
	var w = wm.wins[id]
	var wd = w["quad"].x * wm.main.ui_scale * DOCK_SIZE
	return atan(0.5 * wd / max(0.3, wm.wins["dock"]["dist"] * wm.distance_scale))

# lay every locked window out above the dock (writes yaw / y / dist / size of the window records)
static func place(wm):
	if not wm.wins.has("dock"):
		return
	var list = ids(wm)
	if list.empty():
		return
	var dock = wm.wins["dock"]
	var total = ROW_GAP * (list.size() - 1)
	for id in list:
		total += 2.0 * half(wm, id)
	var a = float(dock["yaw"]) + total * 0.5          # positive yaw turns left: start at the left end
	var s = wm.main.ui_scale * DOCK_SIZE
	var dock_top = float(dock["y"]) + dock["quad"].y * 0.5 * wm.main.ui_scale * float(dock["size"])
	for id in list:
		var w = wm.wins[id]
		var h2 = half(wm, id)
		a -= h2
		w["yaw"] = a
		a -= h2 + ROW_GAP
		w["dist"] = dock["dist"]
		w["size"] = DOCK_SIZE
		# the bar and pill hang under the window: keep them above the dock too
		var under = (ChromeS.bar_height() + 0.09) * s
		w["y"] = dock_top + GAP_ABOVE + under + w["quad"].y * 0.5 * s

static func dock_window(wm, id):
	var w = wm.wins[id]
	if is_docked(w):
		return
	w["slot_was"] = int(w.get("slot", -1))
	w["slot"] = -1
	w["docked"] = true
	w["moved"] = true

static func undock_window(wm, id):
	var w = wm.wins[id]
	if not is_docked(w):
		return
	w["docked"] = false
	w["slot"] = int(w.get("slot_was", -1))    # back to the place it had (the windows hidden meanwhile return around it)
	w["size"] = 1.0                       # (place() had shrunk it to DOCK_SIZE) it comes back at normal size, near: push it back with the pad
	w["dist"] = wm.PushS.NEAR + 0.1
	w["moved"] = true
	# the caller runs apply_visibility(): that brings the hidden windows back, then a free place is found if needed
