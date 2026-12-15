extends Reference

# Stage YZ.5: the OldUI-Go session menu, drawn like the v47 app card: the app's artwork behind its name, a row of round buttons,
# then a blue Resume and a grey Quit. Restart, OldUI-Go Home and App Info are the round buttons. It is a page of the Settings window so it
# reuses the window system (it does not touch the three-window layout). Horizon Classic: it is now drawn by SessionCardWindow.gd (its own window). It is opened by the Menu Lab ("Show the menu card now") or by a
# trigger that brought OldUI-Go forward over the other app. The actions are in Java (menuResume, menuQuit, menuRestart).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const ApiS = preload("res://scripts/MenuLabApi.gd")
const Art = preload("res://scripts/SessionArt.gd")

const PAGES = ["sessionmenu"]
const CARD = Vector2(900, 520)   # only used when the window size can't be read
const BLUE = Color(0.035, 0.27, 0.82, 1)
const GREY = Color(0.42, 0.42, 0.44, 0.88)

var API = ApiS.new()
var _h = null
var _mode = "menu"      # menu | confirm | info
var _msg = ""
var _keep = false
var _pkg = ""
var _name = ""
var _tex = null
var _info = {}
var _debug_tex = null   # tests only

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, id: String):
	_h = h
	if not _keep:
		_mode = "menu"
		_msg = ""
	_keep = false
	_resolve()
	_draw()

func _again():
	_keep = true
	if _h and is_instance_valid(_h):
		_h.show_page("sessionmenu")

func _resolve():
	_pkg = str(_h.session.get("pkg", ""))
	_name = _pkg
	_tex = null
	var am = _h.main.app_manager if _h.main and "app_manager" in _h.main else null
	if am != null and _pkg != "":
		for a in am.apps_data:
			if str(a.get("package", "")) == _pkg:
				_name = str(a.get("name", _pkg))
				var b64 = str(a.get("icon", ""))
				if b64 != "":
					_tex = am._resolve_icon(b64)
	if _tex == null and _debug_tex != null:
		_tex = _debug_tex
	_info = API.details(_pkg) if _pkg != "" else {}
	if _name == _pkg and bool(_info.get("ok", false)):
		_name = str(_info.get("name", _pkg))

const DW = 1000.0   # the card is drawn at this size (Meta's proportions) and scaled to fit the window
const DH = 600.0

func _fit(root, card):
	var sz = root.rect_size
	if sz.x < 50 or sz.y < 50:
		return
	var k = min(sz.x / DW, sz.y / DH)
	card.rect_scale = Vector2(k, k)
	card.rect_position = Vector2((sz.x - DW * k) / 2.0, (sz.y - DH * k) / 2.0)

func _fnt(name: String, px: float):
	var f = UIKit.font(name).duplicate()
	f.size = int(max(10, px))
	return f

# every piece is placed by fractions of the window height, so it keeps Meta's proportions on any window size
func _draw():
	var root = Control.new()
	root.name = "SessionRoot"
	var card = Control.new()
	card.name = "Card"
	card.rect_size = Vector2(DW, DH)
	root.add_child(card)
	root.connect("resized", self, "_fit", [root, card])
	var cw = DW
	var ch = DH
	var bd = Art.backdrop(_tex)
	var base = Panel.new()
	base.add_stylebox_override("panel", UIKit.flat(Color(0.09, 0.16, 0.27, 1), int(ch * 0.035)))
	base.rect_size = Vector2(cw, ch)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(base)
	if bd != null:
		var art = TextureRect.new()
		art.texture = bd
		art.expand = true
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.rect_size = Vector2(cw, ch)
		art.modulate = Color(0.66, 0.66, 0.66, 1)
		art.material = UIKit.rounded_material(0.035)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(art)
	if bd != null and _mode != "info":
		var ic = TextureRect.new()
		ic.texture = _tex
		ic.expand = true
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var isz = ch * 0.42
		ic.rect_size = Vector2(isz, isz)
		ic.rect_position = Vector2(cw * 0.74 - isz / 2.0, ch * 0.42 - isz / 2.0)
		ic.material = UIKit.rounded_material(0.2)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ic)
	elif bd == null and _pkg != "":
		var big = UIKit.label(_name.substr(0, 1).to_upper(), "f_title", Color(1, 1, 1, 0.25))
		big.add_font_override("font", _fnt("f_title", ch * 0.3))
		big.rect_position = Vector2(cw * 0.74 - 120, ch * 0.42 - 100)
		big.rect_size = Vector2(240, 200)
		big.align = Label.ALIGN_CENTER
		big.valign = Label.VALIGN_CENTER
		card.add_child(big)
	var shade = TextureRect.new()
	shade.texture = Art.ramp(0.05, 0.66 if _mode != "info" else 0.8, 0.30 if _mode != "info" else 0.0)
	shade.expand = true
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.rect_size = Vector2(cw, ch)
	shade.material = UIKit.rounded_material(0.035)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(shade)
	var mx = ch * 0.07
	var title = UIKit.label(_name if _pkg != "" else "No app to manage", "f_title", Color(1, 1, 1, 1))
	title.add_font_override("font", _fnt("f_title", ch * 0.056))
	var ty = ch * 0.66 if _mode != "info" else ch * 0.07
	title.rect_position = Vector2(mx, ty - ch * 0.04)
	title.rect_size = Vector2(cw * 0.62 - mx, ch * 0.08)
	title.clip_text = true
	card.add_child(title)
	if _msg != "" and _mode == "menu":
		var m = UIKit.label(_msg, "f_small", Color(1, 1, 1, 0.92))
		m.add_font_override("font", _fnt("f_small", ch * 0.036))
		m.rect_position = Vector2(mx, ch * 0.585)
		m.rect_size = Vector2(cw - mx * 2, ch * 0.055)
		m.clip_text = true
		card.add_child(m)
	if _mode == "info":
		_draw_info(card, mx, ch, cw)
	elif _mode == "confirm":
		_draw_confirm(card, mx, ch, cw)
	else:
		_draw_menu(card, mx, ch)
	_add_close(card, cw)
	_h.use_custom_root(root, VBoxContainer.new())
	call_deferred("_fit", root, card)

# the card is its own window now: a small X in the corner puts it away
func _add_close(card: Control, cw: float):
	if _h == null or not _h.has_method("close_card"):
		return
	var d = DH * 0.075
	var b = Button.new()
	b.rect_size = Vector2(d, d)
	b.rect_position = Vector2(cw - d - DH * 0.03, DH * 0.03)
	b.focus_mode = Control.FOCUS_NONE
	b.hint_tooltip = "Close"
	for st in ["normal", "hover", "pressed"]:
		var cs = StyleBoxFlat.new()
		cs.bg_color = Color(0, 0, 0, 0.45) if st == "normal" else (Color(0.2, 0.2, 0.2, 0.85) if st == "hover" else Color(0.38, 0.38, 0.38, 0.9))
		cs.set_corner_radius_all(int(d / 2.0))
		cs.corner_detail = 12
		b.add_stylebox_override(st, cs)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var x = UIKit.label("X", "f_label", Color(1, 1, 1, 1))
	x.add_font_override("font", _fnt("f_label", d * 0.5))
	x.rect_size = Vector2(d, d)
	x.align = Label.ALIGN_CENTER
	x.valign = Label.VALIGN_CENTER
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(x)
	b.connect("pressed", self, "_close")
	card.add_child(b)

func _close():
	if _h and _h.has_method("close_card"):
		_h.close_card()

func _round_button(card: Control, cx: float, ch: float, icon_path: String, tip: String, method: String, enabled: bool = true):
	var d = ch * 0.083
	var b = Button.new()
	b.rect_size = Vector2(d, d)
	b.rect_position = Vector2(cx - d / 2.0, ch * 0.757 - d / 2.0)
	b.focus_mode = Control.FOCUS_NONE
	b.hint_tooltip = tip
	for st in ["normal", "hover", "pressed", "disabled"]:
		var cs = StyleBoxFlat.new()
		cs.bg_color = Color(0, 0, 0, 0.55) if st == "normal" or st == "disabled" else (Color(0.2, 0.2, 0.2, 0.85) if st == "hover" else Color(0.38, 0.38, 0.38, 0.9))
		cs.set_corner_radius_all(int(d / 2.0))
		cs.corner_detail = 12
		b.add_stylebox_override(st, cs)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not enabled
	var ic = UIKit.icon(icon_path, int(d * 0.5), false)
	ic.rect_position = Vector2(d * 0.25, d * 0.25)
	ic.rect_size = Vector2(d * 0.5, d * 0.5)
	ic.modulate = Color(1, 1, 1, 1 if enabled else 0.4)
	b.add_child(ic)
	b.connect("pressed", self, method)
	card.add_child(b)

func _wide_button(card: Control, ch: float, slot: int, text: String, method: String, fill: Color, enabled: bool = true):
	var mx = ch * 0.07
	var w = ch * 0.32
	var b = Button.new()
	b.text = text
	b.rect_size = Vector2(w, ch * 0.077)
	b.rect_position = Vector2(mx + slot * (w + ch * 0.02), ch * 0.88 - ch * 0.0385)
	b.focus_mode = Control.FOCUS_NONE
	b.add_font_override("font", _fnt("f_label", ch * 0.034))
	for st in ["normal", "hover", "pressed", "disabled"]:
		var cs = StyleBoxFlat.new()
		var c = fill
		if st == "hover":
			c = fill.lightened(0.15)
		elif st == "pressed":
			c = fill.darkened(0.2)
		elif st == "disabled":
			c = Color(fill.r, fill.g, fill.b, 0.4)
		cs.bg_color = c
		cs.set_corner_radius_all(4)
		b.add_stylebox_override(st, cs)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	for c2 in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
		b.add_color_override(c2, Color(1, 1, 1, 1 if enabled else 0.5))
	b.disabled = not enabled
	b.connect("pressed", self, method)
	card.add_child(b)

func _draw_menu(card: Control, mx: float, ch: float):
	var has = _pkg != ""
	var d = ch * 0.083
	var x0 = ch * 0.115
	var step = ch * 0.092
	_round_button(card, x0, ch, "res://ui/v47/g_reload.png", "Restart", "_restart", has)
	_round_button(card, x0 + step, ch, "res://ui/v47/g_home.png", "Home", "_home")
	_round_button(card, x0 + step * 2, ch, "res://ui/icons/g_info.png", "App info", "_show_info", has)
	_wide_button(card, ch, 0, "Resume", "_resume", BLUE, has)
	_wide_button(card, ch, 1, "Quit", "_quit", GREY, has)

func _draw_confirm(card: Control, mx: float, ch: float, cw: float):
	var q = UIKit.label("Quit " + _name + "? Anything not saved in it is lost.", "f_small", Color(1, 0.93, 0.75, 1))
	q.add_font_override("font", _fnt("f_small", ch * 0.038))
	q.rect_position = Vector2(mx, ch * 0.73)
	q.rect_size = Vector2(cw - mx * 2, ch * 0.06)
	q.clip_text = true
	card.add_child(q)
	_wide_button(card, ch, 0, "Cancel", "_cancel", BLUE)
	_wide_button(card, ch, 1, "Quit", "_quit", Color(0.78, 0.18, 0.22, 1))

func _draw_info(card: Control, mx: float, ch: float, cw: float):
	var lines = []
	if bool(_info.get("ok", false)):
		lines.append(_pkg + "    version " + str(_info.get("version", "")) + " (build " + str(_info.get("version_code", "")) + ")")
		lines.append("Size on disk: " + _size(float(_info.get("apk_bytes", 0))) + "   (the app file; its saved data isn't counted)")
		lines.append("Permissions asked for: " + str(_info.get("permissions_total", 0)) + "    " + _groups(_info.get("groups", {})))
		lines.append("Installed by: " + (str(_info.get("installer", "")) if str(_info.get("installer", "")) != "" else "adb / sideload"))
	else:
		lines.append("Android didn't give any details for " + _pkg + ".")
	var t = UIKit.label(PoolStringArray(lines).join("\n"), "f_small", Color(1, 1, 1, 0.95))
	t.add_font_override("font", _fnt("f_small", ch * 0.036))
	t.rect_position = Vector2(mx, ch * 0.2)
	t.rect_size = Vector2(cw - mx * 2, ch * 0.56)
	t.autowrap = true
	card.add_child(t)
	_wide_button(card, ch, 0, "Back", "_cancel", BLUE)
	_wide_button(card, ch, 1, "App screen", "_android_info", GREY)

func _groups(g) -> String:
	if typeof(g) != TYPE_DICTIONARY:
		return ""
	var out = []
	for k in g.keys():
		var v = int(g[k])
		out.append(str(k).capitalize() + ": " + ("allowed" if v == 2 else ("off" if v == 1 else "not asked")))
	return PoolStringArray(out).join(", ")

func _size(b: float) -> String:
	if b >= 1048576.0:
		return str(stepify(b / 1048576.0, 0.1)) + " MB"
	return str(int(b / 1024.0)) + " KB"

func _resume():
	var r = API.resume(_pkg)
	_msg = "Opening " + _name + "..." if r == "sent" else "Couldn't open " + _name + " (" + r + ")"
	_again()
	if r == "sent" and _h and _h.has_method("close_card_later"):
		_h.close_card_later(1.2)

# one tap quits (no second "are you sure" step)
func _ask_quit():
	_quit()

func _quit():
	var r = API.quit(_pkg)
	_mode = "menu"
	if r == "sent":
		if _h and _h.main and "running" in _h.main:
			_h.main.running.clear(_pkg)
			if _h.main.dock:
				_h.main.dock.call_deferred("_rebuild_pins")
		_msg = "Closing " + _name + "..."
	else:
		_msg = "Couldn't close " + _name + ": " + r
	_again()
	if r == "sent" and _h and _h.has_method("close_card_later"):
		_h.close_card_later(0.9)

func _restart():
	var r = API.restart(_pkg)
	_msg = "Restarting " + _name + "..." if r == "sent" else "Couldn't restart " + _name + " (" + r + ")"
	_again()

func _home():
	if _h and _h.main:
		_h.main._on_Tab_pressed("apps")
	_close()

func _show_info():
	_mode = "info"
	_again()

func _cancel():
	_mode = "menu"
	_again()

func _android_info():
	API.open_android_info(_pkg)

# tests only (PC rig): attach the same stand-in the Menu Lab page uses
func debug_use_fake(f):
	API.use_fake(f)

func debug_icon(path):
	_debug_tex = load(str(path))
