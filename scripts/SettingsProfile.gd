extends Reference

# Settings > Personalization > Profile Picture (OldUI-Go): the picture shown in the dock.
# Meta gives a launcher no supported way to read the linked Meta profile picture (and the Go's account services are
# gone), so it is chosen here by hand from pictures saved on the headset. The choice is kept between launches.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const PAGES = ["profile"]
const DIRS = ["/sdcard/Oculus/Screenshots", "/sdcard/Pictures", "/sdcard/DCIM", "/sdcard/DCIM/Camera", "/sdcard/Download", "/sdcard/OldUI-Go", "/sdcard/Oculus/ScreenShots"]
const PER_PAGE = 12
const MAX_BYTES = 12 * 1024 * 1024

var h = null
var browsing = false
var _files = []
var _page = 0
var _gen = 0

func has_page(id: String) -> bool:
	return id in PAGES

func build(host, id: String):
	h = host
	var prof = h.main.profile
	var pv = HBoxContainer.new()
	pv.add_constant_override("separation", 24)
	pv.rect_min_size = Vector2(0, 150)
	var holder = Control.new()
	holder.rect_min_size = Vector2(120, 120)
	var tex = prof._custom_avatar_texture()
	if tex != null:
		var pic = UIKit.icon("res://ui/icons/avatar_sil.png", 120, false)
		pic.texture = tex
		pic.material = UIKit.rounded_material(0.5)
		holder.add_child(pic)
	else:
		var bg = Panel.new()
		bg.rect_size = Vector2(120, 120)
		bg.add_stylebox_override("panel", UIKit.pill_box(h.main.PROFILE_COLORS[h.main.profile_color], 60))
		holder.add_child(bg)
		var sil = UIKit.icon("res://ui/icons/avatar_sil.png", 120, false)
		holder.add_child(sil)
	pv.add_child(holder)
	var note = UIKit.label("Your Meta profile picture can't be used here: Meta gives launchers no supported way to read it. Pick a picture saved on this headset instead.", "f_small", OTheme.c("text_dim"))
	note.autowrap = true
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(note)
	h.col.add_child(pv)
	if not browsing:
		var op = UIKit.row("Open your Profile", "Name, picture and avatar on one page")
		UIKit.add_chevron(op)
		op.connect("pressed", h, "show_page", ["profileview"])
		h.col.add_child(op)
	if browsing:
		_grid()
		return
	var pick = UIKit.row("Choose a picture", "Screenshots, photos and downloads on this headset")
	UIKit.add_chevron(pick)
	pick.connect("pressed", self, "_start_browse")
	h.col.add_child(pick)
	if prof.has_custom():
		var rm = UIKit.row("Use the colour avatar", "Remove the picture you chose")
		rm.connect("pressed", self, "_clear")
		h.col.add_child(rm)
	h.col.add_child(UIKit.section("Avatar colour"))
	h.profile_rows()

func _start_browse():
	browsing = true
	_page = 0
	_files = _scan()
	h.show_page("profile")

func _scan() -> Array:
	var out = []
	for d in DIRS:
		var dir = Directory.new()
		if dir.open(d) != OK:
			continue
		dir.list_dir_begin(true, true)
		var f = dir.get_next()
		while f != "":
			var lf = f.to_lower()
			if not dir.current_is_dir() and (lf.ends_with(".png") or lf.ends_with(".jpg") or lf.ends_with(".jpeg")):
				var p = d + "/" + f
				out.append([p, File.new().get_modified_time(p)])
			f = dir.get_next()
		dir.list_dir_end()
	out.sort_custom(self, "_newest")
	var paths = []
	for e in out:
		paths.append(e[0])
	return paths

func _newest(a, b):
	return a[1] > b[1]

func _grid():
	var back = UIKit.row("Back", "", true)
	back.connect("pressed", self, "_stop_browse")
	h.col.add_child(back)
	if _files.size() == 0:
		var l = UIKit.label("No pictures found in Oculus/Screenshots, Pictures, DCIM, Download or OldUI-Go. Save a picture there and open this page again.", "f_small", OTheme.c("text_dim"))
		l.autowrap = true
		l.rect_min_size = Vector2(0, 80)
		h.col.add_child(l)
		return
	var gc = GridContainer.new()
	gc.columns = 4
	gc.add_constant_override("hseparation", 14)
	gc.add_constant_override("vseparation", 14)
	h.col.add_child(gc)
	var start = _page * PER_PAGE
	var cells = []
	for i in range(start, min(start + PER_PAGE, _files.size())):
		var b = Button.new()
		b.rect_min_size = Vector2(150, 150)
		b.focus_mode = Control.FOCUS_NONE
		b.add_stylebox_override("normal", UIKit.box("field", 14))
		b.add_stylebox_override("hover", UIKit.box("card_hover", 14))
		b.add_stylebox_override("pressed", UIKit.box("card_pressed", 14))
		b.connect("pressed", self, "_choose", [_files[i]])
		gc.add_child(b)
		cells.append([b, _files[i]])
	var nav = HBoxContainer.new()
	nav.add_constant_override("separation", 12)
	if _page > 0:
		var pb = UIKit.row("Previous", "", true)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.connect("pressed", self, "_go", [-1])
		nav.add_child(pb)
	if start + PER_PAGE < _files.size():
		var nb = UIKit.row("Next", str(_files.size() - start - PER_PAGE) + " more", true)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.connect("pressed", self, "_go", [1])
		nav.add_child(nb)
	h.col.add_child(nav)
	_gen += 1
	_load_thumbs(cells, _gen)

# one picture per frame, so a screen of big photos never stalls the headset
func _load_thumbs(cells: Array, gen: int):
	for c in cells:
		yield(h.get_tree(), "idle_frame")
		if gen != _gen or not is_instance_valid(c[0]):
			return
		var t = _thumb(c[1])
		if t != null:
			var tr = TextureRect.new()
			tr.texture = t
			tr.expand = true
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.rect_position = Vector2(6, 6)
			tr.rect_size = Vector2(138, 138)
			c[0].add_child(tr)

func _thumb(path: String):
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return null
	var big = f.get_len() > MAX_BYTES
	f.close()
	if big:
		return null
	var img = Image.new()
	if img.load(path) != OK:
		return null
	var s = 138.0 / max(img.get_width(), img.get_height())
	if s < 1.0:
		img.resize(int(img.get_width() * s), int(img.get_height() * s), Image.INTERPOLATE_BILINEAR)
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	return t

func _go(d: int):
	_page += d
	h.show_page("profile")

func _stop_browse():
	browsing = false
	_gen += 1
	h.show_page("profile")

func _choose(path: String):
	if h.main.profile.set_custom_from(path):
		h.main.notify("system", "Profile picture changed", "", "")
	else:
		h.main.notify("error", "Couldn't use that picture", "Horizon Classic couldn't read it. Pick a PNG or JPG that isn't too large.", "page:profile")
	browsing = false
	_gen += 1
	h.show_page("profile")

func _clear():
	h.main.profile.clear_custom()
	h.show_page("profile")
