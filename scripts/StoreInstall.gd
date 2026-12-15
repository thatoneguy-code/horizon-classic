extends Reference

# Stage YX: installs an APK the honest way. First asks Android what it would say (CPU, Android version, storage, a copy
# already installed with another signing key, a newer version already there ...) and shows the real reason when something
# blocks it. Then hands the file to Android's PackageInstaller; Android's own confirmation screen still opens and the person
# must accept it. The result (installed, or Android's own failure text) comes back and is shown on the page.
# Nothing is installed silently and the original file is never changed.

var store = null              # StoreActions
var path = ""
var pkg = ""
var _timer = null
var _phase = ""          # check, install
var problems = []        # last pre-check problems: [{code, blocking, text}]

const PluginHas = preload("res://scripts/PluginHas.gd")

static func plugin():
	if Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

# Which of the install-permission methods the running app really has (the Java half of the app can be older than the scripts).
static func methods_seen() -> String:
	var p = plugin()
	if p == null:
		return "no AppManagerPlugin at all"
	var have = []
	var miss = []
	for m in ["installApkSession", "preflightApk", "canInstallUnknownApps", "allowUnknownSources", "openInstallPermissionSettings", "installPermissionInfo"]:
		if PluginHas.has(p, m):
			have.append(m)
		else:
			miss.append(m)
	return "has: " + PoolStringArray(have).join(", ") + "; missing: " + (PoolStringArray(miss).join(", ") if miss.size() > 0 else "none")

static func supported() -> bool:
	var p = plugin()
	return p != null and p.has_method("installApkSession") and p.has_method("preflightApk")

func begin(st, apk_path: String, package: String):
	store = st
	path = apk_path
	pkg = package
	problems = []
	var p = plugin()
	var r = str(p.call("preflightApk", path))
	if r != "started" and r != "running":
		_fail("Couldn't check the file (" + r + ").", "", "")
		return
	_phase = "check"
	store._dl_state = "checking"
	store._dl_msg = "Asking Android if this headset can take the file..."
	_start_timer()
	_show()

func _start_timer():
	_stop_timer()
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.connect("timeout", self, "_tick")
	store._h.main.add_child(_timer)
	_timer.start()

func _stop_timer():
	if _timer and is_instance_valid(_timer):
		_timer.stop()
		_timer.queue_free()
	_timer = null

func _show():
	store.changed()

# Shown when Android blocks installs from this app. On the user's Oculus Go (Android 7.1.1) the PC command below fixed it and
# the Store then installed; no way to do it from inside the headset was found (the in-app attempts never worked there).
const UNKNOWN_HELP = "Android is blocking installs from Horizon Classic. This is a one-time setting that has to be switched on from a PC:\n1. Turn on Developer Mode in the Oculus/Meta phone app (headset settings > More Settings > Developer Mode).\n2. Plug the headset into your PC with USB and accept the \"Allow USB debugging\" prompt.\n3. In a terminal with adb, run:  adb shell settings put secure install_non_market_apps 1\n4. Come back here and tap Try again."

func _fail(msg: String, detail: String, code: String):
	_stop_timer()
	store._dl_state = "install_failed"
	if code == "unknown_sources" or code == "blocked":
		msg = UNKNOWN_HELP
		detail = ""
	store._dl_msg = msg + ("\nAndroid says: " + detail if detail != "" else "")
	store._dl_code = code
	_show()

func _tick():
	var p = plugin()
	if p == null:
		_stop_timer()
		return
	if _phase == "check":
		var raw = str(p.call("preflightResult"))
		if raw == "":
			return
		var res = JSON.parse(raw)
		if res.error != OK or typeof(res.result) != TYPE_DICTIONARY:
			_fail("The pre-check gave an unreadable answer. Try again.", "", "")
			return
		problems = res.result.get("problems", [])
		var blocking = []
		for x in problems:
			if bool(x.get("blocking", false)):
				blocking.append(x)
		if not blocking.empty():
			var lines = []
			for x in blocking:
				lines.append(str(x["text"]))
			_fail(PoolStringArray(lines).join("\n"), "", str(blocking[0].get("code", "")))
			return
		var started = str(p.call("installApkSession", path))
		if started != "started":
			_fail("Couldn't hand the file to Android (" + started + ").", "", "")
			return
		_phase = "install"
		store._dl_state = "installing"
		store._dl_msg = "Handing the file to Android..."
		_show()
		return
	var st = JSON.parse(str(p.call("installStatus")))
	if st.error != OK or typeof(st.result) != TYPE_DICTIONARY:
		return
	var s = st.result
	var state = str(s.get("state", ""))
	if state == "copying":
		var tot = max(float(s.get("total", 1)), 1.0)
		store._dl_msg = "Giving Android the file: %d%%" % int(100.0 * float(s.get("copied", 0)) / tot)
		_update_row()
	elif state == "confirm":
		if store._dl_msg != str(s.get("message", "")):
			store._dl_msg = str(s.get("message", ""))
			_show()
	elif state == "success":
		_stop_timer()
		store.recheck()
	elif state == "failed":
		var blocked = int(s.get("code", 0)) == 2
		var msg = str(s.get("message", ""))
		_fail(msg, str(s.get("detail", "")), "blocked" if blocked else "android")

func _update_row():
	store.update_install_text()

func cancel():
	_stop_timer()
