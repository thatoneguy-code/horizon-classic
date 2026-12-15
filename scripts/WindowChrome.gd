extends Reference

# THE window bar. Every app window (launcher, Files, Gallery, Browser, and anything registered later) gets exactly
# this one: close (X) and minimise on the LEFT, the title in the middle, an optional Back on the right, drawn as a
# dark strip glued to the bottom edge of the window (the Quest v47 window footer). Built by the WindowManager, so no app
# has its own close / minimise buttons. The move pill sits under this bar.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

const PX_PER_M = 800.0
const BAR_PX = 60
const GAP = 0.0

var wm = null
var id = ""
var vp = null
var mesh = null
var body = null
var shape = null
var bar = null
var title_lbl = null
var back_btn = null
var close_btn = null
var min_btn = null
var height_m = BAR_PX / PX_PER_M

static func bar_height() -> float:
	return BAR_PX / PX_PER_M + GAP

func build(wm_, id_: String, node: Spatial, quad: Vector2, title: String):
	wm = wm_
	id = id_
	var w_px = int(round(quad.x * PX_PER_M))
	vp = Viewport.new()
	vp.name = "ChromeViewport"
	vp.size = Vector2(w_px, BAR_PX)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.transparent_bg = true
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	var root = Control.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(root)
	bar = Panel.new()
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	root.add_child(bar)
	close_btn = _icon_button("res://ui/v47/g_x.png", 10)
	close_btn.name = "Close"
	close_btn.connect("pressed", wm, "chrome_close", [id])
	bar.add_child(close_btn)
	min_btn = _icon_button("res://ui/v47/g_minus.png", 62)
	min_btn.name = "Minimise"
	min_btn.connect("pressed", wm, "chrome_minimize", [id])
	bar.add_child(min_btn)
	title_lbl = UIKit.label(title, "f_bar", OTheme.c("text"))
	title_lbl.anchor_right = 1.0
	title_lbl.anchor_bottom = 1.0
	title_lbl.align = Label.ALIGN_CENTER
	title_lbl.valign = Label.VALIGN_CENTER
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(title_lbl)
	back_btn = Button.new()
	back_btn.name = "Back"
	back_btn.text = ""
	back_btn.icon = load("res://ui/v47/g_arrow_left.png")
	back_btn.expand_icon = true
	back_btn.flat = true
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.anchor_left = 1.0
	back_btn.anchor_right = 1.0
	back_btn.margin_left = -62
	back_btn.margin_right = -10
	back_btn.margin_top = 8
	back_btn.margin_bottom = 52
	back_btn.visible = false
	back_btn.connect("pressed", wm, "chrome_back", [id])
	bar.add_child(back_btn)

	mesh = MeshInstance.new()
	mesh.name = "ChromeBar"
	var q = QuadMesh.new()
	q.size = Vector2(quad.x, height_m)
	mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	mesh.material_override = mat
	mesh.translation = Vector3(0, -quad.y * 0.5 - height_m * 0.5 - GAP, 0.002)
	node.add_child(mesh)
	mesh.add_child(vp)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = mesh
	shape = CollisionShape.new()
	shape.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(quad.x * 0.5, height_m * 0.5, 0.01)
	shape.shape = bx
	body.add_child(shape)
	apply_theme()

# the bar under a window bends with it (same cylinder, so the edges line up)
func set_curve(level: int):
	set_curve_r(preload("res://scripts/WindowCurve.gd").radius(level))

func set_curve_r(r: float):
	var q = mesh.mesh
	var sz = Vector2(q.size.x, q.size.y) if q is QuadMesh else mesh.get_meta("panel_size")
	preload("res://scripts/WindowCurve.gd").apply_r(mesh, sz, r)

func _icon_button(path: String, x: float) -> Button:
	var b = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.rect_position = Vector2(x, 8)
	b.rect_size = Vector2(46, 44)
	b.rect_min_size = Vector2(46, 44)
	b.icon = load(path)
	b.expand_icon = true
	b.align = Button.ALIGN_CENTER
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func set_title(t: String):
	if title_lbl and title_lbl.text != t:
		title_lbl.text = t

func set_back(on: bool):
	if back_btn:
		back_btn.visible = on

func set_enabled(on: bool):
	if shape:
		shape.disabled = not on

func apply_theme():
	if bar == null:
		return
	var v49 = UIStyle.is_v49()
	var v50 = UIStyle.is_v50()
	# v47: the bar is the bottom strip of the window itself, so only its lower corners are rounded.
	# v49 (sharp, like v47): same corners, a hairline on top, smaller dimmer buttons and a dimmer title.
	var sb = UIKit.flat(OTheme.c("window_bar"), 26)
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	if v49:
		sb.border_width_top = 1
		sb.border_color = Color(1, 1, 1, 0.06)
	if v50:
		# v50 (S01, V02): a darker strip glued to the window, small X and - at the left, small dim title in the middle
		sb.corner_detail = 12
	bar.add_stylebox_override("panel", sb)
	for b in [close_btn, min_btn, back_btn]:
		b.modulate = OTheme.c("icon") if not v49 else OTheme.c("icon").linear_interpolate(OTheme.c("window_bar"), 0.12)
		b.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
		b.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
	_place_buttons(v49 or v50)
	title_lbl.add_color_override("font_color", OTheme.c("text_dim") if (v49 or v50) else OTheme.c("text"))
	title_lbl.add_font_override("font", load("res://ui/fonts/f_small.tres") if v50 else load("res://ui/fonts/f_bar.tres"))

func _place_buttons(v49: bool):
	var sz = Vector2(40, 40) if v49 else Vector2(46, 44)
	var y = 10.0 if v49 else 8.0
	var x1 = 16.0 if v49 else 10.0
	var x2 = 64.0 if v49 else 62.0
	for pair in [[close_btn, x1], [min_btn, x2]]:
		var b = pair[0]
		b.rect_min_size = sz
		b.rect_size = sz
		b.rect_position = Vector2(pair[1], y)
