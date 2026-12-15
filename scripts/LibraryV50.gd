extends Reference

# Stage Z: v50 App Library, on top of the v47 AppManager (same app list, sort, filters, search, menus, locks, pins).
# From the user's Quest 1 v50 footage (V05 1-4 s, V10; docs/v50-ref/C_lib.jpg, C2_lib.jpg):
#  - header: a wide "Search Apps" field, then "Recent v" and "Installed (N) v" (the "Quest" chip seen in the footage
#    was an OS bug according to the user, so it is not recreated)
#  - 4 columns of wide rounded tiles; built-in apps are colour-gradient tiles with a white glyph over the name
#  - other apps: Meta shows store cover art; the Go only gives OldUI-Go a square icon, so the tile is a soft blurred
#    copy of the icon with the icon in the middle (approximation, documented)
#  - hover: the tile darkens and shows "Open" at the top, the name and "last used" at the bottom left, and the dots
# "am" is the AppManager node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")
const Art = preload("res://scripts/SessionArt.gd")

const RATIO = 0.53
const SORTS = ["Recent", "A-Z", "Z-A"]
# built-in app id -> [colour 1, colour 2, glyph, name]   (colours picked by eye from V10 3 s)
const BUILTIN = {
	"store": [Color(0.96, 0.62, 0.17), Color(0.86, 0.42, 0.08), "res://ui/v47/g_bag.png", "Store"],
	"gallery": [Color(0.95, 0.42, 0.55), Color(0.84, 0.24, 0.36), "res://ui/v47/g_camera.png", "Camera"],
	"browser": [Color(0.62, 0.5, 0.92), Color(0.36, 0.44, 0.88), "res://ui/v47/g_globe.png", "Browser"],
	"settings": [Color(0.2, 0.78, 0.52), Color(0.06, 0.56, 0.5), "res://ui/v47/g_gear.png", "Settings"],
	"files": [Color(0.18, 0.78, 0.77), Color(0.1, 0.56, 0.7), "res://ui/v47/g_folder.png", "Files"],
	"events": [Color(0.2, 0.52, 0.95), Color(0.08, 0.36, 0.78), "res://ui/v47/g_compass.png", "Explore"],
	"profile": [Color(0.66, 0.42, 0.9), Color(0.46, 0.3, 0.84), "res://ui/icons/avatar_sil.png", "Profile"],
	"diagnostics": [Color(0.4, 0.46, 0.55), Color(0.28, 0.33, 0.42), "res://ui/v47/g_cube.png", "Diagnostics"],
	"recovery": [Color(0.4, 0.46, 0.55), Color(0.28, 0.33, 0.42), "res://ui/v47/g_reload.png", "Recovery"],
}
const GRAD = {}

static func on() -> bool:
	return UIStyle.is_v50()

static func _grad(c1: Color, c2: Color) -> ImageTexture:
	var key = c1.to_html() + c2.to_html()
	if GRAD.has(key):
		return GRAD[key]
	var img = Image.new()
	img.create(32, 16, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(16):
		for x in range(32):
			img.set_pixel(x, y, c1.linear_interpolate(c2, clamp((x / 31.0) * 0.6 + (y / 15.0) * 0.4, 0.0, 1.0)))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	GRAD[key] = t
	return t

# one Library tile in the v50 look. Returns the Button (already wired to launch).
func build_tile(am, display_name: String, package_name: String, base64_icon: String, ratio: float = RATIO) -> Button:
	var btn = Button.new()
	btn.rect_min_size = Vector2(am.icon_cell_size.x, int(am.icon_cell_size.x * ratio))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = 0
	btn.text = ""
	btn.clip_text = true
	btn.focus_mode = Control.FOCUS_NONE
	var rad = OTheme.rad(18)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_stylebox_override(st, StyleBoxEmpty.new())
	btn.connect("pressed", am, "_on_app_pressed", [display_name, package_name])
	if package_name.begins_with("oldui:") and am.is_inside_tree():
		var mn = am.get_tree().root.get_node_or_null("MainLauncher")
		if mn == null:
			mn = am.get_tree().current_scene
		if mn != null and mn.get("windows") != null and mn.windows.dragout != null:
			mn.windows.dragout.attach_tile(btn, package_name.substr(6))     # hold it and pull it out to put it in a window spot
	var face = Control.new()
	face.name = "Face"
	face.anchor_right = 1.0
	face.anchor_bottom = 1.0
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(face)
	var h = btn.rect_min_size.y
	var id = package_name.substr(6) if package_name.begins_with("oldui:") else ""
	if BUILTIN.has(id):
		var b = BUILTIN[id]
		face.add_child(_fill(_grad(b[0], b[1]), rad))
		var gs = int(h * 0.3)
		var ic = UIKit.icon(b[2], gs, false)
		ic.anchor_left = 0.5
		ic.anchor_right = 0.5
		ic.margin_left = -gs / 2
		ic.margin_right = gs / 2
		ic.margin_top = h * 0.2
		ic.margin_bottom = h * 0.2 + gs
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(ic)
		var l = UIKit.label(display_name, "f_label", Color(1, 1, 1, 1))
		l.anchor_right = 1.0
		l.margin_top = h * 0.56
		l.margin_bottom = h * 0.8
		l.align = Label.ALIGN_CENTER
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(l)
	else:
		var tex = am._resolve_icon(base64_icon)
		var bd = Art.backdrop(tex)
		if bd != null:
			var back = _fill(bd, rad)
			back.modulate = Color(0.8, 0.8, 0.8, 1)
			face.add_child(back)
			var isz = int(h * 0.56)
			var ic2 = TextureRect.new()
			ic2.texture = tex
			ic2.expand = true
			ic2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic2.anchor_left = 0.5
			ic2.anchor_right = 0.5
			ic2.anchor_top = 0.5
			ic2.anchor_bottom = 0.5
			ic2.margin_left = -isz / 2
			ic2.margin_right = isz / 2
			ic2.margin_top = -isz / 2
			ic2.margin_bottom = isz / 2
			ic2.material = UIKit.rounded_material(0.18)
			ic2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(ic2)
		else:
			var plain = Panel.new()
			plain.anchor_right = 1.0
			plain.anchor_bottom = 1.0
			plain.mouse_filter = Control.MOUSE_FILTER_IGNORE
			plain.add_stylebox_override("panel", UIKit.flat(OTheme.c("card"), rad))
			face.add_child(plain)
			var l2 = UIKit.label(display_name, "f_label", Color(1, 1, 1, 1))
			l2.anchor_right = 1.0
			l2.anchor_bottom = 1.0
			l2.margin_left = 14
			l2.margin_right = -14
			l2.align = Label.ALIGN_CENTER
			l2.valign = Label.VALIGN_CENTER
			l2.autowrap = true
			l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(l2)
	btn.add_child(_hover_layer(am, display_name, package_name, rad, h))
	am._add_lock_badge(btn, package_name)
	var more = am._make_more_button(display_name, package_name, true)
	more.anchor_top = 1.0
	more.anchor_bottom = 1.0
	more.margin_top = -52
	more.margin_bottom = -4
	more.margin_left = -52
	more.margin_right = -4
	more.modulate = Color(1, 1, 1, 0)
	more.name = "More"
	btn.add_child(more)
	btn.connect("mouse_entered", self, "_hover", [btn, true])
	btn.connect("mouse_exited", self, "_hover", [btn, false])
	more.connect("mouse_entered", self, "_hover", [btn, true])
	return btn

func _fill(tex: Texture, rad: int) -> Panel:
	var p = Panel.new()
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb = StyleBoxTexture.new()
	sb.texture = tex
	sb.expand_margin_left = 0
	p.add_stylebox_override("panel", sb)
	p.material = UIKit.rounded_material(0.1)
	return p

static func _ago(t: float) -> String:
	if t <= 0:
		return ""
	var d = OS.get_unix_time() - int(t)
	if d < 90:
		return "1 minute ago" if d >= 30 else "Just now"
	if d < 3600:
		return str(int(d / 60)) + " minutes ago"
	if d < 7200:
		return "1 hour ago"
	if d < 86400:
		return str(int(d / 3600)) + " hours ago"
	if d < 172800:
		return "Yesterday"
	return str(int(d / 86400)) + " days ago"

func _hover_layer(am, display_name: String, package_name: String, rad: int, h: float) -> Control:
	var lay = Panel.new()
	lay.name = "Hover"
	lay.anchor_right = 1.0
	lay.anchor_bottom = 1.0
	lay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lay.add_stylebox_override("panel", UIKit.flat(Color(0.03, 0.05, 0.07, 0.72), rad))
	lay.visible = false
	var row = HBoxContainer.new()
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.margin_left = -60
	row.margin_right = 60
	row.margin_top = 10
	row.margin_bottom = 44
	row.alignment = BoxContainer.ALIGN_CENTER
	row.add_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var play = Control.new()
	play.rect_min_size = Vector2(22, 34)
	play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circ = Panel.new()
	circ.rect_position = Vector2(0, 6)
	circ.rect_size = Vector2(22, 22)
	circ.mouse_filter = Control.MOUSE_FILTER_IGNORE
	circ.add_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 1), 11))
	play.add_child(circ)
	var tri = Polygon2D.new()
	tri.polygon = PoolVector2Array([Vector2(8, 11), Vector2(8, 23), Vector2(17, 17)])
	tri.color = Color(0.1, 0.12, 0.15, 1)
	play.add_child(tri)
	row.add_child(play)
	var open = UIKit.label("Open", "f_small", Color(1, 1, 1, 1))
	open.valign = Label.VALIGN_CENTER
	open.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(open)
	lay.add_child(row)
	var n = UIKit.label(display_name, "f_small", Color(1, 1, 1, 1))
	n.anchor_top = 1.0
	n.anchor_bottom = 1.0
	n.anchor_right = 1.0
	n.margin_left = 14
	n.margin_right = -56
	n.margin_top = -58
	n.margin_bottom = -32
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lay.add_child(n)
	var when = _ago(am._last_used(package_name))
	if when != "":
		var w = UIKit.label(when, "f_tiny", Color(1, 1, 1, 0.75))
		w.anchor_top = 1.0
		w.anchor_bottom = 1.0
		w.anchor_right = 1.0
		w.margin_left = 14
		w.margin_right = -56
		w.margin_top = -32
		w.margin_bottom = -8
		w.clip_text = true
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lay.add_child(w)
	return lay

func _hover(btn, on: bool):
	if not is_instance_valid(btn):
		return
	var lay = btn.get_node_or_null("Hover")
	var more = btn.get_node_or_null("More")
	var inside = on
	if not on:
		# leaving the tile for its own dots button keeps the hover look
		var mp = btn.get_local_mouse_position()
		inside = Rect2(Vector2.ZERO, btn.rect_size).has_point(mp)
	if lay:
		lay.visible = inside
	if more:
		more.modulate = Color(1, 1, 1, 1 if inside else 0)

# ---------------- header ----------------
func restyle_header(am):
	if am.view_bar == null:
		return
	var v50 = on()
	var title = am.view_bar.get_node_or_null("TitleLabel")
	if title and v50:
		title.visible = false
	elif title:
		title.visible = true
	var sb = am.search_btn
	if sb:
		var lbl = sb.get_node_or_null("V50Hint")
		if lbl == null and v50:
			lbl = UIKit.label("Search Apps", "f_small", OTheme.c("text_dim"))
			lbl.name = "V50Hint"
			lbl.anchor_bottom = 1.0
			lbl.anchor_right = 1.0
			lbl.margin_left = 52
			lbl.margin_right = -16
			lbl.valign = Label.VALIGN_CENTER
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sb.add_child(lbl)
		if lbl:
			lbl.visible = v50
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL if v50 else 0
		sb.rect_min_size = Vector2(460 if v50 else 56, 48)
		var ic = null
		for c in sb.get_children():
			if c is TextureRect and c.name != "V50Device":
				ic = c
		if ic:
			ic.anchor_left = 0.0 if v50 else 0.5
			ic.anchor_right = 0.0 if v50 else 0.5
			ic.margin_left = 16 if v50 else -15
			ic.margin_right = 46 if v50 else 15
	var spacer = am.view_bar.get_node_or_null("HeaderSpacer")
	if spacer:
		spacer.visible = not v50
	for b in [am.sort_btn, am.filter_btn]:
		if b == null:
			continue
		var chev = b.get_node_or_null("V50Chevron")
		if chev == null and v50:
			chev = UIKit.icon("res://ui/v47/g_chevron_right.png", 20, false)
			chev.name = "V50Chevron"
			chev.anchor_left = 1.0
			chev.anchor_right = 1.0
			chev.anchor_top = 0.5
			chev.anchor_bottom = 0.5
			chev.margin_left = -36
			chev.margin_right = -16
			chev.margin_top = -10
			chev.margin_bottom = 10
			chev.rect_pivot_offset = Vector2(10, 10)
			chev.rect_rotation = 90
			chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(chev)
		if chev:
			chev.visible = v50
		b.rect_min_size = Vector2(230 if v50 else 190, 48)

# dropdown rows: v50 marks the chosen one with a blue pill instead of the "> " prefix
static func style_menu_item(b: Button, selected: bool):
	if not on():
		return
	b.text = b.text.substr(2)
	var nb = StyleBoxEmpty.new()
	nb.content_margin_left = 18
	b.add_stylebox_override("normal", nb)
	if selected:
		var sb = UIKit.flat(OTheme.c("accent"), OTheme.rad(12))
		sb.content_margin_left = 18
		b.add_stylebox_override("normal", sb)
		b.add_stylebox_override("hover", sb)
		for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
			b.add_color_override(cn, Color(1, 1, 1, 1))
