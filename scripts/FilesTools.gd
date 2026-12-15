extends Reference

# Extra tools for the Files window: sort (name / size / newest), find (filter by name), new folder.
# Added to the header of the existing explorer. "fe" is FileExplorer.gd.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const OnScreenKeyboardS = preload("res://scripts/OnScreenKeyboard.gd")
const FilesActionsS = preload("res://scripts/FilesActions.gd")
const SORTS = [["name", "Sort: Name"], ["size", "Sort: Size"], ["newest", "Sort: Newest"], ["oldest", "Sort: Oldest"], ["smallest", "Sort: Smallest"]]
const V47_SORTS = 3   # v47 / v49 cycle through the first three; v50 picks from the View panel
# v50 View panel (V05 9 s): "Sort By" Newest, Oldest, Largest, Smallest; Name kept as OldUI-Go's default
const V50_SORTS = [[0, "Name"], [2, "Newest"], [3, "Oldest"], [1, "Largest"], [4, "Smallest"]]
const UIStyle = preload("res://scripts/UIStyle.gd")

var fe = null
var sort_idx = 0
var filter = ""
var sort_btn = null
var find_btn = null
var _overlay = null
var _mode = ""
var actions = null
var _rename_info = null

func attach(f):
	fe = f
	var header = fe.file_ui.get_node("Header")
	sort_btn = _btn("", "_cycle_sort", "res://ui/v47/g_sort.png")
	find_btn = _btn("", "_open_find", "res://ui/icons/icon_search.png")
	var nf = _btn("", "_open_new", "res://ui/v47/g_newfolder.png")
	for b in [sort_btn, find_btn, nf]:
		header.add_child(b)
	actions = FilesActionsS.new()
	actions.attach(fe, self)

func on_refreshed():
	if actions:
		actions.refreshed()

func start_rename(info):
	_mode = "rename"
	_rename_info = info
	_show_overlay("Rename \"" + str(info["name"]) + "\"", str(info["name"]))

func _btn(t, m, icon_path: String = "") -> Button:
	var b = Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.rect_min_size = Vector2(150 if icon_path == "" else 56, 48)
	if icon_path != "":
		b.icon = load(icon_path)
		b.expand_icon = true
	b.connect("pressed", self, m)
	return b

func sort_mode() -> String:
	return SORTS[sort_idx][0]

func _cycle_sort():
	if UIStyle.is_v50():
		_open_view()
		return
	sort_idx = (sort_idx + 1) % V47_SORTS
	fe._refresh_directory()
	fe._show_feedback(SORTS[sort_idx][1].replace("Sort: ", "Sorted by "))

func _open_find():
	_mode = "find"
	_show_overlay("Find in this folder", filter)

func _open_new():
	_mode = "new"
	_show_overlay("Name for the new folder", "")

func _show_overlay(title: String, start: String):
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Panel.new()
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.add_stylebox_override("panel", UIKit.flat(Color(0.08, 0.08, 0.08, 1), 0))
	var t = UIKit.label(title, "f_small", Color(0.75, 0.77, 0.8, 1))
	t.rect_position = Vector2(30, 14)
	t.rect_size = Vector2(900, 34)
	_overlay.add_child(t)
	var v = UIKit.label(start + "|", "f_body", Color(1, 1, 1, 1))
	v.rect_position = Vector2(30, 52)
	v.rect_size = Vector2(900, 52)
	_overlay.add_child(v)
	var kb = OnScreenKeyboardS.new()
	kb.rect_position = Vector2(30, 120)
	kb.build(900)
	kb.set_text(start)
	kb.connect("text_changed", self, "_typed", [v])
	kb.connect("done", self, "_done", [kb])
	_overlay.add_child(kb)
	fe.file_ui.add_child(_overlay)

func _typed(txt, lab):
	lab.text = txt + "|"

func _done(kb):
	var txt = kb.text.strip_edges()
	_overlay.queue_free()
	if _mode == "find":
		filter = txt
		find_btn.self_modulate = UIKit.blue() if txt != "" else Color(1, 1, 1, 1)
		fe._refresh_directory()
	elif _mode == "rename" and txt != "" and _rename_info != null:
		actions.rename_item(_rename_info, txt)
		_rename_info = null
	elif _mode == "new" and txt != "":
		if txt.find("/") >= 0 or txt.find("\\") >= 0 or txt == "." or txt == "..":
			fe._show_feedback("That name can't be used for a folder")
			return
		var d = Directory.new()
		if d.open(fe.current_path) != OK:
			fe._show_feedback("Can't open this folder")
			return
		if d.dir_exists(txt) or d.file_exists(txt):
			fe._show_feedback("\"" + txt + "\" already exists")
			return
		var err = d.make_dir(txt)
		fe._show_feedback("Folder created" if err == OK else "Couldn't create the folder (error " + str(err) + ")")
		fe._refresh_directory()

func _main():
	var n = fe.get_parent()
	return n if n and n.get("windows") else null

func _hide():
	var m = _main()
	if m:
		m.windows.minimize("files")

func _close():
	var m = _main()
	if m:
		m.windows.close_window("files")


# ---------------- v50 View panel: slides in from the right, the rest of the window dims ----------------
func _open_view():
	var host = fe.file_ui
	var old = host.get_node_or_null("V50View")
	if old:
		old.queue_free()
		return
	var dim = Panel.new()
	dim.name = "V50View"
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_stylebox_override("panel", UIKit.flat(Color(0, 0, 0, 0.45), 0))
	dim.connect("gui_input", self, "_view_dim_input", [dim])
	var pan = Panel.new()
	pan.name = "Side"
	pan.anchor_left = 1.0
	pan.anchor_right = 1.0
	pan.anchor_bottom = 1.0
	pan.margin_left = -380
	pan.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb = UIKit.flat(OTheme.c("pane"), OTheme.rad(26))
	sb.corner_radius_top_left = 0
	sb.corner_radius_bottom_left = 0
	pan.add_stylebox_override("panel", sb)
	dim.add_child(pan)
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 26
	vb.margin_right = -22
	vb.margin_top = 22
	vb.add_constant_override("separation", 6)
	pan.add_child(vb)
	var t = UIKit.label("View", "f_label", OTheme.c("text"))
	t.rect_min_size = Vector2(0, 52)
	vb.add_child(t)
	var st = UIKit.label("Sort By", "f_small", OTheme.c("text_dim"))
	st.rect_min_size = Vector2(0, 40)
	vb.add_child(st)
	for o in V50_SORTS:
		var r = UIKit.row(o[1], "", true)
		if o[0] == sort_idx:
			UIKit.add_check(r)
		r.connect("pressed", self, "_pick_view_sort", [o[0], dim])
		vb.add_child(r)
	host.add_child(dim)
	pan.rect_position.x += 380
	var tw = Tween.new()
	dim.add_child(tw)
	tw.interpolate_property(pan, "rect_position:x", pan.rect_position.x, pan.rect_position.x - 380, 0.18, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.start()

func _view_dim_input(ev, dim):
	if ev is InputEventMouseButton and ev.pressed and is_instance_valid(dim):
		var side = dim.get_node("Side")
		if not side.get_global_rect().has_point(ev.global_position):
			dim.queue_free()

func _pick_view_sort(i: int, dim):
	sort_idx = i
	if is_instance_valid(dim):
		dim.queue_free()
	fe._refresh_directory()
	fe._show_feedback(SORTS[sort_idx][1].replace("Sort: ", "Sorted by "))
