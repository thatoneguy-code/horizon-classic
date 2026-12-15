extends Node

# This node is attached to the Control inside DebugViewport.
# In Godot 3.x, Viewports don't automatically forward _input() events to sub-nodes unless configured,
# so we poll input states every frame in _process() and log only when they change.

var label = null
var log_lines = []
const MAX_LINES = 15

# State tracking for change detection across frames
var prev_arvr_active = false
var prev_arvr_btns = {}
var prev_arvr_axes = {}
var prev_joy_btns = {}
var prev_joy_axes = {}
var prev_actions = {}

func _ready():
	set_process(true)
	
	# Wait one frame so all sibling nodes are ready
	yield(get_tree(), "idle_frame")
	_find_label()
	
	append_log("=== DEBUG CONSOLE ===")
	append_log("OS: " + OS.get_name())
	append_log("Joypads: " + str(Input.get_connected_joypads()))
	append_log("Ready. Press buttons or move joystick...")
	
	Input.connect("joy_connection_changed", self, "_on_joy_connection_changed")

func _find_label():
	label = get_node_or_null("Label")
	if not label:
		label = get_node_or_null("../DebugViewport/DebugConsole/Label")
	if not label:
		label = get_node_or_null("/root/MainLauncher/DebugViewport/DebugConsole/Label")

func _on_joy_connection_changed(device_id, connected):
	append_log("JOY_CONNECT: dev=%d conn=%s" % [device_id, str(connected)])

func _process(delta):
	_poll_inputs_realtime()

func _poll_inputs_realtime():
	# 1. ARVR Controller Poll
	var arvr_controller = get_node_or_null("../../ARVROrigin/ARVRController")
	if not arvr_controller:
		arvr_controller = get_node_or_null("/root/MainLauncher/ARVROrigin/ARVRController")
		
	if arvr_controller:
		var active = arvr_controller.get_is_active()
		if active != prev_arvr_active:
			append_log("ARVR Active: %s (id=%d, name=%s)" % [str(active), arvr_controller.controller_id, arvr_controller.get_controller_name()])
			prev_arvr_active = active
		
		if active:
			# Poll ARVR Buttons (0..19)
			for btn in range(20):
				var pressed = arvr_controller.is_button_pressed(btn)
				var prev = prev_arvr_btns.get(btn, false)
				if pressed != prev:
					append_log("ARVR btn %d: %s" % [btn, "PRESSED" if pressed else "RELEASED"])
					prev_arvr_btns[btn] = pressed
			
			# Poll ARVR Axes (0..5)
			for axis in range(6):
				var val = arvr_controller.get_joystick_axis(axis)
				var prev = prev_arvr_axes.get(axis, 0.0)
				# Only log if change is significant or crosses zero
				if abs(val - prev) > 0.08 or ((abs(val) > 0.01) != (abs(prev) > 0.01)):
					if abs(val) > 0.05 or abs(prev) > 0.05:
						append_log("ARVR axis %d: %.2f" % [axis, val])
					prev_arvr_axes[axis] = val

	# 2. Standard Joypad Poll (Device 0)
	var joypads = Input.get_connected_joypads()
	if joypads.size() > 0:
		var joy_id = 0
		# Poll Joypad Buttons (0..19)
		for btn in range(20):
			var pressed = Input.is_joy_button_pressed(joy_id, btn)
			var prev = prev_joy_btns.get(btn, false)
			if pressed != prev:
				append_log("JOY0 btn %d: %s" % [btn, "PRESSED" if pressed else "RELEASED"])
				prev_joy_btns[btn] = pressed
		
		# Poll Joypad Axes (0..5)
		for axis in range(6):
			var val = Input.get_joy_axis(joy_id, axis)
			var prev = prev_joy_axes.get(axis, 0.0)
			if abs(val - prev) > 0.08 or ((abs(val) > 0.01) != (abs(prev) > 0.01)):
				if abs(val) > 0.05 or abs(prev) > 0.05:
					append_log("JOY0 axis %d: %.2f" % [axis, val])
				prev_joy_axes[axis] = val

	# 3. Actions Poll
	var check_actions = ["ui_click_alternativo", "ui_atras_alternativo", "ui_accept", "ui_cancel"]
	for action in check_actions:
		var pressed = Input.is_action_pressed(action)
		var prev = prev_actions.get(action, false)
		if pressed != prev:
			append_log("ACTION %s: %s" % [action, "PRESSED" if pressed else "RELEASED"])
			prev_actions[action] = pressed

func append_log(line):
	print("[DEBUG_KEY] ", line)
	log_lines.append(str(line))
	if log_lines.size() > MAX_LINES:
		log_lines.remove(0)
	
	if not label:
		_find_label()
	
	if label:
		var full_text = ""
		for l in log_lines:
			full_text += l + "\n"
		label.text = full_text
