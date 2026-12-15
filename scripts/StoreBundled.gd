extends Reference

# Store apps that travel inside OldUI-Go (res://store_apps/<id>.res, see tools/bundle_app.gd).
# "Download" here is a copy out of the app into /sdcard/OldUI-Go/store/<id>.apk with progress, then a SHA-256 check
# (and, on the headset, a look at the APK's real package name). "Install" opens Android's own installer screen:
# the person confirms there. Nothing is installed silently.

const CHUNK = 786432          # bytes written per tick
var store = null              # the StoreActions that owns the _dl_* state (Stage YX.2: the Store is its own window now)
var _res = null
var _file = null
var _off = 0
var _total = 0
var _timer = null
var progress = 0.0            # 0..1 while copying

static func is_bundled(a) -> bool:
	return str(a.get("bundled", "")) != ""

static func available(a) -> bool:
	return is_bundled(a) and ResourceLoader.exists(str(a["bundled"]))

func start(st, a):
	store = st
	var d = Directory.new()
	d.make_dir_recursive(st.user_dir())
	st._dl_id = str(a["id"])
	st._dl_path = st._target_path(a)
	st._dl_state = "downloading"
	st._dl_msg = ""
	progress = 0.0
	if not available(a):
		_fail("This build doesn't contain the package for " + str(a["name"]) + ". Use the developer's page instead.")
		return
	_res = load(str(a["bundled"]))
	if _res == null or not ("bytes" in _res) or _res.bytes.size() == 0:
		_fail("The bundled package couldn't be read.")
		return
	_total = _res.bytes.size()
	_off = 0
	_file = File.new()
	if _file.open(st._dl_path, File.WRITE) != OK:
		_res = null
		_fail("Couldn't write to " + st.user_dir() + ". Allow storage access (Settings > Storage), then try again.")
		return
	_timer = Timer.new()
	_timer.wait_time = 0.04
	_timer.connect("timeout", self, "_tick", [a])
	st._h.main.add_child(_timer)
	_timer.start()

func _tick(a):
	if _file == null or _res == null:
		_stop()
		return
	var n = int(min(CHUNK, _total - _off))
	_file.store_buffer(_res.bytes.subarray(_off, _off + n - 1))
	_off += n
	progress = float(_off) / float(max(_total, 1))
	if _off >= _total:
		_file.close()
		_stop()
		_finish(a)

func _stop():
	if _timer and is_instance_valid(_timer):
		_timer.stop()
		_timer.queue_free()
	_timer = null
	_res = null

func cancel():
	if _file != null and _file.is_open():
		_file.close()
	_file = null
	_stop()

func text() -> String:
	return "%.1f of %.1f MB (%d%%)" % [_off / 1048576.0, _total / 1048576.0, int(progress * 100.0)]

func _fail(msg: String):
	store._stop_progress()
	store._dl_state = "failed"
	store._dl_msg = msg
	_refresh()

var owns_file = true         # false for a file that belongs to the person (StoreLocal): never deleted

func _finish(a, got_hash: String = ""):
	var st = store
	st._stop_progress()
	var path = st._dl_path
	var want = str(a.get("sha256", "")).to_lower()
	var f = File.new()
	var got = got_hash
	if got == "":
		got = f.get_sha256(path) if f.file_exists(path) else ""
	if want != "" and got != want:
		if owns_file:
			Directory.new().remove(path)
		st._dl_state = "bad_hash"
		_refresh()
		return
	# on the headset: the file must really be the app the catalog says it is
	var info = apk_info(path)
	var pkg = str(a.get("package", ""))
	if not info.empty() and pkg != "" and str(info.get("package", "")) != pkg:
		if owns_file:
			Directory.new().remove(path)
		st._dl_state = "failed"
		st._dl_msg = "The package inside is " + str(info.get("package", "?")) + ", not " + pkg + ". " + ("It was deleted." if owns_file else "Your file was left alone.")
		_refresh()
		return
	st._dl_state = "too_new" if too_new(a, info) else "ready"
	st._dl_msg = ""
	if not info.empty():
		st._dl_msg = "Package " + str(info.get("package", "")) + ", version " + str(info.get("versionName", "")) + ", needs Android API " + str(info.get("minSdk", "?")) + " or newer."
	_refresh()

# Android API level of this headset (the Go is 25); 25 when not on a headset, so the PC shows what the Go would do
static func device_sdk() -> int:
	if Engine.has_singleton("AppManagerPlugin"):
		var v = int(Engine.get_singleton("AppManagerPlugin").call("getDeviceSdk"))
		if v > 0:
			return v
	return 25

# the app needs a newer Android than this headset has (from the real APK when read, else from the catalog entry)
static func too_new(a, info: Dictionary = {}) -> bool:
	var need = int(info.get("minSdk", a.get("min_sdk", 0)))
	return need > device_sdk()

# {package, versionName, versionCode, label, minSdk, targetSdk} read from the APK by Android, or {} when not on the headset
static func apk_info(path: String) -> Dictionary:
	if not Engine.has_singleton("AppManagerPlugin"):
		return {}
	var raw = str(Engine.get_singleton("AppManagerPlugin").call("getApkInfo", path))
	if raw == "":
		return {}
	var r = JSON.parse(raw)
	if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
		return r.result
	return {}

func _refresh():
	if store == null:
		return
	if store._dl_state != "downloading":
		store._bundle = null
	store.changed()

# Opens Android's installer. Returns a message for the page.
static func install(path: String) -> Array:
	if not Engine.has_singleton("AppManagerPlugin"):
		return ["failed", "Installing only works on the headset. The file is at " + path + "."]
	var res = str(Engine.get_singleton("AppManagerPlugin").call("installViaSystem", path))
	match res:
		"ok":
			return ["installing", "Android's installer is open. Confirm there. When you come back, the app shows as Installed."]
		"missing":
			return ["failed", "The saved file is gone. Download it again."]
		"no_app":
			return ["failed", "This headset has no package installer. Install " + path.get_file() + " from Files instead."]
		_:
			return ["failed", "Couldn't open the installer (" + res + "). The file is still at " + path + "."]

static func launch(main, package: String) -> bool:
	if main == null or package == "":
		return false
	if Engine.has_singleton("AppManagerPlugin"):
		Engine.get_singleton("AppManagerPlugin").call("launchApp", package)
		return true
	return false
