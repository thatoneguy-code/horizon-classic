extends Reference

# The Store window in the Quest v47 layout (reference: the headset screenshot of the Store "Wishlist" page):
#   left   dark list: "Store" title, the categories, the selected one as a full-width blue bar, the account line at the
#          bottom
#   centre back arrow + a round search field on top, the section title, a 3-column grid of cards (wide cover,
#          title, "category | compatibility" line, grey price chip), a thin scroll bar
#   right  "Filter by" with rows that open their options (chevron on the right)
# The product page keeps the left list and uses the centre and right space for the hero + details.
# All data and actions stay in StoreCore / StoreActions; this file only lays them out.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

const LEFT_W = 288
const RIGHT_W = 300
const PAD = 30
const GAP = 22
const TOP_H = 84
const FILTERS = [["genre", "Genre"], ["compat", "Headset"], ["sort", "Sort by"]]
const SORTS = [["catalog", "Featured"], ["az", "Name (A-Z)"], ["installed", "Installed first"]]
const KINDS = [["all", "Apps and environments"], ["app", "Apps"], ["env", "Environments"]]

var st = null      # StoreCore
var h = null       # StoreWindow
var filter_open = ""
var sort_mode = "catalog"
var kind_filter = "all"

func _init(store):
	st = store

# ---------------- shared frame ----------------
func _frame(detail: bool) -> Array:
	var root = Control.new()
	root.name = "StoreV47"
	var left = Panel.new()
	left.name = "Left"
	left.anchor_bottom = 1.0
	left.margin_right = LEFT_W
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = OTheme.c("pane")
	lsb.corner_radius_top_left = OTheme.rad(26)
	left.add_stylebox_override("panel", lsb)
	root.add_child(left)
	_build_left(left)
	var right_w = 0 if detail else RIGHT_W
	if not detail:
		var right = Panel.new()
		right.name = "Right"
		right.anchor_left = 1.0
		right.anchor_right = 1.0
		right.anchor_bottom = 1.0
		right.margin_left = -RIGHT_W
		var rsb = StyleBoxFlat.new()
		rsb.bg_color = OTheme.c("pane")
		rsb.corner_radius_top_right = OTheme.rad(26)
		right.add_stylebox_override("panel", rsb)
		root.add_child(right)
		_build_right(right)
	var centre = Control.new()
	centre.name = "Centre"
	centre.anchor_right = 1.0
	centre.anchor_bottom = 1.0
	centre.margin_left = LEFT_W
	centre.margin_right = -right_w
	root.add_child(centre)
	_build_top(centre, detail)
	var sc = ScrollContainer.new()
	sc.name = "Scroll"
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.margin_left = PAD
	sc.margin_right = -10
	sc.margin_top = TOP_H
	sc.margin_bottom = -8
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	centre.add_child(sc)
	var col = VBoxContainer.new()
	col.name = "Col"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 10)
	sc.add_child(col)
	return [root, col]

func _build_left(left: Control):
	var title = UIKit.label("Store", "f_title", OTheme.c("text"))
	title.rect_position = Vector2(32, 30)
	title.rect_size = Vector2(LEFT_W - 40, 44)
	left.add_child(title)
	var box = VBoxContainer.new()
	box.anchor_right = 1.0
	box.margin_left = 16
	box.margin_right = -16
	box.margin_top = 94
	box.add_constant_override("separation", 2)
	left.add_child(box)
	for c in st.CATS:
		var b = UIKit.nav_button(c, c == st.category and st.search == "", "", 46)
		b.connect("pressed", self, "_pick_cat", [c])
		box.add_child(b)
	# account line at the bottom (v47 shows the profile picture and "Your account"): here it lists what is installed
	var acc = Button.new()
	acc.text = "Your apps"
	acc.align = Button.ALIGN_LEFT
	acc.anchor_top = 1.0
	acc.anchor_bottom = 1.0
	acc.anchor_right = 1.0
	acc.margin_left = 16
	acc.margin_right = -16
	acc.margin_top = -74
	acc.margin_bottom = -22
	acc.add_font_override("font", UIKit.font("f_small"))
	var av = UIKit.icon("res://ui/icons/avatar.png", 34, false)
	av.rect_position = Vector2(12, 9)
	acc.add_child(av)
	# the profile picture chosen in Settings (the same one the dock shows), in a round frame; the silhouette stays when none is set
	var mn = st.main()
	var ptex = mn.profile._custom_avatar_texture() if mn != null and mn.profile != null else null
	if ptex != null:
		av.texture = ptex
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		av.material = UIKit.rounded_material(0.5)
	var sel = st.category == "Installed"
	var empty = StyleBoxEmpty.new()
	empty.content_margin_left = 60
	var hov = UIKit.flat(OTheme.c("overlay_hover"), _r(8, 24))
	hov.content_margin_left = 60
	var on = UIKit.flat(UIKit.blue(), _r(8, 24))
	on.content_margin_left = 60
	acc.add_stylebox_override("normal", on if sel else empty)
	acc.add_stylebox_override("hover", on if sel else hov)
	acc.add_stylebox_override("pressed", on)
	acc.add_stylebox_override("focus", StyleBoxEmpty.new())
	acc.connect("pressed", self, "_pick_cat", ["Installed"])
	left.add_child(acc)

func _build_top(centre: Control, detail: bool):
	var can_back = detail or st.search != "" or st.category == "Installed"
	if can_back:
		var back = Button.new()
		back.name = "Back"
		back.icon = load("res://ui/v47/g_arrow_left.png")
		back.expand_icon = true
		back.rect_position = Vector2(PAD - 6, 22)
		back.rect_size = Vector2(44, 44)
		back.add_stylebox_override("normal", StyleBoxEmpty.new())
		back.add_stylebox_override("focus", StyleBoxEmpty.new())
		back.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
		back.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
		back.connect("pressed", self, "_back")
		centre.add_child(back)
	var sf = UIKit.search_field(st.search if st.search != "" else "Search for apps, games and more", 46)
	sf.anchor_left = 0.5
	sf.anchor_right = 0.5
	sf.margin_left = -200
	sf.margin_right = 200
	sf.margin_top = 22
	sf.margin_bottom = 68
	if st.search != "":
		sf.get_node("Placeholder").add_color_override("font_color", OTheme.c("text"))
	sf.connect("pressed", st, "_open_search")
	centre.add_child(sf)

func _build_right(right: Control):
	var title = UIKit.label("Filter by", "f_head", OTheme.c("text"))
	title.rect_position = Vector2(28, 34)
	title.rect_size = Vector2(RIGHT_W - 40, 40)
	right.add_child(title)
	var box = VBoxContainer.new()
	box.anchor_right = 1.0
	box.margin_left = 12
	box.margin_right = -12
	box.margin_top = 92
	box.add_constant_override("separation", 2)
	right.add_child(box)
	if filter_open == "":
		for f in FILTERS:
			box.add_child(_filter_row(f[1], _filter_value(f[0]), "_open_filter", f[0]))
		return
	box.add_child(_filter_row("Back", "", "_open_filter", "", true))
	var opts = []
	var cur = ""
	if filter_open == "compat":
		opts = st.COMPAT_FILTERS
		cur = st.compat_filter
	elif filter_open == "sort":
		opts = SORTS
		cur = sort_mode
	else:
		opts = [["All", "All"]]
		for g in st.SECTION_OF.keys():
			if st.category in ["Wishlist", "Installed"] or st.SECTION_OF[g] == st.category:
				opts.append([g, g])
		cur = st.genre
	for o in opts:
		var b = UIKit.nav_button(o[1], false, "", 50)
		if o[0] == cur:
			UIKit.add_check(b)
		b.connect("pressed", self, "_pick_filter", [filter_open, o[0]])
		box.add_child(b)

func _filter_row(text: String, value: String, method: String, arg, back: bool = false) -> Button:
	var b = UIKit.nav_button(text, false, "res://ui/icons/icon_back.png" if back else "", 52)
	b.add_font_override("font", UIKit.font("f_small"))
	if value != "":
		var v = UIKit.label(value, "f_tiny", OTheme.c("text_dim"))
		v.anchor_left = 1.0
		v.anchor_right = 1.0
		v.anchor_bottom = 1.0
		v.margin_left = -150
		v.margin_right = -46
		v.align = Label.ALIGN_RIGHT
		v.valign = Label.VALIGN_CENTER
		v.clip_text = true
		b.add_child(v)
	if not back:
		var c = UIKit.icon("res://ui/v47/g_chevron_right.png", 26)
		c.anchor_left = 1.0
		c.anchor_right = 1.0
		c.anchor_top = 0.5
		c.anchor_bottom = 0.5
		c.margin_left = -40
		c.margin_right = -14
		c.margin_top = -13
		c.margin_bottom = 13
		b.add_child(c)
	b.connect("pressed", self, method, [arg])
	return b

func _filter_value(k: String) -> String:
	if k == "compat":
		return st.compat_label(st.compat_filter)
	if k == "sort":
		for s in SORTS:
			if s[0] == sort_mode:
				return s[1]
	return st.genre

# ---------------- listing ----------------
func build_listing(store_h):
	h = store_h
	st.detail_id = ""
	var parts = _frame(false)
	h.use_custom_root(parts[0], parts[1])
	var col = parts[1]
	var shown = _shown()
	var title = st.category
	if st.category == "Wishlist":
		title = "Your Wishlist"
	if st.search != "":
		title = "Results for \"" + st.search + "\""
	elif st.category == "Installed":
		title = "Your apps"
	if st.genre != "All" and st.search == "":
		title += "  ·  " + st.genre
	var tl = UIKit.label(title, "f_head", OTheme.c("text"))
	tl.rect_min_size = Vector2(0, 46)
	tl.valign = Label.VALIGN_TOP
	col.add_child(tl)
	if shown.empty():
		var msg = "Nothing here yet."
		if st.category == "Wishlist" and st.search == "":
			msg = "Your wishlist is empty. Open an app and choose Add to Wishlist."
		elif st.apps.size() > 0:
			msg += " Try another category, filter or search. More apps can be listed in " + st.user_dir() + "/catalog.json."
		var l = UIKit.label(msg, "f_small", OTheme.c("text_dim"))
		l.autowrap = true
		col.add_child(l)
		return
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_constant_override("hseparation", GAP)
	grid.add_constant_override("vseparation", 26)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	var cw = int((1440 - LEFT_W - RIGHT_W - PAD - 30 - GAP * 2) / 3)
	for a in shown:
		grid.add_child(_card(a, cw))
	var spacer = Control.new()
	spacer.rect_min_size = Vector2(0, 30)
	col.add_child(spacer)

func _shown() -> Array:
	var out = []
	for a in st.apps:
		if st.category == "Installed":
			if st.installed_text(a) == "" or st.is_env(a):
				continue
		elif not st._matches(a):
			continue
		if st.category == "Installed" and not st.compat_match(a):
			continue
		out.append(a)
	if sort_mode == "az":
		out.sort_custom(self, "_cmp_name")
	elif sort_mode == "installed":
		var a1 = []
		var a2 = []
		for a in out:
			(a1 if st.installed_text(a) != "" else a2).append(a)
		out = a1 + a2
	return out

# corner size: v47 / v49 keep their numbers, v50 is rounder
static func _r(old: int, v50: int) -> int:
	return v50 if UIStyle.is_v50() else old

func _cmp_name(a, b) -> bool:
	return str(a["name"]).to_lower() < str(b["name"]).to_lower()

func cover(a, w: int, hgt: int) -> Panel:
	var art = Panel.new()
	art.name = "Cover"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.rect_min_size = Vector2(w, hgt)
	art.rect_clip_content = true
	art.add_stylebox_override("panel", UIKit.flat(st._color_for(a["id"]), _r(14, 22)))
	var tex = st._art_for(a["id"])
	if tex != null:
		var t = TextureRect.new()
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.expand = true
		var square = tex.get_width() < tex.get_height() * 1.4
		if square:
			# a square app icon: centred on its colour, like the Quest shows apps without a wide cover
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.anchor_left = 0.5
			t.anchor_right = 0.5
			t.anchor_top = 0.5
			t.anchor_bottom = 0.5
			var s = int(hgt * 0.66)
			t.margin_left = -s / 2
			t.margin_right = s / 2
			t.margin_top = -s / 2
			t.margin_bottom = s / 2
			t.material = UIKit.rounded_material(0.16)
		else:
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.anchor_right = 1.0
			t.anchor_bottom = 1.0
			t.material = UIKit.rounded_material(0.03 if not UIStyle.is_v50() else 0.09)
		t.texture = tex
		art.add_child(t)
	elif a.get("unofficial", false):
		# a sideloaded app whose icon Android did not give: a plain app glyph, never made-up letters
		var gl = UIKit.icon("res://ui/v47/g_grid.png", int(hgt * 0.4))
		gl.anchor_left = 0.5
		gl.anchor_right = 0.5
		gl.anchor_top = 0.5
		gl.anchor_bottom = 0.5
		gl.margin_left = -int(hgt * 0.2)
		gl.margin_right = int(hgt * 0.2)
		gl.margin_top = -int(hgt * 0.2)
		gl.margin_bottom = int(hgt * 0.2)
		art.add_child(gl)
	else:
		var ini = ""
		for wd in str(a["name"]).split(" "):
			if wd != "" and ini.length() < 2:
				ini += wd.substr(0, 1).to_upper()
		var l = UIKit.label(ini, "f_letter", Color(1, 1, 1, 0.92))
		l.anchor_right = 1.0
		l.anchor_bottom = 1.0
		l.align = Label.ALIGN_CENTER
		l.valign = Label.VALIGN_CENTER
		art.add_child(l)
	return art

func _card(a, cw: int) -> Button:
	var ch = int(cw / 1.9)
	var b = Button.new()
	b.rect_min_size = Vector2(cw, ch + (66 if st.is_env(a) else 108))
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_stylebox_override(k, StyleBoxEmpty.new())
	var art = cover(a, cw, ch)
	art.rect_position = Vector2(0, 0)
	art.rect_size = Vector2(cw, ch)
	b.add_child(art)
	var ring = Panel.new()
	ring.name = "Ring"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.rect_position = Vector2(-3, -3)
	ring.rect_size = Vector2(cw + 6, ch + 6)
	var rs = UIKit.flat(UIKit.blue(), _r(18, 26))
	rs.draw_center = false
	rs.set_border_width_all(3)
	rs.border_color = Color(0.2, 0.5, 1.0, 1)
	ring.add_stylebox_override("panel", rs)
	ring.visible = false
	b.add_child(ring)
	b.connect("mouse_entered", ring, "set_visible", [true])
	b.connect("mouse_exited", ring, "set_visible", [false])
	var chip_text = "Free"
	var itxt = st.installed_text(a)
	if itxt != "":
		chip_text = "Installed" if not st.is_env(a) else "Included"
	elif st.is_env(a):
		chip_text = "Free"
	var chip = UIKit.chip(chip_text, "f_tiny", "card")
	var cwid = int(chip.get_font("font").get_string_size(chip_text).x) + 24
	chip.rect_position = Vector2(cw - cwid, ch + 12)
	chip.rect_size = Vector2(cwid, 30)
	b.add_child(chip)
	var nm = UIKit.label(a["name"], "f_small", OTheme.c("text"))
	nm.rect_position = Vector2(0, ch + 10)
	nm.rect_size = Vector2(cw - cwid - 10, 26)
	nm.clip_text = true
	b.add_child(nm)
	var sub = str(a.get("category", "")) + ("  |  3D environment" if st.is_env(a) else "")
	var sl = UIKit.label(sub, "f_tiny", OTheme.c("text_dim"))
	sl.clip_text = true
	sl.rect_position = Vector2(0, ch + 38)
	sl.rect_size = Vector2(cw - cwid - 10, 22)
	b.add_child(sl)
	if not st.is_env(a):
		var yy = ch + 60
		for line in ["Oculus Go: " + st.go_status(a)[0], "Gear VR: " + st.gear_status(a)[0]]:
			var gl = UIKit.label(line, "f_tiny", OTheme.c("text_dim"))
			gl.clip_text = true
			gl.rect_position = Vector2(0, yy)
			gl.rect_size = Vector2(cw, 22)
			b.add_child(gl)
			yy += 22
	b.connect("pressed", st, "_open", [a["id"]])
	return b

# ---------------- product page ----------------
# Laid out from the headset screenshots of a Store product page: the app's name big on the left with the page's
# sections under it, the section in the middle (back arrow on top, buttons along the bottom), the facts on the right.
# Only sections OldUI-Go can fill truthfully: Summary and More Info (no reviews, prices, add-ons or Meta privacy data).
const DETAIL_L = 360
const DETAIL_R = 300
const SECTIONS = [["summary", "Summary"], ["more", "More Info"]]

func build_detail(store_h, a) -> VBoxContainer:
	h = store_h
	var root = Control.new()
	root.name = "StoreProduct"
	var left = Panel.new()
	left.anchor_bottom = 1.0
	left.margin_right = DETAIL_L
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = OTheme.c("pane")
	lsb.corner_radius_top_left = OTheme.rad(26)
	left.add_stylebox_override("panel", lsb)
	root.add_child(left)
	var nav = VBoxContainer.new()
	nav.anchor_right = 1.0
	nav.anchor_bottom = 1.0
	nav.margin_left = 18
	nav.margin_right = -18
	nav.margin_top = 56
	nav.add_constant_override("separation", 6)
	left.add_child(nav)
	var nm = UIKit.label(a["name"], "f_title", OTheme.c("text"))
	nm.autowrap = true
	nm.rect_min_size = Vector2(DETAIL_L - 70, 0)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nmw = MarginContainer.new()
	nmw.add_constant_override("margin_left", 20)
	nmw.add_child(nm)
	nav.add_child(nmw)
	if a.get("unofficial", false):
		var chip = UIKit.label("Not supported by the Store", "f_tiny", st.AMBER)
		chip.autowrap = true
		var cw = MarginContainer.new()
		cw.add_constant_override("margin_left", 20)
		cw.add_child(chip)
		nav.add_child(cw)
	var gap0 = Control.new()
	gap0.rect_min_size = Vector2(0, 24)
	nav.add_child(gap0)
	for sct in SECTIONS:
		var b = Button.new()
		b.text = sct[1]
		b.align = Button.ALIGN_LEFT
		b.rect_min_size = Vector2(0, 56)
		b.focus_mode = Control.FOCUS_NONE
		var on = st.detail_section == sct[0]
		var e = StyleBoxEmpty.new()
		e.content_margin_left = 22
		var hv = UIKit.flat(OTheme.c("overlay_hover"), 40)
		hv.content_margin_left = 22
		var sl = UIKit.flat(OTheme.c("card"), 40)
		sl.content_margin_left = 22
		b.add_stylebox_override("normal", sl if on else e)
		b.add_stylebox_override("hover", sl if on else hv)
		b.add_stylebox_override("pressed", sl)
		b.add_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_font_override("font", UIKit.font("f_name" if on else "f_body"))
		for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
			b.add_color_override(cn, OTheme.c("text"))
		b.connect("pressed", self, "_pick_section", [sct[0]])
		nav.add_child(b)
	var right = Panel.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.margin_left = -DETAIL_R
	var rsb = StyleBoxFlat.new()
	rsb.bg_color = OTheme.c("pane")
	rsb.corner_radius_top_right = OTheme.rad(26)
	right.add_stylebox_override("panel", rsb)
	root.add_child(right)
	_facts(right, a)
	var centre = Control.new()
	centre.anchor_right = 1.0
	centre.anchor_bottom = 1.0
	centre.margin_left = DETAIL_L
	centre.margin_right = -DETAIL_R
	root.add_child(centre)
	var back = Button.new()
	back.icon = load("res://ui/v47/g_arrow_left.png")
	back.expand_icon = true
	back.rect_position = Vector2(26, 22)
	back.rect_size = Vector2(44, 44)
	back.add_stylebox_override("normal", StyleBoxEmpty.new())
	back.add_stylebox_override("focus", StyleBoxEmpty.new())
	back.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
	back.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
	back.connect("pressed", self, "_back")
	centre.add_child(back)
	var sc = ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.margin_left = 30
	sc.margin_right = -14
	sc.margin_top = 80
	sc.margin_bottom = -120
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	centre.add_child(sc)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 10)
	sc.add_child(col)
	_action_bar(centre, a)
	h.use_custom_root(root, col)
	if st.detail_section == "summary":
		_summary(col, a)
	return col

func _summary(col, a):
	if a.get("unofficial", false):
		var card = PanelContainer.new()
		var sb = UIKit.flat(OTheme.c("card"), 18)
		sb.content_margin_left = 22
		sb.content_margin_right = 22
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		card.add_stylebox_override("panel", sb)
		var nl = UIKit.label("Not supported by the Store. This app isn't on the Store: you installed it yourself, so the Store can't check, update or support it.", "f_small", st.AMBER)
		nl.autowrap = true
		card.add_child(nl)
		col.add_child(card)
	if a.get("unofficial", false):
		# the app's name also sits here, big, above its picture (it was easy to miss in the narrow list on the left)
		var big = UIKit.label(str(a.get("name", "")), "f_title", OTheme.c("text"))
		big.autowrap = true
		col.add_child(big)
		if str(a.get("version", "")) != "":
			col.add_child(UIKit.label("Version " + str(a["version"]), "f_small", OTheme.c("text_dim")))
	var hero = HBoxContainer.new()
	hero.add_constant_override("separation", 30)
	col.add_child(hero)
	var tex = st._art_for(a["id"])
	var square = tex == null or tex.get_width() < tex.get_height() * 1.4
	var art = cover(a, 290 if square else 400, 290 if square else 225)
	art.size_flags_vertical = 0
	hero.add_child(art)
	var d = UIKit.label(str(a.get("description", a.get("summary", ""))), "f_small", OTheme.c("text"))
	d.autowrap = true
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_child(d)

# right column: label in bold, value under it (Developer, Version, Install Size, ...)
func _facts(right: Control, a):
	var box = VBoxContainer.new()
	box.rect_position = Vector2(30, 40)
	box.rect_size = Vector2(DETAIL_R - 50, 700)
	box.add_constant_override("separation", 4)
	right.add_child(box)
	var gs = st.go_status(a)
	var rs = st.gear_status(a)
	var facts = [["Developer", str(a.get("developer", "Unknown"))]]
	if str(a.get("version", "")) != "":
		facts.append(["Version", str(a["version"])])
	if float(a.get("size_mb", 0)) > 0:
		facts.append(["Install Size", str(a["size_mb"]) + " MB"])
	if a.get("unofficial", false):
		facts.append(["Store", "Not supported by the Store"])
		facts.append(["Installed by", str(a.get("installer", "sideloaded"))])
	else:
		facts.append(["Oculus Go", gs[0]])
		facts.append(["Gear VR", rs[0]])
	if int(a.get("min_sdk", 0)) > 0:
		facts.append(["Needs", "Android API " + str(a["min_sdk"]) + " or newer (the Go has 25)"])
	if str(a.get("package", "")) != "":
		facts.append(["Package", str(a["package"])])
	for f in facts:
		var k = UIKit.label(f[0], "f_tiny", OTheme.c("text"))
		k.add_font_override("font", UIKit.font("f_label"))
		box.add_child(k)
		var v = UIKit.label(f[1], "f_tiny", gs[1] if f[0] == "Oculus Go" else (rs[1] if f[0] == "Gear VR" else (st.AMBER if f[0] == "Store" else OTheme.c("text_dim"))))
		v.autowrap = true
		box.add_child(v)
		var gap = Control.new()
		gap.rect_min_size = Vector2(0, 14)
		box.add_child(gap)

# bottom of the middle column: genre line on the left, grey and blue buttons on the right
func _action_bar(centre: Control, a):
	var genre_txt = str(a.get("category", ""))
	var line = UIKit.label(st.section_of(a) + ("" if genre_txt == st.section_of(a) or genre_txt == "" else "  ·  " + genre_txt), "f_small", OTheme.c("text_dim"))
	line.anchor_top = 1.0
	line.anchor_bottom = 1.0
	line.margin_left = 30
	line.margin_right = 400
	line.margin_top = -92
	line.margin_bottom = -56
	centre.add_child(line)
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 14)
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.margin_left = -540
	row.margin_right = -30
	row.margin_top = -104
	row.margin_bottom = -48
	row.alignment = BoxContainer.ALIGN_END
	centre.add_child(row)
	var wl = Button.new()
	var in_wl = str(a["id"]) in st.wishlist()
	wl.text = "Remove from Wishlist" if in_wl else "Add to Wishlist"
	wl.focus_mode = Control.FOCUS_NONE
	wl.rect_min_size = Vector2(230, 0)
	wl.add_font_override("font", UIKit.font("f_small"))
	UIKit.style_button(wl, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 60)
	wl.connect("pressed", st, "toggle_wishlist", [str(a["id"])])
	if not a.get("unofficial", false):
		row.add_child(wl)
	var p = st.primary_action(a)
	var pb = Button.new()
	pb.text = p[0]
	pb.focus_mode = Control.FOCUS_NONE
	pb.rect_min_size = Vector2(230, 0)
	pb.disabled = p[1] == ""
	pb.add_font_override("font", UIKit.font("f_small"))
	UIKit.style_button(pb, UIKit.blue(), OTheme.c("accent_hover"), Color(0.03, 0.25, 0.68, 1), 60)
	if pb.disabled:
		pb.add_stylebox_override("disabled", UIKit.flat(OTheme.c("card"), 60))
		pb.add_color_override("font_color_disabled", OTheme.c("text_dim"))
	else:
		pb.connect("pressed", st.act, p[1], p[2])
	row.add_child(pb)

# More Info: title on the left, a bordered box of icon + fact lines, then the notes
func more_info(col, a, notes: Array):
	var hb = VBoxContainer.new()
	hb.add_constant_override("separation", 14)
	col.add_child(hb)
	var lv = VBoxContainer.new()
	lv.add_child(UIKit.label("More Information", "f_head", OTheme.c("text")))
	var sub = UIKit.label("Compatibility, Android version, package and file details", "f_tiny", OTheme.c("text_dim"))
	sub.autowrap = true
	lv.add_child(sub)
	hb.add_child(lv)
	var boxp = PanelContainer.new()
	var sb = UIKit.flat(Color(0, 0, 0, 0), 20)
	sb.set_border_width_all(2)
	sb.border_color = OTheme.c("divider")
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	boxp.add_stylebox_override("panel", sb)
	boxp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(boxp)
	var g = GridContainer.new()
	g.columns = 2
	g.add_constant_override("hseparation", 24)
	g.add_constant_override("vseparation", 14)
	boxp.add_child(g)
	var go_txt = "Oculus Go: " + st.go_status(a)[0]
	var items = [["res://ui/v47/g_headset.png", go_txt], ["res://ui/v47/g_headset.png", "Gear VR: " + st.gear_status(a)[0]], ["res://ui/icons/g_controller.png", "Supports Oculus Go controller" if not st.is_env(a) else "3D environment"]]
	if int(a.get("min_sdk", 0)) > 0:
		items.append(["res://ui/v47/g_cube.png", "Needs Android API " + str(a["min_sdk"])])
	items.append(["res://ui/v47/g_lock.png", "SHA-256 checked" if str(a.get("sha256", "")) != "" else "No checksum in the catalog"])
	if float(a.get("size_mb", 0)) > 0:
		items.append(["res://ui/v47/g_download.png", str(a["size_mb"]) + " MB"])
	items.append(["res://ui/v47/g_bag.png", "Comes with Horizon Classic" if st.Bundled.available(a) else ("Uses the APK on your headset" if st.Local.is_local(a) else "Download")])
	for it in items:
		var r = HBoxContainer.new()
		r.add_constant_override("separation", 12)
		r.add_child(UIKit.icon(it[0], 26))
		var l = UIKit.label(it[1], "f_tiny", OTheme.c("text"))
		l.rect_min_size = Vector2(270, 0)
		l.autowrap = true
		r.add_child(l)
		g.add_child(r)
	for n in notes:
		var nl = UIKit.label(n[0], "f_tiny", n[1])
		nl.autowrap = true
		col.add_child(nl)

func _pick_section(sid):
	st.detail_section = sid
	h.show_page("store_app")

# a row that should look like the Store's blue primary button
static func make_primary(b: Button):
	UIKit.style_button(b, UIKit.blue(), OTheme.c("accent_hover"), Color(0.03, 0.25, 0.68, 1), 14)
	b.rect_min_size.y = max(b.rect_min_size.y, 72)
	for n in ["Title", "Subtitle", "Value"]:
		var l = b.get_node_or_null(n)
		if l:
			l.add_color_override("font_color", Color(1, 1, 1, 1) if n == "Title" else Color(0.86, 0.9, 1, 1))

# ---------------- actions ----------------
func _pick_cat(c):
	st.category = c
	st.genre = "All"
	st.search = ""
	st.detail_id = ""
	h.show_page("store")

func _open_filter(k):
	filter_open = str(k)
	h.show_page("store")

func _pick_filter(k, v):
	if k == "compat":
		st.compat_filter = v
	elif k == "sort":
		sort_mode = v
	else:
		st.genre = v
	filter_open = ""
	h.show_page("store")

func _back():
	if st.detail_id != "" and h.page_id == "store_app":
		st._back()
		return
	st.search = ""
	if st.category == "Installed":
		st.category = "Games"
	h.show_page("store")
