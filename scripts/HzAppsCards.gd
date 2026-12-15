extends Reference
# Horizon OS 2.10 beta: the cards on the Apps page: the Menu (All / Horizon+ / Hidden / Unknown Sources / Downloads), the search
# line, the popup you get by holding an app or a folder, and renaming a folder with the keyboard.

const UI = preload("res://scripts/HzUI.gd")
const KbS = preload("res://scripts/OnScreenKeyboard.gd")
const CATS = [["all", "All"], ["horizon", "Horizon+"], ["hidden", "Hidden"], ["unknown", "Unknown Sources"], ["downloads", "Downloads"]]

var ap = null
var menu_open = false
var searching = false
var popup = null          # {"kind": "app"|"folder", "idx": n, "sub": bool}
var renaming = ""
var _kb = null
var _unin = ""

func setup(a):
	ap = a

func blocking() -> bool:
	return menu_open or searching or popup != null or renaming != ""

func reset():
	menu_open = false
	searching = false
	popup = null
	renaming = ""
	_unin = ""
	_drop_kb()

func _drop_kb():
	if _kb != null and is_instance_valid(_kb):
		_kb.get_parent().remove_child(_kb)
		_kb.queue_free()
	_kb = null

func _kb_for(text: String, method: String):
	_drop_kb()
	_kb = KbS.new()
	_kb.build(600)
	_kb.text = text
	_kb.connect("text_changed", self, method)
	_kb.connect("done", self, "_kb_done")
	ap.node.add_child(_kb)

# ---- Menu ----
func toggle_menu():
	var was = menu_open
	reset()
	menu_open = not was
	ap.rebuild()

func pick_cat(id: String):
	ap.category = id
	ap.page = 0
	ap.open_folder = ""
	reset()
	ap.rebuild()

# ---- search ----
func toggle_search():
	var was = searching
	reset()
	ap.open_folder = ""
	if was:
		ap.search = ""
	else:
		searching = true
		_kb_for(ap.search, "_search_changed")
	ap.rebuild()

func _search_changed(t: String):
	ap.search = t
	ap.page = 0
	ap.rebuild()

func _kb_done():
	if renaming != "":
		renaming = ""
		_drop_kb()
		ap.rebuild()
	elif searching:
		_drop_kb()

# ---- popups ----
func hold_menu(idx: int):
	if idx >= ap.view.size():
		return
	reset()
	popup = {"kind": ap.view[idx]["kind"], "idx": idx, "sub": false}
	ap.rebuild()

func close_popup():
	popup = null
	_unin = ""
	ap.rebuild()

func rename_folder(fid: String):
	if not ap.fo.folders.has(fid):
		return
	reset()
	renaming = fid
	_kb_for(str(ap.fo.folders[fid]["name"]), "_rename_changed")
	ap.rebuild()

func _rename_changed(t: String):
	if renaming != "" and ap.fo.folders.has(renaming):
		ap.fo.folders[renaming]["name"] = t if t != "" else "Folder"
		ap.fo.save()
		ap.rebuild()

func delete_folder(fid: String):
	var apps = ap.fo.folders[fid]["apps"].duplicate()
	for p in apps:
		ap.fo.remove_from(fid, p)
	if ap.open_folder == fid:
		ap.open_folder = ""
	popup = null
	ap.rebuild()

# ---- drawing ----
func draw(r: Control, grid: Control):
	if menu_open:
		grid.modulate = Color(1, 1, 1, 0.3)
		_draw_menu(r)
	if searching:
		_draw_search(r, grid)
	if popup != null:
		grid.modulate = Color(1, 1, 1, 0.3)
		if popup["kind"] == "folder":
			_draw_folder_popup(r)
		elif popup["sub"]:
			_draw_sub(r)
		else:
			_draw_app_popup(r)

func _card(r: Control, pos: Vector2, size: Vector2, title: String, closer: String) -> Panel:
	var p = UI.panel(pos, size, 34)
	var t = UI.label(title, "f_name", Color(1, 1, 1, 1))
	t.rect_position = Vector2(34, 26)
	t.clip_text = true
	t.rect_size = Vector2(size.x - 110, 50)
	p.add_child(t)
	var x = UI.close_button(Vector2(size.x - 84, 18), 60)
	x.connect("pressed", self, closer)
	p.add_child(x)
	r.add_child(p)
	return p

func _row(p: Control, y: float, text: String, method: String, args: Array = [], on: bool = true, w: float = 330.0) -> Button:
	var b = UI.button(Vector2(18, y), Vector2(w, 66), 33, Color(0, 0, 0, 0))
	var l = UI.label(text, "f_body", Color(1, 1, 1, 1 if on else 0.4))
	l.rect_position = Vector2(28, 0)
	l.rect_size = Vector2(w - 40, 66)
	l.valign = Label.VALIGN_CENTER
	l.clip_text = true
	b.add_child(l)
	if on:
		b.connect("pressed", self, method, args)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(b)
	return b

func _draw_menu(r: Control):
	var p = _card(r, Vector2(210, 250), Vector2(420, 560), "Menu", "toggle_menu")
	for i in range(CATS.size()):
		var sel = ap.category == CATS[i][0]
		var b = UI.button(Vector2(20, 100 + i * 88), Vector2(380, 74), 37, Color(1, 1, 1, 1) if sel else Color(0, 0, 0, 0))
		var l = UI.label(CATS[i][1], "f_body", Color(0.08, 0.08, 0.1, 1) if sel else Color(1, 1, 1, 1))
		l.rect_position = Vector2(34, 0)
		l.rect_size = Vector2(330, 74)
		l.valign = Label.VALIGN_CENTER
		b.add_child(l)
		b.connect("pressed", self, "pick_cat", [CATS[i][0]])
		p.add_child(b)

func _draw_search(r: Control, grid: Control):
	var x = UI.close_button(Vector2(300, 50), 72)
	x.connect("pressed", self, "toggle_search")
	r.add_child(x)
	var pill = UI.panel(Vector2(390, 50), Vector2(820, 72), 36, Color(1, 1, 1, 0.96))
	var shown = ap.search if ap.search != "" else "Search apps"
	var l = UI.label(shown, "f_body", Color(0.1, 0.1, 0.12, 1) if ap.search != "" else Color(0.4, 0.4, 0.45, 1))
	l.rect_position = Vector2(34, 0)
	l.rect_size = Vector2(680, 72)
	l.valign = Label.VALIGN_CENTER
	l.clip_text = true
	pill.add_child(l)
	var mic = Control.new()
	mic.rect_size = Vector2(72, 72)
	mic.rect_position = Vector2(740, 0)
	UI.glyph(mic, "mic", 44, Color(0.15, 0.15, 0.18, 1), 3.0)
	pill.add_child(mic)
	r.add_child(pill)
	if ap.search == "":
		grid.visible = false
		var g = Control.new()
		g.rect_position = Vector2(740, 290)
		r.add_child(g)
		UI.glyph(g, "search", 130, Color(1, 1, 1, 0.55), 6.0, false)
		var t1 = UI.label("Search your apps.", "f_name", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
		t1.rect_position = Vector2(-300, 150)
		t1.rect_size = Vector2(730, 50)
		g.add_child(t1)
		var t2 = UI.label("You don't have any recent searches to show here.", "f_small", Color(1, 1, 1, 0.7), Label.ALIGN_CENTER)
		t2.rect_position = Vector2(-300, 205)
		t2.rect_size = Vector2(730, 40)
		g.add_child(t2)

func _tile_center(idx: int) -> Vector2:
	var c = ap._cell(idx - ap.page * ap.PER) if ap.open_folder == "" else ap._cell(idx)
	return c

func _popup_pos(size: Vector2) -> Vector2:
	var c = _tile_center(int(popup["idx"]))
	return Vector2(clamp(c.x + 60, 220, ap.VW - size.x - 80), clamp(c.y - 80, 70, ap.VH - size.y - 40))

func _draw_app_popup(r: Control):
	var it = ap.view[int(popup["idx"])]
	var pkg = str(it["pkg"])
	var own = pkg.begins_with("oldui:")
	var rec = it["app"]
	var is_sys = str(rec.get("role", "")) == "system"
	var locked = am_locked(pkg)
	var size = Vector2(420, 100 + 6 * 70)
	var p = _card(r, _popup_pos(size), size, str(it["name"]), "close_popup")
	var y = 96.0
	_row(p, y, "Remove lock" if locked else "Lock", "do_lock", [pkg], not own, 380)
	_row(p, y + 70, "Unhide" if ap.fo.is_hidden(pkg) else "Hide", "do_hide", [pkg], true, 380)
	_row(p, y + 140, "Add to folder", "open_sub", [], true, 380)
	_row(p, y + 210, "Settings", "do_perms", [pkg], not own, 380)
	_row(p, y + 280, "See details", "do_details", [pkg], true, 380)
	_row(p, y + 350, "Tap again to remove" if _unin == pkg else "Remove from Library", "do_remove", [pkg], not own and not is_sys, 380)

func _draw_folder_popup(r: Control):
	var it = ap.view[int(popup["idx"])]
	var size = Vector2(420, 250)
	var p = _card(r, _popup_pos(size), size, str(it["name"]), "close_popup")
	_row(p, 96, "Rename", "popup_rename", [it["fid"]], true, 380)
	_row(p, 166, "Delete folder", "delete_folder", [it["fid"]], true, 380)

func popup_rename(fid: String):
	popup = null
	rename_folder(fid)

func _draw_sub(r: Control):
	var fids = ap.fo.folders.keys()
	var size = Vector2(420, 100 + (fids.size() + 1) * 70)
	var p = _card(r, _popup_pos(size), size, "Add to folder", "close_popup")
	var y = 96.0
	var pkg = str(ap.view[int(popup["idx"])]["pkg"])
	for fid in fids:
		_row(p, y, str(ap.fo.folders[fid]["name"]), "do_add", [pkg, fid], true, 380)
		y += 70
	_row(p, y, "New folder", "do_add", [pkg, ""], true, 380)

# ---- app actions ----
func am_locked(pkg: String) -> bool:
	return ap.am.locks.is_locked(pkg)

func open_sub():
	popup["sub"] = true
	ap.rebuild()

func do_add(pkg: String, fid: String):
	if fid == "":
		ap.fo.new_folder_with(pkg)
	else:
		ap.fo.add_to(fid, pkg)
	popup = null
	ap.rebuild()

func do_hide(pkg: String):
	ap.fo.set_hidden(pkg, not ap.fo.is_hidden(pkg))
	popup = null
	ap.rebuild()

func _need_launcher():
	ap.main._on_Tab_pressed("apps")

func do_lock(pkg: String):
	var nm = str(ap.by_pkg[pkg]["name"])
	if am_locked(pkg) or not ap.am.locks.has_pin():
		_need_launcher()
		ap.nav.launched()
	ap.am.menu.on_lock(nm, pkg)
	popup = null
	if ap.panel.is_shown():
		ap.rebuild()

func do_perms(pkg: String):
	ap.am.emit_signal("app_permissions_requested", pkg, str(ap.by_pkg[pkg]["name"]))
	ap.nav.launched()

func do_details(pkg: String):
	var nm = str(ap.by_pkg[pkg]["name"])
	if pkg.begins_with("oldui:"):
		_need_launcher()
	ap.am.menu.on_details(nm, pkg)
	ap.nav.launched()

func do_remove(pkg: String):
	if _unin != pkg:
		_unin = pkg
		ap.rebuild()
		return
	_unin = ""
	_need_launcher()
	ap.am.menu.uninstall_confirmed(str(ap.by_pkg[pkg]["name"]), pkg)
	ap.nav.launched()
