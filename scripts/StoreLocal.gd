extends "res://scripts/StoreBundled.gd"

# Store apps that are too big to travel inside OldUI-Go (catalog field "local_apk": true). The APK is a file the person
# already has: OldUI-Go looks for it in /sdcard/OldUI-Go/store, /sdcard/Download and /sdcard, checks its SHA-256 in small
# steps (so the screen keeps moving), and has Android read its real package and minimum Android version.
# The file is never copied, changed or deleted. Installing goes through Android's own installer like every other app.

const READ = 2097152          # bytes hashed per tick
var _ctx = null
var _path = ""

func _init():
	owns_file = false

static func is_local(a) -> bool:
	return bool(a.get("local_apk", false))

static func names_for(a) -> Array:
	var n = [str(a["id"]) + ".apk"]
	for x in a.get("file_names", []):
		n.append(str(x))
	return n

static func find(a, user_dir: String) -> String:
	var f = File.new()
	for d in [user_dir, "/sdcard/Download", "/sdcard"]:
		for n in names_for(a):
			if f.file_exists(d + "/" + n):
				return d + "/" + n
	return ""

func start(st, a):
	store = st
	st._dl_id = str(a["id"])
	st._dl_path = ""
	st._dl_state = "downloading"
	st._dl_msg = ""
	progress = 0.0
	_path = find(a, st.user_dir())
	if _path == "":
		_fail("The APK isn't on this headset yet. Put " + str(names_for(a)[0]) + " in " + st.user_dir() + " (or in Download), then tap again.")
		return
	_file = File.new()
	if _file.open(_path, File.READ) != OK:
		_fail("Couldn't read " + _path + ". Allow storage access, then try again.")
		return
	_total = int(_file.get_len())
	_off = 0
	_ctx = HashingContext.new()
	_ctx.start(HashingContext.HASH_SHA256)
	_timer = Timer.new()
	_timer.wait_time = 0.03
	_timer.connect("timeout", self, "_tick", [a])
	st._h.main.add_child(_timer)
	_timer.start()

func _tick(a):
	if _file == null or _ctx == null:
		_stop()
		return
	var n = int(min(READ, _total - _off))
	if n > 0:
		_ctx.update(_file.get_buffer(n))
		_off += n
	progress = float(_off) / float(max(_total, 1))
	if _off >= _total:
		_file.close()
		_stop()
		store._dl_path = _path
		var hex = _ctx.finish().hex_encode()
		_ctx = null
		_finish(a, hex)

func cancel():
	_ctx = null
	.cancel()

func text() -> String:
	return "Checking your file: %.0f of %.0f MB (%d%%)" % [_off / 1048576.0, _total / 1048576.0, int(progress * 100.0)]
