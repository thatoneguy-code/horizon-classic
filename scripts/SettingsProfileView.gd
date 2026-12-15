extends Reference

# The Profile page (v47 and v49): your local profile as a window. Opened from the dock, Settings > Personalization >
# Profile Picture and Settings > Apps. Layout follows the v49 reference screenshot: Switch Account top right, round picture, name,
# Edit Profile / Edit Avatar / more, and a large avatar on the right.
# Honest limits: the Go has no Meta account and no Meta avatar service, so
#   - the name and picture are LOCAL (kept on this headset, shown in the dock and here),
#   - "Edit Avatar" edits the local avatar (picture or colour), not a 3D Meta avatar,
#   - "Switch Account" explains that and offers the local alternative (reset to the default profile).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")
const KeyboardS = preload("res://scripts/OnScreenKeyboard.gd")

const PAGES = ["profileview"]
const STAGE = Vector2(1300, 700)

var _h = null
var _mode = "view"     # view | edit | avatar | switch | more
var _msg = ""
var _draft = ""
var _keep = false
var _field = null
var _stage = null

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, _id: String):
	_h = h
	if not _keep:
		_mode = "view"
		_msg = ""
	_keep = false
	_draw()

func _again():
	_keep = true
	if _h and is_instance_valid(_h):
		_h.show_page("profileview")

func _prof():
	return _h.main.profile

func _draw():
	var root = Control.new()
	root.name = "ProfileRoot"
	var bg = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = OTheme.c("bg")
	sb.set_corner_radius_all(0)
	bg.add_stylebox_override("panel", sb)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.anchor_left = 0.5
	_stage.anchor_right = 0.5
	_stage.anchor_top = 0.5
	_stage.anchor_bottom = 0.5
	_stage.margin_left = -STAGE.x / 2
	_stage.margin_right = STAGE.x / 2
	_stage.margin_top = -STAGE.y / 2
	_stage.margin_bottom = STAGE.y / 2
	root.add_child(_stage)
	match _mode:
		"edit":
			_draw_edit()
		"avatar":
			_draw_avatar()
		"switch":
			_draw_switch()
		_:
			_draw_view()
	_h.use_custom_root(root, VBoxContainer.new())

func _btn(text: String, pos: Vector2, size: Vector2, method: String, primary: bool = false, danger: bool = false, args: Array = []):
	var b = Button.new()
	b.text = text
	b.rect_position = pos
	b.rect_size = size
	b.focus_mode = Control.FOCUS_NONE
	UIKit.dialog_button(b, primary, danger)
	b.rect_size = size
	b.connect("pressed", self, method, args)
	_stage.add_child(b)
	return b

func _text(t: String, font: String, col: Color, pos: Vector2, size: Vector2, wrap: bool = false):
	var l = UIKit.label(t, font, col)
	l.autowrap = wrap
	l.clip_text = not wrap
	l.rect_position = pos
	l.rect_min_size = Vector2(size.x, 0)
	l.rect_size = size
	_stage.add_child(l)
	return l

# round picture, or the colour disc with the silhouette when no picture is chosen
func _avatar(pos: Vector2, d: float):
	var holder = Control.new()
	holder.rect_position = pos
	holder.rect_size = Vector2(d, d)
	var tex = _prof()._custom_avatar_texture()
	if tex != null:
		var pic = UIKit.icon("res://ui/icons/avatar_sil.png", int(d), false)
		pic.texture = tex
		pic.rect_size = Vector2(d, d)
		pic.material = UIKit.rounded_material(0.5)
		holder.add_child(pic)
	else:
		var disc = Panel.new()
		disc.rect_size = Vector2(d, d)
		var ds = UIKit.pill_box(_h.main.PROFILE_COLORS[_h.main.profile_color], int(d / 2))
		ds.corner_detail = 24
		disc.add_stylebox_override("panel", ds)
		holder.add_child(disc)
		var sil = UIKit.icon("res://ui/icons/avatar_sil.png", int(d), false)
		sil.rect_size = Vector2(d, d)
		holder.add_child(sil)
	_stage.add_child(holder)

func _draw_view():
	var v49 = UIStyle.is_v49()
	_btn("Switch Account", Vector2(STAGE.x - 320, 24), Vector2(300, 56), "_go", false, false, ["switch"])
	_avatar(Vector2(70, 150), 128)
	_text(_prof().display_name(), "f_title", OTheme.c("text"), Vector2(228, 152), Vector2(560, 52))
	_text("Local profile on this headset", "f_small", OTheme.c("text_dim"), Vector2(228, 208), Vector2(560, 30))
	_btn("Edit Profile", Vector2(70, 300), Vector2(210, 60), "_go", true, false, ["edit"])
	_btn("Edit Avatar", Vector2(296, 300), Vector2(210, 60), "_go", false, false, ["avatar"])
	_btn("...", Vector2(522, 300), Vector2(60, 60), "_toggle_more")
	_avatar(Vector2(STAGE.x - 520, 120), 400)
	if _mode == "more":
		_draw_more()
	if _msg != "":
		_text(_msg, "f_small", Color(0.75, 0.9, 1, 1), Vector2(70, 620), Vector2(780, 50), true)
	else:
		_text("Your name and picture stay on this headset. Meta accounts and avatars need Meta's services, which the Go can't use from a launcher.", "f_small", OTheme.c("text_dim"), Vector2(70, 620), Vector2(760, 60), true)

func _toggle_more():
	_mode = "view" if _mode == "more" else "more"
	_again()

func _draw_more():
	var y = 376
	if _prof().has_custom():
		_btn("Remove picture", Vector2(70, y), Vector2(340, 56), "_remove_picture")
		y += 64
	_btn("Reset profile", Vector2(70, y), Vector2(340, 56), "_reset", false, true)
	_btn("Profile picture settings", Vector2(70, y + 64), Vector2(340, 56), "_open_settings")

func _go(mode: String):
	_mode = mode
	_msg = ""
	if mode == "edit":
		_draft = _prof().display_name()
	_again()

func _draw_edit():
	_text("Edit Profile", "f_title", OTheme.c("text"), Vector2(70, 24), Vector2(700, 52))
	var fb = Panel.new()
	fb.add_stylebox_override("panel", UIKit.box("field", 16))
	fb.rect_position = Vector2(70, 100)
	fb.rect_size = Vector2(STAGE.x - 140, 60)
	_stage.add_child(fb)
	_field = UIKit.label(_draft, "f_body", OTheme.c("text"))
	_field.rect_position = Vector2(92, 104)
	_field.rect_size = Vector2(STAGE.x - 184, 52)
	_field.valign = Label.VALIGN_CENTER
	_stage.add_child(_field)
	var kb = KeyboardS.new()
	kb.rect_position = Vector2(70, 176)
	kb.build(STAGE.x - 140)
	kb.text = _draft
	kb.connect("text_changed", self, "_typed")
	kb.connect("done", self, "_save_name")
	_stage.add_child(kb)
	_btn("Save", Vector2(70, 600), Vector2(220, 60), "_save_name", true)
	_btn("Cancel", Vector2(306, 600), Vector2(220, 60), "_go", false, false, ["view"])
	_btn("Choose a picture", Vector2(542, 600), Vector2(300, 60), "_choose_picture")
	if _prof().has_custom():
		_btn("Remove picture", Vector2(858, 600), Vector2(280, 60), "_remove_picture")

func _typed(t: String):
	_draft = t.left(_prof().MAX_NAME)
	if _field != null and is_instance_valid(_field):
		_field.text = _draft

func _save_name():
	_prof().set_display_name(_draft)
	_mode = "view"
	_msg = "Name saved: " + _prof().display_name()
	_again()

func _draw_avatar():
	_text("Edit Avatar", "f_title", OTheme.c("text"), Vector2(70, 24), Vector2(700, 52))
	_text("Meta's 3D avatars come from Meta's avatar service, which the Oculus Go can't reach from a launcher. Your avatar here is a picture or a colour. Both show in the dock and on this page.", "f_small", OTheme.c("text_dim"), Vector2(70, 92), Vector2(1100, 70), true)
	_avatar(Vector2(70, 190), 180)
	_text("Colour (used when no picture is set)", "f_small", OTheme.c("text"), Vector2(300, 190), Vector2(700, 30))
	for i in range(_h.main.PROFILE_COLORS.size()):
		var c = Button.new()
		c.rect_position = Vector2(300 + i * 80, 230)
		c.rect_size = Vector2(64, 64)
		c.focus_mode = Control.FOCUS_NONE
		var on = (i == _h.main.profile_color)
		var st = UIKit.pill_box(_h.main.PROFILE_COLORS[i], 32)
		if on:
			st.set_border_width_all(4)
			st.border_color = Color(1, 1, 1, 1)
		for n in ["normal", "hover", "pressed"]:
			c.add_stylebox_override(n, st)
		c.add_stylebox_override("focus", StyleBoxEmpty.new())
		c.connect("pressed", self, "_pick_color", [i])
		_stage.add_child(c)
	_btn("Choose a picture", Vector2(300, 330), Vector2(300, 60), "_choose_picture", true)
	if _prof().has_custom():
		_btn("Remove picture", Vector2(616, 330), Vector2(280, 60), "_remove_picture")
	_text("Tip: in Files, tap the three dots on a PNG or JPG and choose \"Use as profile picture\".", "f_small", OTheme.c("text_dim"), Vector2(300, 410), Vector2(800, 60), true)
	_btn("Back", Vector2(70, 600), Vector2(220, 60), "_go", false, false, ["view"])

func _pick_color(i: int):
	_prof().set_profile_color(i)
	_again()

func _draw_switch():
	_text("Switch Account", "f_title", OTheme.c("text"), Vector2(70, 24), Vector2(700, 52))
	_text("This headset can't sign in to another Meta account from Horizon Classic: Meta's account service isn't available to a launcher on the Oculus Go, so there is nothing to switch to.\n\nOldUI-Go keeps one local profile (a name and a picture). If you want a fresh start, you can reset it to the default profile.", "f_body", OTheme.c("text"), Vector2(70, 110), Vector2(1100, 240), true)
	_btn("Reset to the default profile", Vector2(70, 380), Vector2(420, 60), "_reset", false, true)
	_btn("Back", Vector2(506, 380), Vector2(220, 60), "_go", true, false, ["view"])

func _choose_picture():
	_h.PROFILE.browsing = true
	_h.PROFILE._page = 0
	_h.PROFILE._files = _h.PROFILE._scan()
	_h.show_page("profile")

func _remove_picture():
	_prof().clear_custom()
	_mode = "view"
	_msg = "Picture removed. The colour avatar is shown instead."
	_again()

func _reset():
	_prof().reset_profile()
	_mode = "view"
	_msg = "Profile reset to the default: name " + _prof().display_name() + ", no picture."
	_again()

func _open_settings():
	_h.show_page("profile")
