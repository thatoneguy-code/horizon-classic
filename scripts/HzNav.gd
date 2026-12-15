extends Node
# Horizon OS 2.10 developer beta: the Navigator. The Back button (not Meta: the Go has no Meta button) shows / hides it.
# A bar of round buttons with floating pages above it: Apps (icons with no window), Quick settings, Notifications, Profile.
# Off unless Settings > Experimental > "Horizon OS 2.10" is on; with it off nothing here runs.

const PanelS = preload("res://scripts/HzPanel.gd")
const UI = preload("res://scripts/HzUI.gd")
const UIKit = preload("res://scripts/UIKit.gd")
const Exp = preload("res://scripts/Experimental.gd")
const PAGES = {"apps": "res://scripts/HzApps.gd", "quick": "res://scripts/HzQuick.gd", "notifs": "res://scripts/HzNotifs.gd", "profile": "res://scripts/HzProfile.gd"}
const BAR_PX = Vector2(660, 140)
# the Navigator floats CLOSER than the windows (they sit about 1.0 m away), so it is always in front of them
const K = 0.586                # size of every page relative to the windows' scale
const BAR_Q = Vector2(0.3885, 0.0824)
const BAR_Y = 0.9
const BAR_D = 0.85
const PAGE_Y = 1.5
const PAGE_D = 0.85
const PX_M = 0.000589         # metres per pixel on the bar

var main = null
var shown = false
var page_id = "apps"
var yaw = 0.0
var bar = null
var pages = {}
var envcard = null
var scrim = null
var _ms = 0
var fade = 0.0          # 0 = gone, 1 = fully there (it fades in and out like the real one)
var fade_to = 0.0
var _hiding = false

func setup(m):
	main = m
	name = "HzNav"
	main.add_child(self)
	set_process(true)
	call_deferred("_start_clean")
	if main.notifications != null:
		main.notifications.connect("changed", self, "refresh_bar")

func active() -> bool:
	return Exp.is_on("hz210")

func toggle():
	if OS.get_ticks_msec() - _ms < 350:
		return
	_ms = OS.get_ticks_msec()
	if shown:
		close()
	else:
		open()
	if main.pointer_hub:
		main.pointer_hub.log_event("BACK", "navigator " + ("shown" if shown else "hidden"))

func head_yaw() -> float:
	var cam = main.get_viewport().get_camera()
	if cam == null:
		return 0.0
	var f = -cam.global_transform.basis.z
	return atan2(-f.x, -f.z)

# nothing but the environment: the Library window is not part of this build's Navigator, the dock is hidden by WindowManager
func _clear_windows():
	var w = main.get("windows")
	if w != null and bool(w.open.get("launcher", false)):
		w.minimize("launcher", true)

func _start_clean():
	if active():
		_clear_windows()

func _process(delta):
	if fade == fade_to:
		return
	fade = move_toward(fade, fade_to, delta / 0.22)
	_apply_fade()
	if fade <= 0.0 and _hiding:
		_hiding = false
		_hide_all()

func _apply_fade():
	if bar != null:
		bar.set_alpha(fade)
	for id in pages:
		pages[id].panel.set_alpha(fade)
	if envcard != null:
		envcard.set_alpha(fade)
	if scrim != null:
		scrim.material_override.albedo_color = Color(0, 0, 0, 0.42 * fade)

func open():
	shown = true
	_hiding = false
	_clear_windows()
	yaw = head_yaw()
	if bar == null:
		_build_bar()
	bar.place(yaw, BAR_Y, BAR_D)
	bar.show_panel(true)
	_scrim(true)
	fade_to = 1.0
	_apply_fade()
	refresh_bar()
	if main.has_method("play_sfx"):
		main.play_sfx("grab")
	select(page_id, true)

func close():
	shown = false
	if main.has_method("play_sfx"):
		main.play_sfx("release")
	fade_to = 0.0
	_hiding = true
	if fade <= 0.0:
		_hiding = false
		_hide_all()

func _hide_all():
	for id in pages:
		pages[id].close()
	if envcard != null:
		envcard.show_panel(false)
	if bar != null:
		bar.show_panel(false)
	_scrim(false)

func page(id: String):
	if not pages.has(id):
		var p = load(PAGES[id]).new()
		p.build(self)
		pages[id] = p
	return pages[id]

# show a page (the one already showing stays); toggle = false means a second press on the same tab closes the page
func select(id: String, keep: bool = false):
	if envcard != null:
		envcard.show_panel(false)
	if id == page_id and not keep and pages.has(id) and pages[id].is_open():
		pages[id].close()
		refresh_bar()
		return
	for k in pages:
		if k != id:
			pages[k].close()
	page_id = id
	page(id).open(yaw)
	refresh_bar()

func is_page_open(id: String) -> bool:
	return pages.has(id) and pages[id].is_open()

# an app / page was launched from the Navigator: it takes over, the Navigator goes away
func launched():
	close()

# a soft dark curtain between you and the windows, so the floating icons are easy to read (no collision: the pointer goes through)
func _scrim(on: bool):
	if scrim == null:
		scrim = MeshInstance.new()
		var qm = QuadMesh.new()
		qm.size = Vector2(5.2, 3.0)
		scrim.mesh = qm
		var img = Image.new()
		img.create(64, 64, false, Image.FORMAT_RGBA8)
		img.lock()
		for y in range(64):
			for x in range(64):
				var dx = (x - 31.5) / 32.0
				var dy = (y - 31.5) / 32.0
				var a = clamp((1.0 - sqrt(dx * dx + dy * dy)) * 2.4, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		img.unlock()
		var tex = ImageTexture.new()
		tex.create_from_image(img, Texture.FLAGS_DEFAULT)
		var m = SpatialMaterial.new()
		m.flags_transparent = true
		m.flags_unshaded = true
		m.albedo_texture = tex
		m.albedo_color = Color(0, 0, 0, 0)
		scrim.material_override = m
		main.add_child(scrim)
		scrim.visible = false
	if on:
		var rot = Basis(Vector3.UP, yaw)
		scrim.transform = Transform(rot, rot.xform(Vector3(0, 0, -0.95)) + Vector3(0, 1.4, 0))
		scrim.visible = true
	else:
		scrim.visible = false

# ---- the bar ----
func _build_bar():
	bar = PanelS.new()
	bar.build(main, "bar", BAR_PX, BAR_Q, 0.0)

func _tab(x: float, kind: String, on: bool) -> Button:
	var b = UI.button(Vector2(x - 38, 32), Vector2(76, 76), -1, Color(1, 1, 1, 1) if on else Color(0, 0, 0, 0))
	if kind == "apps":
		UI.glyph(b, "grid", 56, Color(0.35, 0.4, 0.95, 1) if on else Color(1, 1, 1, 1), 3.0)
	elif kind == "quick":
		UI.glyph(b, "sliders", 52, Color(0.1, 0.1, 0.12, 1) if on else Color(1, 1, 1, 1), 3.5)
	else:
		UI.icon(b, "res://ui/icons/g_bell.png", 40, Color(0.1, 0.1, 0.12, 1) if on else Color(1, 1, 1, 1))
	return b

func refresh_bar():
	if bar == null:
		return
	bar.clear()
	var r = bar.root
	r.add_child(UI.panel(Vector2(24, 14), Vector2(612, 112), 56, UI.BAR))
	var av = UI.button(Vector2(52, 32), Vector2(76, 76), -1, Color(0.25, 0.27, 0.3, 1))
	UI.icon(av, "res://ui/icons/avatar.png", 66)
	var dot = UI.panel(Vector2(56, 54), Vector2(18, 18), 9, Color(0.2, 0.8, 0.35, 1))
	dot.rect_position = Vector2(56, 54)
	av.add_child(dot)
	av.connect("pressed", self, "select", ["profile"])
	r.add_child(av)
	var ev = UI.button(Vector2(146, 32), Vector2(76, 76), -1, Color(0.25, 0.27, 0.3, 1))
	var th = main.envm.thumb_for(main.envm.id_from_style(main.current_background)) if main.envm != null else null
	if th != null:
		var tr = TextureRect.new()
		tr.texture = th
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.rect_position = Vector2(4, 4)
		tr.rect_size = Vector2(68, 68)
		tr.material = UIKit.rounded_material(0.2)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ev.add_child(tr)
	ev.connect("pressed", self, "toggle_envcard")
	r.add_child(ev)
	r.add_child(_divider(246))
	var apps = _tab(318, "apps", is_page_open("apps"))
	apps.connect("pressed", self, "select", ["apps"])
	r.add_child(apps)
	r.add_child(_divider(390))
	var q = _tab(462, "quick", is_page_open("quick"))
	q.connect("pressed", self, "select", ["quick"])
	r.add_child(q)
	var n = _tab(556, "notifs", is_page_open("notifs"))
	n.connect("pressed", self, "select", ["notifs"])
	r.add_child(n)
	var unread = main.notifications.unread() if main.notifications != null else 0
	if unread > 0:
		var bd = UI.panel(Vector2(580, 28), Vector2(30, 30), 15, UI.BLUE)
		var bl = UI.label(str(min(unread, 99)), "f_tiny", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
		bl.rect_size = Vector2(30, 30)
		bl.valign = Label.VALIGN_CENTER
		bd.add_child(bl)
		r.add_child(bd)
	bar.wake()

func _divider(x: float) -> Panel:
	return UI.panel(Vector2(x, 44), Vector2(2, 52), 1, Color(1, 1, 1, 0.3))

# ---- the environment card (the "Loft" card: Change environment) ----
func toggle_envcard():
	if envcard == null:
		envcard = PanelS.new()
		envcard.build(main, "env", Vector2(440, 220), Vector2(0.396, 0.198) * (BAR_D / 1.3), 0.0)
	if envcard.is_shown():
		envcard.show_panel(false)
		return
	envcard.clear()
	var r = envcard.root
	r.add_child(UI.panel(Vector2(8, 8), Vector2(424, 204), 34))
	var nm = main.envm.display_name(main.current_background) if main.envm != null else ""
	if nm == "":
		nm = "Environment"
	var t = UI.label(nm, "f_name", Color(1, 1, 1, 1))
	t.rect_position = Vector2(34, 30)
	t.clip_text = true
	t.rect_size = Vector2(290, 50)
	r.add_child(t)
	var x = UI.close_button(Vector2(346, 22), 60)
	x.connect("pressed", envcard, "show_panel", [false])
	r.add_child(x)
	var ch = UI.button(Vector2(28, 108), Vector2(384, 76), 38, Color(0.22, 0.23, 0.26, 0.95))
	var cl = UI.label("Change environment", "f_body", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
	cl.rect_size = Vector2(384, 76)
	cl.valign = Label.VALIGN_CENTER
	ch.add_child(cl)
	ch.connect("pressed", self, "_change_env")
	r.add_child(ch)
	# above the environment button of the bar
	var rot = Basis(Vector3.UP, yaw)
	var xo = (184.0 - 330.0) * PX_M
	envcard.mesh.transform = Transform(rot, rot.xform(Vector3(xo, 0, -BAR_D + 0.01)) + Vector3(0, BAR_Y + 0.16, 0))
	envcard.show_panel(true)

func _change_env():
	envcard.show_panel(false)
	main.open_settings_page("virtual_env")
	launched()
