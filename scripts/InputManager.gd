extends Node

signal short_press_up  # Connected to _on_volume_up_click (Click Action)
signal short_press_down # Connected to _on_volume_down_menu (Back/Menu Action)

var use_volume_as_input = true
var invert_volume_actions = false

var click_press_time = 0
var back_press_time = 0
var click_is_down = false
var back_is_down = false
var click_is_long_press = false
var back_is_long_press = false

const LONG_PRESS_THRESHOLD = 800 # milliseconds
const VOLUME_STEP_DB = 3.0 # volume change per step
var last_volume_adjust_time = 0
const VOLUME_ADJUST_INTERVAL = 150 # adjust every 150ms when held
# Debounce duplicate native+Godot events for the same physical press
const PRESS_DEBOUNCE_MS = 250
var last_click_emit_ms = 0
var last_back_emit_ms = 0

func _ready():
	var master_idx = AudioServer.get_bus_index("Master")
	if master_idx == -1:
		push_error("Master audio bus not found")

func _input(event):
	# On PC (non-Android), ignore mouse button events in InputManager
	if OS.get_name() != "Android" and event is InputEventMouseButton:
		return

	# Detect physical volume keys by scancode (Android may report them with
	# different device IDs, so is_action alone can fail to match).
	var is_click = false
	var is_back = false
	var is_volume_key = false
	if event is InputEventKey:
		if event.scancode == KEY_VOLUMEDOWN:
			is_volume_key = true
			is_click = true
		elif event.scancode == KEY_VOLUMEUP:
			is_volume_key = true
			is_back = true

	# Fall back to keyboard/mouse actions on PC
	if not is_click and not is_back:
		if event.is_action("ui_click_alternativo"):
			is_click = true
		elif event.is_action("ui_atras_alternativo"):
			is_back = true

	if not is_click and not is_back:
		return

	if is_volume_key and not use_volume_as_input:
		return

	get_tree().set_input_as_handled()

	if is_click:
		if event.is_pressed() and not event.is_echo():
			_begin_click_press()
		elif not event.is_pressed():
			_end_click_press()
	elif is_back:
		if event.is_pressed() and not event.is_echo():
			_begin_back_press()
		elif not event.is_pressed():
			_end_back_press()

func _process(delta):
	var now = OS.get_ticks_msec()

	if click_is_down:
		var duration = now - click_press_time
		if duration >= LONG_PRESS_THRESHOLD:
			click_is_long_press = true
			if now - last_volume_adjust_time >= VOLUME_ADJUST_INTERVAL:
				last_volume_adjust_time = now
				_adjust_volume(-VOLUME_STEP_DB)

	if back_is_down:
		var duration = now - back_press_time
		if duration >= LONG_PRESS_THRESHOLD:
			back_is_long_press = true
			if now - last_volume_adjust_time >= VOLUME_ADJUST_INTERVAL:
				last_volume_adjust_time = now
				_adjust_volume(VOLUME_STEP_DB)

func _adjust_volume(amount_db):
	var bus_idx = AudioServer.get_bus_index("Master")
	if bus_idx != -1:
		var current_db = AudioServer.get_bus_volume_db(bus_idx)
		var new_db = clamp(current_db + amount_db, -80.0, 6.0)
		AudioServer.set_bus_volume_db(bus_idx, new_db)
		print("[VolumeKey] Master volume: ", new_db, " dB")

func _begin_click_press():
	if click_is_down:
		return
	click_press_time = OS.get_ticks_msec()
	click_is_down = true
	click_is_long_press = false
	print("[VolumeKey] click/vol-down PRESS")

func _end_click_press():
	if not click_is_down:
		return
	var duration = OS.get_ticks_msec() - click_press_time
	if duration < LONG_PRESS_THRESHOLD and not click_is_long_press:
		_emit_click_action()
	click_is_down = false

func _begin_back_press():
	if back_is_down:
		return
	back_press_time = OS.get_ticks_msec()
	back_is_down = true
	back_is_long_press = false
	print("[VolumeKey] back/vol-up PRESS")

func _end_back_press():
	if not back_is_down:
		return
	var duration = OS.get_ticks_msec() - back_press_time
	if duration < LONG_PRESS_THRESHOLD and not back_is_long_press:
		_emit_back_action()
	back_is_down = false

func _emit_click_action():
	var now = OS.get_ticks_msec()
	if now - last_click_emit_ms < PRESS_DEBOUNCE_MS:
		return
	last_click_emit_ms = now
	if invert_volume_actions:
		print("[VolumeKey] short → MENU (inverted)")
		emit_signal("short_press_down")
	else:
		print("[VolumeKey] short → CLICK")
		emit_signal("short_press_up")

func _emit_back_action():
	var now = OS.get_ticks_msec()
	if now - last_back_emit_ms < PRESS_DEBOUNCE_MS:
		return
	last_back_emit_ms = now
	if invert_volume_actions:
		print("[VolumeKey] short → CLICK (inverted)")
		emit_signal("short_press_up")
	else:
		print("[VolumeKey] short → MENU")
		emit_signal("short_press_down")

# Native Android VolumeKeyPlugin — press/release (KeyEvent path)
func _on_native_volume_up_pressed():
	if not use_volume_as_input:
		return
	_begin_back_press()

func _on_native_volume_up_released():
	if not use_volume_as_input:
		return
	_end_back_press()

func _on_native_volume_down_pressed():
	if not use_volume_as_input:
		return
	_begin_click_press()

func _on_native_volume_down_released():
	if not use_volume_as_input:
		return
	_end_click_press()

# Oculus Go HMD rocker arrives via VOLUME_CHANGED_ACTION (KeyEvents are swallowed)
func _on_native_volume_up_short():
	if not use_volume_as_input:
		return
	print("[VolumeKey] broadcast short → back/menu")
	_emit_back_action()

func _on_native_volume_down_short():
	if not use_volume_as_input:
		return
	print("[VolumeKey] broadcast short → click")
	_emit_click_action()
