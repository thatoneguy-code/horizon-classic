extends Reference
# Stage YZ items 2 and 3: the three fixed window positions of Quest v47-v50 (Left, Middle, Right).
# Windows are never left floating anywhere: while you drag one it follows the pointer sideways at a fixed height,
# and on release it snaps into the nearest slot. If that slot is taken the two windows swap.
# The gap between slots follows the widest open window, so resizing one window keeps the row from overlapping.
# All windows sit on the same bottom line, so growing a window makes it grow upwards.

const NAMES = ["Left", "Middle", "Right"]
const GAP = 0.05          # radians between neighbouring windows
const STEP_MIN = 0.5
const STEP_MAX = 1.25
const OPEN_ORDER = [1, 2, 0]   # a window that opens takes the first free slot: Middle, then Right, then Left

# Stage Z.1: the row of windows is carried by the dock. Slot yaws are measured from where the dock is turned to.
# (Z.4 tried a separate row centre so the dock would not carry the windows: the user said no, the dock ALWAYS carries them.)
static func base(wm) -> float:
	return float(wm.wins["dock"]["yaw"]) if wm.wins.has("dock") else 0.0

# yaw of a slot (positive yaw turns left)
static func slot_yaw(step: float, slot: int) -> float:
	return (1 - slot) * step

static func half_angle(wm, id) -> float:
	var w = wm.wins[id]
	var wd = w["quad"].x * wm.main.ui_scale * w["size"]
	return atan(0.5 * wd / max(0.3, wm.eff_dist(w) * wm.distance_scale))

static func step(wm) -> float:
	# the gap between slot centres: the two widest open windows side by side (one window: its own width)
	var halves = []
	for id in wm.APP_WINS:
		if wm.wins.has(id) and wm.open.get(id, false) and not wm.DockedS.is_docked(wm.wins[id]):
			halves.append(half_angle(wm, id))
	halves.sort()
	halves.invert()
	var h0 = halves[0] if halves.size() > 0 else 0.4
	var h1 = halves[1] if halves.size() > 1 else h0
	return clamp(h0 + h1 + GAP, STEP_MIN, STEP_MAX)

# world height of the window centre so that its bottom edge sits on the shared line
static func centre_y(wm, id) -> float:
	var w = wm.wins[id]
	return wm.bottom() + w["quad"].y * 0.5 * wm.main.ui_scale * w["size"]

static func occupant(wm, slot: int, except: String = ""):
	for id in wm.APP_WINS:
		if id != except and wm.wins.has(id) and wm.open.get(id, false) and wm.wins[id].get("slot", -1) == slot:
			return id
	return ""

static func assign_new(wm, id: String):
	var cur = wm.wins[id].get("slot", -1)
	if cur >= 0 and occupant(wm, cur, id) == "":
		return
	for s in OPEN_ORDER:
		if occupant(wm, s, id) == "":
			wm.wins[id]["slot"] = s
			return
	wm.wins[id]["slot"] = 1

# put every open app window on its slot, on the shared bottom line
static func arrange(wm, only: String = ""):
	var st = step(wm)
	for id in wm.APP_WINS:
		if not wm.wins.has(id) or (only != "" and id != only):
			continue
		var w = wm.wins[id]
		if w.get("slot", -1) < 0:
			continue
		w["yaw"] = base(wm) + slot_yaw(st, int(w["slot"]))
		w["y"] = centre_y(wm, id)
	wm.apply_all()

static func nearest(wm, yaw: float) -> int:
	var st = step(wm)
	var best = 1
	var bd = 1e9
	for s in range(3):
		var d = abs(fposmod(yaw - base(wm) - slot_yaw(st, s) + PI, TAU) - PI)
		if d < bd:
			bd = d
			best = s
	return best

# drop a dragged window: nearest slot, swap with whoever is there
static func drop(wm, id: String, old_slot: int):
	var w = wm.wins[id]
	var target = nearest(wm, w["yaw"])
	var other = occupant(wm, target, id)
	if other != "":
		wm.wins[other]["slot"] = old_slot if old_slot >= 0 else 1
	w["slot"] = target
	arrange(wm)
