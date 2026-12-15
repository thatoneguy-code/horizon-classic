extends Control
# PIN keypad overlay for app locks. mode "check": enter the PIN. mode "create": choose a PIN, then repeat it.
# Emits finished(ok). Cancel or tapping outside emits finished(false).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
signal finished(ok)

var locks = null
var mode = "check"
var heading = ""
var _typed = ""
var _first = ""
var _step = 0
var _dots = []
var _msg = null
var _title = null
var _keys = []

func setup(lock_store, m: String, head: String):
	locks = lock_store
	mode = m
	heading = head
	name = "AppLockPad"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel = Panel.new()
	panel.name = "Panel"
	panel.add_stylebox_override("panel", UIKit.dialog_style())
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.margin_left = -230
	panel.margin_right = 230
	panel.margin_top = -360
	panel.margin_bottom = 360
	add_child(panel)
	_title = UIKit.label(_title_text(), "f_name", OTheme.c("text"))
	_title.rect_position = Vector2(20, 22)
	_title.rect_size = Vector2(420, 48)
	_title.align = Label.ALIGN_CENTER
	_title.clip_text = true
	panel.add_child(_title)
	var sub = UIKit.label(head, "f_small", OTheme.c("text_dim"))
	sub.rect_position = Vector2(20, 72)
	sub.rect_size = Vector2(420, 32)
	sub.align = Label.ALIGN_CENTER
	sub.clip_text = true
	panel.add_child(sub)
	for i in range(4):
		var d = Panel.new()
		d.rect_position = Vector2(150 + i * 42, 126)
		d.rect_size = Vector2(22, 22)
		panel.add_child(d)
		_dots.append(d)
	_msg = UIKit.label("", "f_small", Color(1, 0.55, 0.55, 1))
	_msg.rect_position = Vector2(20, 160)
	_msg.rect_size = Vector2(420, 52)
	_msg.align = Label.ALIGN_CENTER
	_msg.autowrap = true
	panel.add_child(_msg)
	var layout = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "<", "0", "x"]
	for i in range(12):
		var b = Button.new()
		var k = layout[i]
		b.text = "Delete" if k == "<" else ("Cancel" if k == "x" else k)
		b.focus_mode = Control.FOCUS_NONE
		b.rect_position = Vector2(30 + (i % 3) * 140, 222 + (i / 3) * 104)
		b.rect_size = Vector2(130, 92)
		UIKit.dialog_button(b, false)
		b.rect_min_size = Vector2(0, 0)
		if k == "<" or k == "x":
			b.add_font_override("font", UIKit.font("f_small"))
		b.connect("pressed", self, "_key", [k])
		panel.add_child(b)
		_keys.append(b)
	_paint()
	_refresh_block()

func _title_text() -> String:
	if mode == "create":
		return "Choose a PIN" if _step == 0 else "Repeat the PIN"
	return "Enter PIN"

func _paint():
	for i in range(4):
		var on = i < _typed.length()
		_dots[i].add_stylebox_override("panel", UIKit.pill_box(OTheme.c("text") if on else OTheme.c("switch_off"), 11))

func _refresh_block():
	var s = locks.blocked_seconds() if locks else 0
	if s > 0:
		_msg.text = "Too many wrong tries. Wait %d s." % s
	for b in _keys:
		b.disabled = false

func _key(k: String):
	if k == "x":
		emit_signal("finished", false)
		queue_free()
		return
	if mode == "check" and locks.blocked_seconds() > 0:
		_refresh_block()
		return
	if k == "<":
		_typed = _typed.substr(0, max(0, _typed.length() - 1))
		_paint()
		return
	if _typed.length() >= 4:
		return
	_typed += k
	_msg.text = ""
	_paint()
	if _typed.length() == 4:
		call_deferred("_submit")

func _submit():
	var pin = _typed
	_typed = ""
	_paint()
	if mode == "create":
		if _step == 0:
			_first = pin
			_step = 1
			_title.text = _title_text()
			return
		if pin != _first:
			_step = 0
			_first = ""
			_title.text = _title_text()
			_msg.text = "The PINs didn't match. Start again."
			return
		locks.set_pin(pin)
		emit_signal("finished", true)
		queue_free()
		return
	var r = locks.check_pin(pin)
	if r == "ok":
		emit_signal("finished", true)
		queue_free()
	elif r == "blocked":
		_refresh_block()
	else:
		_msg.text = "Wrong PIN."

# test hook for the PC rig: types a whole PIN
func debug_type(pin: String):
	for ch in pin:
		_key(ch)
