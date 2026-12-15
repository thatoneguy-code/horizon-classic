extends Node

# Maintenance and recovery: safe mode, crash marker, backup / restore of OldUI-Go's own settings, resets,
# restart, performance numbers and a compatibility checker. Everything here acts on OldUI-Go's own files
# (user:// and /sdcard/OldUI-Go) - it never touches the Oculus system.

const Experimental = preload("res://scripts/Experimental.gd")
const SETTINGS = "user://settings.cfg"
const SESSION = "user://session.cfg"
const BACKUP_FILES = ["settings.cfg", "windows.cfg", "dock.cfg", "workspaces.cfg", "notifications.json"]
const RESET_FILES = ["windows.cfg", "workspaces.cfg", "dock.cfg"]
const CRASHES_FOR_SAFE_MODE = 3

var main = null
var compat = []          # last compatibility results: [label, "ok"|"warn"|"fail"|"info", detail]
var last_backup = ""

static func safe_mode() -> bool:
	var c = ConfigFile.new()
	c.load(SETTINGS)
	return bool(c.get_value("recovery", "safe_mode", false))

func setup(m):
	main = m
	name = "Recovery"
	_check_last_session()
	var t = Timer.new()
	t.wait_time = 4.0
	t.one_shot = true
	t.connect("timeout", self, "_startup_notices")
	add_child(t)
	t.start()

func _startup_notices():
	if main == null or main.notifications == null:
		return
	var c = ConfigFile.new()
	c.load(SESSION)
	var ver = main.settings_pages.launcher_version() if main.settings_pages else ""
	if ver != "" and str(c.get_value("s", "version", "")) != ver:
		main.notifications.post("update", "Horizon Classic updated", ver, "page:about")
		c.set_value("s", "version", ver)
		c.save(SESSION)
	if safe_mode():
		main.notifications.post("system", "Safe mode is on", "Saved window positions, transitions and 3D environments are off.", "page:recovery")
	if main.settings_pages:
		var st = main.settings_pages.get_storage()
		if typeof(st) == TYPE_DICTIONARY and st.has("total") and float(st["total"]) > 0.0:
			var free_gb = float(st["free"]) / 1073741824.0
			if free_gb < 1.0:
				main.notifications.post("storage", "Storage is almost full", "%.1f GB free. Uninstall apps you don't use." % free_gb, "page:storage")

func set_safe_mode(on: bool):
	var c = ConfigFile.new()
	c.load(SETTINGS)
	c.set_value("recovery", "safe_mode", on)
	c.save(SETTINGS)
	Experimental.reload()
	_log("Safe mode " + ("on" if on else "off"))

# ---- crash marker: running=true while the app is in front; cleared on a clean pause / quit ----
func _check_last_session():
	var c = ConfigFile.new()
	c.load(SESSION)
	var crashes = int(c.get_value("s", "crashes", 0))
	if bool(c.get_value("s", "running", false)):
		crashes += 1
		if main and main.notifications:
			main.notifications.post("error", "Horizon Classic didn't close cleanly last time",
				"If this keeps happening, Safe mode starts with the simplest settings.", "page:recovery")
		if crashes >= CRASHES_FOR_SAFE_MODE and not safe_mode():
			set_safe_mode(true)
			if main and main.notifications:
				main.notifications.post("system", "Safe mode turned on",
					"Horizon Classic closed badly %d times in a row. Turn Safe mode off in Recovery when you're ready." % crashes, "page:recovery")
	c.set_value("s", "crashes", crashes)
	c.set_value("s", "running", true)
	c.save(SESSION)

func _mark(running: bool, clean: bool = false):
	var c = ConfigFile.new()
	c.load(SESSION)
	c.set_value("s", "running", running)
	if clean:
		c.set_value("s", "crashes", 0)
	c.save(SESSION)

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST or what == MainLoop.NOTIFICATION_APP_PAUSED:
		_mark(false, true)
	elif what == MainLoop.NOTIFICATION_APP_RESUMED:
		_mark(true)

func _log(t: String):
	if main and main.pointer_hub:
		main.pointer_hub.log_event("SYS", t)

# ---- backup / restore ----
func backup_dir() -> String:
	return "/sdcard/OldUI-Go/backup" if OS.get_name() == "Android" else "user://backup"

func backup() -> Array:
	var d = Directory.new()
	var dir = backup_dir()
	if not d.dir_exists(dir):
		d.make_dir_recursive(dir)
	var n = 0
	for f in BACKUP_FILES:
		if d.file_exists("user://" + f) and d.copy("user://" + f, dir + "/" + f) == OK:
			n += 1
	last_backup = dir
	_log("Backup %d files -> %s" % [n, dir])
	return [n, dir]

func has_backup() -> bool:
	var d = Directory.new()
	for f in BACKUP_FILES:
		if d.file_exists(backup_dir() + "/" + f):
			return true
	return false

func restore() -> int:
	var d = Directory.new()
	var n = 0
	for f in BACKUP_FILES:
		if d.file_exists(backup_dir() + "/" + f) and d.copy(backup_dir() + "/" + f, "user://" + f) == OK:
			n += 1
	_log("Restore %d files" % n)
	return n

# ---- resets ----
func reset_interface():
	var d = Directory.new()
	for f in RESET_FILES:
		if d.file_exists("user://" + f):
			d.remove("user://" + f)
	var c = ConfigFile.new()
	c.load(SETTINGS)
	if c.has_section("ui"):
		c.erase_section("ui")
	c.save(SETTINGS)
	if main:
		main.set_ui_scale(1.0)
		if main.windows:
			main.windows.set_distance_scale(1.0)
			main.windows.set_layout("free")
			main.windows.reset_all()
	_log("Interface reset")

func reset_experimental():
	Experimental.reset_all()
	_log("Experimental reset")

func reset_everything():
	var d = Directory.new()
	for f in RESET_FILES + ["settings.cfg", "notifications.json", "session.cfg"]:
		if d.file_exists("user://" + f):
			d.remove("user://" + f)
	_log("Everything reset")

func restart():
	_mark(false)
	if main:
		main.get_tree().reload_current_scene()

# ---- numbers for the performance monitor ----
func perf_lines() -> Array:
	var mb = 1048576.0
	return [
		["Frames per second", str(Engine.get_frames_per_second())],
		["Draw calls this frame", str(int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME)))],
		["Memory (script and engine)", str(stepify(OS.get_static_memory_usage() / mb, 0.1)) + " MB"],
		["Video memory", str(stepify(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / mb, 0.1)) + " MB"],
		["Texture memory", str(stepify(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / mb, 0.1)) + " MB"],
		["Objects", str(int(Performance.get_monitor(Performance.OBJECT_COUNT)))],
		["Nodes", str(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))],
	]

# ---- compatibility checker: only reports what it really measured ----
func run_compat():
	compat = []
	var on_go = OS.get_name() == "Android"
	compat.append(["Platform", "ok" if on_go else "info", OS.get_name() + (" (Oculus Go expected)" if on_go else " - running on a PC, so headset checks are skipped")])
	compat.append(["Graphics driver", "ok" if OS.get_current_video_driver() == OS.VIDEO_DRIVER_GLES2 else "warn", "GLES2" if OS.get_current_video_driver() == OS.VIDEO_DRIVER_GLES2 else "GLES3"])
	compat.append(["VR mode", "ok" if (main and main.is_vr_active) else "info", "VR is running" if (main and main.is_vr_active) else "Not in VR (PC preview or interface not started)"])
	var plugin = Engine.has_singleton("AppManagerPlugin")
	compat.append(["Launcher plugin (apps, Wi-Fi, battery)", "ok" if plugin else ("fail" if on_go else "info"), "Loaded" if plugin else "Not loaded"])
	compat.append(["Window manager", "ok", "%d windows registered" % (main.windows.wins.size() if main and main.windows else 0)])
	var d = Directory.new()
	var wdir = "/sdcard/OldUI-Go" if on_go else "user://"
	if on_go and not d.dir_exists(wdir):
		d.make_dir_recursive(wdir)
	var f = File.new()
	var p = wdir.plus_file("write_test.tmp")
	var wrote = f.open(p, File.WRITE) == OK
	if wrote:
		f.store_string("ok")
		f.close()
		d.remove(p)
	compat.append(["Can write to " + wdir, "ok" if wrote else "warn", "Yes" if wrote else "No - logs and backups can't be saved there. Allow storage in the app settings."])
	var q = Directory.new()
	var readable = q.open("/sdcard") == OK if on_go else false
	compat.append(["Can read shared storage", "ok" if readable else ("warn" if on_go else "info"), "Yes" if readable else ("No - Files and Camera will only see the app's own folder" if on_go else "Not checked on PC")])
	var has_ca = File.new().file_exists("res://res/ca-bundle.crt")
	compat.append(["HTTPS certificate list (Browser, Store)", "ok" if has_ca else "warn", "Included in this build" if has_ca else "Missing from this build, so https:// sites may fail with a secure-connection error. In Project > Export > Resources add *.crt to 'Filters to export non-resource files', then re-export."])
	compat.append(["Web view (for the in-launcher browser)", _webview_status()[0], _webview_status()[1]])
	var pl = main.pointer_hub if main else null
	compat.append(["Controller", "ok" if (pl and pl.ctrl_active) else "info", "Controller is active" if (pl and pl.ctrl_active) else "Not active right now (gaze mode, or controller asleep)"])
	_log("Compatibility check run")

func _webview_status() -> Array:
	if OS.get_name() != "Android":
		return ["info", "Not checked on PC"]
	# the browser plugin knows which WebView the app really uses (and its Chromium version)
	if Engine.has_singleton("WebViewPlugin"):
		var br = load("res://scripts/WebViewBridge.gd").new()
		var e = br.engine_info()
		if e.empty():
			br.probe()
			return ["info", "Browser plugin is in this build. Looking up the WebView version: run this check again in a few seconds."]
		var cr = int(e.get("chrome", -1))
		var desc = str(e.get("package", "WebView")) + " " + str(e.get("version", "")) + (" (Chromium " + str(cr) + ")" if cr > 0 else "")
		if cr > 0 and cr < 80:
			return ["warn", desc + " - an old WebView: simple pages will work, many modern sites and video players won't. Not yet tested on a Go."]
		return ["ok", desc + " - found. Whether pages and video run inside Horizon Classic is only known after the browser test suite (Browser > menu) has run on this headset."]
	var out = []
	var code = OS.execute("pm", ["list", "packages"], true, out)
	if code != 0 or out.size() == 0:
		return ["warn", "Couldn't ask Android (needs adb: adb shell pm list packages | grep -i webview)"]
	var hits = []
	for l in str(out[0]).split("\n"):
		if l.to_lower().find("webview") != -1:
			hits.append(l.replace("package:", "").strip_edges())
	if hits.size() == 0:
		return ["fail", "No WebView package found - an in-launcher browser isn't possible"]
	return ["ok", PoolStringArray(hits).join(", ") + " (found), but the browser plugin isn't in this build"]