extends Spatial

# Stage Z.6: the pop-up banner for a new notice (an update, a finished download...). It shows for a few seconds in front of the
# windows, then fades away; a tap on it opens the notification list. The notice is also kept in the list (Notifications.gd).
# Not shown while Do Not Disturb is on (the notice is then filed as read) or when pop-ups are switched off in Settings > Notifications.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const NotifPageS = preload("res://scripts/NotifPage.gd")

const VW = 760
const VH = 150
const QUAD = Vector2(0.76, 0.15)
const SHOW_SECS = 5.0
const FADE = 0.6

var main = null
var vp = null
var mesh = null
var mat = null
var _t = 0.0
var _id = -1
var _bg = null
var _icon = null
var _title = null
var _body = null

func setup(m):
	main = m
	name = "NotifToast"
	vp = Viewport.new()
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	add_child(vp)
	var root = Control.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(root)
	_bg = Panel.new()
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	root.add_child(_bg)
	_icon = UIKit.icon("res://ui/v47/g_headset.png", 56)
	_icon.rect_position = Vector2(30, 47)
	root.add_child(_icon)
	_title = UIKit.label("", "f_body", OTheme.c("text"))
	_title.rect_position = Vector2(110, 22)
	_title.rect_size = Vector2(VW - 140, 44)
	_title.clip_text = true
	root.add_child(_title)
	_body = UIKit.label("", "f_small", OTheme.c("text_dim"))
	_body.rect_position = Vector2(110, 72)
	_body.rect_size = Vector2(VW - 140, 56)
	_body.autowrap = true
	_body.clip_text = true
	root.add_child(_body)
	mesh = MeshInstance.new()
	mesh.name = "ToastMesh"
	var q = QuadMesh.new()
	q.size = QUAD
	mesh.mesh = q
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
	bx.extents = Vector3(QUAD.x * 0.5, QUAD.y * 0.5, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	_bg.connect("gui_input", self, "_input_ev")
	mesh.visible = false
	set_process(false)

func show_note(it: Dictionary):
	if main == null or main.windows == null:
		return
	if main.current_tab == "notifs" and main.windows.open.get("launcher", false):
		return          # the list is on screen and refreshes itself
	# the card colours follow the current style each time
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(OTheme.rad(30))
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 10
	_bg.add_stylebox_override("panel", st)
	var ic = NotifPageS.ICONS.get(str(it["kind"]), "res://ui/v47/g_headset.png")
	_icon.texture = load(ic)
	_title.text = str(it["title"])
	_body.text = str(it["body"]) if str(it["body"]) != "" else str(main.notifications.KINDS.get(str(it["kind"]), "System"))
	_title.add_color_override("font_color", OTheme.c("text"))
	_body.add_color_override("font_color", OTheme.c("text_dim"))
	_id = int(it["id"])
	# in front of the windows, above the middle of them, facing you
	var wm = main.windows
	var host_id = wm.focus_id if wm.focus_id != "" else "launcher"
	var yaw = float(wm.wins[host_id]["yaw"]) if wm.wins.has(host_id) else 0.0
	var rot = Basis(Vector3.UP, yaw)
	mesh.transform = Transform(rot, rot.xform(Vector3(0, 0, -0.85)) + Vector3(0, wm.bottom() + 0.95, 0))
	mat.albedo_color = Color(1, 1, 1, 1)
	_t = 0.0
	mesh.visible = true
	main._set_panel_collision_enabled(mesh, true)
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	set_process(true)

func hide_now():
	mesh.visible = false
	main._set_panel_collision_enabled(mesh, false)
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	set_process(false)

func _process(d):
	_t += d
	if _t >= SHOW_SECS:
		hide_now()
		return
	if _t > SHOW_SECS - FADE:
		mat.albedo_color = Color(1, 1, 1, clamp((SHOW_SECS - _t) / FADE, 0.0, 1.0))

func _input_ev(ev):
	if ev is InputEventMouseButton and ev.button_index == BUTTON_LEFT and not ev.pressed:
		hide_now()
		main.open_notifications()
