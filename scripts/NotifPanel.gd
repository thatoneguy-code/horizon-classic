extends Spatial

# Stage Z.6: the Notifications panel. The dock's bell (and the Quick Settings bell, and the Library's Notifications tile) open THIS,
# a floating panel of its own, not a Settings page. It lists the notices (NotifPage.gd draws the cards); the gear in its top left
# opens Settings > Notifications (the switches, NotifSettings.gd). It is not one of the app windows, so it does not count towards
# the limit of three; it has its own X and the usual move pill. Closing it files every notice as read.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const CurveS = preload("res://scripts/WindowCurve.gd")
const NotifPageS = preload("res://scripts/NotifPage.gd")

const VW = 900
const VH = 780
const QUAD = Vector2(0.9, 0.78)
const DIST = 0.95
const CURVE_R = 1.7

var main = null
var vp = null
var mesh = null
var body = null
var page_id = "notifications"      # what the click handlers ask the host to show again
var col = null                     # the rows go here (the page code calls this "h.col")
var _scroll = null
var _m = null                      # a SettingsMaint: owns the click handlers of the cards
var _np = null
var _open = false

func setup(m):
	main = m
	name = "NotifPanel"
	vp = Viewport.new()
	vp.name = "NotifViewport"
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
	root.name = "Root"
	vp.add_child(root)
	var bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	root.add_child(bg)
	bg.name = "Bg"
	var title = UIKit.label("Notifications", "f_body", OTheme.c("text"))
	title.name = "Title"
	title.rect_position = Vector2(32, 18)
	title.rect_size = Vector2(500, 40)
	root.add_child(title)
	var x = Button.new()
	x.name = "Close"
	x.focus_mode = Control.FOCUS_NONE
	x.flat = true
	x.icon = load("res://ui/icons/icon_close.png") if ResourceLoader.exists("res://ui/icons/icon_close.png") else null
	x.text = "" if x.icon != null else "X"
	x.expand_icon = true
	x.rect_position = Vector2(VW - 76, 14)
	x.rect_size = Vector2(48, 48)
	x.add_stylebox_override("normal", StyleBoxEmpty.new())
	x.add_stylebox_override("focus", StyleBoxEmpty.new())
	x.add_stylebox_override("hover", UIKit.pill_box(Color(1, 1, 1, 0.16), 24))
	x.add_stylebox_override("pressed", UIKit.pill_box(Color(1, 1, 1, 0.26), 24))
	x.connect("pressed", self, "close")
	root.add_child(x)
	_scroll = ScrollContainer.new()
	_scroll.rect_position = Vector2(24, 76)
	_scroll.rect_size = Vector2(VW - 48, VH - 100)
	_scroll.scroll_horizontal_enabled = false
	UIKit.style_scroll(_scroll)
	root.add_child(_scroll)
	col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.rect_min_size = Vector2(VW - 72, 0)
	col.add_constant_override("separation", 12)
	_scroll.add_child(col)
	_m = load("res://scripts/SettingsMaint.gd").new()
	_np = _m._np
	mesh = MeshInstance.new()
	mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = QUAD
	mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	mesh.material_override = mat
	mesh.transform = Transform(Basis(), Vector3(0, 1.4, -DIST))
	add_child(mesh)
	body = StaticBody.new()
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
	CurveS.apply_r(mesh, QUAD, CURVE_R)
	mesh.visible = false

func register():
	if main.windows != null:
		main.windows.register("notifs", mesh, QUAD, false, "Notifications")

func is_open() -> bool:
	return _open

func toggle():
	if _open:
		close()
	else:
		open()

func open():
	if _open:
		return
	_open = true
	_np.filter_open = false
	_np.open_menu = -1
	_skin()
	rebuild()
	mesh.visible = true
	main._set_panel_collision_enabled(mesh, true)
	var wm = main.windows
	if wm != null and wm.wins.has("notifs"):
		var host_id = wm.focus_id if wm.focus_id != "" else "launcher"
		var w = wm.wins["notifs"]
		if wm.wins.has(host_id):
			w["yaw"] = float(wm.wins[host_id]["yaw"])
		w["dist"] = DIST
		w["size"] = 1.0
		w["y"] = wm.bottom() + QUAD.y * 0.5
		w["moved"] = false
		wm._apply("notifs")
		wm.gov.wake("notifs", 1.0)
	if main.notif_toast != null:
		main.notif_toast.hide_now()

func close():
	if not _open:
		return
	_open = false
	mesh.visible = false
	main._set_panel_collision_enabled(mesh, false)
	if main.notifications != null:
		main.notifications.mark_all_read()      # seen: the bell's dot goes away

func _skin():
	var bg = vp.get_node("Root/Bg")
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(OTheme.rad(26))
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	bg.add_stylebox_override("panel", st)
	vp.get_node("Root/Title").add_color_override("font_color", OTheme.c("text"))

# the page code (NotifPage + the handlers in SettingsMaint) asks its host to draw the page again
func show_page(_id):
	rebuild()

func rebuild():
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	_np.build(self, _m)
	if main.windows != null and main.windows.gov != null:
		main.windows.gov.wake("notifs", 0.8)

# refresh the open panel when a notice arrives
func on_changed():
	if _open:
		rebuild()
