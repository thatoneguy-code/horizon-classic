extends Reference

# Settings > System > Input Test
# One real control of every kind, each with its own counter, so each can be tested on the headset
# one by one. Every event is also written to the input log (PointerHub), so after a session you can
# send the log back instead of describing what happened.
#
# These controls are built the same way as the real settings controls (same UIKit styles),
# so the hover / focus bug shows up here exactly as it does everywhere else.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

var h = null
var hub = null
var counts = {}
var labels = {}

func build(host):
	h = host
	hub = h.main.pointer_hub
	counts.clear()
	labels.clear()
	hub.clear_watch()
	h._note("Test each control with the real controller. Every event is logged. Turn on the overlay in Developer to watch the raw trigger state.")

	# ---- 1 Button ----
	h.col.add_child(UIKit.section("1  Button"))
	var b = UIKit.row("Press me", "Counts each press", true)
	labels["button"] = UIKit.add_value(b, "presses: 0")
	b.connect("pressed", self, "_on_button")
	hub.watch_button(b)
	h.col.add_child(b)

	# ---- 2 Toggle ----
	h.col.add_child(UIKit.section("2  Toggle switch"))
	var t = UIKit.row("Toggle me", "Switch flips on each press", true)
	var sw = UIKit.add_switch(t, false)
	sw.set_meta("on", false)
	labels["toggle"] = UIKit.add_value(t, "flips: 0")
	labels["toggle"].margin_left = -330
	labels["toggle"].margin_right = -130
	t.connect("pressed", self, "_on_toggle", [sw])
	hub.watch_button(t)
	h.col.add_child(t)

	# ---- 3 Sliders ----
	h.col.add_child(UIKit.section("3  Sliders (click on the bar; try to drag too)"))
	h.col.add_child(h.SYS.slider_row(h, "Slider 0 to 100", "value_changed events are counted", 0, 100, 1, 50, self, "_on_slider_a"))
	labels["slider_a"] = UIKit.label("events: 0   last value: -", "f_small", Color(0.72, 0.74, 0.78, 1))
	h.col.add_child(labels["slider_a"])
	h.col.add_child(h.SYS.slider_row(h, "Slider 0 to 10", "Coarse steps", 0, 10, 1, 5, self, "_on_slider_b", ""))
	labels["slider_b"] = UIKit.label("events: 0   last value: -", "f_small", Color(0.72, 0.74, 0.78, 1))
	h.col.add_child(labels["slider_b"])

	# ---- 4 Selection ----
	h.col.add_child(UIKit.section("4  Selection (one of three)"))
	var seg = HBoxContainer.new()
	seg.add_constant_override("separation", 10)
	seg.rect_min_size = Vector2(0, 72)
	var segs = []
	for k in ["A", "B", "C"]:
		var sb = Button.new()
		sb.text = k
		sb.rect_min_size = Vector2(0, 72)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.connect("pressed", self, "_on_select", [k, segs])
		segs.append(sb)
		seg.add_child(sb)
		hub.watch_button(sb)
	_paint_select(segs, "A")
	labels["select"] = UIKit.label("selected: A", "f_small", Color(0.72, 0.74, 0.78, 1))
	h.col.add_child(seg)
	h.col.add_child(labels["select"])

	# ---- 5 Dropdown ----
	h.col.add_child(UIKit.section("5  Dropdown"))
	var dd = OptionButton.new()
	dd.rect_min_size = Vector2(0, 72)
	for it in ["Option one", "Option two", "Option three", "Option four"]:
		dd.add_item(it)
	dd.connect("item_selected", self, "_on_dropdown")
	h.col.add_child(dd)
	labels["dropdown"] = UIKit.label("selected: Option one", "f_small", Color(0.72, 0.74, 0.78, 1))
	h.col.add_child(labels["dropdown"])

	# ---- 6 Hover grid ----
	h.col.add_child(UIKit.section("6  Hover: sweep across the squares. Each must go back to normal"))
	var grid = HBoxContainer.new()
	grid.add_constant_override("separation", 10)
	for i in range(6):
		var tb = Button.new()
		tb.text = str(i + 1)
		tb.rect_min_size = Vector2(0, 96)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.style_button(tb, UIKit.card(), UIKit.card_hover(), UIKit.card_pressed(), 16)
		tb.connect("mouse_entered", self, "_on_hover", [tb, true])
		tb.connect("mouse_exited", self, "_on_hover", [tb, false])
		tb.connect("pressed", self, "_on_tile_pressed", [tb])
		hub.watch_button(tb)
		grid.add_child(tb)
	h.col.add_child(grid)
	labels["hover"] = UIKit.label("enter 0   exit 0   (a square left in the hover colour = BUG)", "f_small", Color(0.72, 0.74, 0.78, 1))
	h.col.add_child(labels["hover"])

	# ---- 7 Inner scrolling ----
	h.col.add_child(UIKit.section("7  Scroll: use the touchpad over this list, then over the page"))
	var sc = ScrollContainer.new()
	sc.rect_min_size = Vector2(0, 260)
	sc.scroll_horizontal_enabled = false
	var vb = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_constant_override("separation", 6)
	sc.add_child(vb)
	for i in range(24):
		var lr = UIKit.row("List item " + str(i + 1), "", false)
		lr.rect_min_size = Vector2(0, 56)
		vb.add_child(lr)
	h.col.add_child(sc)
	h.col.add_child(UIKit.section("8  Back navigation: use Back at the bottom bar"))
	h._note("Pressing Back should return to the System list. If it doesn't, that is a finding.")

# ---- handlers: every one logs ----
func _bump(k: String) -> int:
	counts[k] = int(counts.get(k, 0)) + 1
	return counts[k]

func _on_button():
	var n = _bump("button")
	labels["button"].text = "presses: " + str(n)
	hub.log_event("TEST", "button pressed (%d)" % n)

func _on_toggle(sw):
	var now = not (sw.has_meta("on") and bool(sw.get_meta("on")))
	sw.set_meta("on", now)
	UIKit.set_switch(sw, now)
	var n = _bump("toggle")
	labels["toggle"].text = "flips: " + str(n)
	hub.log_event("TEST", "toggle -> %s (%d)" % [str(now), n])

func _on_slider_a(v):
	var n = _bump("slider_a")
	labels["slider_a"].text = "events: %d   last value: %s" % [n, str(v)]
	hub.log_event("TEST", "slider A value_changed %s" % str(v))

func _on_slider_b(v):
	var n = _bump("slider_b")
	labels["slider_b"].text = "events: %d   last value: %s" % [n, str(v)]
	hub.log_event("TEST", "slider B value_changed %s" % str(v))

func _on_select(k, segs):
	_paint_select(segs, k)
	labels["select"].text = "selected: " + k
	hub.log_event("TEST", "selection -> " + k)

func _paint_select(segs, k):
	var i = 0
	for sb in segs:
		var on = (sb.text == k)
		UIKit.style_button(sb, UIKit.blue() if on else UIKit.card(), UIKit.blue() if on else UIKit.card_hover(), UIKit.card_pressed(), 16)
		var fc = Color(1, 1, 1, 1) if on else OTheme.c("text")
		sb.add_color_override("font_color", fc)
		sb.add_color_override("font_color_hover", fc)
		sb.add_color_override("font_color_pressed", fc)
		i += 1

func _on_dropdown(idx):
	var txt = ["Option one", "Option two", "Option three", "Option four"][idx]
	labels["dropdown"].text = "selected: " + txt
	hub.log_event("TEST", "dropdown -> " + txt)

func _on_hover(tb, entered):
	var key = "enter" if entered else "exit"
	_bump(key)
	labels["hover"].text = "enter %d   exit %d   (a square left in the hover colour = BUG)" % [int(counts.get("enter", 0)), int(counts.get("exit", 0))]
	hub.log_event("TEST", "tile %s %s" % [tb.text, key])

func _on_tile_pressed(tb):
	hub.log_event("TEST", "tile %s pressed" % tb.text)
