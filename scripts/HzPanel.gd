extends Spatial
# Horizon OS 2.10 beta: one floating panel with NO window around it (no bar, no move pill): a Viewport shown on a (curved)
# quad, clickable like every other panel. The Navigator, the app grid, Quick settings... are all one of these.

const CurveS = preload("res://scripts/WindowCurve.gd")

var main = null
var pid = ""
var vp = null
var root = null
var mesh = null
var mat = null
var quad = Vector2(1, 1)
var radius = 0.0

func build(m, panel_id: String, px: Vector2, q: Vector2, r: float = 0.0):
	main = m
	pid = panel_id
	quad = q
	radius = r
	name = "Hz_" + panel_id
	vp = Viewport.new()
	vp.size = px
	vp.hdr = false
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	add_child(vp)
	root = Control.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(root)
	mesh = MeshInstance.new()
	var qm = QuadMesh.new()
	qm.size = q
	mesh.mesh = qm
	mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	mesh.material_override = mat
	add_child(mesh)
	var body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = mesh
	var cs = CollisionShape.new()
	cs.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(q.x * 0.5, q.y * 0.5, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	if r > 0.0:
		CurveS.apply_r(mesh, q, r)
	mesh.visible = false
	if main.windows != null:
		main.windows.gov.register("hz_" + panel_id, vp, mesh)
	main.add_child(self)

# yaw: the way you face; y: height of the middle (metres); dist: how far in front
func place(yaw: float, y: float, dist: float):
	var rot = Basis(Vector3.UP, yaw)
	mesh.transform = Transform(rot, rot.xform(Vector3(0, 0, -dist)) + Vector3(0, y, 0))

func show_panel(on: bool):
	if mesh.visible == on:
		return
	mesh.visible = on
	main._set_panel_collision_enabled(mesh, on)
	if on:
		wake()
	else:
		vp.render_target_update_mode = Viewport.UPDATE_DISABLED

func set_alpha(a: float):
	mat.albedo_color = Color(1, 1, 1, a)

func is_shown() -> bool:
	return mesh.visible

func wake(secs: float = 0.8):
	if main.windows != null:
		main.windows.gov.wake("hz_" + pid, secs)

func clear():
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
