extends Spatial

# Gallery: browse pictures on the headset (Pictures, Camera roll, Screenshots, Downloads).
# Real: reads image files with Godot's own loader (png/jpg/webp/bmp/tga). No videos, no cloud, no sharing.
# Own 3D window (registered with the WindowManager as "gallery").

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

const VW = 1024
const VH = 768
const COLS = 4
const ROWS = 2   # v47 Camera / Sharing panel: two rows of recent pictures under the big buttons
const THUMB = Vector2(224, 168)
const IMG_EXT = ["png", "jpg", "jpeg", "webp", "bmp", "tga"]
const VID_EXT = ["mp4", "mkv", "webm", "mov", "3gp", "ogv", "m4v"]
const VIDEO_MIME = {"mp4": "video/mp4", "mkv": "video/x-matroska", "webm": "video/webm", "ogv": "video/ogg", "mov": "video/quicktime", "m4v": "video/x-m4v", "3gp": "video/3gpp"}
const CameraPanelS = preload("res://scripts/CameraPanel.gd")
const MAX_BYTES = 20 * 1024 * 1024
const MAX_SIDE = 2048

var main = null
var vp = null
var ui = null
var panel_mesh = null
var body = null

var sources = []       # [label, path]
var src_idx = 0
var files = []         # [{path, name, size, mtime}]
var page = 0
var thumbs = {}        # path -> ImageTexture or "bad"
var queue = []
var cells = {}         # path -> TextureRect

var bg = null
var camera_panel = null
var title_lbl = null
var chips = null
var grid = null
var empty_lbl = null
var page_lbl = null
var btn_prev = null
var btn_next = null
var viewer = null
var viewer_tex = null
var viewer_name = null
var viewer_info = null
var viewer_idx = -1

func setup(m):
	main = m
	name = "GalleryWindow"
	visible = false
	if OS.get_name() == "Android":
		sources = [["Pictures", "/sdcard/Pictures"], ["Videos", "/sdcard/Movies"], ["Camera roll", "/sdcard/DCIM"], ["Headset shots", "/sdcard/Oculus/Screenshots"], ["Downloads", "/sdcard/Download"]]
	else:
		sources = [["Test pictures", "user://gallery"]]
	_build()

func _build():
	vp = Viewport.new()
	vp.name = "GalleryViewport"
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp)
	ui = Control.new()
	ui.anchor_right = 1.0
	ui.anchor_bottom = 1.0
	ui.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(ui)

	bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bg)

	title_lbl = UIKit.label("Camera", "f_label", OTheme.c("text"))
	title_lbl.rect_position = Vector2(VW / 2 - 150, 18)
	title_lbl.rect_size = Vector2(300, 50)
	title_lbl.align = Label.ALIGN_CENTER
	title_lbl.valign = Label.VALIGN_CENTER
	ui.add_child(title_lbl)

	var rf = Button.new()
	rf.name = "Refresh"
	rf.text = "Refresh"
	rf.rect_position = Vector2(VW - 160, 16)
	rf.rect_size = Vector2(130, 52)
	rf.focus_mode = Control.FOCUS_NONE
	rf.connect("pressed", self, "_refresh")
	ui.add_child(rf)
	sort_btn = Button.new()
	sort_btn.name = "Sort"
	sort_btn.text = SORTS[0][1]
	sort_btn.rect_position = Vector2(VW - 320, 16)
	sort_btn.rect_size = Vector2(150, 52)
	sort_btn.focus_mode = Control.FOCUS_NONE
	sort_btn.connect("pressed", self, "_cycle_sort")
	ui.add_child(sort_btn)

	camera_panel = CameraPanelS.new()
	camera_panel.build(self, ui)

	chips = HBoxContainer.new()
	chips.rect_position = Vector2(30, 190)
	chips.rect_size = Vector2(VW - 60, 52)
	chips.add_constant_override("separation", 12)
	ui.add_child(chips)

	var recent = UIKit.label("Recent", "f_label", OTheme.c("text"))
	recent.rect_position = Vector2(30, 252)
	recent.rect_size = Vector2(300, 34)
	ui.add_child(recent)

	grid = GridContainer.new()
	grid.columns = COLS
	grid.rect_position = Vector2(30, 292)
	grid.add_constant_override("hseparation", 12)
	grid.add_constant_override("vseparation", 12)
	ui.add_child(grid)

	empty_lbl = UIKit.label("", "f_body", OTheme.c("text_dim"))
	empty_lbl.rect_position = Vector2(40, 300)
	empty_lbl.rect_size = Vector2(VW - 80, 120)
	empty_lbl.autowrap = true
	empty_lbl.align = Label.ALIGN_CENTER
	ui.add_child(empty_lbl)

	var nav = HBoxContainer.new()
	nav.rect_position = Vector2(30, VH - 76)
	nav.rect_size = Vector2(VW - 60, 52)
	nav.alignment = BoxContainer.ALIGN_CENTER
	nav.add_constant_override("separation", 20)
	ui.add_child(nav)
	btn_prev = _nav_btn("<", "_prev_page")
	page_lbl = UIKit.label("", "f_body", OTheme.c("text"))
	page_lbl.rect_min_size = Vector2(240, 52)
	page_lbl.align = Label.ALIGN_CENTER
	page_lbl.valign = Label.VALIGN_CENTER
	btn_next = _nav_btn(">", "_next_page")
	nav.add_child(btn_prev)
	nav.add_child(page_lbl)
	nav.add_child(btn_next)

	_build_viewer()

	# the 3D panel (same pattern as the Files window)
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = Vector2(1.6, 1.2)
	panel_mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	panel_mesh.material_override = mat
	panel_mesh.translation = Vector3(0, 1.55, -1)
	add_child(panel_mesh)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	panel_mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = panel_mesh
	var cs = CollisionShape.new()
	cs.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(0.8, 0.6, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	apply_theme()

func _icon_in(btn, path):
	# icon as a child so only the glyph is tinted by the theme, not the button background
	var ic = UIKit.icon(path, 26)
	ic.name = "Glyph"
	ic.anchor_left = 0.5
	ic.anchor_right = 0.5
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = -13
	ic.margin_right = 13
	ic.margin_top = -13
	ic.margin_bottom = 13
	btn.add_child(ic)

func _nav_btn(txt, method):
	var b = Button.new()
	b.text = txt
	b.rect_min_size = Vector2(76, 52)
	b.connect("pressed", self, method)
	return b

func _build_viewer():
	viewer = Panel.new()
	viewer.anchor_right = 1.0
	viewer.anchor_bottom = 1.0
	viewer.visible = false
	ui.add_child(viewer)
	viewer_tex = TextureRect.new()
	viewer_tex.rect_position = Vector2(20, 80)
	viewer_tex.rect_size = Vector2(VW - 40, VH - 170)
	viewer_tex.expand = true
	viewer_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	viewer_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(viewer_tex)
	viewer_name = UIKit.label("", "f_body", OTheme.c("text"))
	viewer_name.rect_position = Vector2(100, 22)
	viewer_name.rect_size = Vector2(VW - 200, 40)
	viewer_name.clip_text = true
	viewer.add_child(viewer_name)
	viewer_info = UIKit.label("", "f_small", OTheme.c("text_dim"))
	viewer_info.rect_position = Vector2(30, VH - 76)
	viewer_info.rect_size = Vector2(VW - 60, 26)
	viewer_info.align = Label.ALIGN_CENTER
	viewer.add_child(viewer_info)
	var back = Button.new()
	back.name = "ViewerBack"
	back.rect_position = Vector2(20, 14)
	back.rect_size = Vector2(64, 52)
	_icon_in(back, "res://ui/icons/icon_back.png")
	back.connect("pressed", self, "close_viewer")
	viewer.add_child(back)
	var prev = Button.new()
	prev.name = "ViewerPrev"
	prev.text = "<"
	prev.rect_position = Vector2(VW / 2 - 130, VH - 48)
	prev.rect_size = Vector2(90, 40)
	prev.connect("pressed", self, "_viewer_step", [-1])
	viewer.add_child(prev)
	var nxt = Button.new()
	nxt.name = "ViewerNext"
	nxt.text = ">"
	nxt.rect_position = Vector2(VW / 2 + 40, VH - 48)
	nxt.rect_size = Vector2(90, 40)
	nxt.connect("pressed", self, "_viewer_step", [1])
	viewer.add_child(nxt)
	var sl = Button.new()
	sl.name = "ViewerSlide"
	sl.text = "Slideshow"
	sl.rect_position = Vector2(VW / 2 + 150, VH - 48)
	sl.rect_size = Vector2(150, 40)
	sl.focus_mode = Control.FOCUS_NONE
	sl.connect("pressed", self, "_toggle_slideshow")
	viewer.add_child(sl)
	var spd = Button.new()
	spd.name = "ViewerSpeed"
	spd.text = "5s"
	spd.rect_position = Vector2(VW / 2 + 310, VH - 48)
	spd.rect_size = Vector2(70, 40)
	spd.focus_mode = Control.FOCUS_NONE
	spd.connect("pressed", self, "_cycle_slide_speed")
	viewer.add_child(spd)
	var dl = Button.new()
	dl.name = "ViewerDelete"
	dl.text = "Delete"
	dl.rect_position = Vector2(VW - 190, 14)
	dl.rect_size = Vector2(170, 52)
	dl.focus_mode = Control.FOCUS_NONE
	dl.connect("pressed", self, "_delete_pressed")
	viewer.add_child(dl)
	_build_confirm()
	slide_timer = Timer.new()
	slide_timer.wait_time = SLIDE_SECS[slide_idx]
	slide_timer.connect("timeout", self, "_viewer_step", [1])
	add_child(slide_timer)

var slide_timer = null
var sort_btn = null
var sort_idx = 0
var slide_idx = 1
var confirm = null
var confirm_lbl = null
const SORTS = [["newest", "Sort: Newest"], ["oldest", "Sort: Oldest"], ["name", "Sort: Name"], ["size", "Sort: Size"]]
const SLIDE_SECS = [3.0, 5.0, 10.0]

func _cycle_sort():
	sort_idx = (sort_idx + 1) % SORTS.size()
	sort_btn.text = SORTS[sort_idx][1]
	page = 0
	_scan()

func _sort_files():
	match SORTS[sort_idx][0]:
		"newest":
			files.sort_custom(self, "_newest_first")
		"oldest":
			files.sort_custom(self, "_oldest_first")
		"name":
			files.sort_custom(self, "_by_name")
		"size":
			files.sort_custom(self, "_by_size")

func _oldest_first(a, b):
	return a["mtime"] < b["mtime"]

func _by_name(a, b):
	return a["name"].to_lower() < b["name"].to_lower()

func _by_size(a, b):
	return a["size"] > b["size"]

func _cycle_slide_speed():
	slide_idx = (slide_idx + 1) % SLIDE_SECS.size()
	slide_timer.wait_time = SLIDE_SECS[slide_idx]
	viewer.get_node("ViewerSpeed").text = "%ds" % int(SLIDE_SECS[slide_idx])
	if not slide_timer.is_stopped():
		slide_timer.start()

func _toggle_slideshow():
	var sl = viewer.get_node("ViewerSlide")
	if slide_timer.is_stopped():
		slide_timer.start()
		sl.text = "Stop"
	else:
		slide_timer.stop()
		sl.text = "Slideshow"

# a real confirm dialog (this can't be undone)
func _build_confirm():
	confirm = Control.new()
	confirm.anchor_right = 1.0
	confirm.anchor_bottom = 1.0
	confirm.visible = false
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	confirm.add_child(dim)
	var box = Panel.new()
	box.add_stylebox_override("panel", UIKit.dialog_style())
	box.rect_position = Vector2(VW / 2 - 330, VH / 2 - 150)
	box.rect_size = Vector2(660, 300)
	confirm.add_child(box)
	confirm_lbl = UIKit.label("", "f_body", Color(1, 1, 1, 1))
	confirm_lbl.rect_position = Vector2(30, 28)
	confirm_lbl.rect_size = Vector2(600, 120)
	confirm_lbl.autowrap = true
	box.add_child(confirm_lbl)
	var yes = Button.new()
	yes.text = "Delete"
	yes.rect_position = Vector2(40, 200)
	yes.rect_size = Vector2(270, 64)
	UIKit.dialog_button(yes, false, true)
	yes.connect("pressed", self, "_do_delete")
	box.add_child(yes)
	var no = Button.new()
	no.text = "Keep it"
	no.rect_position = Vector2(350, 200)
	no.rect_size = Vector2(270, 64)
	UIKit.dialog_button(no, true)
	no.connect("pressed", self, "_cancel_delete")
	box.add_child(no)
	viewer.add_child(confirm)

func _delete_pressed():
	if viewer_idx < 0 or viewer_idx >= files.size():
		return
	if slide_timer and not slide_timer.is_stopped():
		_toggle_slideshow()
	confirm_lbl.text = "Delete \"" + files[viewer_idx]["name"] + "\"?\nThe picture file is removed from the headset and can't be brought back."
	confirm.visible = true

func _cancel_delete():
	confirm.visible = false

func _do_delete():
	confirm.visible = false
	if viewer_idx < 0 or viewer_idx >= files.size():
		return
	var info = files[viewer_idx]
	var err = Directory.new().remove(info["path"])
	if err != OK:
		viewer_info.text = "Couldn't delete this picture (error " + str(err) + ")"
		return
	files.remove(viewer_idx)
	thumbs.erase(info["path"])
	_show_page()
	if files.empty():
		close_viewer()
	else:
		open_viewer(min(viewer_idx, files.size() - 1))

func _refresh():
	if OS.get_name() == "Android" and main and main.envm and not main.envm.storage_readable():
		main.envm.request_storage(true)
	_scan()

# ---------- show / hide ----------
func open_window():
	visible = true
	_scan()

func hide_window():
	if main and main.windows:
		main.windows.minimize("gallery")

func close_window():
	if main and main.windows and main.windows.open.get("launcher", false) == false and main.windows.open_count() <= 1:
		main._on_Tab_pressed("apps")   # last window closed: bring the launcher back
	elif main and main.windows:
		main.windows.close_window("gallery")
	elif main:
		main._on_Tab_pressed("apps")

func close_viewer():
	if slide_timer and not slide_timer.is_stopped():
		_toggle_slideshow()
	if confirm:
		confirm.visible = false
	viewer.visible = false
	viewer_tex.texture = null
	viewer_idx = -1

func on_hide():
	close_viewer()
	visible = false

# ---------- sources ----------
func _build_chips():
	for c in chips.get_children():
		chips.remove_child(c)
		c.queue_free()
	for i in range(sources.size()):
		# the big buttons of the v47 Camera panel: one per picture folder, the open one blue
		var b = Button.new()
		b.text = sources[i][0]
		b.align = Button.ALIGN_LEFT
		b.rect_min_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_font_override("font", UIKit.font("f_small"))
		var on = (i == src_idx)
		UIKit.style_button(b, UIKit.blue() if on else UIKit.card(), UIKit.blue() if on else UIKit.card_hover(), UIKit.card_pressed(), 14)
		for k in ["normal", "hover", "pressed"]:
			var sbx = b.get_stylebox(k)
			if sbx is StyleBoxFlat:
				sbx.content_margin_left = 20
				sbx.content_margin_top = 10
		var fc = Color(1, 1, 1, 1) if on else OTheme.c("text")
		b.add_color_override("font_color", fc)
		b.add_color_override("font_color_hover", fc)
		b.add_color_override("font_color_pressed", fc)
		b.connect("pressed", self, "_pick_source", [i])
		chips.add_child(b)

func _pick_source(i):
	src_idx = i
	page = 0
	_scan()

func _scan():
	_build_chips()
	files = []
	_collect(sources[src_idx][1], 0)
	_sort_files()
	_show_page()

func _newest_first(a, b):
	return a["mtime"] > b["mtime"]

func _collect(path: String, depth: int):
	var d = Directory.new()
	if d.open(path) != OK:
		return
	d.list_dir_begin(true, true)
	var n = d.get_next()
	while n != "":
		var full = path.plus_file(n)
		if d.current_is_dir():
			if depth < 2 and files.size() < 400:
				_collect(full, depth + 1)
		elif n.get_extension().to_lower() in IMG_EXT or n.get_extension().to_lower() in VID_EXT:
			files.append({"path": full, "name": n, "size": _file_size(full), "mtime": File.new().get_modified_time(full), "video": n.get_extension().to_lower() in VID_EXT})
		n = d.get_next()
	d.list_dir_end()

func page_count() -> int:
	return int(max(1, ceil(float(files.size()) / float(COLS * ROWS))))

func _show_page():
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	cells.clear()
	queue.clear()
	var total = page_count()
	page = int(clamp(page, 0, total - 1))
	var start = page * COLS * ROWS
	for i in range(start, int(min(files.size(), start + COLS * ROWS))):
		grid.add_child(_make_cell(i))
	empty_lbl.visible = files.empty()
	if files.empty():
		var p = sources[src_idx][1]
		if OS.get_name() != "Android":
			empty_lbl.text = "No pictures here.\nPC preview: put .png or .jpg files in the app's user folder under 'gallery'."
		elif main and main.envm and not main.envm.storage_readable():
			empty_lbl.text = "Horizon Classic can't read the headset's storage yet.\nAccept the permission prompt (or run: adb shell pm grant " + main.envm.PKG + " android.permission.WRITE_EXTERNAL_STORAGE), then tap Refresh."
		else:
			empty_lbl.text = "No pictures found in " + p + ".\nPhotos and screenshots you copy there will show up here."
	page_lbl.text = "Page " + str(page + 1) + " of " + str(total) + "   (" + str(files.size()) + ")"
	btn_prev.disabled = page <= 0
	btn_next.disabled = page >= total - 1

func _make_cell(i):
	var info = files[i]
	var b = Button.new()
	b.rect_min_size = THUMB
	b.rect_clip_content = true
	UIKit.style_button(b, UIKit.card(), UIKit.card_hover(), UIKit.card_pressed(), 14)
	b.connect("pressed", self, "open_viewer", [i])
	var t = TextureRect.new()
	t.rect_position = Vector2.ZERO
	t.rect_size = THUMB
	t.expand = true
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(t)
	var shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.rect_position = Vector2(0, THUMB.y - 34)
	shade.rect_size = Vector2(THUMB.x, 34)
	b.add_child(shade)
	var cap = UIKit.label(info["name"], "f_tiny", Color(1, 1, 1, 1))
	cap.rect_position = Vector2(10, THUMB.y - 30)
	cap.rect_size = Vector2(THUMB.x - 20, 24)
	cap.clip_text = true
	b.add_child(cap)
	if OTheme.UIStyle.is_v50():
		# v50 Camera recents (V07 1 s): a blue rounded outline around the hovered picture
		var ring = Panel.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.rect_size = THUMB
		var rs = UIKit.flat(Color(0, 0, 0, 0), 14)
		rs.draw_center = false
		rs.set_border_width_all(4)
		rs.border_color = Color(0.16, 0.5, 1.0, 1)
		ring.add_stylebox_override("panel", rs)
		ring.visible = false
		b.add_child(ring)
		b.connect("mouse_entered", ring, "set_visible", [true])
		b.connect("mouse_exited", ring, "set_visible", [false])
	cells[info["path"]] = t
	if info.get("video", false):
		var pl = UIKit.label("VIDEO", "f_small", Color(1, 1, 1, 0.9))
		pl.rect_position = Vector2(0, 52)
		pl.rect_size = Vector2(THUMB.x, 40)
		pl.align = Label.ALIGN_CENTER
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pl)
		return b
	if thumbs.has(info["path"]):
		_set_thumb(t, thumbs[info["path"]])
	else:
		queue.append(info["path"])
	return b

func _set_thumb(t, tex):
	if typeof(tex) == TYPE_STRING:
		t.texture = null
	else:
		t.texture = tex

func _prev_page():
	page -= 1
	_show_page()

func _next_page():
	page += 1
	_show_page()

# thumbnails: one per frame so the headset never hitches
func _process(_d):
	if not visible or queue.empty():
		return
	var path = queue.pop_front()
	if not cells.has(path):
		return
	var tex = _load_texture(path, int(THUMB.x), int(THUMB.y), true)
	thumbs[path] = tex if tex != null else "bad"
	_set_thumb(cells[path], thumbs[path])

func _file_size(path) -> int:
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return 0
	var n = f.get_len()
	f.close()
	return n

# Loads an image and fits it into max_w x max_h (cover=true crops to fill). Returns null if unreadable / too big.
func _load_texture(path, max_w, max_h, cover):
	if _file_size(path) > MAX_BYTES:
		return null
	var img = Image.new()
	if img.load(path) != OK:
		return null
	var w = img.get_width()
	var h = img.get_height()
	if w <= 0 or h <= 0:
		return null
	var s
	if cover:
		s = max(float(max_w) / w, float(max_h) / h)
	else:
		s = min(1.0, min(float(max_w) / w, float(max_h) / h))
	if s < 1.0:
		img.resize(int(max(1, w * s)), int(max(1, h * s)), Image.INTERPOLATE_BILINEAR)
	if cover:
		var cw = img.get_width()
		var ch = img.get_height()
		var rw = int(min(cw, max_w))
		var rh = int(min(ch, max_h))
		var cropped = Image.new()
		cropped.create(rw, rh, false, img.get_format())
		cropped.blit_rect(img, Rect2((cw - rw) / 2, (ch - rh) / 2, rw, rh), Vector2.ZERO)
		img = cropped
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	return tex

# ---------- viewer ----------
func open_viewer(i):
	if i < 0 or i >= files.size():
		return
	var info = files[i]
	if info.get("video", false):
		_open_video(info)
		return
	viewer_idx = i
	var tex = _load_texture(info["path"], MAX_SIDE, MAX_SIDE, false)
	viewer.visible = true
	viewer_name.text = info["name"]
	if tex == null:
		viewer_tex.texture = null
		viewer_info.text = "Can't open this picture (too big or not a supported format)"
	else:
		viewer_tex.texture = tex
		var dt = OS.get_datetime_from_unix_time(int(info["mtime"]))
		viewer_info.text = str(tex.get_width()) + " x " + str(tex.get_height()) + "   -   " + _fmt(info["size"]) + "   -   %04d-%02d-%02d" % [dt["year"], dt["month"], dt["day"]] + "   -   " + str(i + 1) + " of " + str(files.size())

func _viewer_step(d):
	if files.empty():
		return
	if slide_timer and not slide_timer.is_stopped():
		slide_timer.start()   # a manual step gives the next picture a full interval
	open_viewer((viewer_idx + d + files.size()) % files.size())

func _fmt(n: int) -> String:
	if n > 1024 * 1024:
		return str(stepify(n / 1048576.0, 0.1)) + " MB"
	return str(int(n / 1024)) + " KB"

# ---------- theme ----------
func apply_theme():
	if bg == null:
		return
	var bsb = UIKit.flat(OTheme.c("bg"), 28)
	bsb.corner_radius_bottom_left = 0
	bsb.corner_radius_bottom_right = 0
	bg.add_stylebox_override("panel", bsb)
	var vb = OTheme.c("viewer_bg")
	viewer.add_stylebox_override("panel", UIKit.flat(Color(vb.r, vb.g, vb.b, 1.0), 28))
	title_lbl.add_color_override("font_color", OTheme.c("text"))
	page_lbl.add_color_override("font_color", OTheme.c("text"))
	empty_lbl.add_color_override("font_color", OTheme.c("text_dim"))
	viewer_name.add_color_override("font_color", OTheme.c("text"))
	viewer_info.add_color_override("font_color", OTheme.c("text_dim"))
	var btns = [btn_prev, btn_next, ui.get_node_or_null("Close"), ui.get_node_or_null("Hide"), viewer.get_node_or_null("ViewerBack"), viewer.get_node_or_null("ViewerPrev"), viewer.get_node_or_null("ViewerNext"), ui.get_node_or_null("Refresh"), ui.get_node_or_null("Sort"), viewer.get_node_or_null("ViewerSpeed"), viewer.get_node_or_null("ViewerSlide"), viewer.get_node_or_null("ViewerDelete")]
	for b in btns:
		if b:
			UIKit.style_button(b, UIKit.card(), UIKit.card_hover(), UIKit.card_pressed(), 16)
			b.add_color_override("font_color", OTheme.c("text"))
			b.add_color_override("font_color_hover", OTheme.c("text"))
			b.add_color_override("font_color_pressed", OTheme.c("text"))
			b.add_color_override("font_color_disabled", OTheme.c("text_dim"))
			var gl = b.get_node_or_null("Glyph")
			if gl:
				gl.modulate = OTheme.c("icon")
	if chips and visible:
		_build_chips()

func on_theme_changed():
	apply_theme()

# ---------- Camera: new files, videos, what Send to PC may list ----------
func on_new_file():
	if visible:
		_scan()

func share_folders() -> Array:
	var out = []
	for sc in sources:
		out.append(sc[1])
	out.append("/sdcard/Pictures/OldUI-Go")
	out.append("/sdcard/Movies/OldUI-Go")
	out.append("/sdcard/Oculus/VideoShots")
	return out

func _open_video(info):
	if OS.get_name() != "Android" or not Engine.has_singleton("AppManagerPlugin"):
		if main:
			main.notify("system", "Video", "Videos open in a player app on the headset. Not available in the PC preview.", "")
		return
	var ext = str(info["name"]).get_extension().to_lower()
	var r = str(Engine.get_singleton("AppManagerPlugin").call("openFileWithSystem", str(info["path"]), VIDEO_MIME.get(ext, "video/*")))
	if r != "ok" and main:
		var msgs = {"no_app": "No video player is installed. Install a video player app, or use Send to PC.", "bad_path": "Videos can only be opened from shared storage.", "missing": "That file isn't there any more."}
		main.notify("error", "Can't open video", str(msgs.get(r, "Couldn't open the video (" + r + ").")), "")
