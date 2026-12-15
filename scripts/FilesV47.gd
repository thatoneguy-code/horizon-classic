extends Reference

# Files in the Quest look (reference: the Files panel beside "Sharing": a list on the left with Recents, Media and
# Downloads, then "Locations" with "This headset"; the folder's contents on the right).
# OldUI-Go keeps no "recent files" history, so the list starts with Media; every entry opens a real folder.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const NAV_W = 260
const PLACES = [["Recents", "res://ui/v47/g_recent.png", "recents://"], ["Media", "res://ui/v47/g_image.png", "/sdcard/DCIM"], ["Downloads", "res://ui/v47/g_download.png", "/sdcard/Download"]]
const LOCATIONS = [["This headset", "res://ui/v47/g_folder.png", "/sdcard"], ["Horizon Classic", "res://ui/v47/g_headset.png", "/sdcard/OldUI-Go"]]

var fe = null
var nav = null

func attach(f):
	fe = f
	var ui = fe.file_ui
	var pane = Panel.new()
	pane.name = "NavPane"
	pane.anchor_bottom = 1.0
	pane.margin_right = NAV_W
	pane.add_stylebox_override("panel", UIKit.flat(OTheme.c("pane"), 0))
	ui.add_child(pane)
	ui.move_child(pane, 1)
	nav = VBoxContainer.new()
	nav.anchor_right = 1.0
	nav.anchor_bottom = 1.0
	nav.margin_left = 12
	nav.margin_right = -12
	nav.margin_top = 18
	nav.add_constant_override("separation", 2)
	pane.add_child(nav)
	_fill()
	var header = ui.get_node("Header")
	header.margin_left = NAV_W + 16
	header.margin_top = 12
	header.margin_bottom = 64
	header.add_constant_override("separation", 10)
	for n in ["ScrollContainer", "StatusLabel"]:
		var c = ui.get_node_or_null(n)
		if c:
			c.margin_left = NAV_W + 12
			c.margin_top = 76
	var sc = ui.get_node_or_null("ScrollContainer")
	if sc:
		UIKit.style_scroll(sc)
	var back = fe.back_btn
	back.text = ""
	back.icon = load("res://ui/v47/g_arrow_left.png")
	back.expand_icon = true
	back.rect_min_size = Vector2(52, 52)
	UIKit.style_button(back, Color(0, 0, 0, 0), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 70)
	fe.path_label.add_font_override("font", UIKit.font("f_label"))
	fe.path_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# grey rounded tool buttons in the header (Sort, Find, New folder)
static func style_tool(b: Button):
	b.add_font_override("font", UIKit.font("f_tiny"))
	b.rect_min_size = Vector2(b.rect_min_size.x, 46)
	UIKit.style_button(b, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 12)

func _fill():
	for c in nav.get_children():
		nav.remove_child(c)
		c.queue_free()
	for p in PLACES:
		nav.add_child(_item(p))
	var sec = UIKit.label("Locations", "f_label", OTheme.c("text"))
	sec.rect_min_size = Vector2(0, 58)
	sec.valign = Label.VALIGN_BOTTOM
	nav.add_child(sec)
	for p in LOCATIONS:
		nav.add_child(_item(p))

func _item(p) -> Button:
	var cur = str(fe.current_path)
	var on = cur == p[2] or (p[2] != "/sdcard" and cur.begins_with(p[2] + "/"))
	var b = UIKit.nav_button(p[0], false, "", 50)
	var sel = UIKit.flat(OTheme.c("card"), 14)
	sel.content_margin_left = 58
	var hov = UIKit.flat(OTheme.c("overlay_hover"), 14)
	hov.content_margin_left = 58
	var e = StyleBoxEmpty.new()
	e.content_margin_left = 58
	b.add_stylebox_override("normal", sel if on else e)
	b.add_stylebox_override("hover", sel if on else hov)
	b.add_stylebox_override("pressed", sel)
	var ic = UIKit.icon(p[1], 26)
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = 16
	ic.margin_right = 42
	ic.margin_top = -13
	ic.margin_bottom = 13
	b.add_child(ic)
	b.connect("pressed", self, "_go", [p[2]])
	return b

func _go(path: String):
	var d = Directory.new()
	if path != fe.RECENTS and not d.dir_exists(path):
		path = "/sdcard" if d.dir_exists("/sdcard") else "user://"
	fe.current_path = path
	fe._refresh_directory()

func refreshed():
	if nav:
		_fill()
	_gen += 1
	_thumbs(_gen)

# picture files get a small preview instead of the glyph; one per frame, only small files, at most 24 per folder
var _gen = 0
func _thumbs(gen: int):
	var n = 0
	for card in fe.file_list.get_children():
		if not card.has_meta("thumb"):
			continue
		n += 1
		if n > 24:
			return
		yield(fe.get_tree(), "idle_frame")
		if gen != _gen or not is_instance_valid(card):
			return
		var img = Image.new()
		if img.load(str(card.get_meta("thumb"))) != OK:
			continue
		var sc = 64.0 / max(img.get_width(), img.get_height())
		img.resize(max(1, int(img.get_width() * sc)), max(1, int(img.get_height() * sc)), Image.INTERPOLATE_BILINEAR)
		var t = ImageTexture.new()
		t.create_from_image(img, Texture.FLAG_FILTER)
		var tr = card.get_node_or_null("Glyph")
		if tr:
			tr.texture = t
			tr.modulate = Color(1, 1, 1, 1)
			tr.rect_min_size = Vector2(56, 56)
			tr.margin_left = 14
			tr.margin_right = 70
			tr.margin_top = -28
			tr.margin_bottom = 28

# one card of the folder grid: glyph (a preview for small pictures), name, "N items" / size, the three-dot menu
# (rename, copy, move, delete) and an Install button on APKs
static func row(fe, info, kind: String, meta_text: String) -> Button:
	var b = Button.new()
	b.text = ""
	b.rect_min_size = Vector2(0, 100)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	UIKit.style_button(b, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 16)
	var icon = {"dir": "res://ui/v47/g_folder.png", "apk": "res://ui/v47/g_bag.png", "video": "res://ui/v47/g_play.png"}.get(kind, "res://ui/icons/icon_files.png")
	var ext = str(info["name"]).get_extension().to_lower()
	var is_pic = ext in ["png", "jpg", "jpeg", "webp"]
	if is_pic:
		icon = "res://ui/v47/g_image.png"
		if int(info.get("size", 0)) > 0 and int(info.get("size", 0)) <= 6 * 1024 * 1024:
			b.set_meta("thumb", str(info["path"]))
	var ic = UIKit.icon(icon, 44)
	ic.name = "Glyph"
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = 18
	ic.margin_right = 62
	ic.margin_top = -22
	ic.margin_bottom = 22
	if kind != "dir":
		ic.modulate = OTheme.c("text_dim")
	b.add_child(ic)
	var nm = UIKit.label(str(info["name"]), "f_small", OTheme.c("text"))
	nm.anchor_right = 1.0
	nm.margin_left = 82
	nm.margin_right = -62
	nm.margin_top = 20
	nm.margin_bottom = 52
	nm.clip_text = true
	b.add_child(nm)
	var sub = meta_text
	if info.has("dir"):
		sub = (meta_text + "  -  " if meta_text != "" else "") + str(info["dir"]).get_file()
	var mt = UIKit.label(sub, "f_tiny", OTheme.c("text_dim"))
	mt.anchor_right = 1.0
	mt.margin_left = 82
	mt.margin_right = -14 if kind != "apk" else -120
	mt.margin_top = 54
	mt.margin_bottom = 84
	mt.clip_text = true
	b.add_child(mt)
	b.connect("pressed", fe, "_on_entry_pressed", [info])
	if fe.tools and fe.tools.actions:
		var more = Button.new()
		more.icon = load("res://ui/v47/g_more.png")
		more.expand_icon = true
		more.anchor_left = 1.0
		more.anchor_right = 1.0
		more.margin_left = -56
		more.margin_right = -10
		more.margin_top = 10
		more.margin_bottom = 56
		UIKit.style_button(more, Color(0, 0, 0, 0), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 70)
		more.connect("pressed", fe.tools.actions, "open", [info])
		b.add_child(more)
	if kind == "apk":
		var ins = Button.new()
		ins.text = Language.translate("FILES_INSTALL")
		ins.add_font_override("font", UIKit.font("f_tiny"))
		UIKit.style_button(ins, UIKit.blue(), OTheme.c("accent_hover"), UIKit.blue(), 12)
		ins.anchor_left = 1.0
		ins.anchor_right = 1.0
		ins.anchor_top = 1.0
		ins.anchor_bottom = 1.0
		ins.margin_left = -110
		ins.margin_right = -12
		ins.margin_top = -46
		ins.margin_bottom = -12
		ins.connect("pressed", fe, "_ask_install", [info])
		b.add_child(ins)
	return b
