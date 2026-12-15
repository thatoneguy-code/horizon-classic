extends Reference

# Stage Z.1 (window step 2): putting an app on one of the three window spots (dragged out of the dock).
# What you described:
#  - the spot is free: the app opens there
#  - MIDDLE is taken: the window that was in the middle moves to a free side (the right one first, then the left)
#  - a SIDE is taken: with all three spots full the window that was there is replaced; with a spot free that window
#    moves to the free one (the middle first, else the other side)
#  - the app is already open: its window moves to that spot and the window that was there takes its old spot (swap)
# While a window is locked to the dock only that one window is shown, so a drop there replaces it (like a click).

const SlotsS = preload("res://scripts/WindowSlots.gd")

static func free_spots(wm, except: String = "") -> Array:
	var out = []
	for s in range(3):
		if SlotsS.occupant(wm, s, except) == "":
			out.append(s)
	return out

# which spot does a window that is sitting on `slot` move to? (-1 = none free)
static func shift_target(wm, slot: int, except: String = "") -> int:
	var free = free_spots(wm, except)
	var order = [2, 0] if slot == 1 else [1, 0 if slot == 2 else 2]
	for s in order:
		if s in free:
			return s
	return -1

# tab: the dock tab name of the app ("store", "files", "gallery", "browser", "events", "apps", "settings")
# returns a short description of what happened (for the log and the tests)
static func drop(wm, tab: String, slot: int) -> String:
	var target = tab if tab in ["files", "gallery", "browser", "store", "events"] else "launcher"
	slot = clamp(slot, 0, 2)
	var strapped = ""
	for id in wm.APP_WINS:
		if wm.wins.has(id) and wm.open.get(id, false) and wm.DockedS.is_docked(wm.wins[id]):
			strapped = id
	if strapped != "":
		wm.main._on_Tab_pressed(tab)                 # locked: it just replaces, like a click
		return "replaced the locked window " + strapped
	if wm.open.get(target, false):
		var old = int(wm.wins[target].get("slot", 1))
		var other = SlotsS.occupant(wm, slot, target)
		if other != "":
			wm.wins[other]["slot"] = old
		wm.wins[target]["slot"] = slot
		wm.focus_id = target
		SlotsS.arrange(wm)
		return "moved " + target + " to " + SlotsS.NAMES[slot]
	var occ = SlotsS.occupant(wm, slot, target)
	var note = "opened " + target + " on " + SlotsS.NAMES[slot]
	if occ != "":
		var dest = shift_target(wm, slot, target)
		if dest >= 0:
			wm.wins[occ]["slot"] = dest
			note += ", " + occ + " moved to " + SlotsS.NAMES[dest]
		else:
			wm.minimize(occ, true)                        # all three spots are full: the one that was there makes way
			note += ", replaced " + occ
	wm.wins[target]["slot"] = slot
	wm.wins[target]["docked"] = false
	wm.keep_all_once = true                          # a drop opens exactly where you put it: nothing else is replaced
	wm.main._on_Tab_pressed(tab)
	return note
