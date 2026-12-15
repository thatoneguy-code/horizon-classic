extends Spatial
# Horizon Classic: the 3D Oculus Go remote that follows the pointer. Built from code (ControllerMesh.gd): a white pebble-shaped body,
# wide at the top where the round touchpad is, narrowing to the grip, Back and Oculus buttons under the pad, the trigger under the
# front, and the wrist-strap loop at the end. An original drawing of the shape, no Meta artwork. The tip is at the origin and the
# body runs back along +Z, so the laser leaves from the tip. The trackpad lights where the thumb is, the trigger/buttons when pressed.

const MeshS = preload("res://scripts/ControllerMesh.gd")

const BODY = Color(0.95, 0.955, 0.965)
const PAD = Color(0.80, 0.82, 0.86)
const RING = Color(0.30, 0.31, 0.35)
const DARK = Color(0.24, 0.25, 0.29)
const LIT = Color(0.25, 0.55, 1.0)

const PAD_T = 0.30             # touchpad centre, as a fraction of the body length
const PAD_R = 0.0135
const BTN_T = 0.56             # Back / Oculus buttons

var hand = "right"
var _pad = null
var _dot = null
var _trigger = null
var _btn_a = null
var _btn_b = null
var _mats = {}
var _pad_pos = Vector3()

func _ready():
	name = "ControllerModel"
	_build()

func _mat(c: Color) -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.albedo_color = c
	return m

func _vc_mat() -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.vertex_color_use_as_albedo = true
	m.params_cull_mode = SpatialMaterial.CULL_DISABLED
	return m

func _add(mesh, c: Color, pos: Vector3, rot_x: float = 0.0, key: String = "") -> MeshInstance:
	var mi = MeshInstance.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	mi.transform = Transform(Basis(Vector3(1, 0, 0), rot_x), pos)
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if key != "":
		_mats[key] = mi
	return mi

func _disc(r: float, h: float, segs: int = 24):
	var c = CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

func _build():
	var body = MeshInstance.new()
	body.mesh = MeshS.body(BODY)
	body.material_override = _vc_mat()
	body.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	var L = MeshS.LEN
	var pz = L * PAD_T
	var py = MeshS.top_y(PAD_T)
	# touchpad: a dark rim and a light round pad sitting on the top surface
	_add(_disc(PAD_R + 0.0022, 0.0016), RING, Vector3(0, py + 0.0004, pz))
	_pad = _add(_disc(PAD_R, 0.0016), PAD, Vector3(0, py + 0.0013, pz), 0.0, "pad")
	_pad_pos = Vector3(0, py + 0.0026, pz)
	var dot = SphereMesh.new()
	dot.radius = 0.0032
	dot.height = 0.0064
	dot.radial_segments = 8
	dot.rings = 4
	_dot = _add(dot, LIT, _pad_pos)
	_dot.visible = false
	# Back (left) and Oculus (right) buttons under the pad
	var by = MeshS.top_y(BTN_T)
	var bz = L * BTN_T
	_btn_a = _add(_disc(0.0046, 0.0016, 14), PAD, Vector3(-0.0095, by + 0.0006, bz), 0.0, "a")
	_btn_b = _add(_disc(0.0046, 0.0016, 14), PAD, Vector3(0.0095, by + 0.0006, bz), 0.0, "b")
	# trigger: a dark bump under the front of the body
	var tr = CapsuleMesh.new()
	tr.radius = 0.0052
	tr.mid_height = 0.012
	tr.radial_segments = 10
	tr.rings = 3
	var tz = L * 0.36
	var ty = MeshS.center_y(0.36) - MeshS.thick(0.36) * 0.5 - 0.0008
	_trigger = _add(tr, DARK, Vector3(0, ty, tz), PI / 2, "trigger")
	# wrist-strap loop at the end of the body
	var ring = MeshInstance.new()
	ring.mesh = MeshS.torus(0.0105, 0.0016, DARK)
	ring.material_override = _vc_mat()
	ring.transform = Transform(Basis(Vector3(0, 1, 0), PI / 2), Vector3(0, MeshS.center_y(1.0) - 0.002, L + 0.006))
	ring.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

func set_hand(h: String):
	hand = h

# pad_pos: thumb position on the trackpad (-1..1 each) or null; trigger_down / pad_down: pressed bools
func update_state(pad_pos, trigger_down: bool, pad_down: bool):
	if _dot != null:
		_dot.visible = pad_pos != null
		if pad_pos != null:
			_dot.translation = _pad_pos + Vector3(float(pad_pos.x) * (PAD_R - 0.003), 0.0, -float(pad_pos.y) * (PAD_R - 0.003))
	_tint("trigger", LIT if trigger_down else DARK)
	_tint("pad", LIT.lightened(0.35) if pad_down else PAD)

func _tint(key: String, c: Color):
	if _mats.has(key) and is_instance_valid(_mats[key]):
		var m = _mats[key].material_override
		if m != null and m.albedo_color != c:
			m.albedo_color = c
