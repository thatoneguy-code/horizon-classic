extends Control

# Quest-style settings sub-pages, built in code. Real data wherever the headset allows it;
# pages for Quest-only services say so plainly instead of pretending.

const SysAppsUI = preload("res://scripts/SettingsSysApps.gd")
const AppsPagesS = preload("res://scripts/SettingsApps.gd")
const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const SettingsSystemS = preload("res://scripts/SettingsSystem.gd")
const SettingsLabS = preload("res://scripts/SettingsLab.gd")
const SettingsMaintS = preload("res://scripts/SettingsMaint.gd")
const SettingsStartupS = preload("res://scripts/SettingsStartup.gd")
const SettingsMenuLabS = preload("res://scripts/SettingsMenuLab.gd")
const SettingsSessionS = preload("res://scripts/SettingsSession.gd")
const SettingsProfileS = preload("res://scripts/SettingsProfile.gd")
const SettingsProfileViewS = preload("res://scripts/SettingsProfileView.gd")
const SettingsEnvManageS = preload("res://scripts/SettingsEnvManage.gd")
const SettingsMediaS = preload("res://scripts/SettingsMedia.gd")
const EnvSelectorS = preload("res://scripts/EnvSelector.gd")
const Cats = preload("res://scripts/SettingsCats.gd")
const PagesExtra = preload("res://scripts/SettingsPagesExtra.gd")
var EXTRA = PagesExtra.new()
const OLDUI_VERSION = "1.0.0"
var SYS = SettingsSystemS.new()
var ENVSEL = EnvSelectorS.new()
var MAINT = SettingsMaintS.new()
var STARTUP = SettingsStartupS.new()
var MENULAB = SettingsMenuLabS.new()
var SESSION = SettingsSessionS.new()
var session = {}   # what the session menu card is about: {pkg, source}
var PROFILE = SettingsProfileS.new()
var PROFVIEW = SettingsProfileViewS.new()
var ENVMAN = SettingsEnvManageS.new()
var MEDIA = SettingsMediaS.new()
var LAB = SettingsLabS.new()
var nav_scroll = null
var nav_col = null

var main = null
var page_id = ""
var scroll = null
var col = null
var status_msg = ""
var _env_tiles = {}
var _test_apps = null   # tests only: lets me render the page without a headset
var _swatches = []
var APPSUI = AppsPagesS.new()
var custom_root = null   # a page with its own full-window layout (Store) puts its root here
var _orig_col = null

const PARENTS = {"timezone": "time", "envdiag": "personalization", "envmanage": "personalization", "envitem": "envmanage", "media": "storage", "appitem": "installed_apps", "appperms": "installed_apps", "perm_location": "permissions", "perm_microphone": "permissions", "perm_storage": "permissions"}
const TITLES = {
	"system": "System", "timezone": "Time zone", "wifi": "Wi-Fi", "personalization": "Personalization", "profile": "Profile Picture",
	"storage": "Storage", "apps": "Apps", "hands": "Hands and Controllers", "accessibility": "Accessibility",
	"experimental": "Experimental Lab", "guardian": "Guardian", "notifications": "Notifications",
	"accounts": "Accounts", "privacy": "Privacy", "security": "Security",
	"recovery": "Recovery and Diagnostics", "startup": "Startup and Return", "menulab": "Menu Lab", "sessionmenu": "Menu", "profileview": "Profile", "workspaces": "Workspaces", "search": "Search results", "envdiag": "Environment diagnostics", "envmanage": "Manage environments", "envitem": "Environment", "media": "Media", "appitem": "App", "appperms": "App permissions", "perm_location": "Location", "perm_microphone": "Microphone", "perm_storage": "Storage"}
const UNAVAILABLE = {
	"guardian": "Guardian isn't available on Oculus Go. The Go only tracks the rotation of your head, so there is no play area or boundary to set up.",
	"accounts": "Meta accounts and app sharing need Meta's online services, which the Oculus Go can no longer reach. Horizon Classic works without an account.",
	"privacy": "Activity and friends-list privacy belong to Meta's social features, which aren't available on Oculus Go.",
	"security": "Headset unlock patterns are a Quest feature. The Oculus Go doesn't have one."}
const ZONES = [
	["Honolulu", "Pacific/Honolulu"], ["Anchorage", "America/Anchorage"], ["Los Angeles", "America/Los_Angeles"],
	["Denver", "America/Denver"], ["Chicago", "America/Chicago"], ["New York", "America/New_York"],
	["Halifax", "America/Halifax"], ["Mexico City", "America/Mexico_City"], ["Bogota", "America/Bogota"],
	["Sao Paulo", "America/Sao_Paulo"], ["Buenos Aires", "America/Argentina/Buenos_Aires"], ["Santiago", "America/Santiago"],
	["Montevideo", "America/Montevideo"], ["UTC", "UTC"], ["London", "Europe/London"], ["Madrid", "Europe/Madrid"],
	["Paris", "Europe/Paris"], ["Berlin", "Europe/Berlin"], ["Athens", "Europe/Athens"], ["Cairo", "Africa/Cairo"],
	["Lagos", "Africa/Lagos"], ["Johannesburg", "Africa/Johannesburg"], ["Istanbul", "Europe/Istanbul"],
	["Moscow", "Europe/Moscow"], ["Dubai", "Asia/Dubai"], ["Karachi", "Asia/Karachi"], ["India", "Asia/Kolkata"],
	["Bangkok", "Asia/Bangkok"], ["Beijing", "Asia/Shanghai"], ["Tokyo", "Asia/Tokyo"], ["Seoul", "Asia/Seoul"],
	["Sydney", "Australia/Sydney"], ["Auckland", "Pacific/Auckland"]]

func _ready():
	anchor_right = 1.0
	anchor_bottom = 1.0
	margin_left = 28
	margin_top = 24
	margin_right = -28
	margin_bottom = -24
	visible = false
	scroll = ScrollContainer.new()
	scroll.anchor_right = 1.0
	scroll.anchor_bottom = 1.0
	scroll.scroll_horizontal_enabled = false
	UIKit.style_scroll(scroll)
	add_child(scroll)
	col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 12)
	scroll.add_child(col)

func parent_page() -> String:
	if Cats.CHILD_OF.has(page_id):
		return Cats.CHILD_OF[page_id]
	return PARENTS.get(page_id, "")

# a closed launcher window lets go of the page it had built
func release():
	_drop_custom_root()
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	page_id = ""

# A page that needs its own layout (v47 Store: left list, centre grid, right filters) covers the whole window with
# root; its content column becomes "col" so the shared helpers (_note, rows) keep working while it is shown.
func use_custom_root(root: Control, content_col: VBoxContainer):
	_drop_custom_root()
	custom_root = root
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.margin_left = -margin_left
	root.margin_top = -margin_top
	root.margin_right = -margin_right
	root.margin_bottom = -margin_bottom
	add_child(root)
	scroll.visible = false
	if nav_scroll:
		nav_scroll.visible = false
	_orig_col = col
	col = content_col

func _drop_custom_root():
	if custom_root != null:
		if is_instance_valid(custom_root):
			remove_child(custom_root)
			custom_root.queue_free()
		custom_root = null
	if _orig_col != null:
		col = _orig_col
		_orig_col = null
	scroll.visible = true

func show_page(id: String):
	id = Cats.resolve(id)
	_drop_custom_root()
	page_id = id
	_env_tiles.clear()
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	scroll.scroll_vertical = 0
	var cat = Cats.category_of(id)
	var sysmode = cat != ""
	_set_system_layout(sysmode, id)
	var title = Cats.label_of(id)
	if title == "":
		title = TITLES.get(id, SYS.label_for(id) if SYS.is_sub(id) else id.capitalize())
	if id == "timezone":
		title = "Time zone"
	if id == "appitem" or id == "appperms":
		title = APPSUI.page_title(id)
	if id != "notiflist":
		col.add_child(_page_header(title, id, sysmode))
	if main:
		main.set_chrome_title("Notifications" if id == "notiflist" else "Settings")
	if APPSUI.has_page(id):
		APPSUI.build(self, id)
	elif EXTRA.has_page(id):
		EXTRA.build(self, id)
	elif SYS.is_sub(id):
		SYS.build(self, id)
	elif id == "timezone":
		_page_timezone()
	elif id == "notiflist":
		MAINT._np.build(self, MAINT)          # the bell's list of notices (launcher page "notifs")
	elif MAINT.has_page(id):
		MAINT.build(self, id)
	elif STARTUP.has_page(id):
		STARTUP.build(self, id)
	elif MENULAB.has_page(id):
		MENULAB.build(self, id)
	elif SESSION.has_page(id):
		SESSION.build(self, id)
	elif PROFVIEW.has_page(id):
		PROFVIEW.build(self, id)
	elif ENVMAN.has_page(id):
		ENVMAN.build(self, id)
	elif MEDIA.has_page(id):
		MEDIA.build(self, id)
	elif main and main.envm and main.envm.diag.has_page(id):
		main.envm.diag.build(self, id)
	elif UNAVAILABLE.has(id):
		_page_unavailable(id)
	elif has_method("_page_" + id):
		call("_page_" + id)
	status_msg = ""

func _np_state():
	return MAINT._np

func _set_system_layout(on: bool, current: String):
	if nav_scroll == null:
		nav_scroll = ScrollContainer.new()
		nav_scroll.anchor_bottom = 1.0
		nav_scroll.margin_right = 380
		nav_scroll.scroll_horizontal_enabled = false
		UIKit.style_scroll(nav_scroll)
		add_child(nav_scroll)
		nav_col = VBoxContainer.new()
		nav_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_col.rect_min_size = Vector2(360, 0)
		nav_col.add_constant_override("separation", 4)
		nav_scroll.add_child(nav_col)
	nav_scroll.visible = on
	scroll.margin_left = 404 if on else 0
	if not on:
		return
	for c in nav_col.get_children():
		nav_col.remove_child(c)
		c.queue_free()
	Cats.fill_nav(self, nav_col, current)

func _reveal_nav(it):
	if is_instance_valid(it) and nav_scroll:
		yield(get_tree(), "idle_frame")
		if is_instance_valid(it):
			# Godot 3.2.2 has no ensure_control_visible: scroll so the open entry sits in view
			var y = it.rect_position.y
			var vh = nav_scroll.rect_size.y
			if y + it.rect_size.y > nav_scroll.scroll_vertical + vh:
				nav_scroll.scroll_vertical = int(y + it.rect_size.y - vh + 20)

const NAV_ICONS = {"display": "res://ui/icons/g_display.png", "windows": "res://ui/v47/g_windows.png", "inputtest": "res://ui/v47/g_input.png",
	"sound": "res://ui/v47/g_volume.png", "voice": "res://ui/v47/g_mic.png", "camera": "res://ui/v47/g_camera.png",
	"language": "res://ui/v47/g_globe.png", "time": "res://ui/icons/g_clock.png", "keyboard": "res://ui/v47/g_keyboard.png",
	"quest_link": "res://ui/v47/g_link.png", "tracking": "res://ui/v47/g_wave.png", "backup": "res://ui/v47/g_cloud.png",
	"developer": "res://ui/v47/g_cube.png", "software": "res://ui/v47/g_update.png", "power": "res://ui/v47/g_power.png",
	"about": "res://ui/icons/g_info.png", "support": "res://ui/v47/g_bulb.png"}

func _nav_item_icon(id: String, text: String, icon_path: String, selected: bool) -> Button:
	var b = _nav_item(id, text, "real", selected)
	var ic = b.get_child(0)
	ic.texture = load(icon_path)
	return b

func _nav_item(id: String, text: String, kind: String, selected: bool) -> Button:
	# v47 Settings list: glyph + name, the open page on a lighter rounded bar (not blue)
	var b = Button.new()
	b.text = text
	b.align = Button.ALIGN_LEFT
	b.clip_text = true
	b.rect_min_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clear = StyleBoxEmpty.new()
	clear.content_margin_left = 66
	var hov = UIKit.flat(OTheme.c("overlay_hover"), 40)
	hov.content_margin_left = 66
	var sel = UIKit.flat(OTheme.c("card"), 40)
	sel.content_margin_left = 66
	b.add_stylebox_override("normal", sel if selected else clear)
	b.add_stylebox_override("hover", sel if selected else hov)
	b.add_stylebox_override("pressed", sel)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var fc = OTheme.c("text") if kind == "real" or selected else OTheme.c("text_dim")
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, fc)
	b.add_font_override("font", UIKit.font("f_name" if selected else "f_body"))
	var ic = UIKit.icon(NAV_ICONS.get(id, "res://ui/icons/g_gear.png"), 30)
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = 20
	ic.margin_right = 50
	ic.margin_top = -15
	ic.margin_bottom = 15
	if kind != "real" and not selected:
		ic.modulate = OTheme.c("text_dim")
	b.add_child(ic)
	b.connect("pressed", self, "show_page", [id])
	return b

# v47 page header: the page name centred on top, a back arrow on the left when there is somewhere to go back to
func _page_header(title: String, id: String, sysmode: bool) -> Control:
	var head = Control.new()
	head.rect_min_size = Vector2(0, 70)
	var l = UIKit.label(title, "f_head", OTheme.c("text"))
	l.anchor_right = 1.0
	l.anchor_bottom = 1.0
	l.align = Label.ALIGN_CENTER
	l.valign = Label.VALIGN_CENTER
	head.add_child(l)
	if (not sysmode) or (sysmode and parent_page() != ""):
		var back = Button.new()
		back.icon = load("res://ui/v47/g_arrow_left.png")
		back.expand_icon = true
		back.rect_position = Vector2(0, 13)
		back.rect_size = Vector2(44, 44)
		back.add_stylebox_override("normal", StyleBoxEmpty.new())
		back.add_stylebox_override("focus", StyleBoxEmpty.new())
		back.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
		back.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
		back.connect("pressed", self, "_header_back")
		head.add_child(back)
	return head

# ---- Settings search ("Search Settings" on the home grid) ----
var search_text = ""
const OSK = preload("res://scripts/OnScreenKeyboard.gd")
const EmojiLabelS = preload("res://scripts/EmojiLabel.gd")

func open_search():
	var host = get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("SettingsSearchOverlay")
	if old:
		old.queue_free()
	var o = Panel.new()
	o.name = "SettingsSearchOverlay"
	o.anchor_right = 1.0
	o.anchor_bottom = 1.0
	o.add_stylebox_override("panel", UIKit.flat(OTheme.c("bg"), 0))
	var f = UIKit.search_field(search_text + "|", 54)
	f.rect_position = Vector2(430, 30)
	f.rect_size = Vector2(580, 54)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.get_node("Placeholder").add_color_override("font_color", OTheme.c("text"))
	o.add_child(f)
	var kb = OSK.new()
	kb.rect_position = Vector2(80, 130)
	kb.build(1280)
	kb.set_text(search_text)
	kb.connect("text_changed", self, "_search_typed", [f])
	kb.connect("done", self, "_search_done", [o])
	o.add_child(kb)
	host.add_child(o)

func _search_typed(t, f):
	search_text = str(t)
	EmojiLabelS.set_text(f.get_node("Placeholder"), search_text, "|")

func _search_done(o):
	o.queue_free()
	main.open_settings_page("search")

func _page_search():
	var q = search_text.strip_edges().to_lower()
	var found = 0
	var all = []
	for e in main.settings_grid.ENTRIES:
		all.append([e[0], e[2], e[3]])
	for c in Cats.CATS.keys():
		for sb in Cats.CATS[c][1]:
			all.append([sb[0], sb[1], Cats.CATS[c][0]])
	for e2 in all:
		if q == "" or str(e2[1]).to_lower().find(q) >= 0 or str(e2[2]).to_lower().find(q) >= 0:
			var r = UIKit.row(e2[1], e2[2])
			UIKit.add_chevron(r)
			r.connect("pressed", main, "open_settings_page", [e2[0]])
			col.add_child(r)
			found += 1
	if found == 0:
		_note("Nothing in Settings matches \"" + search_text + "\".")

# list under a dropdown chip; picking calls target.method(index)
func _open_dropdown(chip, options, current, target, method):
	var host = get_parent()
	if host == null:
		return
	_close_dropdown()
	var overlay = Control.new()
	overlay.name = "SettingsDropdown"
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.connect("gui_input", self, "_dropdown_bg_input")
	var menu = Panel.new()
	var st = UIKit.flat(OTheme.c("card"), 14)
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 14
	menu.add_stylebox_override("panel", st)
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 8
	vb.margin_right = -8
	vb.margin_top = 8
	vb.margin_bottom = -8
	vb.add_constant_override("separation", 2)
	menu.add_child(vb)
	for i in range(options.size()):
		var b = UIKit.nav_button(str(options[i]), false, "", 52)
		if i == current:
			UIKit.add_check(b)
		b.connect("pressed", self, "_dropdown_pick", [target, method, i])
		vb.add_child(b)
	var rect = chip.get_global_rect()
	var mw = max(rect.size.x, 300)
	var mh = 16 + options.size() * 54
	var origin = host.get_global_rect().position
	var pos = rect.position - origin
	var y = pos.y + rect.size.y + 6
	if y + mh > host.rect_size.y - 10:
		y = max(10, pos.y - mh - 6)
	menu.rect_size = Vector2(mw, mh)
	menu.rect_position = Vector2(clamp(pos.x + rect.size.x - mw, 10, max(10, host.rect_size.x - mw - 10)), y)
	overlay.add_child(menu)
	host.add_child(overlay)

func _dropdown_bg_input(ev):
	if ev is InputEventMouseButton and ev.pressed:
		_close_dropdown()

func _close_dropdown():
	var host = get_parent()
	if host:
		var o = host.get_node_or_null("SettingsDropdown")
		if o:
			host.remove_child(o)
			o.queue_free()

func _dropdown_pick(target, method, i):
	_close_dropdown()
	target.call(method, i)

func _header_back():
	var p = parent_page()
	if p != "":
		show_page(p)
	else:
		_to_grid()

func _to_grid():
	if main:
		main._on_Tab_pressed("settings")

func launcher_version() -> String:
	return OLDUI_VERSION + " (based on OculusGo-dot-Launcher 1.0.1)"

# ---------- helpers ----------
func _plugin():
	if Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

func _note(text: String, color: Color = Color(0.72, 0.74, 0.78, 1)):
	var l = UIKit.label(text, "f_small", color)
	l.autowrap = true
	l.rect_min_size = Vector2(0, 34)
	col.add_child(l)

func _getprop(name: String) -> String:
	var out = []
	if OS.execute("getprop", [name], true, out) == 0 and out.size() > 0:
		return str(out[0]).strip_edges()
	return ""

func get_storage():
	var paths = ["/sdcard", "/data", "/"]
	for p in paths:
		var out = []
		if OS.execute("df", ["-k", p], true, out) != 0 or out.size() == 0:
			continue
		var lines = str(out[0]).split("\n", false)
		if lines.size() < 2:
			continue
		var toks = str(lines[lines.size() - 1]).split(" ", false)
		var first = 0
		for i in range(toks.size()):
			if str(toks[i]).is_valid_integer():
				first = i
				break
		if toks.size() < first + 3:
			continue
		var total = float(toks[first]) * 1024.0
		var used = float(toks[first + 1]) * 1024.0
		var avail = float(toks[first + 2]) * 1024.0
		if total > 0:
			return {"total": total, "used": used, "free": avail}
	return null

func _gb(bytes: float) -> String:
	return "%.2f GB" % (bytes / 1073741824.0)

func storage_summary() -> String:
	var s = get_storage()
	if s == null:
		return "Storage unavailable"
	return _gb(s["free"]) + " free of " + _gb(s["total"])

func wifi_info() -> Dictionary:
	var info = {"state": "unknown", "ssid": "", "level": -1}
	var p = _plugin()
	if p == null:
		return info
	var st = str(p.call("getWifiStatus"))
	if st.begins_with("connected:"):
		var parts = st.split(":")
		info["state"] = "connected"
		info["ssid"] = parts[1] if parts.size() >= 2 else ""
		info["level"] = int(parts[2]) if parts.size() >= 3 else -1
	elif st == "disabled":
		info["state"] = "off"
	elif st == "disconnected":
		info["state"] = "disconnected"
	return info

func wifi_summary() -> String:
	var w = wifi_info()
	match w["state"]:
		"connected":
			return w["ssid"] if w["ssid"] != "" else "Connected"
		"off":
			return "Wi-Fi is off"
		"disconnected":
			return "Not connected"
	return "Not available"

func _tz_id() -> String:
	var p = _plugin()
	if p:
		var parts = str(p.call("getTimeInfo")).split("|")
		if parts.size() >= 1 and parts[0] != "":
			return parts[0]
	return "UTC"

func _tz_name(id: String) -> String:
	for z in ZONES:
		if z[1] == id:
			return z[0]
	return id

func _info_row(title: String, value: String):
	var r = UIKit.row(title, "", false)
	var v = UIKit.add_value(r, value if value != "" else "Unknown")
	v.margin_left = -560
	v.margin_right = -26
	col.add_child(r)

# ---------- pages ----------


func _on_sync():
	var p = _plugin()
	if p == null:
		status_msg = "Not available on this device"
	elif str(p.call("syncNetworkTime")) == "ok":
		status_msg = "Clock synced"
	else:
		status_msg = "Couldn't sync - check your Wi-Fi connection"
	show_page("system")

func _page_timezone():
	if status_msg != "":
		_note(status_msg, Color(1, 0.8, 0.4, 1))
	var cur = _tz_id()
	for z in ZONES:
		var r = UIKit.row(z[0], "", true)
		if z[1] == cur:
			UIKit.add_check(r)
		r.connect("pressed", self, "_on_set_zone", [z[1]])
		col.add_child(r)

func _on_set_zone(tz_id: String):
	var p = _plugin()
	if p and str(p.call("setTimezone", tz_id)) == "ok":
		var cfg = ConfigFile.new()
		cfg.load("user://settings.cfg")
		cfg.set_value("system", "timezone", tz_id)
		cfg.save("user://settings.cfg")
		status_msg = "Time zone updated"
	else:
		status_msg = "This headset wouldn't let the launcher change the time zone"
	show_page("timezone")

func _page_wifi():
	var w = wifi_info()
	var title = "Wi-Fi is off"
	var sub = "Turn Wi-Fi on from the headset's Wi-Fi screen"
	var levels = ["Very weak", "Weak", "Fair", "Good", "Excellent"]
	if w["state"] == "connected":
		title = w["ssid"] if w["ssid"] != "" else "Connected"
		sub = "Connected"
		if w["level"] >= 0 and w["level"] < levels.size():
			sub += " - signal: " + levels[w["level"]]
	elif w["state"] == "disconnected":
		title = "Not connected"
		sub = "Choose a network to get online"
	elif w["state"] == "unknown":
		title = "Wi-Fi status unavailable"
		sub = "The launcher couldn't read the Wi-Fi state"
	var card = UIKit.row(title, sub, false)
	col.add_child(card)
	col.add_child(UIKit.section("Networks"))
	var r = UIKit.row("Wi-Fi network settings", "Choose or add a network")
	UIKit.add_chevron(r)
	r.connect("pressed", self, "_call_main", ["_on_BtnWifi_pressed"])
	col.add_child(r)
	_note("Picking a network opens the headset's own Wi-Fi screen.")

func _call_main(method_name: String):
	if main and main.has_method(method_name):
		main.call(method_name)

func _page_personalization():
	ENVSEL.build(self)

# OldUI-Go's own profile picture and colour (shown in Experimental > Appearance)
func profile_rows():
	var sw_row = HBoxContainer.new()
	sw_row.add_constant_override("separation", 14)
	_swatches.clear()
	for i in range(main.PROFILE_COLORS.size()):
		var c = Button.new()
		c.rect_min_size = Vector2(64, 64)
		c.connect("pressed", self, "_on_pick_color", [i])
		_swatches.append(c)
		sw_row.add_child(c)
	_style_swatches()
	col.add_child(sw_row)

# theme (dark / light) and accent colour, applied to the whole launcher straight away
func _appearance():
	col.add_child(UIKit.section("Appearance (Horizon Classic)"))
	var a = UIKit.row("Accent colour", "Buttons, switches and highlights", false)
	var ab = HBoxContainer.new()
	ab.add_constant_override("separation", 8)
	ab.anchor_left = 1.0
	ab.anchor_right = 1.0
	ab.anchor_top = 0.5
	ab.anchor_bottom = 0.5
	ab.margin_left = -700
	ab.margin_right = -22
	ab.margin_top = -26
	ab.margin_bottom = 26
	for i in range(OTheme.ACCENTS.size()):
		var sw = Button.new()
		sw.text = OTheme.ACCENTS[i][0]
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var on2 = (OTheme.accent_index() == i)
		var base = OTheme.ACCENTS[i][1]
		UIKit.style_button(sw, base if on2 else base.darkened(0.45), base, base, 22)
		for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
			sw.add_color_override(cn, Color(1, 1, 1, 1))
		sw.connect("pressed", self, "_pick_accent", [i])
		ab.add_child(sw)
	a.add_child(ab)
	col.add_child(a)

func _pick_theme(m):
	main.set_theme_mode(m)
	show_page("personalization")

func _pick_accent(i):
	OTheme.set_accent(i)
	main.shell_theme.apply()
	main.play_sfx("confirm")
	show_page("personalization")

func _env_tile(style: String) -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(0, 218)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = ""
	_style_env_tile(b, style == main.current_background)
	var path = "res://res/thumbs/thumb_" + style + ".jpg"
	var thumb = TextureRect.new()
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.expand = true
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.anchor_right = 1.0
	thumb.margin_left = 10
	thumb.margin_right = -10
	thumb.margin_top = 10
	thumb.margin_bottom = 158
	if ResourceLoader.exists(path):
		thumb.texture = load(path)
	else:
		thumb.texture = null
	b.add_child(thumb)
	var name_lbl = UIKit.label(main._style_label(style), "f_small", Color(1, 1, 1, 1))
	name_lbl.anchor_right = 1.0
	name_lbl.anchor_top = 1.0
	name_lbl.anchor_bottom = 1.0
	name_lbl.margin_top = -52
	name_lbl.margin_bottom = -8
	name_lbl.align = Label.ALIGN_CENTER
	name_lbl.valign = Label.VALIGN_CENTER
	name_lbl.clip_text = true
	b.add_child(name_lbl)
	b.connect("pressed", self, "_on_pick_env", [style])
	_env_tiles[style] = b
	return b

func _style_env_tile(b: Button, selected: bool):
	var n = UIKit.flat(UIKit.card(), 16)
	var h = UIKit.flat(UIKit.card_hover(), 16)
	if selected:
		for sb in [n, h]:
			sb.set_border_width_all(4)
			sb.border_color = OTheme.c("text")
	b.add_stylebox_override("normal", n)
	b.add_stylebox_override("hover", h)
	b.add_stylebox_override("pressed", h)
	b.add_stylebox_override("focus", n)

func _on_pick_env(style: String):
	main.set_background_style(style)
	for s in _env_tiles.keys():
		_style_env_tile(_env_tiles[s], s == main.current_background)

func _on_gaze(sw):
	if main.gaze_raycast:
		var now = not main.gaze_raycast.show_gaze_cursor
		main._on_BtnToggleGaze_toggled(now)
		UIKit.set_switch(sw, now)


func _page_storage():
	if status_msg != "":
		_note(status_msg, Color(1, 0.8, 0.4, 1))
	var s = get_storage()
	if s == null:
		_note("Storage information isn't available on this device.")
	else:
		var card = UIKit.row(_gb(s["free"]) + " free of " + _gb(s["total"]), "", false)
		card.rect_min_size = Vector2(0, 118)
		var t = card.get_node("Title")
		t.anchor_bottom = 0.0
		t.margin_top = 18
		t.margin_bottom = 56
		t.rect_size.y = 38
		var track = Panel.new()
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_stylebox_override("panel", UIKit.flat(Color(0.4, 0.41, 0.43, 1), 11))
		track.anchor_right = 1.0
		track.margin_left = 26
		track.margin_right = -26
		track.margin_top = 72
		track.margin_bottom = 94
		var fill = Panel.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_stylebox_override("panel", UIKit.flat(UIKit.blue(), 11))
		fill.anchor_bottom = 1.0
		fill.anchor_right = clamp(s["used"] / s["total"], 0.02, 1.0)
		track.add_child(fill)
		card.add_child(track)
		col.add_child(card)
	col.add_child(UIKit.section("Applications"))
	var apps = _storage_apps()
	if apps == null:
		_note("App sizes aren't available on this device, so no apps are listed.")
	elif apps.size() == 0:
		_note("No removable apps are installed.")
	else:
		for a in apps:
			col.add_child(_app_row(a))
	col.add_child(UIKit.section("Files"))
	var mr = UIKit.row("Media", "Videos and photos in one list")
	UIKit.add_chevron(mr)
	mr.connect("pressed", self, "show_page", ["media"])
	col.add_child(mr)
	var r = UIKit.row("Manage files", "Browse and delete files on the headset")
	UIKit.add_chevron(r)
	r.connect("pressed", self, "_call_main_arg", ["_on_Tab_pressed", "files"])
	col.add_child(r)

func _cmp_size(a, b):
	return float(a.get("size_bytes", 0)) > float(b.get("size_bytes", 0))

# the installed-app list comes from Java as one big JSON text with every icon inside: parse it once and reuse it
var _apps_cache = null
var _apps_cache_ms = -100000
var _tex_cache = {}
const APPS_CACHE_MS = 30000

func invalidate_app_cache():
	_apps_cache = null
	_tex_cache.clear()

func _storage_apps():
	if _test_apps != null:
		return _test_apps
	var p = _plugin()
	if p == null:
		return null
	if _apps_cache != null and OS.get_ticks_msec() - _apps_cache_ms < APPS_CACHE_MS:
		return _apps_cache
	var parsed = JSON.parse(str(p.call("getUninstallableAppsJson")))
	if parsed.error != OK or typeof(parsed.result) != TYPE_ARRAY:
		return null
	var out = []
	for a in parsed.result:
		if typeof(a) == TYPE_DICTIONARY and str(a.get("package", "")) != "":
			out.append(a)
	out.sort_custom(self, "_cmp_size")
	_apps_cache = out
	_apps_cache_ms = OS.get_ticks_msec()
	return out

func _fmt_size(bytes: float) -> String:
	if bytes <= 0:
		return "Size unknown"
	if bytes >= 1073741824.0:
		return "%.2f GB" % (bytes / 1073741824.0)
	if bytes >= 1048576.0:
		return "%.0f MB" % (bytes / 1048576.0)
	return "%.0f KB" % (bytes / 1024.0)

func _tex_from_b64(b64):
	if b64 == null or str(b64) == "":
		return null
	var key = str(b64).hash()
	if _tex_cache.has(key):
		return _tex_cache[key]
	var image = Image.new()
	var bytes = Marshalls.base64_to_raw(str(b64))
	var err = image.load_jpg_from_buffer(bytes)
	if err != OK:
		err = image.load_png_from_buffer(bytes)
	if err != OK:
		return null
	var tex = ImageTexture.new()
	tex.create_from_image(image, Texture.FLAG_FILTER)
	_tex_cache[key] = tex
	return tex

func _app_row(a) -> Button:
	var app_name = str(a.get("name", "?"))
	var pkg = str(a.get("package", ""))
	var r = UIKit.row(app_name, _fmt_size(float(a.get("size_bytes", 0))), false)
	r.get_node("Title").margin_left = 100
	r.get_node("Subtitle").margin_left = 100
	var tex = _tex_from_b64(a.get("icon", ""))
	var holder = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.anchor_top = 0.5
	holder.anchor_bottom = 0.5
	holder.margin_left = 24
	holder.margin_right = 80
	holder.margin_top = -28
	holder.margin_bottom = 28
	if tex != null:
		var ic = TextureRect.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.expand = true
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture = tex
		ic.material = UIKit.rounded_material(0.24)
		ic.anchor_right = 1.0
		ic.anchor_bottom = 1.0
		holder.add_child(ic)
	else:
		var ph = Panel.new()
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 0.18), 14))
		ph.anchor_right = 1.0
		ph.anchor_bottom = 1.0
		var lt = UIKit.label(app_name.substr(0, 1).to_upper(), "f_name", Color(1, 1, 1, 1))
		lt.anchor_right = 1.0
		lt.anchor_bottom = 1.0
		lt.align = Label.ALIGN_CENTER
		lt.valign = Label.VALIGN_CENTER
		ph.add_child(lt)
		holder.add_child(ph)
	r.add_child(holder)
	var trash = Button.new()
	trash.name = "Trash"
	trash.flat = true
	trash.icon = load("res://ui/icons/icon_trash.png")
	trash.align = Button.ALIGN_CENTER
	trash.hint_tooltip = "Uninstall"
	trash.anchor_left = 1.0
	trash.anchor_right = 1.0
	trash.anchor_top = 0.5
	trash.anchor_bottom = 0.5
	trash.margin_left = -92
	trash.margin_right = -24
	trash.margin_top = -34
	trash.margin_bottom = 34
	trash.add_stylebox_override("normal", StyleBoxEmpty.new())
	trash.add_stylebox_override("focus", StyleBoxEmpty.new())
	trash.add_stylebox_override("hover", UIKit.flat(Color(0.85, 0.25, 0.3, 0.4), 34))
	trash.add_stylebox_override("pressed", UIKit.flat(Color(0.85, 0.25, 0.3, 0.75), 34))
	trash.connect("pressed", self, "_confirm_uninstall", [app_name, pkg])
	r.add_child(trash)
	return r

func _close_confirm():
	var host = get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("UninstallConfirm")
	if old:
		host.remove_child(old)
		old.queue_free()

func _confirm_uninstall(app_name: String, pkg: String):
	var host = get_parent()
	if host == null:
		return
	_close_confirm()
	var overlay = Control.new()
	overlay.name = "UninstallConfirm"
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	var dlg = Panel.new()
	dlg.add_stylebox_override("panel", UIKit.dialog_style())
	dlg.anchor_left = 0.5
	dlg.anchor_right = 0.5
	dlg.anchor_top = 0.5
	dlg.anchor_bottom = 0.5
	dlg.margin_left = -340
	dlg.margin_right = 340
	dlg.margin_top = -170
	dlg.margin_bottom = 170
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 36
	vb.margin_right = -36
	vb.margin_top = 32
	vb.margin_bottom = -30
	vb.add_constant_override("separation", 14)
	var title = UIKit.label("Uninstall " + app_name + "?", "f_name", Color(1, 1, 1, 1))
	title.align = Label.ALIGN_CENTER
	title.clip_text = true
	title.rect_min_size = Vector2(0, 72)
	title.valign = Label.VALIGN_CENTER
	vb.add_child(title)
	var body = UIKit.label("This removes the app and its data from your headset.", "f_small", Color(0.78, 0.8, 0.85, 1))
	body.align = Label.ALIGN_CENTER
	body.clip_text = true
	body.rect_min_size = Vector2(0, 60)
	body.valign = Label.VALIGN_CENTER
	vb.add_child(body)
	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)
	var hb = HBoxContainer.new()
	hb.add_constant_override("separation", 16)
	var cancel = Button.new()
	cancel.text = "Cancel"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.dialog_button(cancel, false)
	cancel.connect("pressed", self, "_close_confirm")
	hb.add_child(cancel)
	var go = Button.new()
	go.text = "Uninstall"
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit.dialog_button(go, false, true)
	go.connect("pressed", self, "_do_uninstall", [app_name, pkg])
	hb.add_child(go)
	vb.add_child(hb)
	dlg.add_child(vb)
	overlay.add_child(dlg)
	host.add_child(overlay)
	if main:
		main.play_sfx("open")

func _do_uninstall(app_name: String, pkg: String):
	_close_confirm()
	var p = _plugin()
	var result = "unavailable"
	if p:
		result = str(p.call("uninstallApp", pkg))
	invalidate_app_cache()
	if result == "ok":
		status_msg = app_name + " was uninstalled"
		if main:
			main.play_sfx("confirm")
			if main.app_manager.has_method("refresh_app_list"):
				main.app_manager.refresh_app_list()
	elif result == "protected" or result == "self":
		status_msg = app_name + " is part of the system and can't be removed"
		if main:
			main.play_sfx("error")
	else:
		status_msg = "Couldn't uninstall " + app_name + ". Removing apps needs developer (ADB) access on this headset."
		if main:
			main.play_sfx("error")
	show_page("storage")

func _call_main_arg(method_name: String, arg):
	if main and main.has_method(method_name):
		main.call(method_name, arg)

func open_own(id: String):
	var act = SysAppsUI.OPEN.get(id, null)
	if act == null:
		return
	if act[0] == "tab":
		main._on_Tab_pressed(str(act[1]))
	elif act[0] == "notif":
		main.open_notifications()
	else:
		main.open_settings_page(str(act[1]))

func show_system_apps():
	main.app_manager.filter_mode = 4
	main.app_manager._rebuild_ui()
	main._on_Tab_pressed("apps")

func _on_unpin(pkg: String):
	main._on_pin_toggled(pkg, false)
	show_page("app_library")

func _ctrl():
	return main.arvr_origin.get_node_or_null("ARVRController") if main and main.arvr_origin else null

func _cfg_set(key: String, v):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("controller", key, v)
	cfg.save("user://settings.cfg")
	var c = _ctrl()
	if c != null and c.has_method("apply_prefs"):
		c.apply_prefs()

func _pick_hand():
	var c = _ctrl()
	var cur = c.hand_pref if c != null else "auto"
	_cfg_set("hand", {"auto": "left", "left": "right", "right": "auto"}.get(cur, "auto"))
	show_page("hands")

func _toggle_model(sw):
	var c = _ctrl()
	var now = not (c != null and c.show_model)
	_cfg_set("show_model", now)
	UIKit.set_switch(sw, now)

func _page_hands():
	var c = _ctrl()
	col.add_child(UIKit.section("Your controller"))
	var hr = UIKit.row("Controller hand", "Left, right, or follow what the headset reports (Go: Settings > Device > Controller)")
	var pref = c.hand_pref if c != null else "auto"
	UIKit.add_value(hr, {"auto": "Auto", "left": "Left", "right": "Right"}.get(pref, "Auto"))
	hr.connect("pressed", self, "_pick_hand")
	col.add_child(hr)
	if c != null:
		col.add_child(UIKit.row("Detected", c.hand_text(), false))
	var mr = UIKit.row("Show controller", "Draw the controller in front of you, with the laser coming from its tip")
	var msw = UIKit.add_switch(mr, c != null and c.show_model)
	mr.connect("pressed", self, "_toggle_model", [msw])
	col.add_child(mr)
	_note("Which way the headset reports the hand has not been confirmed on an Oculus Go yet. If Auto picks the wrong side, choose Left or Right here.")
	col.add_child(UIKit.section("Controller"))
	var pair = UIKit.row("Pair Oculus Go controller", "Connect or reconnect your controller")
	UIKit.add_chevron(pair)
	pair.connect("pressed", self, "_call_main", ["_on_BtnConfigureController_pressed"])
	col.add_child(pair)
	var gaze = UIKit.row("Gaze cursor", "Show a dot where you're looking")
	var sw = UIKit.add_switch(gaze, main.gaze_raycast != null and main.gaze_raycast.show_gaze_cursor)
	gaze.connect("pressed", self, "_on_gaze", [sw])
	col.add_child(gaze)

func _page_accessibility():
	col.add_child(UIKit.section("Selecting without a controller"))
	var info = UIKit.row("Gaze selection", "Look at a button for about 1 second to highlight it, then 3 more seconds to click", false)
	col.add_child(info)
	col.add_child(UIKit.section("System"))
	var r = UIKit.row("Accessibility options", "Open the headset's accessibility settings")
	UIKit.add_chevron(r)
	r.connect("pressed", self, "_on_android_access")
	col.add_child(r)

func _on_android_access():
	var p = _plugin()
	if p:
		p.call("launchAccessibilitySettings")



func _page_unavailable(id: String):
	var card = UIKit.row("Not available on Oculus Go", "", false)
	col.add_child(card)
	_note(UNAVAILABLE[id])

func _style_swatches():
	for i in range(_swatches.size()):
		var n = UIKit.flat(main.PROFILE_COLORS[i], 32)
		if i == main.profile_color:
			n.set_border_width_all(5)
			n.border_color = Color(1, 1, 1, 1)
		_swatches[i].add_stylebox_override("normal", n)
		_swatches[i].add_stylebox_override("hover", n)
		_swatches[i].add_stylebox_override("pressed", n)
		_swatches[i].add_stylebox_override("focus", n)

func _on_pick_color(i: int):
	main.set_profile_color(i)
	_style_swatches()

func _on_clear_recents(row):
	main.dock.clear_recents()
	row.get_node("Subtitle").text = "Cleared. Open an app and it shows up here again"

func _on_reload_avatar(row):
	var found = main.refresh_avatar()
	row.get_node("Subtitle").text = "Picture loaded" if found else "No avatar.png found in the OldUI-Go folder"



func _page_experimental():
	EXTRA.appearance(self)
	LAB.build(self)

func _exp_toggle(id: String, sw):
	var now = not (sw.has_meta("on") and bool(sw.get_meta("on")))
	sw.set_meta("on", now)
	UIKit.set_switch(sw, now)
	if id == "recents":
		main.set_show_recents(now)
		return
	Experimental.set_on(id, now)
	if id == "clock24":
		main.dock._update_dock_clock(OS.get_time())
	elif id == "battery_percent":
		main._refresh_battery_dock_btn()
	elif id == "remember_windows" and main.windows and not now:
		main.windows.forget_saved()
	elif id in ["perf_mode", "ui_msaa", "debug_console", "clock_seconds", "clock_date", "lock_windows", "snap", "follow_head", "dock_autohide"]:
		main.apply_lab(false)
