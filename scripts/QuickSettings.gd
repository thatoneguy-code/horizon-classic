extends Control

# Quest-style Quick Settings. Everything here talks to the real device:
# battery / Wi-Fi / volume come from the Android plugins, buttons are real actions.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var main = null
var battery_lbl = null
var date_lbl = null
var vol_slider = null
var wifi_sub = null
var storage_sub = null
var mute_btn = null
var dnd_btn = null
var sleep_btn = null
var gaze_btn = null
var bright_slider = null
var hint_lbl = null
var _timer = null

func _ready():
	anchor_right = 1.0
	anchor_bottom = 1.0
	margin_left = 28
	margin_top = 22
	margin_right = -28
	margin_bottom = -24
	visible = false
	_build()
	_timer = Timer.new()
	_timer.wait_time = 3.0
	_timer.autostart = true
	add_child(_timer)
	_timer.connect("timeout", self, "_on_tick")

func rebuild():
	for ch in get_children():
		if ch != _timer:
			remove_child(ch)
			ch.queue_free()
	_build()
	refresh()

func _on_tick():
	if visible:
		refresh()

func _build():
	# v47 Quick Settings (reference screenshot): status line, two thick sliders, two large tiles, a row of six
	# icon-only buttons. Everything below is real: battery and Wi-Fi from the plugin, volume through Android,
	# the second slider is the 3D environment's brightness (the Go has no display brightness control for apps).
	var col = VBoxContainer.new()
	col.anchor_right = 1.0
	col.anchor_bottom = 1.0
	col.margin_left = 14
	col.margin_right = -14
	col.margin_top = 6
	col.add_constant_override("separation", 22)
	add_child(col)
	var head = Control.new()
	head.rect_min_size = Vector2(0, 58)
	col.add_child(head)
	var bat_icon = UIKit.icon("res://ui/icons/icon_battery.png", 30)
	bat_icon.rect_position = Vector2(0, 14)
	head.add_child(bat_icon)
	battery_lbl = UIKit.label("--%", "f_small", OTheme.c("text_value"))
	battery_lbl.rect_position = Vector2(40, 15)
	head.add_child(battery_lbl)
	date_lbl = UIKit.label("", "f_small", OTheme.c("text_value"))
	date_lbl.anchor_right = 1.0
	date_lbl.anchor_bottom = 1.0
	date_lbl.align = Label.ALIGN_CENTER
	date_lbl.valign = Label.VALIGN_CENTER
	head.add_child(date_lbl)
	var set_btn = Button.new()
	set_btn.text = "Settings"
	set_btn.icon = load("res://ui/v47/g_gear.png")
	set_btn.expand_icon = true
	set_btn.anchor_left = 1.0
	set_btn.anchor_right = 1.0
	set_btn.margin_left = -170
	set_btn.margin_top = 6
	set_btn.margin_bottom = 52
	set_btn.add_font_override("font", UIKit.font("f_body"))
	set_btn.add_constant_override("hseparation", 12)
	UIKit.style_button(set_btn, Color(0, 0, 0, 0), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 14)
	set_btn.connect("pressed", self, "_on_settings")
	head.add_child(set_btn)
	# ---- two sliders: volume | environment brightness
	var srow = HBoxContainer.new()
	srow.add_constant_override("separation", 22)
	col.add_child(srow)
	vol_slider = _make_slider("res://ui/v47/g_volume.png")
	vol_slider.connect("value_changed", self, "_on_vol_changed")
	srow.add_child(vol_slider)
	bright_slider = _make_slider("res://ui/v47/g_sun.png")
	bright_slider.min_value = 30
	bright_slider.max_value = 120
	bright_slider.connect("value_changed", self, "_on_bright_changed")
	srow.add_child(bright_slider)
	# ---- two large tiles: Wi-Fi | Controller
	var tiles = HBoxContainer.new()
	tiles.add_constant_override("separation", 22)
	col.add_child(tiles)
	var wifi_tile = UIKit.tile("res://ui/icons/g_wifi.png", "Wi-Fi", "", 200)
	wifi_sub = wifi_tile.get_node("Subtitle")
	wifi_tile.connect("pressed", self, "_open_page", ["wifi"])
	tiles.add_child(wifi_tile)
	var ctl_tile = UIKit.tile("res://ui/icons/g_controller.png", "Controller", "Pair or reconnect", 200)
	storage_sub = null
	ctl_tile.connect("pressed", self, "_open_page", ["hands"])
	tiles.add_child(ctl_tile)
	# ---- six icon-only buttons (v47 row of small square buttons); blue while a switch is on
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 22)
	col.add_child(row)
	var rc = _small("res://ui/v47/g_recenter.png", "Recenter")
	rc.connect("pressed", self, "_call_main", ["recenter_ui"])
	row.add_child(rc)
	mute_btn = _small("res://ui/v47/g_volume.png", "Mute")
	mute_btn.connect("pressed", self, "_on_mute")
	row.add_child(mute_btn)
	gaze_btn = _small("res://ui/icons/g_gaze.png", "Gaze cursor")
	gaze_btn.connect("pressed", self, "_on_gaze")
	row.add_child(gaze_btn)
	var tz = _small("res://ui/icons/g_clock.png", "Time zone")
	tz.connect("pressed", self, "_open_page", ["timezone"])
	row.add_child(tz)
	var shot = _small("res://ui/v47/g_photo.png", "Screenshot")
	shot.connect("pressed", self, "_on_screenshot")
	row.add_child(shot)
	var nt = _small("res://ui/v47/g_bell.png", "Notifications")
	nt.connect("pressed", self, "_open_page", ["notifications"])
	row.add_child(nt)
	# second row (Stage Z.4): Do Not Disturb and the sleep timer
	var row2 = HBoxContainer.new()
	row2.add_constant_override("separation", 22)
	col.add_child(row2)
	dnd_btn = _small("res://ui/v47/g_moon.png", "Do Not Disturb")
	dnd_btn.connect("pressed", self, "_on_dnd")
	row2.add_child(dnd_btn)
	sleep_btn = _small("res://ui/v47/g_power.png", "Sleep timer")
	sleep_btn.connect("pressed", self, "_on_sleep")
	row2.add_child(sleep_btn)
	for i in range(4):
		var pad = Control.new()
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(pad)
	# what the hovered small button does (the Quest shows no labels; this line keeps them findable)
	hint_lbl = UIKit.label("", "f_small", OTheme.c("text_dim"))
	hint_lbl.align = Label.ALIGN_CENTER
	col.add_child(hint_lbl)

func _small(icon_path: String, tip: String) -> Button:
	var b = Button.new()
	b.text = ""
	b.hint_tooltip = tip
	b.rect_min_size = Vector2(0, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	UIKit.style_button(b, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 12)
	var ic = UIKit.icon(icon_path, 36)
	ic.anchor_left = 0.5
	ic.anchor_right = 0.5
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = -18
	ic.margin_right = 18
	ic.margin_top = -18
	ic.margin_bottom = 18
	b.add_child(ic)
	b.connect("mouse_entered", self, "_hint", [tip])
	b.connect("mouse_exited", self, "_hint", [""])
	return b

func _hint(t: String):
	if hint_lbl:
		hint_lbl.text = t

func _set_on(b: Button, on: bool):
	if on:
		UIKit.style_button(b, UIKit.blue(), OTheme.c("accent_hover"), UIKit.blue(), 12)
	else:
		UIKit.style_button(b, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 12)

# v47 slider: a thick bar, blue up to the value, the icon sitting at the left inside it, no knob
func _make_slider(icon_path: String) -> HSlider:
	var s = HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.rect_min_size = Vector2(0, 62)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track = UIKit.flat(OTheme.c("card"), 10)
	track.content_margin_top = 31
	track.content_margin_bottom = 31
	var fill = UIKit.flat(UIKit.blue(), 10)
	fill.content_margin_top = 31
	fill.content_margin_bottom = 31
	s.add_stylebox_override("slider", track)
	s.add_stylebox_override("grabber_area", fill)
	s.add_stylebox_override("grabber_area_highlight", fill)
	var none = ImageTexture.new()
	var im = Image.new()
	im.create(2, 62, false, Image.FORMAT_RGBA8)
	none.create_from_image(im)
	s.add_icon_override("grabber", none)
	s.add_icon_override("grabber_highlight", none)
	s.add_icon_override("grabber_disabled", none)
	var ic = UIKit.icon(icon_path, 30)
	ic.rect_position = Vector2(18, 16)
	s.add_child(ic)
	if OTheme.UIStyle.is_v50():
		# v50 (V04 4.5 s): pill-shaped track, blue fill, a white round knob carrying the icon at the end of the fill
		for k in ["slider", "grabber_area", "grabber_area_highlight"]:
			s.get_stylebox(k).set_corner_radius_all(31)
		var kt = _knob_tex()
		s.add_icon_override("grabber", kt)
		s.add_icon_override("grabber_highlight", kt)
		ic.modulate = Color(0.12, 0.16, 0.2, 1)
		s.connect("value_changed", self, "_knob_icon", [s, ic])
		s.connect("resized", self, "_knob_icon", [0, s, ic])
		call_deferred("_knob_icon", 0, s, ic)
	return s

const KNOB = {}
static func _knob_tex() -> ImageTexture:
	if KNOB.has("t"):
		return KNOB["t"]
	var n = 58
	var img = Image.new()
	img.create(n, n, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(n):
		for x in range(n):
			var d = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(n / 2.0, n / 2.0))
			img.set_pixel(x, y, Color(1, 1, 1, clamp(n / 2.0 - 1.0 - d, 0.0, 1.0)))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	KNOB["t"] = t
	return t

func _knob_icon(_v, s, ic):
	if not is_instance_valid(s) or not is_instance_valid(ic):
		return
	var r = (s.value - s.min_value) / max(1.0, s.max_value - s.min_value)
	var cx = r * (s.rect_size.x - 58) + 29
	ic.rect_position = Vector2(cx - 15, 16)

func _on_bright_changed(v):
	if main and main.envm and main.envm.has_method("set_brightness"):
		main.envm.set_brightness(float(v) / 100.0)

func _open_page(id: String):
	if main:
		if id == "notifications":
			main.open_notifications()
			return
		main.open_settings_page(id)

func _call_main(method_name: String):
	if main and main.has_method(method_name):
		main.call(method_name)

func _on_screenshot():
	if main == null:
		return
	var r = load("res://scripts/Screenshot.gd").take(main.content_viewport)
	if r["ok"]:
		main.notify("system", "Screenshot saved", r["path"], "tab:gallery")
	else:
		main.notify("error", "Screenshot failed", r["error"], "")

func _on_settings():
	if main:
		main._on_Tab_pressed("settings")

func _vol_plugin():
	if Engine.has_singleton("VolumeKeyPlugin"):
		return Engine.get_singleton("VolumeKeyPlugin")
	return null

func _on_vol_changed(v):
	var p = _vol_plugin()
	if p:
		p.call("setMusicVolumePercent", int(v))
		if main:
			main._refresh_vol_dock_btn()

func _on_mute():
	var p = _vol_plugin()
	if p:
		p.call("toggleMusicMute")
	refresh()
	if main:
		main._refresh_vol_dock_btn()

func _on_dnd():
	if main and main.notifications:
		main.notifications.set_dnd(not main.notifications.dnd)
	refresh()

func _on_sleep():
	if main and main.sleep_timer:
		main.sleep_timer.cycle()
		hint_lbl.text = main.sleep_timer.label()
	refresh()

func _on_gaze():
	if main and main.gaze_raycast:
		var now = not main.gaze_raycast.show_gaze_cursor
		main._on_BtnToggleGaze_toggled(now)
	refresh()

func _refresh_row2():
	if dnd_btn != null and main and main.notifications:
		_set_on(dnd_btn, main.notifications.dnd_active())
	if sleep_btn != null and main and main.sleep_timer:
		_set_on(sleep_btn, main.sleep_timer.active())

func refresh():
	_refresh_row2()
	# battery
	var pct = "--%"
	if Engine.has_singleton("AppManagerPlugin"):
		var st = str(Engine.get_singleton("AppManagerPlugin").call("getBatteryStatus"))
		if st != "unknown" and st != "":
			var parts = st.split(":")
			pct = str(int(parts[0])) + "%"
	battery_lbl.text = pct
	# date
	var d = OS.get_datetime()
	date_lbl.text = DAYS[int(d["weekday"]) % 7] + ", " + MONTHS[(int(d["month"]) - 1) % 12] + " " + str(d["day"])
	# volume
	var p = _vol_plugin()
	if p:
		var cur = int(p.call("getMusicVolume"))
		var mx = max(1, int(p.call("getMusicVolumeMax")))
		var muted = bool(p.call("isMusicMuted"))
		vol_slider.set_block_signals(true)
		vol_slider.value = 0 if muted else int(round(100.0 * float(cur) / float(mx)))
		vol_slider.set_block_signals(false)
		_set_on(mute_btn, muted or cur <= 0)
		mute_btn.hint_tooltip = "Unmute" if (muted or cur <= 0) else "Mute"
	# wifi
	var wifi = "Not available"
	if Engine.has_singleton("AppManagerPlugin"):
		var status = str(Engine.get_singleton("AppManagerPlugin").call("getWifiStatus"))
		if status.begins_with("connected:"):
			var wp = status.split(":")
			wifi = wp[1] if wp.size() >= 2 and wp[1] != "" else "Connected"
		elif status == "disabled":
			wifi = "Off"
		elif status == "disconnected":
			wifi = "Not connected"
	wifi_sub.text = wifi
	if main and main.envm and bright_slider:
		bright_slider.set_block_signals(true)
		bright_slider.value = int(round(float(main.envm.brightness) * 100.0))
		bright_slider.set_block_signals(false)
	# gaze
	if main and main.gaze_raycast:
		_set_on(gaze_btn, main.gaze_raycast.show_gaze_cursor)
