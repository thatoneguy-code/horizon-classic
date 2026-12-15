extends Reference
# Horizon OS 2.10 beta: the Apps page of the Navigator. App icons float over the room (no window), 4 x 3 per page, with a side
# bar (search, menu, Store), a page strip on the right and the status line on top. Folders, drag and the popups live in
# HzAppsDrag.gd and HzAppsCards.gd.

const UI = preload("res://scripts/HzUI.gd")
const PanelS = preload("res://scripts/HzPanel.gd")
const NodeS = preload("res://scripts/HzPageNode.gd")
const FoldersS = preload("res://scripts/HzFolders.gd")
const DragS = preload("res://scripts/HzAppsDrag.gd")
const CardsS = preload("res://scripts/HzAppsCards.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const IconS = preload("res://scripts/HzIcon.gd")
const VW = 1600.0
const VH = 900.0
const PER = 12
const CX = [455.0, 725.0, 995.0, 1265.0]
const CY = [250.0, 465.0, 680.0]
const ICON = 150.0

var nav = null
var main = null
var am = null
var panel = null
var node = null
var fo = null
var drag = null
var cards = null
var category = "all"
var search = ""
var open_folder = ""
var page = 0
var view = []
var tiles = []
var by_pkg = {}
var _clock = 0.0
var mouse = Vector2(-1, -1)        # last pointer position in this page (from the motion events)

func build(n):
	nav = n
	main = n.main
	am = main.app_manager
	fo = FoldersS.new()
	drag = DragS.new()
	drag.setup(self)
	cards = CardsS.new()
	cards.setup(self)
	panel = PanelS.new()
	panel.build(main, "apps", Vector2(VW, VH), Vector2(2.0, 1.125) * n.K, n.PAGE_D)
	node = NodeS.new()
	node.target = self
	panel.vp.add_child(node)

func is_open() -> bool:
	return panel.is_shown()

func open(yaw: float):
	panel.place(yaw, nav.PAGE_Y, nav.PAGE_D)
	panel.show_panel(true)
	rebuild()

func close():
	if not panel.is_shown():
		return
	drag.cancel()
	cards.reset()
	search = ""
	open_folder = ""
	panel.show_panel(false)

# ---- what is listed ----
func lib_apps() -> Array:
	var out = []
	for a in am.apps_data:
		if a.get("no_library", false):
			continue
		if str(a.get("role", "")) == "system" and not (am.show_system or a.get("always", false)):
			continue
		out.append(a)
	return out

func _visible(p: String) -> bool:
	return by_pkg.has(p) and not fo.is_hidden(p)

func _app_item(a: Dictionary) -> Dictionary:
	return {"kind": "app", "pkg": a["package"], "name": a["name"], "app": a, "key": "a:" + a["package"]}

func compute_view():
	var list = lib_apps()
	by_pkg = {}
	var pk = []
	for a in list:
		by_pkg[a["package"]] = a
		pk.append(a["package"])
	fo.sync(pk)
	view = []
	if search != "":
		for a in list:
			if not fo.is_hidden(a["package"]) and String(a["name"]).to_lower().find(search.to_lower()) != -1:
				view.append(_app_item(a))
	elif open_folder != "":
		if fo.folders.has(open_folder):
			for p in fo.folders[open_folder]["apps"]:
				if _visible(p):
					view.append(_app_item(by_pkg[p]))
	elif category == "all":
		for k in fo.order:
			var ks = str(k)
			if ks.begins_with("a:") and _visible(ks.substr(2)):
				view.append(_app_item(by_pkg[ks.substr(2)]))
			elif ks.begins_with("f:") and fo.folders.has(ks.substr(2)):
				var fid = ks.substr(2)
				var any = false
				for p in fo.folders[fid]["apps"]:
					any = any or _visible(p)
				if any:
					view.append({"kind": "folder", "fid": fid, "name": fo.folders[fid]["name"], "key": ks})
	else:
		for a in list:
			var p2 = a["package"]
			var ok = false
			if category == "hidden":
				ok = fo.is_hidden(p2)
			elif category == "unknown":
				ok = not fo.is_hidden(p2) and not p2.begins_with("oldui:") and str(a.get("role", "")) != "system" and not p2.begins_with("com.oculus") and not p2.begins_with("com.facebook")
			if ok:
				view.append(_app_item(a))
	var pages = max(1, int(ceil(view.size() / float(PER))))
	page = int(clamp(page, 0, pages - 1))

func pages() -> int:
	return int(max(1, ceil(view.size() / float(PER))))

# ---- drawing ----
func rebuild():
	compute_view()
	panel.clear()
	tiles = []
	var r = panel.root
	_status(r)
	_side(r)
	if open_folder != "":
		_folder_head(r)
	if view.empty():
		_empty(r)
	var first = page * PER
	var shown = view.size() - first
	var n = int(min(PER, shown)) if open_folder == "" else view.size()
	var grid = Control.new()
	grid.name = "Grid"
	grid.anchor_right = 1.0
	grid.anchor_bottom = 1.0
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(grid)
	for i in range(max(0, n)):
		var it = view[first + i]
		var c = _cell(i)
		var t = _tile(it, c.x, c.y, first + i)
		grid.add_child(t)
		tiles.append(t)
	if open_folder == "" and pages() > 1:
		_pager(r)
	if open_folder != "":
		var x = UI.close_button(Vector2(VW * 0.5 - 36, 772), 72)
		x.connect("pressed", self, "close_folder")
		r.add_child(x)
	cards.draw(r, grid)
	panel.wake()

func _cell(i: int) -> Vector2:
	if open_folder != "":
		var n = view.size()
		var x0 = VW * 0.5 - (n - 1) * 135.0
		return Vector2(x0 + i * 270.0, 440.0)
	return Vector2(CX[i % 4], CY[i / 4])

func _tile(it: Dictionary, cx: float, cy: float, idx: int) -> Button:
	var b = UI.button(Vector2(cx - 100, cy - 90), Vector2(200, 224), 40)
	b.name = "T" + str(idx)
	var ic = IconS.make(self, it, ICON)
	ic.rect_position = Vector2(25, 10)
	b.add_child(ic)
	var l = UI.label(str(it["name"]), "f_label", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
	l.rect_position = Vector2(0, 172)
	l.clip_text = true
	l.rect_size = Vector2(200, 36)
	b.add_child(l)
	b.connect("button_down", drag, "down", [idx, b])
	return b

func _empty(r: Control):
	var msg = "No apps here"
	if search != "":
		msg = "Nothing matches your search"
	elif category == "horizon":
		msg = "Horizon+ isn't part of this headset"
	elif category == "hidden":
		msg = "You haven't hidden any apps"
	elif category == "downloads":
		msg = "Nothing is downloading"
	elif category == "unknown":
		msg = "No apps from unknown sources"
	var l = UI.label(msg, "f_name", Color(1, 1, 1, 0.8), Label.ALIGN_CENTER)
	l.rect_position = Vector2(300, 420)
	l.rect_size = Vector2(1000, 60)
	r.add_child(l)

func _folder_head(r: Control):
	var fn = str(fo.folders[open_folder]["name"]) if fo.folders.has(open_folder) else "Folder"
	var pill = UI.button(Vector2(VW * 0.5 - 200, 150), Vector2(400, 76), -1, Color(1, 1, 1, 0.2))
	if cards.renaming == open_folder:
		for stn in ["normal", "hover", "pressed"]:
			pill.add_stylebox_override(stn, UI.box(Color(1, 1, 1, 0.14), 38, 3.0, UI.BLUE))
	var pen = UI.glyph(pill, "pen", 40, Color(1, 1, 1, 0.9), 3.0, false)
	pen.rect_position = Vector2(26, 18)
	var l = UI.label(fn, "f_name", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
	l.rect_size = Vector2(400, 76)
	l.valign = Label.VALIGN_CENTER
	pill.add_child(l)
	pill.connect("pressed", cards, "rename_folder", [open_folder])
	r.add_child(pill)

func _status(r: Control):
	var st = _status_text()
	var l = UI.label(st, "f_small", Color(1, 1, 1, 0.95), Label.ALIGN_CENTER)
	l.name = "Status"
	l.rect_position = Vector2(500, 26)
	l.rect_size = Vector2(600, 40)
	r.add_child(l)

func _status_text() -> String:
	var bat = "--%"
	var bs = main._battery_status()
	if bs != "" and bs != "unknown":
		bat = str(int(bs.split(":")[0])) + "%"
	var dt = OS.get_datetime()
	var h = int(dt["hour"])
	var tm = "%d:%02d %s" % [(h + 11) % 12 + 1, int(dt["minute"]), "AM" if h < 12 else "PM"]
	if Experimental.is_on("clock24"):
		tm = "%02d:%02d" % [h, int(dt["minute"])]
	return bat + "      " + tm + "      Wi-Fi"

func _side(r: Control):
	r.add_child(UI.panel(Vector2(92, 300), Vector2(84, 290), 42, Color(0.07, 0.075, 0.09, 0.55)))
	var s = UI.button(Vector2(96, 312), Vector2(76, 76))
	UI.glyph(s, "search", 48, Color(1, 1, 1, 1), 3.5)
	s.connect("pressed", cards, "toggle_search")
	r.add_child(s)
	var m = UI.button(Vector2(96, 400), Vector2(76, 76))
	UI.glyph(m, "x" if cards.menu_open else "list", 46, Color(1, 1, 1, 1), 3.5)
	m.connect("pressed", cards, "toggle_menu")
	r.add_child(m)
	var st = UI.button(Vector2(100, 490), Vector2(68, 68), 20, Color(0.94, 0.52, 0.12, 1))
	UI.icon(st, "res://ui/v47/g_bag.png", 38)
	st.connect("pressed", self, "open_store")
	r.add_child(st)

func _pager(r: Control):
	var n = pages()
	var shown = int(min(n, 9))
	var y0 = 450.0 - (shown - 1) * 20.0
	for i in range(shown):
		var cur = (i == int(round(float(page) * (shown - 1) / max(1, n - 1))))
		var edge = i == 0 or i == shown - 1
		var d = UI.button(Vector2(1484, y0 + i * 40 - 18), Vector2(36, 36))
		if not edge:
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			d.connect("pressed", self, "set_page", [0 if i == 0 else n - 1])
		var dot = UI.panel(Vector2(11, 11), Vector2(14, 14), 7, Color(1, 1, 1, 1.0 if cur else 0.4))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.add_child(dot)
		r.add_child(d)

func set_page(p: int):
	var np = int(clamp(p, 0, pages() - 1))
	if np != page:
		page = np
		rebuild()

# ---- input ----
func on_input(ev):
	if ev is InputEventMouseMotion:
		mouse = ev.position
		return
	if not panel.is_shown() or not (ev is InputEventMouseButton) or not ev.pressed or open_folder != "" or cards.blocking():
		return
	if ev.button_index == BUTTON_WHEEL_DOWN:
		set_page(page + 1)
	elif ev.button_index == BUTTON_WHEEL_UP:
		set_page(page - 1)

func tick(d):
	drag.tick(d)
	_clock += d
	if _clock > 10.0:
		_clock = 0.0
		var l = panel.root.get_node_or_null("Status")
		if l != null:
			l.text = _status_text()
			panel.wake(0.3)

# ---- actions ----
func open_item(idx: int):
	if idx < 0 or idx >= view.size():
		return
	var it = view[idx]
	if it["kind"] == "folder":
		open_folder = it["fid"]
		page = 0
		rebuild()
		return
	if am.menu.allow_launch(it["name"], it["pkg"]):
		am._launch_unlocked(it["name"], it["pkg"])
		nav.launched()

func close_folder():
	open_folder = ""
	rebuild()

func open_store():
	main._on_Tab_pressed("store")
	nav.launched()
