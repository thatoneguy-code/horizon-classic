extends Node

# Camera > Record: saves the launcher's own windows as an .mp4 (H.264, no sound).
# GDScript grabs a frame ten times a second and writes it as raw pixels into one private file; the Java side (FrameRecorder)
# reads it and encodes it. Whichever window you used last (other than the Camera) is what gets recorded.
# Not verified on a Go: whether the headset's encoder accepts this, and how much it slows the headset.

const Capture = preload("res://scripts/CameraCapture.gd")
const Screenshot = preload("res://scripts/Screenshot.gd")
const PluginHas = preload("res://scripts/PluginHas.gd")

const FPS = 10
const BITRATE = 3000000
const MAX_W = 1024
const MAX_H = 768
const MAX_SECONDS = 600

signal changed

var main = null
var plugin_override = null   # PC tests: a stand-in for the Java plugin
var recording = false
var elapsed = 0.0
var frames = 0
var path = ""
var last_error = ""
var target = "launcher"
var _acc = 0.0
var _w = 0
var _h = 0
var _bad = 0
var _raw = ""

func _ready():
	set_process(false)

func plugin():
	if plugin_override != null:
		return plugin_override
	if Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

func supported() -> bool:
	var p = plugin()
	return p != null and PluginHas.has(p, "recStart") and PluginHas.has(p, "recFrame") and PluginHas.has(p, "recStop")

func why_not() -> String:
	var p = plugin()
	if p == null:
		return "Recording needs the headset app. It is not available in the PC preview."
	return PluginHas.why_not(p, "recStart")

func _pick_target():
	var wm = main.windows if main else null
	if wm == null:
		return
	var f = wm.focus_id
	if f != "gallery" and wm.open.get(f, false):
		target = f
	elif not wm.open.get(target, false) or target == "gallery":
		target = "launcher"

# "" when recording began, else the reason
func start() -> String:
	if recording:
		return ""
	if not supported():
		return why_not()
	_pick_target()
	var img = Screenshot.grab(Capture.viewport_of(main, target))
	if img == null:
		return "There is nothing on screen to record yet."
	var s = min(1.0, min(float(MAX_W) / img.get_width(), float(MAX_H) / img.get_height()))
	_w = int(max(2, int(img.get_width() * s)) / 16) * 16
	_h = int(max(2, int(img.get_height() * s)) / 16) * 16
	_w = int(max(_w, 64))
	_h = int(max(_h, 64))
	var dir = Capture.video_dir()
	var d = Directory.new()
	if d.make_dir_recursive(dir) != OK and not d.dir_exists(dir):
		return "Could not create " + dir + " (storage permission?)."
	path = dir.plus_file(Screenshot.stamp("recording", "mp4"))
	_raw = OS.get_user_data_dir().plus_file("rec_frame.raw")
	var real_path = path if not path.begins_with("user://") else ProjectSettings.globalize_path(path)
	var err = str(plugin().call("recStart", real_path, _w, _h, FPS, BITRATE))
	if err != "":
		return "The headset's video encoder said: " + err
	recording = true
	elapsed = 0.0
	frames = 0
	_acc = 0.0
	_bad = 0
	last_error = ""
	set_process(true)
	emit_signal("changed")
	_write_frame(img)
	return ""

func _write_frame(img):
	var fit = Capture.fit(img, _w, _h)
	var f = File.new()
	if f.open(_raw, File.WRITE) != OK:
		_bad += 1
		last_error = "Could not write the frame file."
		return
	f.store_buffer(fit.get_data())
	f.close()
	var e = str(plugin().call("recFrame", _raw))
	if e != "":
		_bad += 1
		last_error = e
	else:
		frames += 1
		_bad = 0

func _process(d):
	if not recording:
		return
	elapsed += d
	_acc += d
	if elapsed >= MAX_SECONDS or _bad >= 5:
		stop()
		return
	if _acc < 1.0 / FPS:
		return
	_acc = 0.0
	_pick_target()
	var img = Screenshot.grab(Capture.viewport_of(main, target))
	if img != null:
		_write_frame(img)
	if int(elapsed) != int(elapsed - d):
		emit_signal("changed")

# Returns {"ok", "path", "error", "seconds"}
func stop() -> Dictionary:
	if not recording:
		return {"ok": false, "path": "", "error": "Not recording.", "seconds": 0}
	recording = false
	set_process(false)
	var r = str(plugin().call("recStop"))
	var secs = int(elapsed)
	var out = {"ok": true, "path": r, "error": "", "seconds": secs}
	if r.begins_with("ERR:"):
		out = {"ok": false, "path": "", "error": r.substr(4) + ((" (" + last_error + ")") if last_error != "" else ""), "seconds": secs}
	elif PluginHas.has(plugin(), "scanMedia"):
		plugin().call("scanMedia", r)
	var dd = Directory.new()
	if _raw != "" and dd.file_exists(_raw):
		dd.remove(_raw)
	emit_signal("changed")
	if main:
		if out["ok"]:
			main.notify("system", "Recording saved", path.get_file() + "  (" + str(secs) + " s)", "tab:gallery")
		else:
			main.notify("error", "Recording failed", out["error"], "")
	return out

func clock() -> String:
	var s = int(elapsed)
	return "%d:%02d" % [s / 60, s % 60]
