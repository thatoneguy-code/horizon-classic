extends Reference

# How Settings is organised, following the Quest (v47 structure, v50 headset screenshots for the details):
# every category opens the same window: grid button + category name on top of a list of its sections on the left,
# the section's page on the right with its name centred on top.
# Only sections that really work on the Oculus Go are listed. Left out on purpose (they need Meta's servers or
# hardware the Go doesn't have): Voice Commands, Camera, Quest Link, Headset Tracking, Backup, Keyboard, Guardian,
# Accounts, Privacy, Security, Phone Notifications, Mouse.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const G = "res://ui/v47/"
const I = "res://ui/icons/"

const CATS = {
	"system": ["System", [
		["display", "Display", G + "g_sun.png"], ["windows", "Windows", G + "g_windows.png"],
		["workspaces", "Workspaces", G + "g_grid.png"], ["sound", "Sound", G + "g_volume.png"],
		["language", "Language and Region", G + "g_globe.png"], ["time", "Time", I + "g_clock.png"],
		["developer", "Developer", G + "g_cube.png"], ["software", "Software Update", G + "g_update.png"],
		["power", "Power", G + "g_power.png"], ["startup", "Startup and Return", G + "g_headset.png"], ["menulab", "Menu Lab", G + "g_cube.png"], ["recovery", "Recovery", G + "g_reload.png"],
		["about", "About", I + "g_info.png"], ["support", "Tips and Support", G + "g_bulb.png"]]],
	"personalization": ["Personalization", [
		["virtual_env", "Virtual Environment", I + "g_personalization.png"], ["display_theme", "Display Theme", G + "g_moon.png"],
		["text", "Text", G + "g_keyboard.png"], ["app_library", "App Library", G + "g_grid.png"],
		["profile", "Profile Picture", G + "g_photo.png"]]],
	"apps": ["Apps", [["permissions", "Permissions", G + "g_headset.png"], ["applocks", "App Locks", G + "g_lock.png"], ["installed_apps", "Installed Apps", G + "g_grid.png"]]],
	"notifications": ["Notifications", [["notifications", "Notifications", G + "g_bell.png"]]],
	"hands": ["Hands and Controllers", [["hands", "Controllers", I + "g_controller.png"], ["bluetooth", "Bluetooth", G + "g_link.png"]]],
	"accessibility": ["Accessibility", [["accessibility", "Mobility", G + "g_input.png"]]],
	"wifi": ["Wi-Fi", [["wifi", "Wi-Fi", I + "g_wifi.png"]]],
	"storage": ["Storage", [["storage", "Storage", I + "g_storage.png"], ["media", "Media", G + "g_image.png"]]],
	"experimental": ["Experimental", [["experimental", "Experimental", I + "g_experimental.png"]]],
}
# pages opened from inside another page (back arrow returns there)
const CHILD_OF = {"timezone": "time", "envmanage": "virtual_env", "envdiag": "virtual_env", "envitem": "envmanage", "inputtest": "developer", "search": "", "sessionmenu": "", "profileview": "",
	"perm_location": "permissions", "perm_microphone": "permissions", "perm_storage": "permissions", "appitem": "installed_apps", "appperms": "installed_apps"}

# the category a page belongs to, "" for pages without the list (Store, search)
static func category_of(id: String) -> String:
	var p = id
	for _i in range(4):
		for c in CATS.keys():
			for s in CATS[c][1]:
				if s[0] == p:
					return c
		if CHILD_OF.has(p) and CHILD_OF[p] != "":
			p = CHILD_OF[p]
		else:
			return ""
	return ""

# a category id opens its first section
static func resolve(id: String) -> String:
	if CATS.has(id):
		var first = CATS[id][1][0][0]
		if first != id or CATS[id][1].size() == 1:
			return first
	return id

static func label_of(id: String) -> String:
	for c in CATS.keys():
		for s in CATS[c][1]:
			if s[0] == id:
				return s[1]
	return ""

# the left list of a category; "current" may be a child page (its parent section is highlighted)
static func fill_nav(h, nav_col: VBoxContainer, current: String):
	var cat = category_of(current)
	if cat == "":
		return
	var sel = current
	while CHILD_OF.has(sel) and CHILD_OF[sel] != "" and label_of(sel) == "":
		sel = CHILD_OF[sel]
	var top = Control.new()
	top.rect_min_size = Vector2(0, 78)
	var gb = Button.new()
	gb.icon = load(G + "g_gear.png")
	gb.expand_icon = true
	gb.rect_position = Vector2(14, 16)
	gb.rect_size = Vector2(44, 44)
	gb.add_stylebox_override("normal", StyleBoxEmpty.new())
	gb.add_stylebox_override("focus", StyleBoxEmpty.new())
	gb.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
	gb.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
	gb.connect("pressed", h, "_to_grid")
	top.add_child(gb)
	var ttl = UIKit.label(CATS[cat][0], "f_name", OTheme.c("text"))
	ttl.rect_position = Vector2(84, 14)
	ttl.rect_size = Vector2(270, 50)
	ttl.valign = Label.VALIGN_CENTER
	ttl.clip_text = true
	top.add_child(ttl)
	nav_col.add_child(top)
	var sel_item = null
	for s in CATS[cat][1]:
		var it = h._nav_item_icon(s[0], s[1], s[2], s[0] == sel)
		if s[0] == sel:
			sel_item = it
		nav_col.add_child(it)
	if sel_item:
		h.call_deferred("_reveal_nav", sel_item)

# ---------------- v50-style dropdown rows ("Medium (Default)  v") ----------------
static func dropdown_row(h, title: String, sub: String, options: Array, current: int, target: Object, method: String) -> Button:
	var r = UIKit.row(title, sub, false)
	var chip = Button.new()
	chip.name = "Dropdown"
	chip.text = str(options[clamp(current, 0, options.size() - 1)]) + "      "
	chip.focus_mode = Control.FOCUS_NONE
	chip.add_font_override("font", UIKit.font("f_small"))
	UIKit.style_button(chip, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 12)
	var w = int(chip.get_font("font").get_string_size(chip.text).x) + 60
	chip.anchor_left = 1.0
	chip.anchor_right = 1.0
	chip.anchor_top = 0.5
	chip.anchor_bottom = 0.5
	chip.margin_left = -w - 20
	chip.margin_right = -20
	chip.margin_top = -26
	chip.margin_bottom = 26
	var ch = UIKit.icon(G + "g_chevron_right.png", 22)
	ch.rect_rotation = 90
	ch.anchor_left = 1.0
	ch.anchor_right = 1.0
	ch.margin_left = -14
	ch.margin_right = 8
	ch.margin_top = 15
	ch.margin_bottom = 37
	chip.add_child(ch)
	chip.connect("pressed", h, "_open_dropdown", [chip, options, current, target, method])
	r.add_child(chip)
	return r

# a grey rounded button on the right of a row ("Reset", "Pair", "Apply Changes")
static func button_row(h, title: String, sub: String, button_text: String, target: Object, method: String, args: Array = []) -> Button:
	var r = UIKit.row(title, sub, false)
	var b = Button.new()
	b.text = button_text
	b.focus_mode = Control.FOCUS_NONE
	b.add_font_override("font", UIKit.font("f_small"))
	UIKit.style_button(b, OTheme.c("card"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 12)
	var w = int(b.get_font("font").get_string_size(button_text).x) + 48
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.5
	b.anchor_bottom = 0.5
	b.margin_left = -w - 20
	b.margin_right = -20
	b.margin_top = -26
	b.margin_bottom = 26
	b.connect("pressed", target, method, args)
	r.add_child(b)
	return r

# a row with the "open outside" mark on the right (links)
static func link_row(title: String, sub: String) -> Button:
	var r = UIKit.row(title, sub, true)
	var ic = UIKit.icon(G + "g_arrow_right.png", 24)
	ic.anchor_left = 1.0
	ic.anchor_right = 1.0
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = -52
	ic.margin_right = -28
	ic.margin_top = -12
	ic.margin_bottom = 12
	r.add_child(ic)
	return r
