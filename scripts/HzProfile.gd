extends Reference
# Horizon OS 2.10 beta: the profile card: your picture and name with an Active status line, and "View profile", which opens the
# profile page we already have (it is NOT redesigned yet). No avatar editing, no profile switching, no friends.

const UI = preload("res://scripts/HzUI.gd")
const PanelS = preload("res://scripts/HzPanel.gd")
const UIKit = preload("res://scripts/UIKit.gd")

var nav = null
var main = null
var panel = null

func build(n):
	nav = n
	main = n.main
	panel = PanelS.new()
	panel.build(main, "profile", Vector2(1000, 560), Vector2(1.0, 0.56) * n.K, n.PAGE_D)

func is_open() -> bool:
	return panel.is_shown()

func open(yaw: float):
	panel.place(yaw, nav.PAGE_Y - 0.1, nav.PAGE_D)
	panel.show_panel(true)
	_draw()

func close():
	panel.show_panel(false)

func _draw():
	panel.clear()
	var r = panel.root
	r.add_child(UI.panel(Vector2(0, 0), Vector2(1000, 560), 44))
	# the side icons: your picture (this page) and View profile
	var me = UI.button(Vector2(36, 60), Vector2(84, 84), -1, Color(1, 1, 1, 0.22))
	UI.icon(me, "res://ui/icons/avatar_sil.png", 56)
	r.add_child(me)
	var vp = UI.button(Vector2(36, 164), Vector2(84, 84))
	UI.icon(vp, "res://ui/icons/g_accounts.png", 46)
	vp.connect("pressed", self, "_view")
	r.add_child(vp)
	var tip = UI.label("View profile", "f_tiny", Color(1, 1, 1, 0.75))
	tip.rect_position = Vector2(28, 252)
	r.add_child(tip)
	# big picture in a ring
	var ring = UI.panel(Vector2(260, 90), Vector2(300, 300), 150, Color(1, 1, 1, 0.12))
	r.add_child(ring)
	var tex = main.profile._custom_avatar_texture() if main.profile != null else null
	var im = TextureRect.new()
	im.texture = tex if tex != null else load("res://ui/icons/avatar.png")
	im.expand = true
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.rect_position = Vector2(20, 20)
	im.rect_size = Vector2(260, 260)
	im.material = UIKit.rounded_material(0.5)
	ring.add_child(im)
	var nm = main.profile.display_name() if main.profile != null else "Oculus Go"
	var n = UI.label(nm, "f_title" if ResourceLoader.exists("res://ui/fonts/f_title.tres") else "f_name", Color(1, 1, 1, 1))
	n.rect_position = Vector2(640, 110)
	n.clip_text = true
	n.rect_size = Vector2(320, 60)
	r.add_child(n)
	var st = UI.label("This headset", "f_small", Color(1, 1, 1, 0.7))
	st.rect_position = Vector2(640, 178)
	r.add_child(st)
	var vb = UI.button(Vector2(640, 300), Vector2(300, 76), 38, Color(1, 1, 1, 1))
	var vl = UI.label("View profile", "f_body", Color(0.08, 0.08, 0.1, 1), Label.ALIGN_CENTER)
	vl.rect_size = Vector2(300, 76)
	vl.valign = Label.VALIGN_CENTER
	vb.add_child(vl)
	vb.connect("pressed", self, "_view")
	r.add_child(vb)
	panel.wake()

func _view():
	main.open_settings_page("profileview")
	nav.launched()
