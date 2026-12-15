extends Reference
# Horizon OS 2.10 beta: the notification list as a floating card: "N notifications" with mute, trash and settings icons, one row per
# notification (Open + "..."), and "N more" when there are many. Same notifications as the bell in the classic build.

const UI = preload("res://scripts/HzUI.gd")
const PanelS = preload("res://scripts/HzPanel.gd")
const NotifPageS = preload("res://scripts/NotifPage.gd")
const SHOW = 4
const ROW = 118

var nav = null
var main = null
var panel = null
var expanded = false
var _was_open = false

func build(n):
	nav = n
	main = n.main
	panel = PanelS.new()
	panel.build(main, "notifs", Vector2(1000, 860), Vector2(1.0, 0.86) * n.K, n.PAGE_D)
	main.notifications.connect("changed", self, "_changed")

func is_open() -> bool:
	return panel.is_shown()

func open(yaw: float):
	panel.place(yaw, nav.PAGE_Y + 0.0, nav.PAGE_D)
	panel.show_panel(true)
	_was_open = true
	expanded = false
	_draw()

func close():
	if not panel.is_shown():
		return
	panel.show_panel(false)
	if _was_open:
		_was_open = false
		main.notifications.mark_all_read()      # seen: the badge goes away

func _changed():
	if panel.is_shown():
		_draw()

func _draw():
	panel.clear()
	var items = main.notifications.items
	var n = items.size()
	var shown = n if expanded else int(min(n, SHOW))
	shown = int(min(shown, 6))
	var h = 130 + max(1, shown) * ROW + (80 if n > shown else 20)
	var r = panel.root
	r.add_child(UI.panel(Vector2(0, 0), Vector2(1000, h), 44))
	var t = UI.label(str(n) + " notification" + ("" if n == 1 else "s"), "f_name", Color(1, 1, 1, 1))
	t.rect_position = Vector2(40, 34)
	t.rect_size = Vector2(500, 56)
	r.add_child(t)
	var dnd = main.notifications.dnd_active()
	var mute = UI.button(Vector2(620, 26), Vector2(72, 72), -1, Color(0.2, 0.45, 1, 1) if dnd else Color(0, 0, 0, 0))
	UI.icon(mute, "res://ui/v47/g_moon.png", 40)
	mute.connect("pressed", self, "_mute")
	r.add_child(mute)
	var tr = UI.button(Vector2(710, 26), Vector2(72, 72))
	UI.icon(tr, "res://ui/icons/icon_trash.png", 40)
	tr.connect("pressed", self, "_clear_all")
	r.add_child(tr)
	var gr = UI.button(Vector2(800, 26), Vector2(72, 72))
	UI.icon(gr, "res://ui/v47/g_gear.png", 40)
	gr.connect("pressed", self, "_gear")
	r.add_child(gr)
	if n == 0:
		var e = UI.label("You're all caught up", "f_body", Color(1, 1, 1, 0.7), Label.ALIGN_CENTER)
		e.rect_position = Vector2(0, 150)
		e.rect_size = Vector2(1000, 60)
		r.add_child(e)
	for i in range(shown):
		_row(r, items[i], 120 + i * ROW)
	if n > shown:
		var mb = UI.button(Vector2(300, 130 + shown * ROW + 4), Vector2(400, 64), 32, Color(1, 1, 1, 0.14))
		var ml = UI.label(str(n - shown) + " more", "f_small", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
		ml.rect_size = Vector2(400, 64)
		ml.valign = Label.VALIGN_CENTER
		mb.add_child(ml)
		mb.connect("pressed", self, "_more")
		r.add_child(mb)
	r.rect_min_size = Vector2(1000, h)
	panel.wake()

func _row(r: Control, it: Dictionary, y: float):
	var ic = UI.panel(Vector2(40, y + 18), Vector2(76, 76), 38, Color(0.26, 0.28, 0.32, 1))
	UI.icon(ic, NotifPageS.ICONS.get(str(it["kind"]), "res://ui/v47/g_headset.png"), 44)
	r.add_child(ic)
	var tt = UI.label(str(it["title"]) + "  •  " + main.notifications.age_short(int(it["t"])), "f_body", Color(1, 1, 1, 1))
	tt.rect_position = Vector2(140, y + 8)
	tt.clip_text = true
	tt.rect_size = Vector2(560, 46)
	r.add_child(tt)
	var body = str(it["body"]) if str(it["body"]) != "" else str(main.notifications.KINDS.get(str(it["kind"]), "System"))
	var bt = UI.label(body, "f_small", Color(1, 1, 1, 0.65))
	bt.rect_position = Vector2(140, y + 56)
	bt.clip_text = true
	bt.rect_size = Vector2(560, 40)
	r.add_child(bt)
	if str(it["action"]) != "":
		var ob = UI.button(Vector2(720, y + 20), Vector2(150, 64), 32, Color(1, 1, 1, 0.18))
		var ol = UI.label("Open", "f_small", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
		ol.rect_size = Vector2(150, 64)
		ol.valign = Label.VALIGN_CENTER
		ob.add_child(ol)
		ob.connect("pressed", self, "_open", [int(it["id"])])
		r.add_child(ob)
	var mo = UI.button(Vector2(890, y + 20), Vector2(64, 64), -1, Color(1, 1, 1, 0.18))
	UI.glyph(mo, "dots_h", 40, Color(1, 1, 1, 1), 3.0)
	mo.connect("pressed", self, "_dismiss", [int(it["id"])])
	r.add_child(mo)

func _open(id: int):
	for it in main.notifications.items:
		if int(it["id"]) == id:
			main.notifications.open_action(it)
			break
	nav.launched()

func _dismiss(id: int):
	main.notifications.clear(id)

func _more():
	expanded = true
	_draw()

func _mute():
	main.notifications.set_dnd(not main.notifications.dnd)
	_draw()

func _clear_all():
	main.notifications.clear_all()

func _gear():
	main.open_settings_page("notifications")
	nav.launched()
