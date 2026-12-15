extends Reference

# The Browser window's menu (the "..." button, or "Menu" on the right in real-browser mode): page choices that don't
# fit on the toolbar. Built once; refresh() sets the labels from the current state. Used by BrowserWindow.gd.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

var win = null
var overlay = null
var info = null
var diag_panel = null
var diag_label = null
var buttons = {}

func build(w, vw: int, vh: int):
	win = w
	overlay = Panel.new()
	overlay.name = "MenuOverlay"
	overlay.rect_size = Vector2(vw, vh)
	overlay.visible = false
	win.ui.add_child(overlay)
	var t = UIKit.label("Browser menu", "f_title", OTheme.c("text"))
	t.rect_position = Vector2(30, 16)
	t.rect_size = Vector2(600, 56)
	overlay.add_child(t)
	_btn("close", "Close", Vector2(vw - 190, 16), Vector2(160, 56), "hide")
	var items = [
		["desk", "_desktop"], ["tests", "_tests"],
		["zoom_out", "_zoom_out"], ["zoom_in", "_zoom_in"],
		["input", "_input"], ["quality", "_quality"],
		["live", "_live"], ["newtab", "_newtab"],
		["report", "_report"], ["clear", "_clear"],
		["side", "_side"], ["sound", "_sound"],
		["external", "_external"], ["reader", "_reader"],
		["readadd", "_readadd"], ["readlist", "_readlist"],
	]
	for i in range(items.size()):
		_btn(items[i][0], "", Vector2(30 + (i % 2) * 620, 96 + (i / 2) * 74), Vector2(600, 64), items[i][1])
	info = UIKit.label("", "f_small", OTheme.c("text_dim"))
	info.rect_position = Vector2(30, 96 + 8 * 74 + 2)
	info.rect_size = Vector2(vw - 60, 100)
	info.autowrap = true
	overlay.add_child(info)
	_btn("diag", "Diagnostics", Vector2(vw - 400, 16), Vector2(190, 56), "_diag")
	diag_panel = Panel.new()
	diag_panel.rect_position = Vector2(0, 90)
	diag_panel.rect_size = Vector2(vw, vh - 90)
	diag_panel.visible = false
	overlay.add_child(diag_panel)
	diag_label = UIKit.label("", "f_small", OTheme.c("text"))
	diag_label.rect_position = Vector2(30, 12)
	diag_label.rect_size = Vector2(vw - 60, vh - 90 - 100)
	diag_label.autowrap = true
	diag_panel.add_child(diag_label)
	var b1 = Button.new()
	b1.text = "Refresh"
	b1.focus_mode = Control.FOCUS_NONE
	b1.rect_position = Vector2(30, vh - 90 - 76)
	b1.rect_size = Vector2(240, 60)
	b1.connect("pressed", self, "_diag")
	diag_panel.add_child(b1)
	var b2 = Button.new()
	b2.text = "Back"
	b2.focus_mode = Control.FOCUS_NONE
	b2.rect_position = Vector2(290, vh - 90 - 76)
	b2.rect_size = Vector2(240, 60)
	b2.connect("pressed", self, "_diag_back")
	diag_panel.add_child(b2)

func _btn(id, text, pos, size, method):
	var b = Button.new()
	b.text = text
	b.rect_position = pos
	b.rect_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, method)
	overlay.add_child(b)
	win._themed_btns.append(b)
	buttons[id] = b

func show():
	refresh()
	overlay.visible = true

func hide():
	overlay.visible = false
	if diag_panel:
		diag_panel.visible = false

func refresh():
	var w = win.web
	var on = w != null and w.on
	var st = w.state if on else {}
	buttons["desk"].text = "Desktop site: " + ("On" if (w != null and w.desktop_on) else "Off")
	buttons["desk"].disabled = not on
	buttons["tests"].text = "Run browser tests"
	buttons["tests"].disabled = not on
	buttons["zoom_out"].text = "Text smaller"
	buttons["zoom_in"].text = "Text bigger (" + str(w.zoom_pct if w != null else 100) + "%)"
	buttons["zoom_out"].disabled = not on
	buttons["zoom_in"].disabled = not on
	buttons["input"].text = "Pointer acts as: " + ("a mouse" if w != null and w.input_mode == "mouse" else "a finger")
	buttons["quality"].text = "Picture: " + (str(w.QUALITY[w.quality][0]) if w != null else "-")
	buttons["live"].text = "Tabs kept in memory: " + str(w.live_tabs if w != null else 2)
	buttons["newtab"].text = "New tab"
	buttons["report"].text = "Save test report"
	buttons["report"].disabled = not (on and w.tests != null)
	buttons["clear"].text = "Clear cookies and cache"
	buttons["clear"].disabled = not on
	buttons["side"].text = "Side buttons: " + ("Shown" if (w != null and w.side) else "Hidden")
	buttons["side"].disabled = not on
	buttons["sound"].text = "Sound test (2 beeps)"
	buttons["sound"].disabled = not on
	buttons["external"].text = "Open in headset browser"
	buttons["readadd"].text = "Add this page to the reading list"
	buttons["readlist"].text = "Reading list (" + str(win.data.unread_count()) + " unread)"
	buttons["reader"].text = "Switch to " + ("reader" if on else "real browser")
	info.text = _info_text(w, on)

func _info_text(w, on) -> String:
	if not on:
		return "Reader mode: page text and links only. " + (w.why_not if w != null else "")
	var e = w.bridge.engine_info()
	var s = "Engine: Android WebView"
	if e.has("package"):
		s += " (" + str(e["package"]) + " " + str(e.get("version", "")) + ")"
	if int(e.get("chrome", -1)) > 0:
		s += ", Chromium " + str(int(e["chrome"]))
	s += ".  Drawing: " + str(w.state.get("mode", "?")) + ".  " + str(stepify(w.fps, 0.1)) + " pictures/s.  Tabs in memory: " + str(int(w.state.get("live", 0))) + "."
	if int(e.get("chrome", 999)) > 0 and int(e.get("chrome", 999)) < 80:
		s += "  This WebView is old: many modern sites will not work."
	return s

func _desktop():
	win.web.toggle_desktop()
	refresh()

func _tests():
	hide()
	win.start_tests()

func _zoom_out():
	win.web.zoom(-1)
	refresh()

func _zoom_in():
	win.web.zoom(1)
	refresh()

func _input():
	win.web.toggle_input_mode()
	refresh()

func _quality():
	win.web.cycle_quality()
	refresh()

func _live():
	win.web.cycle_live_tabs()
	refresh()

func _newtab():
	hide()
	win.add_tab()

func _report():
	hide()
	win.save_test_report()

func _clear():
	win.web.clear_data()
	win._set_status("Cookies and cache cleared.")
	hide()

func _external():
	hide()
	win.open_external()

func _readadd():
	hide()
	win.add_reading()

func _readlist():
	hide()
	win.show_list("reading")

func _reader():
	hide()
	win._toggle_web()

func _side():
	win.web.toggle_side()
	refresh()

func _sound():
	win.web.bridge.sound_test()
	win.web.say("You should hear two beeps: first one from Android, then one from the page.", 5000)
	hide()

func _diag():
	var w = win.web
	var t = "Browser diagnostics (send me this)\n"
	t += "Version " + str(load("res://scripts/SettingsPages.gd").OLDUI_VERSION) + "\n"
	if w == null or not w.on:
		t += "Real browser is off. " + (w.why_not if w != null else "")
	else:
		t += "Drawing: " + str(w.state.get("mode", "?")) + ". Godot showed " + str(w.frames) + " pictures so far.\n"
		t += w.bridge.diag_text() + "\n"
		t += "Copying one picture takes " + str(stepify(w.pull_ms(), 0.1)) + " ms. About " + str(stepify(w.fps, 0.1)) + " pictures/s.\n"
		t += "Tab: " + str(w.state.get("url", "")) + " | " + str(w.state.get("title", "")) + " | loading " + str(w.state.get("progress", "")) + "%\n"
		t += "Engine: " + str(w.bridge.engine_info())
	diag_label.text = t
	diag_panel.visible = true

func _diag_back():
	diag_panel.visible = false
