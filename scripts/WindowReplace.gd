extends Reference

# Stage Z.1 (window step 2): opening an app NEVER adds a window, it REPLACES one.
#  - clicking an app in the dock (or anywhere that is not inside an app window): the MIDDLE window is replaced
#  - clicking an app inside a window (Store from the Library): that window is replaced
# The new app takes over the old window's place, size, curve and dock lock. The old window is minimised, not closed, so the
# page, folder or tabs it had are still there if you bring it back from the tray.
# Windows are added by dragging an app out (WindowDrop.gd), not by clicking.

# the app window the pointer is on right now ("" = dock, tray, nothing)
static func origin(wm) -> String:
	var hub = wm.main.get("pointer_hub")
	if hub == null:
		return ""
	var n = hub.get("last_hit_node")
	if n == null or not is_instance_valid(n):
		return ""
	for id in wm.APP_WINS:
		if wm.wins.has(id) and wm.open.get(id, false):
			var node = wm.wins[id]["node"]
			if node != null and is_instance_valid(node) and (node == n or node.is_a_parent_of(n)):
				return id
	return ""

# the window in the middle (a window locked to the dock counts as the middle one)
static func middle(wm, except: String = "") -> String:
	for id in wm.APP_WINS:
		if id != except and wm.wins.has(id) and wm.open.get(id, false) and wm.DockedS.is_docked(wm.wins[id]):
			return id
	return wm.SlotsS.occupant(wm, 1, except)

static func victim(wm, target: String) -> String:
	var o = origin(wm)
	if o != "" and o != target:
		return o
	return middle(wm, target)

# call BEFORE the target is marked open. Returns the window that was replaced ("" = nothing, the app just opens).
static func prepare(wm, target: String) -> String:
	if not (target in wm.APP_WINS) or wm.open.get(target, false) or not wm.wins.has(target):
		return ""
	var v = victim(wm, target)
	if v == "" or not wm.wins.has(v):
		return ""
	var t = wm.wins[target]
	var o = wm.wins[v]
	for k in ["slot", "slot_was", "size", "docked", "dist", "yaw", "y", "moved"]:
		if o.has(k):
			t[k] = o[k]
	o["docked"] = false
	o["slot"] = -1
	o["size"] = max(float(o["size"]), wm.SIZE_MIN)
	wm.minimize(v, true)
	return v
