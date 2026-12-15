extends Reference

# Profile picture / colour in the dock.
# Moved out of MainLauncher.gd unchanged in behaviour; "main" is the MainLauncher node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

var main = null
var avatar_bg = null
var avatar_sil = null
var avatar_pic = null

func setup(main_node):
	main = main_node

func _load_profile():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		main.profile_color = int(cfg.get_value("profile", "color", 0)) % main.PROFILE_COLORS.size()
	refresh_avatar()

func set_profile_color(i: int):
	main.profile_color = i % main.PROFILE_COLORS.size()
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("profile", "color", main.profile_color)
	cfg.save("user://settings.cfg")
	refresh_avatar()

const DEFAULT_NAME = "Oculus Go"
const MAX_NAME = 24

# the local display name (Meta accounts can't be read on the Go, so the name is chosen here)
func display_name() -> String:
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	var n = str(cfg.get_value("profile", "name", DEFAULT_NAME)).strip_edges()
	return n if n != "" else DEFAULT_NAME

func set_display_name(n: String):
	n = n.strip_edges().left(MAX_NAME)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("profile", "name", n if n != "" else DEFAULT_NAME)
	cfg.save("user://settings.cfg")

# back to the plain profile: default name, no picture, first colour
func reset_profile():
	clear_custom()
	set_display_name(DEFAULT_NAME)
	set_profile_color(0)

const CUSTOM = "user://avatar_custom.png"     # the picture chosen in Settings > Personalization > Profile Picture

func has_custom() -> bool:
	return File.new().file_exists(CUSTOM)

# centre-crops any picture to a square, keeps a 256 px copy in the app's own storage (so it survives the original
# being moved or deleted) and shows it. Returns false when the file can't be read.
func set_custom_from(path: String) -> bool:
	var img = Image.new()
	if img.load(path) != OK or img.get_width() < 8 or img.get_height() < 8:
		return false
	var w = img.get_width()
	var hh = img.get_height()
	var sq = min(w, hh)
	var cropped = img.get_rect(Rect2((w - sq) / 2, (hh - sq) / 2, sq, sq))
	cropped.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	if cropped.save_png(CUSTOM) != OK:
		return false
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("profile", "picture_from", path)
	cfg.save("user://settings.cfg")
	refresh_avatar()
	return true

func clear_custom():
	if has_custom():
		Directory.new().remove(CUSTOM)
	refresh_avatar()

func _texture_from(path: String):
	var img = Image.new()
	if img.load(path) != OK:
		return null
	var w = img.get_width()
	var h = img.get_height()
	var sq = min(w, h)
	var cropped = img.get_rect(Rect2((w - sq) / 2, (h - sq) / 2, sq, sq))
	cropped.resize(128, 128, Image.INTERPOLATE_BILINEAR)
	var tex = ImageTexture.new()
	tex.create_from_image(cropped, Texture.FLAG_FILTER)
	return tex

# a picture chosen by hand always wins; the old "avatar.png in the OldUI-Go folder" is only a fallback
func _custom_avatar_texture():
	if has_custom():
		var t = _texture_from(CUSTOM)
		if t != null:
			return t
	for path in ["/sdcard/OldUI-Go/avatar.png", "/sdcard/OldUI-Go/avatar.jpg", "/sdcard/OldUI-Go/avatar.jpeg", "user://avatar.png"]:
		if File.new().file_exists(path):
			var t2 = _texture_from(path)
			if t2 != null:
				return t2
	return null

func refresh_avatar() -> bool:
	if avatar_bg == null or avatar_sil == null or avatar_pic == null:
		return false
	var tex = _custom_avatar_texture()
	if tex != null:
		avatar_pic.texture = tex
		avatar_pic.visible = true
		avatar_bg.visible = false
		avatar_sil.visible = false
		return true
	avatar_pic.visible = false
	avatar_bg.visible = true
	avatar_sil.visible = true
	avatar_bg.add_stylebox_override("panel", UIKit.flat(main.PROFILE_COLORS[main.profile_color], 16))
	return false

