extends Reference

# Horizon Classic: the Profile icon on the dock. It shows your profile picture (or the default person on a purple tile) and opens the
# Profile Picture page. Drawn here so DockController keeps its size.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

static func fill(b: Button, main, tile: float):
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.18) if OTheme.is_dark() else Color(0, 0, 0, 0.12), 14))
	b.add_stylebox_override("pressed", UIKit.flat(Color(1, 1, 1, 0.3) if OTheme.is_dark() else Color(0, 0, 0, 0.2), 14))
	var custom = null
	if main != null and main.profile != null:
		custom = main.profile._custom_avatar_texture()
	if custom != null:
		var tr = TextureRect.new()
		tr.texture = custom
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.material = UIKit.rounded_material(0.16)
		_full(tr)
		b.add_child(tr)
		return
	var img = Image.new()
	img.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.36, 0.86, 1))
	var itex = ImageTexture.new()
	itex.create_from_image(img)
	var bg = TextureRect.new()
	bg.texture = itex
	bg.expand = true
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.material = UIKit.rounded_material(0.16)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(bg)
	b.add_child(bg)
	var sil = TextureRect.new()
	sil.texture = load("res://ui/icons/avatar_sil.png")
	sil.expand = true
	sil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sil.anchor_right = 1.0
	sil.anchor_bottom = 1.0
	sil.margin_left = tile * 0.14
	sil.margin_top = tile * 0.14
	sil.margin_right = -tile * 0.14
	sil.margin_bottom = -tile * 0.14
	b.add_child(sil)

static func _full(c: Control):
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.margin_left = 1
	c.margin_top = 1
	c.margin_right = -1
	c.margin_bottom = -1
