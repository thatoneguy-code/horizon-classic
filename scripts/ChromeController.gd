extends Reference

# Window bar under the content panel (close, minimise, title, back).
# Moved out of MainLauncher.gd unchanged in behaviour; "main" is the MainLauncher node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")

var main = null
var chrome_title = null
var chrome_back = null
var window_bar = null

func setup(main_node):
	main = main_node

func _chrome_button(icon_path: String, x: float) -> Button:
	var b = Button.new()
	b.modulate = OTheme.c("icon")
	b.flat = true
	b.icon = load(icon_path)
	b.align = Button.ALIGN_CENTER
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(OTheme.c("overlay_hover"), 12))
	b.add_stylebox_override("pressed", UIKit.flat(OTheme.c("overlay_pressed"), 12))
	b.rect_position = Vector2(x, 8)
	b.rect_min_size = Vector2(48, 44)
	b.rect_size = Vector2(48, 44)
	return b

# The launcher's bar (X, minimise, title, Back) is the shared WindowChrome built by the WindowManager.
func _build_chrome():
	pass

func _close_pressed():
	if main.windows:
		main.windows.chrome_close("launcher")

func _minimise_pressed():
	if main.windows:
		main.windows.chrome_minimize("launcher")

func _update_chrome(tab_name: String):
	if main.windows == null:
		return
	var titles = {"apps": "Library", "settings": "Settings", "quick": "Quick settings", "notifs": "Notifications"}
	if tab_name != "settings_page":
		main.windows.set_chrome_title("launcher", titles.get(tab_name, ""))
	main.windows.set_chrome_back("launcher", tab_name == "settings_page")

func set_chrome_title(text: String):
	if main.windows:
		main.windows.set_chrome_title("launcher", text)

func _on_back_pressed():
	if main.current_tab == "settings_page" and main.settings_pages:
		var parent = main.settings_pages.parent_page()
		if parent != "":
			main.settings_pages.show_page(parent)
		else:
			main._on_Tab_pressed("settings")
	else:
		main._on_Tab_pressed("apps")


func apply_theme():
	if main.windows:
		main.windows.apply_theme()
