extends Reference

# GDScript side of the browser plugin (android/build/src/com/godot/game/WebViewPlugin.java). Used by BrowserWeb.gd.
# available() is false when the plugin isn't in the build (and on the PC), so a normal run never touches it.
# Tested on the PC against a stand-in plugin (tools/perf/rt.gd FakeWeb); the real thing has not run on a Go yet.

var plugin = null
var w = 920
var h = 482
var texture = null
var state = {}
var last_seq = -1

func _init(p = null):
	if p != null:
		plugin = p
	elif Engine.has_singleton("WebViewPlugin"):
		plugin = Engine.get_singleton("WebViewPlugin")

func available() -> bool:
	return plugin != null and plugin.isAvailable()

# asks the plugin to look up which WebView the device has (it loads the WebView, so only when asked); read it with engine_info()
func probe():
	if plugin:
		plugin.probeEngine()

func engine_info() -> Dictionary:
	if plugin == null:
		return {}
	var parsed = JSON.parse(str(plugin.getEngineInfo()))
	return parsed.result if parsed.error == OK and typeof(parsed.result) == TYPE_DICTIONARY else {}

# width x height = picture pixels, css = page width in CSS pixels, soft = skip the hardware path
func open(width: int = 920, height: int = 482, css: int = 1000, soft: bool = false) -> bool:
	if not available():
		return false
	w = width
	h = height
	last_seq = -1
	plugin.create(w, h, css, soft)
	return true

func resize(width: int, height: int):
	if plugin and (width != w or height != h):
		w = width
		h = height
		plugin.resize(w, h)

func close():
	if plugin:
		plugin.destroy()
	state = {}
	texture = null

func set_paused(p: bool):
	if plugin:
		plugin.setPaused(p)

func set_limits(max_tabs: int, live: int):
	if plugin:
		plugin.setLimits(max_tabs, live)

# ---- frames ----
func frame_seq() -> int:
	return int(plugin.getFrameSeq()) if plugin else 0

func frame_changed() -> bool:
	return frame_seq() != last_seq

# How pictures reach Godot: the plugin returns a byte[]. If Godot can't take that (the call gives nothing, or the wrong
# size, several times in a row while pictures exist) the bridge asks the plugin to write each picture to a file and reads that.
var use_file = false
var _bad = 0
var frame_path = ""
var diag = {"how": "bytes", "type": -1, "size": -1, "want": 0, "pulls": 0, "bad": 0, "file_err": 0}

func _read_file(want: int):
	var f = File.new()
	if frame_path == "" or not f.file_exists(frame_path):
		diag["file_err"] = 1
		return null
	if f.open(frame_path, File.READ) != OK:
		diag["file_err"] = 2
		return null
	var b = f.get_buffer(want)
	f.close()
	diag["size"] = b.size()
	return b

# Pulls the newest picture (null when there is none, or its size doesn't match yet: a resize is in flight).
func pull_frame():
	if plugin == null:
		return null
	var seq = frame_seq()
	var fw = int(state.get("w", w))
	var fh = int(state.get("h", h))
	var want = fw * fh * 4
	diag["want"] = want
	var bytes = null
	if use_file:
		bytes = _read_file(want)
	else:
		bytes = plugin.getFrame()
		diag["type"] = typeof(bytes)
		diag["size"] = bytes.size() if (bytes != null and typeof(bytes) == TYPE_RAW_ARRAY) else -1
	diag["pulls"] = int(diag["pulls"]) + 1
	if bytes == null or typeof(bytes) != TYPE_RAW_ARRAY or fw <= 0 or fh <= 0 or bytes.size() != want:
		if seq > 0 and not use_file:
			_bad += 1
			diag["bad"] = _bad
			if _bad >= 8:
				use_file = true
				diag["how"] = "file"
				frame_path = str(plugin.getFramePath())
				plugin.setFrameFile(true)
		return null
	_bad = 0
	last_seq = seq
	var img = Image.new()
	img.create_from_data(fw, fh, false, Image.FORMAT_RGBA8, bytes)
	if texture == null or int(texture.get_width()) != fw or int(texture.get_height()) != fh:
		texture = ImageTexture.new()
		texture.create_from_image(img, Texture.FLAG_FILTER)
	else:
		texture.set_data(img)
	return texture

# one line for the Browser menu: what the plugin says and what Godot received
func diag_text() -> String:
	var s = "Pictures made: " + str(int(state.get("pictures", 0))) + ", with content: " + str(int(state.get("pictureContent", 0)))
	s += ". Size " + str(int(state.get("frameLen", 0))) + " bytes (wanted " + str(int(diag["want"])) + "). Received via " + str(diag["how"])
	s += " (type " + str(diag["type"]) + ", got " + str(diag["size"]) + " bytes, " + str(int(diag["pulls"])) + " pulls, " + str(int(diag["bad"])) + " bad)"
	s += ". Android " + str(int(state.get("sdk", 0))) + ". Plugin error: " + str(state.get("error", "")) + ". Page error: " + str(state.get("pageError", ""))
	var au = state.get("audio", {})
	if typeof(au) == TYPE_DICTIONARY:
		s += "\nAndroid sound: volume " + str(au.get("vol", "?")) + " of " + str(au.get("max", "?")) + ", muted " + str(au.get("muted", "?")) + ", music playing " + str(au.get("active", "?")) + ", audio mode " + str(au.get("mode", "?"))
	else:
		s += "\nAndroid sound: " + str(au)
	s += "\nLast video/audio in the page: " + (str(state.get("media", "")) if str(state.get("media", "")) != "" else "none seen yet")
	return s

func sound_test():
	if plugin:
		plugin.soundTest()

func pull_state() -> Dictionary:
	if plugin == null:
		return {}
	var parsed = JSON.parse(str(plugin.getState()))
	if parsed.error == OK and typeof(parsed.result) == TYPE_DICTIONARY:
		state = parsed.result
	return state

func poll_events() -> Array:
	if plugin == null:
		return []
	var parsed = JSON.parse(str(plugin.pollEvents()))
	return parsed.result if parsed.error == OK and typeof(parsed.result) == TYPE_ARRAY else []

# ---- tabs (ids are the plugin's) ----
func new_tab(u: String) -> int:
	return int(plugin.newTab(u)) if plugin else -1

func switch_tab(id: int):
	if plugin:
		plugin.switchTab(id)

func close_tab(id: int):
	if plugin:
		plugin.closeTab(id)

# ---- navigation ----
func load_url(u: String):
	if plugin:
		plugin.loadUrl(u)

func back():
	if plugin:
		plugin.goBack()

func forward():
	if plugin:
		plugin.goForward()

func reload():
	if plugin:
		plugin.reload()

func stop_loading():
	if plugin:
		plugin.stopLoading()

func set_desktop(on: bool):
	if plugin:
		plugin.setDesktopMode(on)

func set_text_zoom(percent: int):
	if plugin:
		plugin.setTextZoom(percent)

func exit_fullscreen():
	if plugin:
		plugin.exitFullscreen()

func clear_data():
	if plugin:
		plugin.clearBrowsingData()

# ---- input (x, y in picture pixels) ----
func touch(x: float, y: float, action: int):          # 0 down, 1 up, 2 move: a finger
	if plugin:
		plugin.touch(int(x), int(y), action)

func tap(x: float, y: float):
	touch(x, y, 0)
	touch(x, y, 1)

func mouse(x: float, y: float, action: int, buttons: int = 1):      # 0 down, 1 up, 2 drag, 3 hover; buttons 1 left 2 right 4 middle
	if plugin:
		plugin.mouse(int(x), int(y), action, buttons)

func wheel(x: float, y: float, dx: float, dy: float):   # in notches; dy > 0 scrolls down
	if plugin:
		plugin.wheel(int(x), int(y), dx, dy)

func scroll(dy: float):
	if plugin:
		plugin.scrollBy(int(dy))

func key(code: int, action: int):
	if plugin:
		plugin.key(code, action)

func type_text(t: String):
	if plugin and t != "":
		plugin.typeText(t)

func set_field_text(t: String):
	if plugin:
		plugin.setFocusedValue(t)

func press_enter():
	if plugin:
		plugin.pressEnter()

# ---- test hooks ----
func eval_js(code: String):
	if plugin:
		plugin.evalJs(code)

# "seq:json" from the plugin; returns {"seq": int, "value": String}
func js_result() -> Dictionary:
	if plugin == null:
		return {"seq": 0, "value": ""}
	var s = str(plugin.getJsResult())
	var i = s.find(":")
	return {"seq": int(s.substr(0, i)) if i > 0 else 0, "value": s.substr(i + 1) if i >= 0 else ""}
