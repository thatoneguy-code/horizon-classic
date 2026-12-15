extends Node

# Stage YX.2: the Store's download manager. One download at a time (a second press on the same app does nothing; another
# app is told to wait). On the headset it hands the work to the native Java engine (Android's own HTTPS and certificate
# store, runs on its own thread); anywhere else it uses the GDScript engine (StoreDlHttp.gd). Both report the same fields:
#   state: connecting | downloading | retrying | verifying | done | failed | cancelled | none
#   bytes, total, speed (bytes/s), attempt, code, message, path, sha256, cached (an earlier verified file was reused), resumed

const Engine_ = preload("res://scripts/StoreDlHttp.gd")
signal changed(st)

var job_id = ""
var job = {"state": "none"}
var backend = "godot"
var force_godot = false          # test hook: use the GDScript engine even on a headset
var _eng = null
var _acc = 0.0
var _last_state = ""

static func plugin():
	if Engine.has_singleton("AppManagerPlugin"):
		var p = Engine.get_singleton("AppManagerPlugin")
		if p.has_method("dlStart"):
			return p
	return null

func is_native() -> bool:
	return plugin() != null and not force_godot

func is_active() -> bool:
	return str(job.get("state", "none")) in ["connecting", "downloading", "retrying", "verifying"]

func active_id() -> String:
	return job_id if is_active() else ""

# "started" | "running" (that app is already downloading) | "busy" (another app is) | "bad"
func start(id: String, url: String, dest: String, sha: String, size: int) -> String:
	if is_active():
		return "running" if id == job_id else "busy"
	if url == "" or dest == "":
		return "bad"
	job_id = id
	_last_state = ""
	job = {"state": "connecting", "bytes": 0, "total": 0, "speed": 0, "attempt": 1, "code": "", "message": "", "path": dest, "sha256": "", "cached": false, "resumed": false}
	if is_native():
		backend = "native"
		var r = str(plugin().call("dlStart", id, url, dest, sha, float(size)))
		if r != "started" and r != "running":
			job = {"state": "failed", "code": "bad_args", "message": "The downloader refused the request (" + r + ").", "path": dest, "bytes": 0, "total": 0}
			emit_signal("changed", job)
			return "bad"
	else:
		backend = "godot"
		_eng = Engine_.new()
		_eng.start(id, url, dest, sha, size)
		job = _eng.status()
	set_process(true)
	emit_signal("changed", job)
	return "started"

# Pause keeps the partly downloaded file so Resume continues; cancel (delete_partial) throws it away
func cancel(delete_partial: bool):
	if not is_active():
		return
	if backend == "native":
		plugin().call("dlCancel", job_id, delete_partial)
	elif _eng != null:
		_eng.cancel(delete_partial)

func partial_bytes(dest: String) -> int:
	if is_native():
		return int(plugin().call("dlPartial", dest))
	var f = File.new()
	if f.open(dest + ".part", File.READ) == OK:
		var n = int(f.get_len())
		f.close()
		return n
	return 0

func discard_partial(dest: String):
	var d = Directory.new()
	d.remove(dest + ".part")
	d.remove(dest + ".part.json")

func _ready():
	set_process(false)

func _process(delta):
	if backend == "godot":
		if _eng != null:
			_eng.tick()
			_publish(_eng.status())
			if _eng.finished:
				_eng = null
				set_process(false)
		return
	_acc += delta
	if _acc < 0.3:
		return
	_acc = 0.0
	var p = plugin()
	if p == null:
		return
	var r = JSON.parse(str(p.call("dlStatus", job_id)))
	if r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
		return
	_publish(r.result)
	if not is_active():
		set_process(false)

func _publish(st: Dictionary):
	job = st
	var key = str(st.get("state", "")) + "|" + str(int(st.get("bytes", 0)) / 262144)
	if key != _last_state:
		_last_state = key
		emit_signal("changed", job)

# test hook: blocks (while frames run) until the current job ends; for scripted tests only
func debug_summary() -> String:
	return JSON.print(job)
