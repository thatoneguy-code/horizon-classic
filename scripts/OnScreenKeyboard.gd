extends Control

# Stage Z.4: the old per-window keyboard is gone. This is now only a stand-in with the same small interface (text, set_text,
# symbols, build, signals text_changed / done), so the 8 places that open "their" keyboard did not have to change. While it is
# visible it asks the ONE floating keyboard window (KeyboardWindow.gd, main.keyboard_window) to type into it; when it is
# hidden the keyboard goes away.

signal text_changed(text)
signal done

var symbols = false   # a web address is being typed: the keyboard offers .com and does no autocorrect
var text = ""

func _init():
	rect_min_size = Vector2(0, 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func build(width: float):
	rect_min_size = Vector2(width, 6)

func _ready():
	connect("visibility_changed", self, "_vis")
	call_deferred("_vis")

func _exit_tree():
	var kw = _window()
	if kw != null:
		kw.detach(self)

func _window():
	if not is_inside_tree():
		return null
	var m = get_tree().root.get_node_or_null("MainLauncher")
	if m == null:
		m = get_tree().current_scene
	if m != null and m.get("keyboard_window") != null:
		return m.keyboard_window
	return null

func _vis():
	var kw = _window()
	if kw == null:
		return
	if is_visible_in_tree():
		kw.attach(self)
	else:
		kw.detach(self)

func set_text(t: String):
	text = t
	emit_signal("text_changed", text)

func _done():
	emit_signal("done")
