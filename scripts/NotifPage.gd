extends Reference

# The notification list, laid out like the v47 notification window: gear (opens Settings > Notifications) top left, a
# filter drop-down and Mark all as read top right, then one rounded card per notice (icon tile, bold title + age,
# grey text, "..." menu). Stage Z.6: it is the launcher page "notifs" in the middle window, no longer a Settings page, and the
# Phone tab is gone. "h" is the panel (col, main, show_page), "m" a SettingsMaint that owns the click handlers.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

const ICONS = {"system": "res://ui/v47/g_headset.png", "storage": "res://ui/icons/g_storage.png", "error": "res://ui/icons/g_info.png",
	"env": "res://ui/icons/g_personalization.png", "update": "res://ui/v47/g_update.png", "download": "res://ui/v47/g_download.png",
	"install": "res://ui/v47/g_bag.png"}
const LIMIT = 20
const FILTERS = [["all", "All"], ["system", "System"], ["update", "Updates"], ["download", "Downloads"], ["install", "Installs"],
	["storage", "Storage"], ["env", "Environments"], ["error", "Problems"]]

var tab = "headset"        # headset | phone
var filter = "all"
var filter_open = false
var show_settings = false
var open_menu = -1         # id of the card whose "..." menu is open

func build(h, m):
	var n = h.main.notifications
	h.col.add_child(_header(h, m, n))
	if filter_open:
		for f in FILTERS:
			var r = UIKit.row(f[1], "", true)
			if f[0] == filter:
				UIKit.add_check(r)
			r.connect("pressed", m, "_note_filter", [h, f[0]])
			h.col.add_child(r)
		return
	var shown = []
	if n != null:
		for it in n.items:
			if filter == "all" or it["kind"] == filter:
				shown.append(it)
	if shown.size() == 0:
		_empty(h, "No notifications" if filter == "all" else "Nothing here", "You're all caught up")
		return
	# only the newest ones are drawn (each card is a dozen controls; the older ones are still kept, Clear all removes them)
	for i in range(min(LIMIT, shown.size())):
		h.col.add_child(_card(h, m, n, shown[i]))
	if shown.size() > LIMIT:
		var more = UIKit.label("%d older notices are kept. Clear all removes them." % (shown.size() - LIMIT), "f_small", OTheme.c("text_dim"))
		more.align = Label.ALIGN_CENTER
		h.col.add_child(more)

func _pill(text: String, icon_path: String, selected: bool, w: int) -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.rect_min_size = Vector2(w, 56)
	var base = OTheme.c("field") if selected else Color(0, 0, 0, 0)
	b.add_stylebox_override("normal", UIKit.pill_box(base, 28))
	b.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("card_hover"), 28))
	b.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("card_pressed"), 28))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var x = 22
	if icon_path != "":
		var ic = UIKit.icon(icon_path, 26)
		ic.rect_position = Vector2(18, 15)
		b.add_child(ic)
		x = 54
	if text != "":
		var l = UIKit.label(text, "f_small", OTheme.c("text"))
		l.rect_position = Vector2(x, 0)
		l.rect_size = Vector2(w - x - 14, 56)
		l.valign = Label.VALIGN_CENTER
		b.add_child(l)
	return b

func _header(h, m, n) -> Control:
	var bar = HBoxContainer.new()
	bar.add_constant_override("separation", 10)
	bar.rect_min_size = Vector2(0, 64)
	var gear = _pill("", "res://ui/v47/g_gear.png", false, 56)
	gear.connect("pressed", m, "_note_toggle", [h, "settings"])
	bar.add_child(gear)
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	if n != null and n.items.size() > 0:
		var all_read = n.unread() == 0
		var mk = _pill("Clear all" if all_read else "Mark all as read", "", false, 210 if not all_read else 150)
		mk.connect("pressed", m, "_note_mark_or_clear", [h])
		bar.add_child(mk)
	var cur = "All"
	for f in FILTERS:
		if f[0] == filter:
			cur = f[1]
	var fb = _pill(cur, "res://ui/v47/g_globe.png", filter_open, 190)
	var ch = UIKit.icon("res://ui/icons/icon_back.png", 22)
	ch.rect_pivot_offset = Vector2(11, 11)
	ch.rect_rotation = -90.0 if filter_open else 270.0
	ch.rect_position = Vector2(190 - 40, 17)
	fb.add_child(ch)
	fb.connect("pressed", m, "_note_toggle", [h, "filter"])
	bar.add_child(fb)
	return bar

func _empty(h, title: String, sub: String):
	var box = VBoxContainer.new()
	box.rect_min_size = Vector2(0, 360)
	box.alignment = BoxContainer.ALIGN_CENTER
	box.add_constant_override("separation", 10)
	var ic = UIKit.icon("res://ui/v47/g_bell.png", 64)
	ic.modulate = OTheme.c("text_dim")
	var c = CenterContainer.new()
	c.add_child(ic)
	box.add_child(c)
	var l1 = UIKit.label(title, "f_body", OTheme.c("text"))
	l1.align = Label.ALIGN_CENTER
	box.add_child(l1)
	var l2 = UIKit.label(sub, "f_small", OTheme.c("text_dim"))
	l2.align = Label.ALIGN_CENTER
	l2.autowrap = true
	box.add_child(l2)
	h.col.add_child(box)

func _card(h, m, n, it) -> Control:
	var pc = PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_stylebox_override("panel", UIKit.box("card" if it["read"] else "field", 16))
	var mg = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mg.add_constant_override("margin_" + side, 16)
	pc.add_child(mg)
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 16)
	mg.add_child(row)
	# icon tile
	var tile = Panel.new()
	tile.rect_min_size = Vector2(64, 64)
	tile.size_flags_vertical = 0
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_stylebox_override("panel", UIKit.box("overlay_hover" if false else "card_hover", 14))
	var ic = UIKit.icon(ICONS.get(it["kind"], "res://ui/v47/g_headset.png"), 34)
	ic.rect_position = Vector2(15, 15)
	tile.add_child(ic)
	row.add_child(tile)
	# text
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 4)
	var tr = HBoxContainer.new()
	tr.add_constant_override("separation", 8)
	if not it["read"]:
		var dot = Panel.new()
		dot.rect_min_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_stylebox_override("panel", UIKit.pill_box(Color(0.13, 0.45, 0.98, 1), 6))
		tr.add_child(dot)
	var t = UIKit.label(it["title"], "f_body", OTheme.c("text"))
	tr.add_child(t)
	var age = UIKit.label("· " + n.age_short(it["t"]), "f_small", OTheme.c("text_dim"))
	tr.add_child(age)
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(gap)
	col.add_child(tr)
	var body = it["body"] if it["body"] != "" else n.KINDS.get(it["kind"], "System")
	var bl = UIKit.label(body, "f_small", OTheme.c("text_dim"))
	bl.autowrap = true
	bl.rect_min_size = Vector2(0, 30)
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(bl)
	if open_menu == it["id"]:
		col.add_child(_actions(h, m, it))
	row.add_child(col)
	var more = _pill("", "res://ui/v47/g_more.png", open_menu == it["id"], 56)
	more.size_flags_vertical = 0
	more.connect("pressed", m, "_note_menu", [h, it["id"]])
	row.add_child(more)
	pc.connect("gui_input", self, "_card_input", [m, h, it["id"]])
	return pc

func _actions(h, m, it) -> Control:
	var hb = HBoxContainer.new()
	hb.add_constant_override("separation", 10)
	hb.rect_min_size = Vector2(0, 60)
	if it["action"] != "":
		hb.add_child(_act("Open", m, "_note_do", [h, it["id"], "open"]))
	if not it["read"]:
		hb.add_child(_act("Mark as read", m, "_note_do", [h, it["id"], "read"]))
	hb.add_child(_act("Dismiss", m, "_note_do", [h, it["id"], "clear"]))
	return hb

func _act(text: String, m, method: String, args: Array) -> Button:
	var b = _pill(text, "", false, 24 + 13 * text.length())
	b.add_stylebox_override("normal", UIKit.pill_box(OTheme.c("card_hover"), 28))
	b.rect_min_size = Vector2(24 + 13 * text.length(), 52)
	b.connect("pressed", m, method, args)
	return b

func _card_input(ev, m, h, id):
	if ev is InputEventMouseButton and ev.button_index == BUTTON_LEFT and not ev.pressed:
		m._note_do(h, id, "tap")
