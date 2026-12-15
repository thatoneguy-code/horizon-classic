extends Reference

# Stage Z.1: the faint dark boxes that show where a window can be put (Left / Middle / Right) while you carry an app out of
# the dock. The spot the pointer is nearest to is a little darker. They sit where the windows will stand, on the shared bottom line.

const SlotsS = preload("res://scripts/WindowSlots.gd")
const QUAD = Vector2(1.8, 1.0825)
const FRONT = 0.96      # a little closer than the windows, so a window already standing on a spot is darkened too

var root = null
var boxes = []
var mats = []
var target = -1

func build(wm):
	root = Spatial.new()
	root.name = "WindowGhosts"
	root.visible = false
	wm.main.add_child(root)
	for i in range(3):
		var mi = MeshInstance.new()
		var qm = QuadMesh.new()
		qm.size = QUAD
		var m = SpatialMaterial.new()
		m.flags_unshaded = true
		m.flags_transparent = true
		m.params_cull_mode = SpatialMaterial.CULL_DISABLED
		m.albedo_color = Color(0, 0, 0, 0.28)
		mi.mesh = qm
		mi.material_override = m
		root.add_child(mi)
		boxes.append(mi)
		mats.append(m)

# gap between the spots with the new window counted in (it is as wide as a default window)
func _step(wm) -> float:
	var halves = []
	for id in wm.APP_WINS:
		if wm.wins.has(id) and wm.open.get(id, false) and not wm.DockedS.is_docked(wm.wins[id]):
			halves.append(SlotsS.half_angle(wm, id))
	var wd = QUAD.x * wm.main.ui_scale
	halves.append(atan(0.5 * wd / max(0.3, 1.0 * wm.distance_scale)))
	halves.sort()
	halves.invert()
	return clamp(halves[0] + (halves[1] if halves.size() > 1 else halves[0]) + SlotsS.GAP, SlotsS.STEP_MIN, SlotsS.STEP_MAX)

func show_for(wm):
	if root == null:
		build(wm)
	var st = _step(wm)
	var d = FRONT * wm.distance_scale
	var y = wm.bottom() + QUAD.y * 0.5 * wm.main.ui_scale
	for i in range(3):
		var yaw = SlotsS.base(wm) + SlotsS.slot_yaw(st, i)
		var rot = Basis(Vector3.UP, yaw)
		var pos = rot.xform(Vector3(0, 0, -d))
		pos.y = y
		boxes[i].transform = Transform(rot, pos)
		var sc = wm.main.ui_scale * FRONT
		boxes[i].scale = Vector3(sc, sc, sc)
	root.visible = true
	set_target(-1)

func set_target(slot: int):
	target = slot
	for i in range(mats.size()):
		mats[i].albedo_color = Color(0.02, 0.03, 0.08, 0.55) if i == slot else Color(0, 0, 0, 0.26)

# the spot nearest to a yaw (the same step the ghosts were placed with)
func nearest(wm, yaw: float) -> int:
	var st = _step(wm)
	var best = 1
	var bd = 1e9
	for s in range(3):
		var dd = abs(fposmod(yaw - SlotsS.base(wm) - SlotsS.slot_yaw(st, s) + PI, TAU) - PI)
		if dd < bd:
			bd = dd
			best = s
	return best

func hide():
	if root != null:
		root.visible = false
