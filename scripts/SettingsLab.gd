extends Reference

# OldUI-Go Experimental Lab: only things OldUI-Go itself does. Every row changes real behaviour, is saved, and can be reset.
# (Meta's own Experimental page is not copied: its features need Quest hardware or Meta services.)
# "h" is the SettingsPages node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

const ANIM = [["Off", 0.0], ["Fast", 0.5], ["Normal", 1.0], ["Slow", 2.0]]
const COLS = [["Auto", 0], ["3", 3], ["4", 4], ["5", 5]]
const DOCK_H = [["Low", 0], ["Middle", 1], ["High", 2]]
const STYLE_OPTS = [["v47", 47], ["v49", 49], ["v50", 50]]

var _h = null

func build(h):
	_h = h
	var m = h.main
	h.col.add_child(UIKit.section("Horizon Classic Experimental Lab"))
	h._note("Things in development that only exist in Horizon Classic. Each one works, is saved, and can be reset below.")
	h.col.add_child(UIKit.section("Interface"))
	_choice(h, "UI style", "v47: the interface Horizon Classic has had so far (default). v49 (experimental): redesigned dock, App Library, window bar and Profile. v50 (experimental): the v50 dock, windows, App Library, Settings, Quick Settings, Notifications, Profile, Files, Camera and a rounder Store", STYLE_OPTS, UIStyle.current(), "_set_style")
	h.col.add_child(UIKit.section("Windows"))
	_toggle(h, "keep_windows")
	_toggle(h, "snap")
	_toggle(h, "lock_windows")
	_toggle(h, "reverse_push")
	_toggle(h, "follow_head")
	h.col.add_child(h.SYS.slider_row(h, "Window transparency", "How see-through the launcher, Files and Camera are", 40, 100, 5, float(Experimental.get_val("window_alpha")), self, "_set_alpha"))
	var lay = UIKit.row("Window layouts", "Single, side by side, three-panel. Opens the Windows page")
	UIKit.add_value(lay, "Open")
	lay.connect("pressed", h, "show_page", ["windows"])
	h.col.add_child(lay)
	h.col.add_child(UIKit.section("Dock"))
	_choice(h, "Dock height", "Where the dock floats", DOCK_H, int(Experimental.get_val("dock_height")), "_set_dock_h")
	_toggle(h, "dock_autohide")
	_toggle(h, "back_dock")
	_back_row(h)
	_toggle(h, "clock_seconds")
	_toggle(h, "clock_date")
	_toggle(h, "clock24")
	_toggle(h, "battery_percent")
	h.col.add_child(UIKit.section("Library"))
	_choice(h, "Library columns", "How many app tiles per row", COLS, int(Experimental.get_val("lib_cols")), "_set_cols")
	h.col.add_child(UIKit.section("Feel"))
	_choice(h, "Animation speed", "How fast windows open. Off removes the animation", ANIM, float(Experimental.get_val("anim_speed")), "_set_anim")
	_toggle(h, "transitions")
	_toggle(h, "hover_sounds")
	_toggle(h, "remember_windows")
	_toggle(h, "perf_mode")
	h.col.add_child(UIKit.section("Microphone"))
	load("res://scripts/MicTestRow.gd").add(h)
	h.col.add_child(UIKit.section("Reset"))
	var rs = UIKit.row("Reset the Lab", "Puts every switch and choice on this page back to its default")
	rs.connect("pressed", self, "_reset", [h])
	h.col.add_child(rs)

func _toggle(h, id: String):
	var title = ""
	var sub = ""
	var on = Experimental.is_on(id)
	for f in Experimental.OLDUI:
		if f[0] == id:
			title = f[1]
			sub = f[2]
	if id == "recents":
		on = h.main.show_dock_recents
	var row = UIKit.row(title, sub)
	var sw = UIKit.add_switch(row, on)
	sw.set_meta("on", on)
	row.connect("pressed", h, "_exp_toggle", [id, sw])
	h.col.add_child(row)

# a row with a few buttons on the right; the current one is lit
func _choice(h, title: String, sub: String, options: Array, current, method: String):
	var row = UIKit.row(title, sub, false)
	var seg = HBoxContainer.new()
	seg.add_constant_override("separation", 8)
	seg.anchor_left = 1.0
	seg.anchor_right = 1.0
	seg.anchor_top = 0.5
	seg.anchor_bottom = 0.5
	seg.margin_left = -(110 * options.size() + 8 * (options.size() - 1) + 22)
	seg.margin_right = -22
	seg.margin_top = -26
	seg.margin_bottom = 26
	for o in options:
		var b = Button.new()
		b.text = o[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var on = abs(float(o[1]) - float(current)) < 0.001
		UIKit.style_button(b, UIKit.blue() if on else OTheme.c("dialog_btn"), UIKit.blue() if on else OTheme.c("dialog_btn_hover"), UIKit.blue(), 22)
		var fc = Color(1, 1, 1, 1) if on else OTheme.c("text")
		for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
			b.add_color_override(cn, fc)
		b.connect("pressed", self, method, [o[1]])
		seg.add_child(b)
	row.add_child(seg)
	h.col.add_child(row)

func _refresh():
	_h.main.apply_lab()
	_h.show_page("experimental")

func _set_alpha(v):
	Experimental.set_val("window_alpha", int(v))
	_h.main.windows.apply_transparency()

func _set_style(v):
	UIStyle.set_style(int(v))
	_h.main.apply_ui_style()
	_h.show_page("experimental")

func _set_dock_h(v):
	Experimental.set_val("dock_height", int(v))
	_refresh()

func _set_cols(v):
	Experimental.set_val("lib_cols", int(v))
	_refresh()

func _set_anim(v):
	Experimental.set_val("anim_speed", float(v))
	_refresh()

func _reset(h):
	Experimental.reset_all()
	h.main.set_show_recents(true)
	h.main.apply_lab()
	h.main.notify("system", "Experimental Lab reset", "", "")
	h.show_page("experimental")


# Stage Z.3: teach the app which controller button is Back (the number is not known for the Go)
func _back_row(h):
	var hub = h.main.pointer_hub
	var cur = hub.back_btn if hub != null else -1
	var row = UIKit.row("Find the Back button", "Tap this, then press the controller's Back button once. The app remembers which button it was. Back is button " + str(hub.back_index() if hub != null else 1) + " until you teach it (a guess from the Oculus Remote layout, not confirmed on a Go)")
	UIKit.add_value(row, "Learned: button " + str(cur) if cur >= 0 else "Default")
	row.connect("pressed", self, "_learn_back", [h])
	h.col.add_child(row)
	if cur >= 0:
		var r2 = UIKit.row("Back button: use the default", "Forget the learned button")
		r2.connect("pressed", self, "_reset_back", [h])
		h.col.add_child(r2)

func _reset_back(h):
	if h.main.pointer_hub != null:
		h.main.pointer_hub.forget_back()
	h.show_page("experimental")

func _learn_back(h):
	var hub = h.main.pointer_hub
	if hub == null:
		return
	hub.start_learning_back()
	h.main.notify("system", "Press the Back button now", "Press the controller's Back button once. If nothing happens, the headset keeps that button for itself.", "")
