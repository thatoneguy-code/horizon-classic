extends Reference

# The real-browser mode of the Browser window (Stage YZ.4). Android's WebView draws each page hardware-accelerated into a
# private surface; this file shows its pictures on the window (a TextureRect), turns the Go pointer into touch / mouse /
# wheel events, keeps the window's tab strip in step with the plugin's tabs and reacts to its events (downloads,
# full-screen video, pop-ups, a text field getting focus). The reader browser (BrowserWindow.gd) is the fallback.
# On by default; Settings > Experimental Lab > "Real web browser" turns it off. Never run on a Go: the PC rig uses a stand-in plugin.

const Bridge = preload("res://scripts/WebViewBridge.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const QUALITY = [["Fast", 0.6], ["Balanced", 0.8], ["Sharp", 1.0]]
const FULL = Vector2(1280, 800)
const MAX_PULL_GAP = 0.1   # slowest allowed gap between picture copies when copying is expensive (seconds)
const POLL = 0.0          # look for a new picture every frame
const STATE_EVERY = 0.25
const WHEEL_NOTCH = 3.0

var win = null
var bridge = null
var rect = null
var exit_btn = null
var bar = null
var on = false
var reader_only = false
var why_not = ""
var quality = 1                 # YZ.7: Balanced by default (was Sharp): 36% fewer pixels to copy per picture; Sharp is one tap away in the menu
var side = false                # the six buttons on the right edge (Up, Down, Top, Menu, Text, Reader)
var _pull_cost = 0.0            # smoothed seconds one picture copy takes (measured), used to keep the launcher responsive
var input_mode = "touch"        # "touch": drag scrolls, tap clicks.  "mouse": hover, buttons, text selection; wheel scrolls
var live_tabs = 2
var fullscreen = false
var state = {}
var info = {}
var frames = 0
var fps = 0.0
var active_wid = -1
var tests = null
var _t = 0.0
var _pull_t = 0.0
var _state_t = 0.0
var _fps_t = 0.0
var _fps_n = 0
var _since_open = 0.0
var _down = false
var _hover_t = 0
var _last_click = -100000
var _last_title = ""
var _last_url = ""
var _warned = false
var _fb = false
var _msg_until = 0           # a message (download, blocked link) stays on the status line until then
var _choice_until = 0        # right after a menu choice the local value wins over the (older) plugin state
var zoom_pct = 100
var desktop_on = false

func setup(w):
	win = w
	_load_prefs()
	rect = TextureRect.new()
	rect.name = "WebRect"
	rect.expand = true
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	rect.visible = false
	rect.connect("gui_input", self, "_gui")
	w.ui.add_child(rect)
	bar = ColorRect.new()
	bar.color = Color(0.25, 0.55, 1.0, 1.0)
	bar.rect_position = Vector2(16, 136)
	bar.rect_size = Vector2(0, 4)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.visible = false
	w.ui.add_child(bar)
	exit_btn = Button.new()
	exit_btn.text = "Exit full screen"
	exit_btn.rect_position = Vector2(FULL.x - 250, 14)
	exit_btn.rect_size = Vector2(230, 56)
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.visible = false
	exit_btn.connect("pressed", self, "exit_fullscreen")
	w.ui.add_child(exit_btn)
	w.ui.move_child(w.status, w.ui.get_child_count() - 1)   # messages show over the page
	_apply_rect()

func _load_prefs():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		quality = int(clamp(int(cfg.get_value("browser", "quality", 1)), 0, QUALITY.size() - 1))
		side = bool(cfg.get_value("browser", "side", false))
		input_mode = str(cfg.get_value("browser", "input_mode", "touch"))
		live_tabs = int(clamp(int(cfg.get_value("browser", "live_tabs", 2)), 1, 3))

func save_pref(key, value):
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("browser", key, value)
	cfg.save("user://settings.cfg")

func wanted() -> bool:
	return Experimental.is_on("webview") and not reader_only

# the area the page picture fills, in window pixels
func area() -> Rect2:
	if fullscreen:
		return Rect2(Vector2.ZERO, FULL)
	# bigger than the reader's text area: it starts right under the toolbar and reaches the bottom; the side buttons are optional
	var right = win.VW - 112 if side else win.VW - 8
	return Rect2(Vector2(8, 138), Vector2(right - 8, win.VH - 138 - 6))

func toggle_side():
	side = not side
	save_pref("side", side)
	_apply_rect()
	_apply_mode()
	if on:
		var fs = frame_size()
		bridge.resize(int(fs.x), int(fs.y))

func frame_size() -> Vector2:
	var a = area().size * float(QUALITY[quality][1])
	return Vector2(int(a.x) & ~1, int(a.y) & ~1)

func _apply_rect():
	var a = area()
	rect.rect_position = a.position
	rect.rect_size = a.size
	exit_btn.visible = fullscreen

# ---------- start / stop ----------
# Tries to start (or keep) the browser. Returns true when the real browser will show pages.
func enter() -> bool:
	if on:
		return true
	if not wanted():
		return false
	if bridge == null:
		bridge = Bridge.new()
	if not bridge.available():
		why_not = "The browser plugin isn't loaded in this build (needs the APK from the YZ.4 patch with WebViewPlugin enabled in the manifest). Using the reader."
		bridge = null
		_warn()
		return false
	var fs = frame_size()
	if not bridge.open(int(fs.x), int(fs.y), 1000, false):
		why_not = "The browser couldn't start. Using the reader."
		bridge = null
		_warn()
		return false
	bridge.set_limits(win.MAX_TABS, live_tabs)
	bridge.probe()
	on = true
	frames = 0
	_since_open = 0.0
	why_not = ""
	_fb = false
	active_wid = -1
	for t in win.tabs:
		t.erase("wid")
	ensure_tab(win.cur)
	_apply_mode()
	return true

func _warn():
	if win and not _warned:
		win._set_status(why_not)
		_warned = true

# frees the browser (all its memory) and goes back to the reader
func leave():
	if bridge != null:
		bridge.close()
	bridge = null
	on = false
	fullscreen = false
	state = {}
	active_wid = -1
	if rect:
		rect.texture = null
		_apply_rect()
	if bar:
		bar.visible = false
	_apply_mode()

func reopened():
	_warned = false

func pause(p: bool):
	if on and bridge != null:
		bridge.set_paused(p)

func toggle_reader():
	reader_only = not reader_only
	if reader_only:
		leave()
	else:
		enter()
	win._show_tab()
	var u = str(win.tabs[win.cur]["url"])
	if u != "":
		win._load(u, false)

func _apply_mode():
	if win == null or rect == null:
		return
	var showing = on and str(win.tabs[win.cur]["url"]) != ""
	rect.visible = showing
	win.content.visible = not showing
	if win.size_btn:
		win.size_btn.text = "Type" if on else ("Text " + win.TEXT_SIZES[win.text_idx][0])
	if win.ext_btn:
		win.ext_btn.text = "Menu" if on else "Browser"
	if win.mode_btn:
		win.mode_btn.text = "Reader" if on else ("Web" if (Experimental.is_on("webview") and reader_only) else "")
		win.mode_btn.visible = Experimental.is_on("webview")
	if showing and not side:
		for b in win.side_btns:
			b.visible = false
	else:
		for b in win.side_btns:
			if b != win.mode_btn:
				b.visible = true
	if win.has_method("_sync_home"):
		win._sync_home()

# ---------- tabs ----------
func ensure_tab(i: int):
	if not on or i < 0 or i >= win.tabs.size():
		return
	var t = win.tabs[i]
	var wid = int(t.get("wid", -1))
	if wid < 0:
		t["wid"] = bridge.new_tab(str(t["url"]))
	elif wid != active_wid:
		bridge.switch_tab(wid)
	active_wid = int(t["wid"])
	_last_url = ""
	_last_title = ""

func close_tab(i: int):
	if on and i >= 0 and i < win.tabs.size():
		var wid = int(win.tabs[i].get("wid", -1))
		if wid >= 0:
			bridge.close_tab(wid)
		if wid == active_wid:
			active_wid = -1

# ---------- navigation ----------
func load_url(u: String):
	if on:
		bridge.load_url(u)
		_apply_mode()

func go_back():
	if on:
		bridge.back()

func go_forward():
	if on:
		bridge.forward()

func reload():
	if on:
		bridge.reload()

func stop_loading():
	if on:
		bridge.stop_loading()

func scroll_page(dir: int):
	if not on:
		return
	var c = _center()
	bridge.wheel(c.x, c.y, 0.0, -300.0 if dir == -99 else float(dir) * WHEEL_NOTCH)

func type_and_enter(text: String):
	if on:
		bridge.set_field_text(text)
		bridge.press_enter()

# ---------- page choices (the menu) ----------
func toggle_desktop() -> bool:
	desktop_on = not desktop_on
	_choice_until = OS.get_ticks_msec() + 1500
	if on:
		bridge.set_desktop(desktop_on)
	return desktop_on

func zoom(step: int):
	zoom_pct = int(clamp(zoom_pct + step * 10, 50, 250))
	_choice_until = OS.get_ticks_msec() + 1500
	if on:
		bridge.set_text_zoom(zoom_pct)

func toggle_input_mode() -> String:
	input_mode = "mouse" if input_mode == "touch" else "touch"
	save_pref("input_mode", input_mode)
	return input_mode

func cycle_quality() -> String:
	quality = (quality + 1) % QUALITY.size()
	save_pref("quality", quality)
	if on:
		var fs = frame_size()
		bridge.resize(int(fs.x), int(fs.y))
	return str(QUALITY[quality][0])

func cycle_live_tabs() -> int:
	live_tabs = live_tabs % 3 + 1
	save_pref("live_tabs", live_tabs)
	if on:
		bridge.set_limits(win.MAX_TABS, live_tabs)
	return live_tabs

func clear_data():
	if on:
		bridge.clear_data()

func exit_fullscreen():
	if on:
		bridge.exit_fullscreen()

func _set_fullscreen(f: bool):
	if f == fullscreen:
		return
	fullscreen = f
	_apply_rect()
	if on:
		var fs = frame_size()
		bridge.resize(int(fs.x), int(fs.y))

# ---------- frames, state, events ----------
# copy pictures as fast as they arrive, but never spend more than about a third of the time doing it
func _pull_gap() -> float:
	return clamp(_pull_cost * 2.0, 0.0, MAX_PULL_GAP)

func pull_ms() -> float:
	return _pull_cost * 1000.0

func tick(delta: float):
	if not on or bridge == null:
		return
	_since_open += delta
	_t += delta
	_pull_t += delta
	_state_t += delta
	_fps_t += delta
	if tests != null:
		tests.tick(delta)
	if _t >= POLL:
		_t = 0.0
		if _pull_t >= _pull_gap() and bridge.frame_changed():
			var t0 = OS.get_ticks_usec()
			var tex = bridge.pull_frame()
			if tex != null:
				_pull_cost = lerp(_pull_cost, float(OS.get_ticks_usec() - t0) / 1000000.0, 0.2)
				_pull_t = 0.0
				if rect.texture != tex:
					rect.texture = tex
				frames += 1
				_fps_n += 1
				if not rect.visible and str(win.tabs[win.cur]["url"]) != "":
					_apply_mode()
	if _fps_t >= 2.0:
		fps = float(_fps_n) / _fps_t
		_fps_n = 0
		_fps_t = 0.0
	if _state_t >= STATE_EVERY:
		_state_t = 0.0
		state = bridge.pull_state()
		_sync_tabs()
		for ev in bridge.poll_events():
			_event(ev)
		if frames == 0 and _since_open > 8.0 and not _warned:
			_warned = true
			win._set_status("No picture from the browser after 8 seconds. Tap Reader to use the reader instead. " + bridge.diag_text())

func _sync_tabs():
	if state.empty():
		return
	var list = state.get("tabs", [])
	for pt in list:
		for gt in win.tabs:
			if int(gt.get("wid", -1)) == int(pt.get("id", -2)) and str(pt.get("title", "")) != "" and gt["title"] != pt["title"] and int(pt["id"]) != active_wid:
				gt["title"] = str(pt["title"])
	if int(state.get("tab", -1)) != active_wid:
		return
	var t = win.tabs[win.cur]
	var u = str(state.get("url", ""))
	if u == "about:blank":
		u = ""                      # "Home" loads a blank page; the window shows its own start page then
	var ti = str(state.get("title", ""))
	var changed = false
	if u != "" and u != _last_url:
		_last_url = u
		t["url"] = u
		win.url_btn.text = "  " + u
		win.data.add_history(ti if ti != "" else u, u)
		win._save_tabs()
		changed = true
	if ti != "" and ti != _last_title:
		_last_title = ti
		t["title"] = ti
		changed = true
	var pr = int(state.get("progress", 100))
	bar.visible = pr < 100
	bar.rect_size.x = 1248.0 * float(pr) / 100.0
	var err = str(state.get("pageError", ""))
	if OS.get_ticks_msec() >= _msg_until:
		win._set_status(("Couldn't load: " + err) if (err != "" and pr >= 100) else "")
	if OS.get_ticks_msec() >= _choice_until:
		zoom_pct = int(state.get("zoom", 100))
		desktop_on = bool(state.get("desktop", false))
	win.btn_back.disabled = not bool(state.get("canBack", false))
	win.btn_fwd.disabled = not bool(state.get("canForward", false))
	_set_fullscreen(bool(state.get("fullscreen", false)))
	if changed:
		win.refresh_tab_row()

func say(msg: String, ms: int = 6000):
	_msg_until = OS.get_ticks_msec() + ms
	win._set_status(msg)

func _status_line() -> String:
	return str(state.get("mode", "?")) + " draw, " + str(int(fps)) + " pictures/s, " + str(int(state.get("live", 0))) + " tab(s) in memory"

func _event(ev):
	var ty = str(ev.get("type", ""))
	if ty == "input_focus":
		if OS.get_ticks_msec() - int(_last_click) < 1500:      # only after a tap: pages that focus a field by themselves don't pop the keyboard
			win.open_page_keyboard(str(ev.get("value", "")), str(ev.get("kind", "text")))
	elif ty == "fullscreen":
		_set_fullscreen(bool(ev.get("on", false)))
	elif ty == "download_started":
		say("Downloading " + str(ev.get("name", "file")) + " to Download/ ...")
	elif ty == "download_done":
		say("Download finished (see the Download folder in Files).")
	elif ty == "download_failed":
		say("Download failed: " + str(ev.get("message", "")), 10000)
	elif ty == "blocked":
		say("Blocked a link that would open another app.")
	elif ty == "js_alert":
		say("Page says: " + str(ev.get("message", "")).substr(0, 120), 8000)
	elif ty == "too_many_tabs":
		say("Up to " + str(win.MAX_TABS) + " tabs. Close one first.")
	elif ty == "new_tab":
		win.adopt_plugin_tab(int(ev.get("tab", -1)))
	elif ty == "tab_closed":
		win.drop_plugin_tab(int(ev.get("tab", -1)))
	elif ty == "mode_fallback" and not _fb:
		_fb = true
		say("The fast drawing path didn't start, so the browser switched to slow drawing: pages work, video and WebGL will not show.", 15000)
		active_wid = -1
		for t in win.tabs:
			t.erase("wid")
		ensure_tab(win.cur)
	elif ty == "error":
		why_not = str(ev.get("message", ""))
		say("Browser error: " + why_not + ". Tap Reader to use the reader.", 15000)

# ---------- pointer: the trackpad click is a finger or a mouse on the page ----------
func _center() -> Vector2:
	return Vector2(float(bridge.w) / 2.0, float(bridge.h) / 2.0)

func _to_page(pos: Vector2) -> Vector2:
	var s = rect.rect_size
	return Vector2(clamp(pos.x / max(s.x, 1.0) * float(bridge.w), 0, bridge.w - 1), clamp(pos.y / max(s.y, 1.0) * float(bridge.h), 0, bridge.h - 1))

func _gui(ev):
	if not on or bridge == null:
		return
	if ev is InputEventMouseButton:
		var p = _to_page(ev.position)
		if ev.button_index == BUTTON_WHEEL_UP or ev.button_index == BUTTON_WHEEL_DOWN:
			if ev.pressed:
				bridge.wheel(p.x, p.y, 0.0, WHEEL_NOTCH if ev.button_index == BUTTON_WHEEL_DOWN else -WHEEL_NOTCH)
			return
		var buttons = 1 if ev.button_index == BUTTON_LEFT else (2 if ev.button_index == BUTTON_RIGHT else 4)
		if ev.pressed:
			_down = true
			_last_click = OS.get_ticks_msec()
			if input_mode == "mouse":
				bridge.mouse(p.x, p.y, 0, buttons)
			elif ev.button_index == BUTTON_LEFT:
				bridge.touch(p.x, p.y, 0)
		elif _down:
			_down = false
			if input_mode == "mouse":
				bridge.mouse(p.x, p.y, 1, buttons)
			elif ev.button_index == BUTTON_LEFT:
				bridge.touch(p.x, p.y, 1)
	elif ev is InputEventMouseMotion:
		var q = _to_page(ev.position)
		if _down:
			if input_mode == "mouse":
				bridge.mouse(q.x, q.y, 2, 1)
			else:
				bridge.touch(q.x, q.y, 2)
		elif input_mode == "mouse":
			var now = OS.get_ticks_msec()
			if now - _hover_t > 60:
				_hover_t = now
				bridge.mouse(q.x, q.y, 3, 0)
