extends Reference

# Settings > System: the left list of sub-pages (names taken from the Quest reference screenshots)
# and the pages themselves. "h" is the SettingsPages node that owns the layout (h.col is where rows go).
#
# Every row here is one of:
#   real        - reads or changes something on the headset / launcher
#   addition    - an OldUI-Go addition (labelled as such)
#   unavailable - the Quest feature can't exist on Oculus Go (explained)
#   pending     - the Quest page exists, but no reference screenshot has been supplied yet, so nothing is invented

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const InputDiagS = preload("res://scripts/InputDiag.gd")

# id, label, kind
const SUBS = [
	["display", "Display", "real"],
	["windows", "Windows", "real"],
	["inputtest", "Input Test", "real"],
	["sound", "Sound", "real"],
	["voice", "Voice Commands", "unavailable"],
	["camera", "Camera", "unavailable"],
	["language", "Language and Region", "real"],
	["time", "Time", "real"],
	["keyboard", "Keyboard", "real"],
	["transfer", "Wi-Fi Transfer", "real"],
	["quest_link", "Quest Link", "unavailable"],
	["tracking", "Headset Tracking", "unavailable"],
	["backup", "Backup", "unavailable"],
	["developer", "Developer", "real"],
	["software", "Software Update", "real"],
	["power", "Power", "real"],
	["about", "About", "real"],
	["support", "Tips and support", "pending"],
]

const WHY = {
	"voice": "Voice commands use Meta's online voice service, which isn't available on Oculus Go.",
	"camera": "The Oculus Go has no cameras, so there are no camera settings.",
	"quest_link": "Quest Link is a Quest feature. The Oculus Go can't be used as a PC VR headset this way.",
	"tracking": "The Oculus Go tracks the rotation of your head only (3DoF), so there are no tracking options.",
	"backup": "Backup stores your data in a Meta account, and Meta's online services can no longer be reached from Oculus Go.",
}
const PENDING = {
	"support": "This page exists on the Quest, but no reference screenshot of it has been added yet, so it hasn't been built.",
}

var _host = null
var _diag = null

func label_for(id: String) -> String:
	for s in SUBS:
		if s[0] == id:
			return s[1]
	return id.capitalize()

func is_sub(id: String) -> bool:
	for s in SUBS:
		if s[0] == id:
			return true
	return false

func build(h, id: String):
	_host = h
	if WHY.has(id):
		h.col.add_child(UIKit.row("Not available on Oculus Go", "", false))
		h._note(WHY[id])
	elif PENDING.has(id):
		h.col.add_child(UIKit.row("Not built yet", "", false))
		h._note(PENDING[id])
	elif has_method("page_" + id):
		call("page_" + id, h)

# ---------- shared row helpers ----------
func slider_row(h, title: String, sub: String, mn: float, mx: float, step: float, val: float, target, method: String, suffix: String = "%") -> Button:
	var row = UIKit.row(title, sub, false)
	var lab = UIKit.add_value(row, str(int(round(val))) + suffix)
	lab.margin_left = -150
	lab.margin_right = -26
	var sl = UIKit.thin_slider(mn, mx, step, val)
	sl.anchor_left = 1.0
	sl.anchor_right = 1.0
	sl.anchor_top = 0.5
	sl.anchor_bottom = 0.5
	sl.margin_left = -540
	sl.margin_right = -170
	sl.margin_top = -16
	sl.margin_bottom = 16
	sl.connect("value_changed", self, "_slider_changed", [lab, suffix, target, method])
	row.add_child(sl)
	return row

func _slider_changed(v, lab, suffix: String, target, method: String):
	lab.text = str(int(round(v))) + suffix
	if target and is_instance_valid(target):
		target.call(method, v)

func switch_row(h, title: String, sub: String, on: bool, target, method: String) -> Button:
	var row = UIKit.row(title, sub)
	var sw = UIKit.add_switch(row, on)
	sw.set_meta("on", on)
	row.connect("pressed", self, "_switch_pressed", [sw, target, method])
	return row

func _switch_pressed(sw, target, method: String):
	var now = not (sw.has_meta("on") and bool(sw.get_meta("on")))
	sw.set_meta("on", now)
	UIKit.set_switch(sw, now)
	if target and is_instance_valid(target):
		target.call(method, now)

func tag(row: Button, text: String):
	# small label under the title that says where a row comes from
	var s = row.get_node_or_null("Subtitle")
	if s:
		s.text = text + "  -  " + s.text

# ---------- pages ----------
# Stage Z.4: Settings > System > Keyboard (the Quest has just this one switch)
func page_keyboard(h):
	_host = h
	h.col.add_child(switch_row(h, "Auto-Correction", "Auto-correct words", load("res://scripts/KeyboardPrefs.gd").autocorrect(), self, "_set_autocorrect"))

func _set_autocorrect(on: bool):
	load("res://scripts/KeyboardPrefs.gd").set_autocorrect(on)
	if _host != null and _host.main.get("keyboard_window") != null:
		_host.main.keyboard_window.autocorrect = on

func page_transfer(h):
	_host = h
	load("res://scripts/TransferPage.gd").build(h)

func page_display(h):
	_host = h
	var main = h.main
	h.col.add_child(UIKit.section("Interface"))
	h.col.add_child(slider_row(h, "Interface size", "Make the menus bigger or smaller", 70, 130, 5, round(main.ui_scale * 100.0), self, "_set_scale"))
	var dist = 100.0
	if main.windows:
		dist = round(main.windows.distance_scale * 100.0)
	h.col.add_child(slider_row(h, "Menu distance", "Horizon Classic: how far from you the menus float", 70, 160, 5, dist, self, "_set_distance"))
	h.col.add_child(UIKit.section("Windows (Horizon Classic)"))
	if main.windows:
		var cv = UIKit.row("Window curve", "Off, Subtle or Medium: how much big app windows bend around you (small windows stay flat). Now: " + CurveNames[main.windows.curve_level], true)
		cv.connect("pressed", self, "_cycle_curve", [h])
		h.col.add_child(cv)
		h.col.add_child(UIKit.row("Moving windows", "Hold the trigger on the bar above a window and drag, then let go. A quick tap picks it up; press again to drop it", false))
		h.col.add_child(UIKit.row("Resizing", "Same, on the corner handle at the bottom right", false))
		for d in main.windows.describe():
			h.col.add_child(UIKit.row(d["title"], "Turn " + str(int(d["yaw_deg"])) + " deg, height " + str(stepify(d["y"], 0.01)) + " m, size " + str(int(round(d["size"] * 100.0))) + "%", false))
		var rw = UIKit.row("Reset window positions", "Put the launcher, dock and Files back where they started")
		rw.connect("pressed", self, "_reset_windows", [h])
		h.col.add_child(rw)
	h.col.add_child(UIKit.section("Screen"))
	h._info_row("Refresh rate", str(int(Engine.iterations_per_second)) + " Hz" if main.is_vr_active else "Not in VR (preview)")

# ---------- Windows: open/minimise, layouts (OldUI-Go) ----------
const WIN_TITLES = {"launcher": "Launcher", "files": "Files", "gallery": "Camera", "browser": "Browser", "store": "Store", "events": "Explore"}

func page_windows(h):
	_host = h
	var wm = h.main.windows
	if wm == null:
		h.col.add_child(UIKit.row("Window manager not running", "", false))
		return
	h.col.add_child(UIKit.section("Open windows (up to 3)"))
	for id in wm.APP_WINS:
		var st = "Open" if wm.is_open(id) else "Minimised"
		if wm.is_open(id) and wm.focus_id == id and wm.open_count() > 1:
			st += ", in front"
		var r = UIKit.row(WIN_TITLES[id], st + ". Tap to " + ("minimise" if wm.is_open(id) else "open"))
		UIKit.add_value(r, "Hide" if wm.is_open(id) else "Show")
		r.connect("pressed", self, "_win_toggle", [h, id])
		h.col.add_child(r)
	var mx = UIKit.row("Maximise or restore the front window", "Makes it bigger and centres it. Tap again to put it back")
	mx.connect("pressed", self, "_win_max", [h])
	h.col.add_child(mx)
	h.col.add_child(UIKit.section("Layouts"))
	var layouts = [["single", "Single window", "Only the front window, in the middle"],
		["side", "Side by side", "The launcher and one other window next to each other"],
		["three", "Three-panel", "Files, launcher and Camera in a row"]]
	for l in layouts:
		var lr = UIKit.row(l[1], l[2])
		if wm.layout == l[0]:
			UIKit.add_value(lr, "Active")
		lr.connect("pressed", self, "_win_layout", [h, l[0]])
		h.col.add_child(lr)
	h.col.add_child(UIKit.section("Moving"))
	h.col.add_child(UIKit.row("Three window positions", "Windows sit in a Left, Middle or Right slot. Drag the bar under a window and let go: it snaps into the nearest slot, and swaps with the window that was there", false))
	h.col.add_child(UIKit.row("Resizing", "Point at a window corner until the blue bracket appears, then drag it", false))
	h.col.add_child(UIKit.section("Window height"))
	var hr = UIKit.row("Height of the windows", _lift_text(wm) + ". You can also drag a window's bar up or down. Every window moves together, so the row stays level", false)
	h.col.add_child(hr)
	var lr2 = HBoxContainer.new()
	lr2.add_constant_override("separation", 12)
	for b in [["Lower", -1], ["Higher", 1]]:
		var lb = Button.new()
		lb.text = b[0]
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.rect_min_size = Vector2(0, 56)
		lb.add_font_override("font", UIKit.font("f_small"))
		UIKit.style_button(lb, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 16)
		lb.disabled = (b[1] < 0 and wm.lift <= wm.LIFT_MIN + 0.001) or (b[1] > 0 and wm.lift >= wm.LIFT_MAX - 0.001)
		lb.connect("pressed", self, "_win_lift", [h, b[1]])
		lr2.add_child(lb)
	var rb = Button.new()
	rb.text = "Standard height"
	rb.focus_mode = Control.FOCUS_NONE
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.rect_min_size = Vector2(0, 56)
	rb.add_font_override("font", UIKit.font("f_small"))
	UIKit.style_button(rb, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 16)
	rb.disabled = abs(wm.lift) < 0.001
	rb.connect("pressed", self, "_win_lift_reset", [h])
	lr2.add_child(rb)
	h.col.add_child(lr2)
	h._note("This is an adjustable setting. How high the real Quest keeps its windows isn't something Horizon Classic could verify, so it starts at the standard height and you choose.")
	var rw = UIKit.row("Reset window positions", "Put the launcher, dock and Files back where they started")
	rw.connect("pressed", self, "_reset_windows_win", [h])
	h.col.add_child(rw)

func _lift_text(wm) -> String:
	if abs(wm.lift) < 0.001:
		return "Standard height"
	return "%d cm %s than standard" % [int(round(abs(wm.lift) * 100.0)), "higher" if wm.lift > 0 else "lower"]

func _win_lift(h, steps: int):
	h.main.windows.nudge_lift(steps)
	h.show_page("windows")

func _win_lift_reset(h):
	h.main.windows.set_lift(0.0)
	h.show_page("windows")

func _win_toggle(h, id: String):
	var wm = h.main.windows
	if wm.is_open(id):
		wm.minimize(id)
	else:
		wm.show_window(id)
	h.show_page("windows")

func _win_max(h):
	var wm = h.main.windows
	wm.toggle_maximize(wm.focus_id)
	h.show_page("windows")

func _win_layout(h, name: String):
	h.main.windows.set_layout(name)
	h.show_page("windows")

func _reset_windows_win(h):
	h.main.windows.reset_all()
	h.show_page("windows")

func _reset_windows(h):
	if h.main.windows:
		h.main.windows.reset_all()
		h.show_page("display")

const CurveNames = ["Off", "Subtle", "Medium"]

func _cycle_curve(h):
	var wm = h.main.windows
	if wm:
		wm.set_curve((wm.curve_level + 1) % 3)
		h.show_page("display")

func _set_scale(v):
	h_main().set_ui_scale(float(v) / 100.0)

func _set_distance(v):
	var m = h_main()
	if m.windows:
		m.windows.set_distance_scale(float(v) / 100.0)

func _toggle_theme(h):
	h.main.set_theme_mode("dark" if not OTheme.is_dark() else "light")

func h_main():
	return _host.main

func page_sound(h):
	_host = h
	var vp = null
	if Engine.has_singleton("VolumeKeyPlugin"):
		vp = Engine.get_singleton("VolumeKeyPlugin")
	h.col.add_child(UIKit.section("Volume"))
	if vp:
		var cur = int(vp.call("getMusicVolume"))
		var mx = max(1, int(vp.call("getMusicVolumeMax")))
		h.col.add_child(slider_row(h, "Media volume", "The headset volume", 0, 100, 5, round(100.0 * cur / mx), self, "_set_media_volume"))
		var mute = switch_row(h, "Mute", "Silence all sound", bool(vp.call("isMusicMuted")), self, "_set_mute")
		h.col.add_child(mute)
	else:
		h.col.add_child(UIKit.row("Volume control", "Available on the headset only", false))
	h.col.add_child(UIKit.section("Interface sounds (Horizon Classic)"))
	h.col.add_child(switch_row(h, "Interface sounds", "Short, quiet sounds when you click and open menus", h.main.sounds_enabled, h.main, "set_sounds_enabled"))
	h.col.add_child(slider_row(h, "Interface sound volume", "How loud those sounds are", 0, 100, 10, h.main.sound_volume, self, "_set_ui_volume"))
	h.col.add_child(switch_row(h, "Hover sounds", "A soft tick when you point at a button", Experimental.is_on("hover_sounds"), self, "_set_hover"))
	var sr = UIKit.row("Open Android sound settings", "For output device and system sounds")
	UIKit.add_chevron(sr)
	sr.connect("pressed", self, "_android_sound")
	h.col.add_child(sr)

func _set_media_volume(v):
	if Engine.has_singleton("VolumeKeyPlugin"):
		Engine.get_singleton("VolumeKeyPlugin").call("setMusicVolumePercent", int(v))
		h_main()._refresh_vol_dock_btn()

func _set_mute(on):
	if Engine.has_singleton("VolumeKeyPlugin"):
		var p = Engine.get_singleton("VolumeKeyPlugin")
		if bool(p.call("isMusicMuted")) != on:
			p.call("toggleMusicMute")
		h_main()._refresh_vol_dock_btn()

func _set_ui_volume(v):
	h_main().set_sound_volume(int(v))

func _set_hover(on):
	Experimental.set_on("hover_sounds", on)

func _install_info() -> String:
	if not Engine.has_singleton("AppManagerPlugin"):
		return "unknown (no app manager)"
	var raw = Engine.get_singleton("AppManagerPlugin").call("installPermissionInfo")
	if raw == null:
		return "unknown (older build). " + load("res://scripts/StoreInstall.gd").methods_seen()
	var r = JSON.parse(str(raw))
	if r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
		return "unknown"
	var d = r.result
	var st = int(d.get("state", -1))
	var t = "Android says: " + ("allowed" if st == 1 else ("blocked" if st == 0 else "can't tell"))
	t += ". Settings switch: " + str(d.get("secure", "?")) + ". Pages here: " + ("install-permission " if d.get("perAppPage", false) else "") + ("security " if d.get("securityPage", false) else "") + ("app-info" if d.get("appInfoPage", false) else "")
	return t

func _install_page():
	var r = null
	if Engine.has_singleton("AppManagerPlugin"):
		r = Engine.get_singleton("AppManagerPlugin").call("openInstallPermissionSettings")
	if r == null and _host != null:
		_host._note("The app on this headset didn't answer. " + load("res://scripts/StoreInstall.gd").methods_seen())

func _install_permission():
	var h = _host
	var Inst = load("res://scripts/StoreInstall.gd")
	var r0 = null
	if Engine.has_singleton("AppManagerPlugin"):
		r0 = Engine.get_singleton("AppManagerPlugin").call("allowUnknownSources")
	if r0 == null:
		if h != null:
			h._note("The app on this headset didn't answer. " + Inst.methods_seen())
		return
	var r = str(r0)
	if h != null:
		if r == "ok":
			h._note("Unknown sources is on. The Store can install now.")
		elif r == "no_adb":
			h._note("The headset's debug bridge isn't reachable. From a PC: adb shell settings put global install_non_market_apps 1")
		else:
			h._note("Android didn't accept the change. From a PC: adb shell settings put global install_non_market_apps 1")

func _android_sound():
	if Engine.has_singleton("AppManagerPlugin"):
		Engine.get_singleton("AppManagerPlugin").call("launchSoundSettings")

func page_language(h):
	_host = h
	h.col.add_child(UIKit.section("Language"))
	for pair in [["English", "en"], ["Espanol", "es"]]:
		var r = UIKit.row(pair[0], "", true)
		if Language.current_locale == pair[1]:
			UIKit.add_check(r)
		r.connect("pressed", self, "_on_language", [h, pair[1]])
		h.col.add_child(r)

func _on_language(h, locale: String):
	Language.set_locale(locale)
	h.show_page("language")

func page_time(h):
	_host = h
	h.col.add_child(UIKit.section("Time zone"))
	var tz = UIKit.row("Time zone", "Used for the clock in the dock")
	UIKit.add_value(tz, h._tz_name(h._tz_id()))
	UIKit.add_chevron(tz)
	tz.connect("pressed", h, "show_page", ["timezone"])
	h.col.add_child(tz)
	var sync = UIKit.row("Set time automatically", h.status_msg if h.status_msg != "" else "Sync the clock from the internet")
	UIKit.add_value(sync, "Sync now")
	sync.connect("pressed", h, "_on_sync")
	h.col.add_child(sync)
	h.col.add_child(UIKit.section("Clock (Horizon Classic)"))
	h.col.add_child(switch_row(h, "24-hour clock", "Show 13:05 instead of 1:05 PM in the dock", Experimental.is_on("clock24"), self, "_set_clock24"))

func _set_clock24(on):
	Experimental.set_on("clock24", on)
	var m = h_main()
	m.dock._update_dock_clock(OS.get_time())

func page_software(h):
	h.col.add_child(UIKit.section("This headset"))
	h._info_row("Android version", h._getprop("ro.build.version.release"))
	h._info_row("Build", h._getprop("ro.build.display.id"))
	h.col.add_child(UIKit.section("Horizon Classic"))
	h._info_row("Launcher version", h.launcher_version())
	h._info_row("Interface", "Quest v47 recreation, v0.8")
	h._note("System updates for the Oculus Go are installed by the headset itself. Horizon Classic doesn't change them.")

func page_power(h):
	h.col.add_child(UIKit.section("Battery"))
	var pct = "Unknown"
	var state = ""
	if Engine.has_singleton("AppManagerPlugin"):
		var st = str(Engine.get_singleton("AppManagerPlugin").call("getBatteryStatus"))
		if st != "unknown" and st != "":
			var parts = st.split(":")
			pct = str(int(parts[0])) + "%"
			state = "Charging" if parts.size() >= 2 and parts[1] == "1" else "Not charging"
	var card = UIKit.row("Battery " + pct, state if state != "" else "Battery level isn't available outside the headset", false)
	card.rect_min_size = Vector2(0, 92)
	h.col.add_child(card)
	h.col.add_child(UIKit.section("Dock (Horizon Classic)"))
	h.col.add_child(switch_row(h, "Battery percentage in dock", "Show the number next to the battery icon", Experimental.is_on("battery_percent"), self, "_set_battery_pct"))
	h._note("Sleep and power-off are handled by the headset's own sensors; Horizon Classic has no control over them.")

func _set_battery_pct(on):
	Experimental.set_on("battery_percent", on)
	h_main()._refresh_battery_dock_btn()

func page_about(h):
	h.col.add_child(UIKit.section("This headset"))
	h._info_row("Model", OS.get_model_name())
	h._info_row("Android version", h._getprop("ro.build.version.release"))
	h._info_row("Build", h._getprop("ro.build.display.id"))
	h._info_row("Storage", h.storage_summary())
	var bat = "Unknown"
	if Engine.has_singleton("AppManagerPlugin"):
		var st = str(Engine.get_singleton("AppManagerPlugin").call("getBatteryStatus"))
		if st != "unknown" and st != "":
			bat = str(int(st.split(":")[0])) + "%"
	h._info_row("Battery", bat)
	h.col.add_child(UIKit.section("Horizon Classic"))
	h._info_row("Launcher version", h.launcher_version())
	var gv = Engine.get_version_info()
	h._info_row("Engine", "Godot " + str(gv.get("string", "3.2.2")))
	h._info_row("Package", "aaa.oculusgodotlauncher.app")
	h.col.add_child(UIKit.section("Open source"))
	h._note("Based on OculusGo-dot-Launcher by jonathanhecl (MIT license). Onest font by The Onest Project Authors (SIL Open Font License 1.1). Horizon Classic is an unofficial recreation and is not affiliated with Meta.")

func page_inputtest(h):
	_host = h
	_diag = InputDiagS.new()   # kept here so its signal targets stay alive
	_diag.build(h)

func _overlay_toggle(on):
	var m = h_main()
	if m.debug_overlay:
		m.debug_overlay.set_enabled(on)

func _clear_log(h):
	if h.main.pointer_hub:
		h.main.pointer_hub.clear_log()
		h.show_page("developer")

func page_developer(h):
	_host = h
	h.col.add_child(UIKit.section("Input debugging (Horizon Classic)"))
	var on = h.main.debug_overlay != null and h.main.debug_overlay.enabled
	h.col.add_child(switch_row(h, "Input debug overlay", "Shows the raw controller trigger and buttons, what the pointer hits and the latest events, in front of you", on, self, "_overlay_toggle"))
	if h.main.pointer_hub:
		h.col.add_child(UIKit.row("Input log file", h.main.pointer_hub.log_path(), false))
		var cl = UIKit.row("Clear input log", "Start a fresh log before a test", true)
		cl.connect("pressed", self, "_clear_log", [h])
		h.col.add_child(cl)
		h._note("Copy the log to a PC with:  adb pull /sdcard/OldUI-Go/input_log.txt")
	h.col.add_child(UIKit.section("Debugging"))
	var adb = h._getprop("persist.sys.usb.config")
	if adb == "":
		adb = h._getprop("sys.usb.config")
	h._info_row("USB mode", adb if adb != "" else "Unknown")
	h._info_row("Device ID", OS.get_unique_id().substr(0, 8) + "..." if OS.get_unique_id() != "" else "Unknown")
	h.col.add_child(UIKit.section("Installing apps"))
	var ip0 = UIKit.row("Open install permission page", "Opens Android's page where Horizon Classic is allowed to install apps. The pop-up Android shows when an install is blocked can't be pressed in VR; this is the same page as a normal screen.", true)
	ip0.connect("pressed", self, "_install_page")
	h.col.add_child(ip0)
	var ip = UIKit.row("Allow with debug bridge", "Only if the page above doesn't exist on your headset: switches Unknown sources on through the headset's local debug bridge (needs adb over the network on the headset). Installs still ask Android to confirm.", true)
	ip.connect("pressed", self, "_install_permission")
	h.col.add_child(ip)
	h._info_row("Install permission", _install_info())
	h.col.add_child(UIKit.section("Launcher"))
	h._info_row("Package", "aaa.oculusgodotlauncher.app")
	h._info_row("VR mode", "Active" if h.main.is_vr_active else "Preview (no headset)")
	h._info_row("Android plugin", "Loaded" if Engine.has_singleton("AppManagerPlugin") else "Not loaded")
	h._note("Install apps over USB with: adb install -r app.apk")
