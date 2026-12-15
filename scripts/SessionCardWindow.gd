extends Spatial

# Horizon Classic: the Meta-button card as its OWN window (like Meta's: a card floating in front of you with the app's art, its
# name, the round buttons, a blue Resume and a grey Quit). It is not one of the three app windows and not a Settings page:
# the WindowManager does not count it, move it, minimise it or lay it out, so the three-window system is untouched.
# The drawing and the actions are the same SettingsSession.gd code; this class is the small "host" it expects.

const UIKit = preload("res://scripts/UIKit.gd")
const SessionS = preload("res://scripts/SettingsSession.gd")

const VW = 1200
const VH = 720
const QUAD = Vector2(1.5, 0.9)
const DIST = 0.95            # metres in front of the head when it opens
const DROP = 0.04            # a little below eye level

var main = null
var vp = null
var ui = null
var panel_mesh = null
var body = null
var holder = null
var session = {}             # same dictionary the Settings page used: {"pkg", "source"}
var page_id = "sessionmenu"
var page = SessionS.new()
var _root = null
var _close_gen = 0

func setup(m):
	main = m
	name = "SessionCardWindow"
	visible = false
	vp = Viewport.new()
	vp.name = "SessionViewport"
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	add_child(vp)
	ui = Control.new()
	ui.anchor_right = 1.0
	ui.anchor_bottom = 1.0
	ui.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(ui)
	holder = Control.new()
	holder.name = "Pages"
	holder.anchor_right = 1.0
	holder.anchor_bottom = 1.0
	ui.add_child(holder)
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = QUAD
	panel_mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	panel_mesh.material_override = mat
	add_child(panel_mesh)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	panel_mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = panel_mesh
	var cs = CollisionShape.new()
	cs.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(QUAD.x * 0.5, QUAD.y * 0.5, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)

# ---- what SettingsSession.gd needs from its host ----
func show_page(id: String):
	_drop_root()
	page_id = id
	page.build(self, id)

func use_custom_root(root: Control, _content_col):
	_drop_root()
	_root = root
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	holder.add_child(root)

func _drop_root():
	if _root != null and is_instance_valid(_root):
		holder.remove_child(_root)
		_root.queue_free()
	_root = null

# ---- lifecycle ----
func is_open() -> bool:
	return visible

func open_card(pkg: String, source: String = ""):
	_close_gen += 1
	session = {"pkg": pkg, "source": source}
	_place()
	visible = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	main._set_panel_collision_enabled(panel_mesh, true)
	show_page("sessionmenu")

func close_card():
	_close_gen += 1
	visible = false
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	main._set_panel_collision_enabled(panel_mesh, false)
	_drop_root()

func close_card_later(sec: float):
	_close_gen += 1
	var g = _close_gen
	yield(get_tree().create_timer(sec), "timeout")
	if g == _close_gen and visible:
		close_card()

# in front of where the person is looking now, turned to face them
func _place():
	var cam = get_viewport().get_camera()
	var o = Vector3(0, 1.5, 0)
	var fwd = Vector3(0, 0, -1)
	if cam != null:
		var t = cam.global_transform
		o = t.origin
		fwd = -t.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.05:
			fwd = Vector3(0, 0, -1)
		fwd = fwd.normalized()
	var pos = o + fwd * DIST + Vector3(0, -DROP, 0)
	var xf = Transform(Basis(), pos)
	xf = xf.looking_at(Vector3(o.x, pos.y, o.z), Vector3.UP)
	# the quad faces +Z, looking_at points -Z at the target: turn it round so the front faces the head
	xf.basis = xf.basis.rotated(Vector3.UP, PI)
	global_transform = xf

func apply_theme():
	pass

func on_theme_changed():
	pass
