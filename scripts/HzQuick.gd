extends Reference
# Horizon OS 2.10 beta: Quick settings as a floating card (battery, date, settings gear, volume, brightness, Wi-Fi, controller
# and a row of round buttons). Every control calls what the Quick Settings page already uses.

const UI = preload("res://scripts/HzUI.gd")
const PanelS = preload("res://scripts/HzPanel.gd")
const DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

var nav = null
var main = null
var panel = null
var _vol = null

func build(n):
	nav = n
	main = n.main
	panel = PanelS.new()
	panel.build(main, "quick", Vector2(1000, 640), Vector2(1.0, 0.64) * n.K, n.PAGE_D)

func is_open() -> bool:
	return panel.is_shown()

func open(yaw: float):
	panel.place(yaw, nav.PAGE_Y - 0.12, nav.PAGE_D)
	panel.show_panel(true)
	_draw()

func close():
	panel.show_panel(false)

func _vol_plugin():
	if Engine.has_singleton("VolumeKeyPlugin"):
		return Engine.get_singleton("VolumeKeyPlugin")
	return null

func _wifi_text() -> String:
	if not Engine.has_singleton("AppManagerPlugin"):
		return "Not available"
	var st = str(Engine.get_singleton("AppManagerPlugin").call("getWifiStatus"))
	if st.begins_with("connected:"):
		var p = st.split(":")
		return p[1] if p.size() >= 2 and p[1] != "" else "Connected"
	return "Off" if st == "disabled" else "Not connected"

func _draw():
	panel.clear()
	var r = panel.root
	r.add_child(UI.panel(Vector2(0, 0), Vector2(1000, 640), 44))
	var bs = main._battery_status()
	var bat = (str(int(bs.split(":")[0])) + "%") if bs != "" and bs != "unknown" else "--%"
	var bi = UI.icon(r, "res://ui/icons/icon_battery.png", 36)
	bi.rect_position = Vector2(40, 30)
	var bl = UI.label(bat, "f_small", Color(1, 1, 1, 1))
	bl.rect_position = Vector2(84, 30)
	r.add_child(bl)
	var d = OS.get_datetime()
	var dl = UI.label(DAYS[int(d["weekday"]) % 7] + ", " + MONTHS[(int(d["month"]) - 1) % 12] + " " + str(d["day"]), "f_small", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
	dl.rect_position = Vector2(300, 30)
	dl.rect_size = Vector2(400, 40)
	r.add_child(dl)
	var gear = UI.button(Vector2(900, 18), Vector2(72, 72))
	UI.icon(gear, "res://ui/v47/g_gear.png", 44)
	gear.connect("pressed", self, "_settings", ["system"])
	r.add_child(gear)
	# volume: mute button + slider
	var p = _vol_plugin()
	var vv = 60.0
	var muted = false
	if p:
		var mx = max(1, int(p.call("getMusicVolumeMax")))
		muted = bool(p.call("isMusicMuted"))
		vv = 0.0 if muted else round(100.0 * float(p.call("getMusicVolume")) / float(mx))
	var mb = UI.button(Vector2(40, 108), Vector2(76, 76), -1, Color(0.2, 0.45, 1, 1) if muted else Color(0.22, 0.23, 0.26, 0.95))
	UI.icon(mb, "res://ui/v47/g_volume.png", 40)
	mb.connect("pressed", self, "_mute")
	r.add_child(mb)
	_vol = UI.slider(Vector2(136, 108), Vector2(824, 76), 0, 100, vv)
	_vol.connect("value_changed", self, "_vol_changed")
	r.add_child(_vol)
	# brightness (of the environment)
	var sun = UI.panel(Vector2(40, 204), Vector2(76, 76), 38, Color(0.22, 0.23, 0.26, 0.95))
	UI.icon(sun, "res://ui/v47/g_sun.png", 40)
	r.add_child(sun)
	var br = UI.slider(Vector2(136, 204), Vector2(824, 76), 30, 120, round(float(main.envm.brightness) * 100.0) if main.envm != null else 100.0)
	br.connect("value_changed", self, "_bright")
	r.add_child(br)
	# tiles
	_tile(r, Vector2(40, 310), "res://ui/icons/g_wifi.png", "Wi-Fi", _wifi_text(), "wifi")
	_tile(r, Vector2(520, 310), "res://ui/icons/g_controller.png", "Controller", "Pair or reconnect", "hands")
	# round buttons
	var items = [["res://ui/v47/g_recenter.png", "_recenter", false], ["res://ui/v47/g_moon.png", "_dnd", main.notifications != null and main.notifications.dnd_active()],
		["res://ui/v47/g_photo.png", "_shot", false], ["res://ui/v47/g_power.png", "_sleep", main.sleep_timer != null and main.sleep_timer.active()],
		["res://ui/icons/g_clock.png", "_tz", false], ["res://ui/icons/g_gaze.png", "_gaze", main.gaze_raycast != null and main.gaze_raycast.show_gaze_cursor]]
	for i in range(items.size()):
		var b = UI.button(Vector2(70 + i * 160, 490), Vector2(100, 100), -1, Color(0.2, 0.45, 1, 1) if items[i][2] else Color(0.22, 0.23, 0.26, 0.95))
		UI.icon(b, items[i][0], 48)
		b.connect("pressed", self, items[i][1])
		r.add_child(b)
	panel.wake()

func _tile(r: Control, pos: Vector2, ic: String, title: String, sub: String, page: String):
	var b = UI.button(pos, Vector2(440, 150), 40, Color(0.22, 0.23, 0.26, 0.95))
	var i = UI.icon(b, ic, 50)
	i.rect_position = Vector2(30, 24)
	var t = UI.label(title, "f_name", Color(1, 1, 1, 1))
	t.rect_position = Vector2(30, 76)
	t.rect_size = Vector2(380, 36)
	b.add_child(t)
	var s = UI.label(sub, "f_small", Color(1, 1, 1, 0.7))
	s.rect_position = Vector2(30, 108)
	s.clip_text = true
	s.rect_size = Vector2(380, 30)
	b.add_child(s)
	b.connect("pressed", self, "_settings", [page])
	r.add_child(b)

func _settings(page: String):
	main.open_settings_page(page)
	nav.launched()

func _vol_changed(v):
	var p = _vol_plugin()
	if p:
		p.call("setMusicVolumePercent", int(v))
		main._refresh_vol_dock_btn()

func _mute():
	var p = _vol_plugin()
	if p:
		p.call("toggleMusicMute")
		main._refresh_vol_dock_btn()
	_draw()

func _bright(v):
	if main.envm != null:
		main.envm.set_brightness(float(v) / 100.0)

func _recenter():
	main.recenter_ui()

func _dnd():
	main.notifications.set_dnd(not main.notifications.dnd)
	_draw()

func _shot():
	var r = load("res://scripts/Screenshot.gd").take(main.content_viewport)
	if r["ok"]:
		main.notify("system", "Screenshot saved", r["path"], "tab:gallery")
	else:
		main.notify("error", "Screenshot failed", r["error"], "")

func _sleep():
	main.sleep_timer.cycle()
	_draw()

func _tz():
	_settings("timezone")

func _gaze():
	main._on_BtnToggleGaze_toggled(not main.gaze_raycast.show_gaze_cursor)
	_draw()
