extends Node

# PointerHub: ONE place that knows what the pointer is doing.
#
# Stage 1 (this build) is observation + safety, not new behaviour:
#   - reads the real controller state every physics frame (raw buttons 0..15, touchpad axes, active flag)
#     so we can SEE what the Oculus Go controller actually sends
#   - gets hit / click / exit reports from ControllerPointer and GazePointer
#   - keeps a time-stamped event log (memory ring + file) that you can pull with adb
#   - owns "capture": anything that takes over the pointer (a carried window) registers here,
#     and the hub guarantees it ends: second trigger press anywhere, Menu/back, timeout, hidden, tab change.
#
# Nothing here changes how clicks reach the panels.

const MAX_LINES = 300
const TRIGGER_BUTTONS = [15, 7, 1, 3]      # same set ControllerPointer uses for "trigger"
const NUM_BUTTONS = 16
const DEBOUNCE_MS = 250                   # a press this soon after a capture began is the same click
const FLUSH_SECONDS = 5.0       # file writes happen on the main thread: rarely, and never while the trigger is held
const LOG_USER = "user://input_log.txt"
const LOG_SDCARD_DIR = "/sdcard/OldUI-Go"
const LOG_SDCARD = "/sdcard/OldUI-Go/input_log.txt"
const MAX_FILE_BYTES = 262144

signal trigger_pressed
signal trigger_released(hold_seconds)
signal capture_ended(id, reason)
signal back_pressed
signal back_learned(index)

# Stage Z.3/Z.5: the controller's Back button. It reaches the app as a controller BUTTON (not as an Android key): the Go
# controller acts like the Oculus Remote, where the Back button is the "B" button, which Godot numbers 1 (my reading of the
# documentation; NOT yet confirmed on a Go). Button 1 used to count as a click, which is why Back clicked. Now button 1 is
# Back by default and no longer a click. If the Go turns out to use another number, Settings > Experimental > "Find the
# Back button" learns it (press Back once; the button that clicked the row is skipped) and saves it.
const DEFAULT_BACK = 1
var back_btn = -1               # -1 = not learned, DEFAULT_BACK is used
var learning_back = false
var learn_skip = []             # buttons that were pressed just before learning started (the trigger that clicked the row)
var _learn_t = 0.0
var _press_ms = {}              # button -> last time it went down
const BACK_CFG = "user://settings.cfg"
const LEARN_SECONDS = 25.0

func _load_back():
	var c = ConfigFile.new()
	if c.load(BACK_CFG) == OK:
		back_btn = int(c.get_value("controller", "back_button", -1))

func back_index() -> int:
	return back_btn if back_btn >= 0 else DEFAULT_BACK

# does this controller button count as the click / trigger?  (Back never does; while learning only the button that
# started the learning does, so the Back press itself clicks nothing)
func click_button(i: int) -> bool:
	if not (i in TRIGGER_BUTTONS):
		return false
	if learning_back:
		return i in learn_skip
	return i != back_index()

func start_learning_back():
	learn_skip = []
	var now = OS.get_ticks_msec()
	for i in range(NUM_BUTTONS):
		if btn[i] or (_press_ms.has(i) and now - int(_press_ms[i]) < 3000):
			learn_skip.append(i)
	learning_back = true
	_learn_t = 0.0
	log_event("BACK", "learning: press the Back button now (skipping %s)" % str(learn_skip))

func forget_back():
	back_btn = -1
	learning_back = false
	var c = ConfigFile.new()
	c.load(BACK_CFG)
	c.set_value("controller", "back_button", -1)
	c.save(BACK_CFG)
	log_event("BACK", "back button reset to the default (%d)" % DEFAULT_BACK)

func _back_edge(i: int):
	_press_ms[i] = OS.get_ticks_msec()
	if learning_back:
		if i in learn_skip:
			return
		learning_back = false
		back_btn = i
		var c = ConfigFile.new()
		c.load(BACK_CFG)
		c.set_value("controller", "back_button", i)
		c.save(BACK_CFG)
		log_event("BACK", "learned: button %d" % i)
		emit_signal("back_learned", i)
	elif i == back_index():
		log_event("BACK", "button %d pressed" % i)
		emit_signal("back_pressed")

var main = null
var controller = null

# ---- live state (read by the overlay and by tests) ----
var source = "none"            # controller | gaze | mouse | none
var ctrl_active = false
var ctrl_id = -1
var btn = []                    # NUM_BUTTONS bools
var axes = [0.0, 0.0, 0.0, 0.0]
var trig_down = false
var trig_since_ms = 0
var presses = 0
var releases = 0
var last_hold = 0.0
var max_hold = 0.0
var clicks = 0
var last_hit_name = ""
var last_hit_node = null        # the collider the pointer is on (window step 2: which window a click came from)
var last_hit_vp = Vector2.ZERO
var last_hit_src = ""
var last_click_desc = ""
var hover_desc = ""
var stuck_count = 0
var test_sim = false            # tests only: pretend the trigger is held (no headset)

var lines = []                  # recent log lines (overlay + page)
var capture = null              # {id, obj, method, t0, timeout, drop_on_press, press_serial}

var _pending = []
var _flush_t = 0.0
var _hover_id = 0
var _watch = []                 # buttons registered by the Input Test page
var _watch_t = 0.0
var _log_ready = false
var _vr_logged = false

func setup(m):
	main = m
	name = "PointerHub"
	btn.resize(NUM_BUTTONS)
	for i in range(NUM_BUTTONS):
		btn[i] = false
	_load_back()
	_prepare_log()
	log_event("HUB", "start os=%s vr=%s" % [OS.get_name(), str(main.is_vr_active)])
	if main.input_manager:
		main.input_manager.connect("short_press_down", self, "_on_menu_key")
		main.input_manager.connect("short_press_up", self, "_on_click_key")

func _prepare_log():
	var f = File.new()
	if f.file_exists(LOG_USER) and _size(LOG_USER) > MAX_FILE_BYTES:
		Directory.new().remove(LOG_USER)
	if OS.get_name() == "Android":
		Directory.new().make_dir_recursive(LOG_SDCARD_DIR)
	_log_ready = true

func _size(p) -> int:
	var f = File.new()
	if f.open(p, File.READ) != OK:
		return 0
	var n = f.get_len()
	f.close()
	return n

# ---------------- logging ----------------
func log_event(kind: String, msg: String):
	var line = "%7.2f %-6s %s" % [OS.get_ticks_msec() / 1000.0, kind, msg]
	lines.append(line)
	if lines.size() > MAX_LINES:
		lines.pop_front()
	_pending.append(line)

func flush_log():
	if _pending.empty():
		return
	for p in [LOG_USER, LOG_SDCARD]:
		if p == LOG_SDCARD and OS.get_name() != "Android":
			continue
		var f = File.new()
		var mode = File.READ_WRITE if f.file_exists(p) else File.WRITE
		if f.open(p, mode) == OK:
			if mode == File.READ_WRITE:
				f.seek_end()
			for l in _pending:
				f.store_line(l)
			f.close()
	_pending.clear()

func clear_log():
	lines.clear()
	_pending.clear()
	Directory.new().remove(LOG_USER)
	if OS.get_name() == "Android":
		Directory.new().remove(LOG_SDCARD)
	log_event("HUB", "log cleared")

func log_path() -> String:
	if OS.get_name() == "Android":
		return LOG_SDCARD
	return ProjectSettings.globalize_path(LOG_USER)

# ---------------- polling the real controller ----------------
func _find_controller():
	if controller and is_instance_valid(controller):
		return controller
	if main and main.arvr_origin:
		controller = main.arvr_origin.get_node_or_null("ARVRController")
	return controller

func _physics_process(delta):
	if not _vr_logged and OS.get_ticks_msec() > 4000:
		_vr_logged = true
		log_event("HUB", "vr_active=%s controller_node=%s" % [str(main.is_vr_active), str(_find_controller() != null)])
	_poll(delta)
	if learning_back:
		_learn_t += delta
		if _learn_t > LEARN_SECONDS:
			learning_back = false
			log_event("BACK", "learning timed out")
	_update_capture()
	_flush_t += delta
	# not while the keyboard is open: opening and writing a file on the SD card in the middle of typing could be a hitch
	var kb_open = main != null and main.get("keyboard_window") != null and main.keyboard_window.is_open()
	if kb_open and _pending.size() > 400:
		_pending = _pending.slice(_pending.size() - 400, _pending.size() - 1)
	if _flush_t >= FLUSH_SECONDS and not trig_down and not kb_open:
		_flush_t = 0.0
		flush_log()
	_watch_t += delta
	if _watch_t >= 0.5:
		_watch_t = 0.0
		_check_watched()

func _poll(delta):
	var c = _find_controller()
	var active = false
	var down = test_sim
	if c:
		active = c.get_is_active() or bool(c.get("debug_force_active"))
		if c.get("controller_id") != null and int(c.controller_id) != ctrl_id:
			ctrl_id = int(c.controller_id)
			log_event("CTRL", "controller_id -> %d" % ctrl_id)
		for i in range(NUM_BUTTONS):
			var b = int(c.is_button_pressed(i)) != 0
			if b != btn[i]:
				btn[i] = b
				log_event("BTN", "%d %s" % [i, "down" if b else "up"])
				if b:
					_back_edge(i)
		for i in range(4):
			axes[i] = c.get_joystick_axis(i)
		for i in TRIGGER_BUTTONS:
			if btn[i] and click_button(i):
				down = true
		if Input.is_joy_button_pressed(0, 7) or Input.is_joy_button_pressed(0, 3):
			down = true
	if active != ctrl_active:
		ctrl_active = active
		log_event("CTRL", "active -> %s" % str(active))
	var src = "controller" if ctrl_active else "gaze"
	if OS.get_name() != "Android" and not ctrl_active and not main.is_vr_active:
		src = "mouse"
	if src != source:
		source = src
		log_event("SRC", "pointer source -> " + src)
	if down != trig_down:
		trig_down = down
		if down:
			trig_since_ms = OS.get_ticks_msec()
			presses += 1
			log_event("TRIG", "DOWN #%d" % presses)
			emit_signal("trigger_pressed")
			_on_press_edge()
		else:
			releases += 1
			last_hold = (OS.get_ticks_msec() - trig_since_ms) / 1000.0
			max_hold = max(max_hold, last_hold)
			log_event("TRIG", "UP   #%d held %.2fs" % [releases, last_hold])
			emit_signal("trigger_released", last_hold)

func held_seconds() -> float:
	if trig_down:
		return (OS.get_ticks_msec() - trig_since_ms) / 1000.0
	return 0.0

func down_buttons() -> String:
	var out = []
	for i in range(NUM_BUTTONS):
		if btn[i]:
			out.append(str(i))
	return PoolStringArray(out).join(",") if out.size() > 0 else "-"

# ---------------- reports from the pointers ----------------
func report_hit(src: String, collider, point: Vector3, clicked: bool):
	var nm = _short(collider)
	var vp = collider.get("last_mouse_pos") if collider and collider.get("last_mouse_pos") != null else Vector2.ZERO
	if nm != last_hit_name:
		log_event("HIT", "%s -> %s" % [src, nm])
	last_hit_name = nm
	last_hit_node = collider
	last_hit_vp = vp
	last_hit_src = src
	var hc = collider.get("last_clickable") if collider else null
	var hid = hc.get_instance_id() if (hc != null and is_instance_valid(hc)) else 0
	if hid != _hover_id:
		_hover_id = hid
		hover_desc = _ctl_desc(hc) if hid != 0 else ""
		if hid != 0:
			log_event("HOVER", hover_desc)
	if clicked:
		clicks += 1
		last_click_desc = "%s %s vp=(%d,%d)" % [src, nm, int(vp.x), int(vp.y)]
		log_event("CLICK", "#%d %s on %s" % [clicks, last_click_desc, hover_desc if hover_desc != "" else "(no button)"])

func report_exit(src: String, collider):
	if last_hit_name != "":
		log_event("EXIT", "%s left %s" % [src, last_hit_name])
	last_hit_name = ""
	last_hit_node = null
	_hover_id = 0
	hover_desc = ""

func _short(n) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	var p = n.get_parent()
	if p and n.name == "StaticBody":
		return str(p.name)
	return str(n.name)

func _ctl_desc(c) -> String:
	if c == null or not is_instance_valid(c):
		return ""
	var t = ""
	if "text" in c and str(c.text) != "":
		t = str(c.text)
	else:
		var tl = c.get_node_or_null("Title")
		if tl and "text" in tl:
			t = str(tl.text)
	return "%s '%s'" % [c.get_class(), t.substr(0, 28)]

# ---------------- capture (guaranteed to end) ----------------
func begin_capture(id: String, obj, method: String, timeout: float = 6.0, drop_on_press: bool = true):
	if capture != null:
		_finish_capture("replaced")
	capture = {"id": id, "obj": obj, "method": method, "t0": OS.get_ticks_msec(), "timeout": timeout, "drop_on_press": drop_on_press}
	log_event("CAPT", "begin %s (timeout %.0fs)" % [id, timeout])

# the owner ended it by itself
func end_capture(id: String):
	if capture != null and capture["id"] == id:
		log_event("CAPT", "end %s (owner)" % id)
		capture = null

func cancel_capture(reason: String):
	if capture != null:
		_finish_capture(reason)

# tests only: pretend the capture started this many seconds earlier
func debug_age_capture(sec: float):
	if capture != null:
		capture["t0"] = capture["t0"] - int(sec * 1000.0)

# raw trigger state straight from the controller (false when only gaze / volume key is used)
func trigger_down() -> bool:
	if test_sim:
		return true
	for i in TRIGGER_BUTTONS:
		if i < NUM_BUTTONS and btn[i] and click_button(i):
			return true
	return false

# a held drag keeps its capture alive
func touch_capture():
	if capture != null:
		capture["t0"] = OS.get_ticks_msec()

func is_capturing() -> bool:
	return capture != null

func capture_age() -> float:
	if capture == null:
		return 0.0
	return (OS.get_ticks_msec() - capture["t0"]) / 1000.0

func _finish_capture(reason: String):
	var c = capture
	capture = null
	if c == null:
		return
	log_event("CAPT", "finish %s reason=%s" % [c["id"], reason])
	if c["obj"] and is_instance_valid(c["obj"]):
		c["obj"].call(c["method"], reason)
	emit_signal("capture_ended", c["id"], reason)

func _update_capture():
	if capture == null:
		return
	if capture_age() >= capture["timeout"]:
		_finish_capture("timeout")

func _on_press_edge():
	if capture != null and capture["drop_on_press"]:
		if OS.get_ticks_msec() - capture["t0"] > DEBOUNCE_MS:
			_finish_capture("press")

func _on_click_key():
	# volume key click (gaze users): counts as a press for ending a capture
	_on_press_edge()

func _on_menu_key():
	if capture != null:
		_finish_capture("menu")

# ---------------- stuck hover / focus detector (used by the Input Test page) ----------------
func watch_button(b):
	if b and not (b in _watch):
		_watch.append(b)

func clear_watch():
	_watch.clear()
	stuck_count = 0

func _check_watched():
	var n = 0
	var alive = []
	for b in _watch:
		if not is_instance_valid(b):
			continue
		alive.append(b)
		var pointer_here = (last_hit_name == "ContentPanelMesh")
		var stuck_hover = b.is_hovered() and not pointer_here
		var stuck_focus = b.has_focus() and not b.is_hovered()
		if stuck_hover or stuck_focus:
			n += 1
			if not (b.has_meta("stuck_logged") and bool(b.get_meta("stuck_logged"))):
				b.set_meta("stuck_logged", true)
				log_event("STUCK", "%s %s" % [("hover" if stuck_hover else "focus"), _ctl_desc(b)])
		else:
			b.set_meta("stuck_logged", false)
	_watch = alive
	stuck_count = n

# ---------------- status text for the overlay ----------------
func status_lines() -> Array:
	var out = []
	out.append("src %s   ctrl %s id=%d   fps %d" % [source, "ACTIVE" if ctrl_active else "inactive", ctrl_id, Engine.get_frames_per_second()])
	out.append("trigger %s %.2fs   presses %d releases %d   last hold %.2fs max %.2fs" % ["DOWN" if trig_down else "up", held_seconds(), presses, releases, last_hold, max_hold])
	out.append("buttons down: %s" % down_buttons())
	out.append("pad axes: %.2f %.2f %.2f %.2f" % [axes[0], axes[1], axes[2], axes[3]])
	out.append("ray: %s vp(%d,%d) via %s" % [last_hit_name if last_hit_name != "" else "-", int(last_hit_vp.x), int(last_hit_vp.y), last_hit_src if last_hit_src != "" else "-"])
	out.append("hover: %s" % (hover_desc if hover_desc != "" else "-"))
	out.append("clicks %d  last: %s" % [clicks, last_click_desc if last_click_desc != "" else "-"])
	out.append("capture: %s   stuck: %d" % [(capture["id"] + " %.1fs" % capture_age()) if capture != null else "none", stuck_count])
	return out
