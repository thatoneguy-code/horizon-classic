extends Reference
# OldUI-Go's own app lock: the apps you lock ask for a 4-digit PIN before this launcher opens them.
# It guards launching from the Library, dock and search. It can't stop another launcher or adb from starting the app.
# Stored in user://settings.cfg [locks]: apps (package list), salt, hash. The PIN itself is never stored.

const FILE = "user://settings.cfg"
const MAX_TRIES = 5
const LOCKOUT_MS = 30000

var apps = []
var _salt = ""
var _hash = ""
var _fails = 0
var _blocked_until = 0

func _init():
	load_from_disk()

func load_from_disk():
	var cfg = ConfigFile.new()
	cfg.load(FILE)
	var a = cfg.get_value("locks", "apps", [])
	apps = []
	if typeof(a) == TYPE_ARRAY:
		for p in a:
			if typeof(p) == TYPE_STRING:
				apps.append(p)
	_salt = str(cfg.get_value("locks", "salt", ""))
	_hash = str(cfg.get_value("locks", "hash", ""))

func _save():
	var cfg = ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("locks", "apps", apps)
	cfg.set_value("locks", "salt", _salt)
	cfg.set_value("locks", "hash", _hash)
	cfg.save(FILE)

func has_pin() -> bool:
	return _hash != ""

func is_locked(pkg: String) -> bool:
	return pkg in apps

func count() -> int:
	return apps.size()

func _digest(pin: String) -> String:
	return (_salt + ":" + pin).sha256_text()

func set_pin(pin: String):
	_salt = str(OS.get_unix_time()) + str(OS.get_ticks_usec())
	_hash = _digest(pin)
	_fails = 0
	_save()

# "ok", "wrong" or "blocked" (too many wrong tries, wait for blocked_seconds())
func check_pin(pin: String) -> String:
	if blocked_seconds() > 0:
		return "blocked"
	if _hash != "" and _digest(pin) == _hash:
		_fails = 0
		return "ok"
	_fails += 1
	if _fails >= MAX_TRIES:
		_fails = 0
		_blocked_until = OS.get_ticks_msec() + LOCKOUT_MS
		return "blocked"
	return "wrong"

func blocked_seconds() -> int:
	var left = _blocked_until - OS.get_ticks_msec()
	return int(ceil(left / 1000.0)) if left > 0 else 0

func set_locked(pkg: String, on: bool):
	if on and not pkg in apps:
		apps.append(pkg)
	elif not on and pkg in apps:
		apps.erase(pkg)
	else:
		return
	if apps.empty():
		_salt = ""
		_hash = ""     # no locks left: the next lock asks for a fresh PIN
	_save()

func set_many(pkgs: Array, on: bool):
	for p in pkgs:
		if on and not p in apps:
			apps.append(p)
		elif not on and p in apps:
			apps.erase(p)
	if apps.empty():
		_salt = ""
		_hash = ""
	_save()
