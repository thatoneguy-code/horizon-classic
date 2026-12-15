extends Reference

# Settings sections laid out from the Quest headset screenshots (Personalization: Virtual Environment, Display Theme,
# Text, App Library; Hands and Controllers > Bluetooth; System > Tips and Support) plus OldUI-Go's own Appearance
# options, which live in Experimental because Meta's Settings never had them.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Cats = preload("res://scripts/SettingsCats.gd")
const SettingsDock = preload("res://scripts/SettingsDock.gd")
const PAGES = ["virtual_env", "display_theme", "text", "app_library", "bluetooth", "support", "profile"]
const TEXT_SIZES = [["Small", 90], ["Medium (Default)", 100], ["Large", 115], ["Largest", 130]]
const SUPPORT_URL = "https://www.meta.com/help/quest/"

var h = null

func has_page(id: String) -> bool:
	return id in PAGES

func build(host, id: String):
	h = host
	call("page_" + id)

func page_virtual_env():
	h.ENVSEL.build(h)

func page_display_theme():
	h.col.add_child(_theme_preview())
	h.col.add_child(Cats.dropdown_row(h, "Display Theme", "Change the appearance of Horizon Classic's menus", ["Dark", "Light"], 0 if OTheme.is_dark() else 1, self, "_pick_theme"))

func _pick_theme(i):
	h._pick_theme("dark" if i == 0 else "light")

# small picture of a window over the dock, in the current theme (like the Quest's preview)
func _theme_preview() -> Control:
	var box = Panel.new()
	box.rect_min_size = Vector2(0, 330)
	box.add_stylebox_override("panel", UIKit.flat(Color(0.33, 0.36, 0.42, 1), 14))
	var win = Panel.new()
	win.anchor_left = 0.5
	win.anchor_right = 0.5
	win.margin_left = -200
	win.margin_right = 200
	win.margin_top = 40
	win.margin_bottom = 220
	win.add_stylebox_override("panel", UIKit.flat(OTheme.c("bg"), 14))
	box.add_child(win)
	for r in range(2):
		for c in range(4):
			var t = Panel.new()
			t.rect_position = Vector2(20 + c * 92, 20 + r * 76)
			t.rect_size = Vector2(80, 64)
			t.add_stylebox_override("panel", UIKit.flat(OTheme.c("card"), 8))
			win.add_child(t)
	var dock = Panel.new()
	dock.anchor_left = 0.5
	dock.anchor_right = 0.5
	dock.margin_left = -130
	dock.margin_right = 130
	dock.margin_top = 244
	dock.margin_bottom = 290
	dock.add_stylebox_override("panel", UIKit.flat(OTheme.c("dock_bar"), 10))
	box.add_child(dock)
	var cols = [Color(0.95, 0.55, 0.1), Color(0.12, 0.55, 0.88), Color(0.92, 0.25, 0.4), Color(0.3, 0.33, 0.85), Color(0.15, 0.7, 0.5)]
	for i in range(cols.size()):
		var sq = Panel.new()
		sq.rect_position = Vector2(60 + i * 38, 9)
		sq.rect_size = Vector2(28, 28)
		sq.add_stylebox_override("panel", UIKit.flat(cols[i], 6))
		dock.add_child(sq)
	return box

func page_text():
	var cur = 1
	var sc = int(round(h.main.ui_scale * 100.0))
	var best = 999
	for i in range(TEXT_SIZES.size()):
		if abs(TEXT_SIZES[i][1] - sc) < best:
			best = abs(TEXT_SIZES[i][1] - sc)
			cur = i
	var names = []
	for t in TEXT_SIZES:
		names.append(t[0])
	h.col.add_child(Cats.dropdown_row(h, "Text Size", "Change the size of the menus and their text", names, cur, self, "_pick_text"))

func _pick_text(i):
	h.main.set_ui_scale(float(TEXT_SIZES[i][1]) / 100.0)
	h.show_page("text")

func page_app_library():
	var am = h.main.app_manager
	h.col.add_child(Cats.button_row(h, "Reset Filter Preferences", "Reset to default, displaying all apps and sorted by most recent", "Reset", self, "_reset_lib"))
	h.col.add_child(UIKit.section("Change Default Filter Preferences"))
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	h.col.add_child(Cats.dropdown_row(h, "Filter By", "", am.FILTER_NAMES, int(cfg.get_value("apps", "default_filter", 0)), self, "_pick_filter"))
	h.col.add_child(Cats.dropdown_row(h, "Sort By", "", ["Recent", "A-Z"], int(cfg.get_value("apps", "default_sort", 0)), self, "_pick_sort"))
	SettingsDock.build(h)

func _save_lib(k: String, v: int):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("apps", k, v)
	cfg.save("user://settings.cfg")

func _apply_lib(f: int, s: int):
	var am = h.main.app_manager
	am.filter_mode = f
	am.sort_mode = s
	am._rebuild_ui()

func _pick_filter(i):
	_save_lib("default_filter", i)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	_apply_lib(i, int(cfg.get_value("apps", "default_sort", 0)))
	h.show_page("app_library")

func _pick_sort(i):
	_save_lib("default_sort", i)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	_apply_lib(int(cfg.get_value("apps", "default_filter", 0)), i)
	h.show_page("app_library")

func _reset_lib():
	_save_lib("default_filter", 0)
	_save_lib("default_sort", 0)
	_apply_lib(0, 0)
	h.show_page("app_library")

func page_bluetooth():
	h.col.add_child(Cats.button_row(h, "Bluetooth Pairing", "Pair a keyboard, mouse, gamepad or headphones with your headset. Opens the headset's own Bluetooth screen", "Pair", h, "_call_main", ["_on_BtnBluetooth_pressed"]))

func page_profile():
	h.PROFILE.build(h, "profile")

func page_support():
	var r = Cats.link_row("Support", SUPPORT_URL)
	r.connect("pressed", self, "_open_url", [SUPPORT_URL])
	h.col.add_child(r)
	h.col.add_child(UIKit.row("Horizon Classic", "Version " + h.OLDUI_VERSION + ". Notes and known problems are in the project folder", false))

func _open_url(u):
	if h.main and h.main.has_method("open_browser"):
		h.main.open_browser(u)

# Experimental > Appearance: OldUI-Go's own looks (accent colour, corners, profile)
func appearance(host):
	h = host
	h._appearance()
	h.col.add_child(UIKit.section("Experimental features"))
