extends Reference

# Stage Z.4: Explore. The blue-compass dock icon opens this; Events lives inside it as a section.
# Everything shown comes from this headset or from our own lists (Store catalog, installed apps, environments, events): nothing from Meta's servers.
# v50 look: one page (search, featured card, "Popular now", "Recent apps" on the right). v47 / v49: left list (Home, Apps, Environments, Events).
# Drawn inside the Events window (EventsWindow.gd); pages: explore, explore_apps, explore_envs, explore_results.

const SysIcon = preload("res://scripts/SysIcon.gd")
const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const DataS = preload("res://scripts/EventsData.gd")

const LEFT_W = 288
const PAD = 30
const FEATURED = ["youtube-vr", "firefox-reality"]   # the featured card picks one of these at random; more apps are added as the catalog grows

var win = null
var data = null
var ui = null          # EventsUI (frame, button helpers)
var query = ""
var _featured_id = ""

func attach(w, d, events_ui):
	win = w
	data = d
	ui = events_ui

func is_page(id: String) -> bool:
	return id in ["explore", "explore_apps", "explore_envs", "explore_results"]

func build(id: String):
	match id:
		"explore_apps":
			_apps_page()
		"explore_envs":
			_envs_page()
		"explore_results":
			_results_page()
		_:
			_home()

# ---------------- data ----------------
func main():
	return win.main

func store_apps() -> Array:
	var m = main()
	if m == null or m.store_instance == null:
		return []
	var core = m.store_instance.core
	if not core._loaded:
		core._load()
	var out = []
	for a in core.apps:
		if core.is_env(a) or a.get("hidden", false):
			continue
		out.append(a)
	return out

func _entry(id: String):
	for a in store_apps():
		if str(a["id"]) == id:
			return a
	return null

func featured():
	var ok = []
	for id in FEATURED:
		if _entry(id) != null:
			ok.append(id)
	if ok.empty():
		var all = store_apps()
		return all[0] if not all.empty() else null
	if _featured_id == "" or not (_featured_id in ok):
		_featured_id = str(ok[randi() % ok.size()])
	return _entry(_featured_id)

func new_visit():
	_featured_id = ""

# apps used on this headset, newest first
func recent_apps(limit: int) -> Array:
	var m = main()
	var out = []
	if m == null or m.app_manager == null:
		return out
	var lp = m.app_manager.last_launched
	var pk = lp.keys()
	pk.sort_custom(self, "_by_time")
	for p in pk:
		var a = m.app_manager.find_app(str(p))
		if a != null:
			out.append(a)
		if out.size() >= limit:
			break
	return out

var _times = {}
func _by_time(a, b):
	return _times.get(a, 0) > _times.get(b, 0)

func _recent_sorted(limit: int) -> Array:
	var m = main()
	if m == null or m.app_manager == null:
		return []
	_times = m.app_manager.last_launched
	return recent_apps(limit)

func env_ids() -> Array:
	var m = main()
	if m == null or m.envm == null:
		return []
	var out = []
	for id in m.envm.builtin_ids():
		out.append(id)
	return out

# ---------------- pieces ----------------
func _go(page: String):
	win.show_page(page)

func _search_field(w: int) -> Button:
	var sf = UIKit.search_field("Search apps, environments and events", 56)
	sf.rect_min_size = Vector2(w, 56)
	sf.size_flags_horizontal = 0
	sf.connect("pressed", self, "_ask_search")
	return sf

func _ask_search():
	win.ask_text("Search Explore", query, self, "_search_done")

func _search_done(t: String):
	query = t.strip_edges()
	win.show_page("explore_results" if query != "" else "explore")

func _head(col: VBoxContainer, text: String, more_page: String = ""):
	var r = HBoxContainer.new()
	r.add_constant_override("separation", 12)
	col.add_child(r)
	var l = UIKit.label(text, "f_name", OTheme.c("text"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	if more_page != "":
		var b = ui.button("See all", self, "_go", [more_page])
		b.rect_min_size = Vector2(130, 44)
		r.add_child(b)

# one tile: picture on top (texture, or a coloured block with the first letter), title and small line below
func _tile(w: int, art, title: String, sub: String, target, method: String, args: Array, badge: String = "", sys: String = "") -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(w, 196)
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "focus"]:
		b.add_stylebox_override(k, StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(OTheme.c("overlay_hover"), 14))
	b.add_stylebox_override("pressed", UIKit.flat(OTheme.c("overlay_pressed"), 14))
	var pic = Panel.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.rect_size = Vector2(w, 118)
	pic.add_stylebox_override("panel", UIKit.flat(Color.from_hsv(float(title.hash() % 360) / 360.0, 0.4, 0.5 if OTheme.is_dark() else 0.8), 14))
	b.add_child(pic)
	if sys != "":
		var si = SysIcon.build(sys, 100)    # a system app (Store, Settings...): its dock icon, centred on the card
		si.rect_position = Vector2((w - 100) / 2, 9)
		pic.add_child(si)
	elif art != null:
		var tr = TextureRect.new()
		tr.texture = art
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.rect_size = Vector2(w, 118)
		tr.rect_clip_content = true
		pic.add_child(tr)
	else:
		var ch = UIKit.label(title.substr(0, 1).to_upper(), "f_letter", Color(1, 1, 1, 0.9))
		ch.align = Label.ALIGN_CENTER
		ch.rect_size = Vector2(w, 118)
		ch.rect_position = Vector2(0, 22)
		pic.add_child(ch)
	if badge != "":
		var bl = UIKit.label(badge, "f_tiny", Color(1, 1, 1, 1))
		bl.align = Label.ALIGN_CENTER
		bl.valign = Label.VALIGN_CENTER
		bl.rect_position = Vector2(w - 74, 8)
		bl.rect_size = Vector2(64, 28)
		bl.add_stylebox_override("normal", UIKit.pill_box(UIKit.blue(), 14))
		b.add_child(bl)
	var t = UIKit.label(title, "f_small", OTheme.c("text"))
	t.rect_position = Vector2(2, 124)
	t.rect_size = Vector2(w - 4, 30)
	t.clip_text = true
	b.add_child(t)
	var s = UIKit.label(sub, "f_tiny", OTheme.c("text_dim"))
	s.rect_position = Vector2(2, 154)
	s.rect_size = Vector2(w - 4, 26)
	s.clip_text = true
	b.add_child(s)
	b.connect("pressed", target, method, args)
	return b

func _app_art(a):
	var m = main()
	if m == null or m.store_instance == null:
		return null
	return m.store_instance.core._art_for(str(a["id"]))

func _app_tile(w: int, a) -> Button:
	return _tile(w, _app_art(a), str(a["name"]), str(a.get("category", "")), self, "_open_app", [str(a["id"])], "NEW" if is_new(a) else "")

# listed in the Store within the last 14 days (catalog field "added": "YYYY-MM-DD", set when we add a listing)
func is_new(a) -> bool:
	var d = str(a.get("added", "")).split("-")
	if d.size() != 3:
		return false
	var t = OS.get_unix_time_from_datetime({"year": int(d[0]), "month": int(d[1]), "day": int(d[2]), "hour": 0, "minute": 0, "second": 0})
	var age = OS.get_unix_time() - t
	return age >= 0 and age < 14 * 86400

# apps the person pinned to the dock, in dock order
func pinned_apps(limit: int) -> Array:
	var m = main()
	var out = []
	if m == null or m.app_manager == null:
		return out
	for pk in m.app_manager.pinned_packages:
		var d = m.app_manager.find_app(str(pk))
		if d != null:
			out.append(d)
		if out.size() >= limit:
			break
	return out

# "store", "settings"... for one of Horizon Classic's own apps, else ""
func _sys_id(d) -> String:
	var pk = str(d.get("package", ""))
	if pk.begins_with("oldui:") and SysIcon.has(pk.substr(6)):
		return pk.substr(6)
	return ""

func _installed_icon_tile(w: int, d, sub: String = "Opened recently") -> Button:
	var m = main()
	var tex = null
	if str(d.get("icon", "")) != "":
		tex = m.app_manager._resolve_icon(str(d["icon"]))
	return _tile(w, tex, str(d.get("name", "?")), sub, self, "_launch_pkg", [str(d.get("package", ""))], "", _sys_id(d))

func _env_tile(w: int, id: String) -> Button:
	var m = main()
	var name = id
	var e = m.envm.entry(id)
	if e != null:
		name = str(e["name"])
	var sub = "Home environment"
	if m.current_background == m.envm.style_for(id):
		sub = "In use"
	return _tile(w, m.envm.thumb_for(id), name, sub, self, "_use_env", [id])

func _event_tile(w: int, e, at: int) -> Button:
	var t = DataS.fmt_date(int(e["start"])) + "  ·  " + DataS.until_text(e, at)
	return _tile(w, null, str(e["title"]), t, self, "_open_event", [str(e["id"])])

func _row_of(col: VBoxContainer, tiles: Array):
	var r = HBoxContainer.new()
	r.add_constant_override("separation", 20)
	col.add_child(r)
	for t in tiles:
		r.add_child(t)

# ---------------- actions ----------------
func _open_app(id: String):
	var m = main()
	if m == null or m.store_instance == null:
		return
	m._on_Tab_pressed("store")
	m.store_instance.core._open(id)

func _launch_pkg(pkg: String):
	var m = main()
	if m == null or pkg == "":
		return
	var d = m.app_manager.find_app(pkg)
	var nm = str(d.get("name", pkg)) if d != null else pkg
	m.app_manager._on_app_pressed(nm, pkg)

func _open_featured():
	var a = featured()
	if a == null:
		return
	var pk = str(a.get("package", ""))
	var m = main()
	if pk != "" and m.app_manager.installed_by_package(pk) != null:
		_launch_pkg(pk)
	else:
		_open_app(str(a["id"]))

func _use_env(id: String):
	var m = main()
	if m.envm.is_installed(id):
		m.set_background_style(m.envm.style_for(id))
		win.show_page(win.page_id)

func _open_event(id: String):
	ui.detail_id = id
	win.show_page("detail")

func _events_all():
	ui.tab = "upcoming"
	win.show_page("list")

# ---------------- frame ----------------
func _frame(title: String, selected: String) -> VBoxContainer:
	if OTheme.UIStyle.is_v50():
		return _frame_v50(title, selected)
	var root = Control.new()
	root.name = "ExploreRoot"
	var left = Panel.new()
	left.anchor_bottom = 1.0
	left.margin_right = LEFT_W
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = OTheme.c("pane")
	lsb.corner_radius_top_left = OTheme.rad(26)
	left.add_stylebox_override("panel", lsb)
	root.add_child(left)
	var t = UIKit.label("Explore", "f_title", OTheme.c("text"))
	t.rect_position = Vector2(32, 30)
	t.rect_size = Vector2(LEFT_W - 40, 44)
	left.add_child(t)
	var box = VBoxContainer.new()
	box.anchor_right = 1.0
	box.margin_left = 16
	box.margin_right = -16
	box.margin_top = 94
	box.add_constant_override("separation", 2)
	left.add_child(box)
	for it in [["Home", "explore"], ["Apps", "explore_apps"], ["Environments", "explore_envs"], ["Events", "events"]]:
		var b = UIKit.nav_button(it[0], selected == it[1], "", 52)
		b.connect("pressed", self, "_nav", [it[1]])
		box.add_child(b)
	var centre = Control.new()
	centre.anchor_right = 1.0
	centre.anchor_bottom = 1.0
	centre.margin_left = LEFT_W
	root.add_child(centre)
	return _scroll(root, centre, title, PAD)

func _frame_v50(title: String, selected: String) -> VBoxContainer:
	var root = Control.new()
	root.name = "ExploreRoot"
	var centre = Control.new()
	centre.anchor_right = 1.0
	centre.anchor_bottom = 1.0
	root.add_child(centre)
	# a slim pill row at the top replaces the left list
	var r = HBoxContainer.new()
	r.rect_position = Vector2(40, 22)
	r.rect_size = Vector2(1360, 48)
	r.add_constant_override("separation", 10)
	centre.add_child(r)
	for it in [["Home", "explore"], ["Apps", "explore_apps"], ["Environments", "explore_envs"], ["Events", "events"]]:
		var b = Button.new()
		b.text = it[0]
		b.focus_mode = Control.FOCUS_NONE
		b.rect_min_size = Vector2(150, 44)
		b.add_font_override("font", UIKit.font("f_small"))
		if selected == it[1]:
			UIKit.style_button(b, UIKit.blue(), OTheme.c("accent_hover"), UIKit.blue(), 60)
		else:
			UIKit.style_button(b, OTheme.c("field"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 60)
		b.connect("pressed", self, "_nav", [it[1]])
		r.add_child(b)
	return _scroll(root, centre, title, 40, 84)

func _scroll(root: Control, centre: Control, title: String, pad: int, top: int = 90) -> VBoxContainer:
	if title != "":
		var tl = UIKit.label(title, "f_head", OTheme.c("text"))
		tl.rect_position = Vector2(pad, 24)
		tl.rect_size = Vector2(700, 46)
		if top == 84:
			tl.visible = false
		centre.add_child(tl)
	var sc = ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.margin_left = pad
	sc.margin_right = -16
	sc.margin_top = top
	sc.margin_bottom = -8
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	centre.add_child(sc)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 16)
	sc.add_child(col)
	win.use_custom_root(root, col)
	return col

func _nav(page: String):
	if page == "events":
		ui.tab = "upcoming"
		win.show_page("list")
	else:
		win.show_page(page)

func _content_w() -> int:
	return 1360 if OTheme.UIStyle.is_v50() else 1090

# ---------------- pages ----------------
func _home():
	var col = _frame("Explore" if not OTheme.UIStyle.is_v50() else "", "explore")
	var cw = _content_w()
	col.add_child(_search_field(cw - 20))
	var f = featured()
	var rec = _recent_sorted(4)
	var v50 = OTheme.UIStyle.is_v50()
	var top = HBoxContainer.new()
	top.add_constant_override("separation", 20)
	col.add_child(top)
	if f != null:
		top.add_child(_featured_card((cw - 20 - 330) if v50 else (cw - 20), f))
	if v50:
		top.add_child(_recent_column(310, rec))
	var apps = store_apps()
	if not apps.empty():
		_head(col, "Popular now" if v50 else "Most popular")
		var tiles = []
		var tw = 250
		for a in apps:
			tiles.append(_app_tile(tw, a))
			if tiles.size() >= (5 if v50 else 4):
				break
		_row_of(col, tiles)
	var pins = pinned_apps(5 if v50 else 4)
	if not pins.empty():
		_head(col, "Pinned by you")
		var pt = []
		for d in pins:
			pt.append(_installed_icon_tile(250, d, "Pinned to the dock"))
		_row_of(col, pt)
	if not v50 and not rec.empty():
		_head(col, "Pick up where you left off")
		var rt = []
		for d in rec:
			rt.append(_installed_icon_tile(250, d))
		_row_of(col, rt)
	var ids = env_ids()
	if not ids.empty():
		_head(col, "Home environments", "explore_envs")
		var et = []
		for id in ids:
			et.append(_env_tile(250, id))
			if et.size() >= (5 if v50 else 4):
				break
		_row_of(col, et)
	var at = DataS.now()
	var ev = data.list("upcoming", at)
	_head(col, "Events", "events")
	if ev.empty():
		col.add_child(ui.card_text("Nothing coming up. Add your own events or import a calendar in Events.", "f_tiny", OTheme.c("text_dim"), true))
	else:
		var evt = []
		for e in ev:
			evt.append(_event_tile(250, e, at))
			if evt.size() >= (5 if v50 else 4):
				break
		_row_of(col, evt)

func _featured_card(w: int, a) -> Control:
	var p = Panel.new()
	p.rect_min_size = Vector2(w, 260)
	var sb = UIKit.flat(Color.from_hsv(float(str(a["name"]).hash() % 360) / 360.0, 0.45, 0.42 if OTheme.is_dark() else 0.75), 22)
	p.add_stylebox_override("panel", sb)
	var art = _app_art(a)
	if art != null:
		var tr = TextureRect.new()
		tr.texture = art
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.rect_clip_content = true
		tr.rect_size = Vector2(w, 260)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(tr)
		var shade = Panel.new()       # keeps the white text readable on top of the picture
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.rect_size = Vector2(w, 260)
		shade.add_stylebox_override("panel", UIKit.flat(Color(0, 0, 0, 0.55), 22))
		p.add_child(shade)
	var k = UIKit.label("FEATURED", "f_label", Color(1, 1, 1, 0.8))
	k.rect_position = Vector2(30, 24)
	k.rect_size = Vector2(300, 26)
	p.add_child(k)
	var n = UIKit.label(str(a["name"]), "f_title", Color(1, 1, 1, 1))
	n.rect_position = Vector2(30, 62)
	n.rect_size = Vector2(w - 60, 48)
	n.clip_text = true
	p.add_child(n)
	var s = UIKit.label(str(a.get("summary", "")), "f_small", Color(1, 1, 1, 0.9))
	s.rect_position = Vector2(30, 118)
	s.rect_size = Vector2(w - 60, 60)
	s.autowrap = true
	p.add_child(s)
	var m = main()
	var installed = m != null and m.app_manager.installed_by_package(str(a.get("package", ""))) != null
	var ob = ui.button("Open" if installed else "View in Store", self, "_open_featured", [], true)
	ob.rect_position = Vector2(30, 196)
	ob.rect_size = Vector2(200, 52)
	p.add_child(ob)
	return p

# v50 only: the column on the right of the featured card (where Meta's own page shows People)
func _recent_column(w: int, rec: Array) -> Control:
	var p = Panel.new()
	p.rect_min_size = Vector2(w, 260)
	p.add_stylebox_override("panel", UIKit.flat(OTheme.c("card"), 22))
	var h = UIKit.label("Recent apps", "f_name", OTheme.c("text"))
	h.rect_position = Vector2(22, 16)
	h.rect_size = Vector2(w - 44, 30)
	p.add_child(h)
	if rec.empty():
		var e = UIKit.label("Apps you open will show up here.", "f_tiny", OTheme.c("text_dim"))
		e.rect_position = Vector2(22, 60)
		e.rect_size = Vector2(w - 44, 60)
		e.autowrap = true
		p.add_child(e)
		return p
	var y = 56
	for d in rec:
		var b = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.rect_position = Vector2(10, y)
		b.rect_size = Vector2(w - 20, 46)
		for k in ["normal", "focus"]:
			b.add_stylebox_override(k, StyleBoxEmpty.new())
		b.add_stylebox_override("hover", UIKit.flat(OTheme.c("overlay_hover"), 12))
		b.add_stylebox_override("pressed", UIKit.flat(OTheme.c("overlay_pressed"), 12))
		var m = main()
		if _sys_id(d) != "":
			var si = SysIcon.build(_sys_id(d), 36)
			si.rect_position = Vector2(8, 5)
			b.add_child(si)
		elif str(d.get("icon", "")) != "":
			var tex = m.app_manager._resolve_icon(str(d["icon"]))
			if tex != null:
				var tr = TextureRect.new()
				tr.texture = tex
				tr.expand = true
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.rect_position = Vector2(8, 5)
				tr.rect_size = Vector2(36, 36)
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(tr)
		var l = UIKit.label(str(d.get("name", "?")), "f_small", OTheme.c("text"))
		l.rect_position = Vector2(54, 6)
		l.rect_size = Vector2(w - 84, 34)
		l.clip_text = true
		b.add_child(l)
		b.connect("pressed", self, "_launch_pkg", [str(d.get("package", ""))])
		p.add_child(b)
		y += 50
	return p

func _grid(col: VBoxContainer, tiles: Array):
	var g = GridContainer.new()
	g.columns = 5 if OTheme.UIStyle.is_v50() else 4
	g.add_constant_override("hseparation", 20)
	g.add_constant_override("vseparation", 20)
	col.add_child(g)
	for t in tiles:
		g.add_child(t)

func _apps_page():
	var col = _frame("Apps", "explore_apps")
	var apps = store_apps()
	if apps.empty():
		col.add_child(ui.card_text("No apps listed yet.", "f_small", OTheme.c("text_dim"), true))
		return
	var t = []
	for a in apps:
		t.append(_app_tile(250, a))
	_grid(col, t)

func _envs_page():
	var col = _frame("Home environments", "explore_envs")
	var t = []
	for id in env_ids():
		t.append(_env_tile(250, id))
	_grid(col, t)

func _results_page():
	var col = _frame("Results for \"" + query + "\"", "explore")
	var q = query.to_lower()
	var tiles = []
	for a in store_apps():
		if str(a["name"]).to_lower().find(q) >= 0 or str(a.get("summary", "")).to_lower().find(q) >= 0:
			tiles.append(_app_tile(250, a))
	var m = main()
	for id in env_ids():
		var e = m.envm.entry(id)
		if e != null and str(e["name"]).to_lower().find(q) >= 0:
			tiles.append(_env_tile(250, id))
	var at = DataS.now()
	for e in data.list("upcoming", at):
		if str(e["title"]).to_lower().find(q) >= 0:
			tiles.append(_event_tile(250, e, at))
	if tiles.empty():
		col.add_child(ui.card_text("Nothing matches that.", "f_small", OTheme.c("text_dim"), true))
	else:
		_grid(col, tiles)
