extends Reference

# Interface sounds and button hover/click hooks.
# Moved out of MainLauncher.gd unchanged in behaviour; "main" is the MainLauncher node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")

var main = null
var sfx = null
var _skip_click_until = 0

func setup(main_node):
	main = main_node

func _setup_sfx():
	sfx = Node.new()
	sfx.set_script(load("res://scripts/Sfx.gd"))
	main.add_child(sfx)
	sfx.enabled = main.sounds_enabled
	sfx.volume = main.sound_volume / 100.0
	_hook_buttons(main)
	main.get_tree().connect("node_added", self, "_on_node_added")

func _hook_buttons(node):
	if node is BaseButton:
		_hook_button(node)
	for c in node.get_children():
		_hook_buttons(c)

func _on_node_added(n):
	if n is BaseButton:
		_hook_button(n)

func _hook_button(b):
	if not b.is_connected("pressed", self, "_sfx_click"):
		b.connect("pressed", self, "_sfx_click")
		b.connect("mouse_entered", self, "_sfx_hover", [b])

func _sfx_click():
	if OS.get_ticks_msec() < _skip_click_until:
		return
	play_sfx("click")

func _sfx_hover(b):
	if not Experimental.is_on("hover_sounds"):
		return
	if is_instance_valid(b) and not b.disabled:
		play_sfx("hover")

func play_sfx(sound_name: String):
	if sfx:
		sfx.play(sound_name)

func _play_exclusive(sound_name: String):
	_skip_click_until = OS.get_ticks_msec() + 60
	play_sfx(sound_name)

func _tab_sound(prev: String, now: String):
	if now == prev:
		return
	if now == "none":
		_play_exclusive("close")
	elif prev == "none" or now in ["apps", "files", "settings", "quick"]:
		_play_exclusive("open")

func set_sounds_enabled(on: bool):
	main.sounds_enabled = on
	if sfx:
		sfx.enabled = on
	main.dock._save_pins()

func set_sound_volume(v: int):
	main.sound_volume = int(clamp(v, 0, 100))
	if sfx:
		sfx.volume = main.sound_volume / 100.0
	main.dock._save_pins()

