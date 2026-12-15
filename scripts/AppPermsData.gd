extends Reference
# What each installed app asks for and has been allowed: Location, Microphone, Storage (plus the other Android groups
# for the per-app panel). Read through AppManagerPlugin on the headset. On the PC there is no Android, so the rig gets
# a small in-memory stand-in that behaves the same way (the Settings page says so).

const SHOWN = ["LOCATION", "MICROPHONE", "STORAGE"]
const NAMES = {"LOCATION": "Location", "MICROPHONE": "Microphone", "STORAGE": "Storage", "CAMERA": "Camera",
	"CONTACTS": "Contacts", "CALENDAR": "Calendar", "PHONE": "Phone", "SENSORS": "Body sensors", "SMS": "SMS"}
const ORDER = ["LOCATION", "MICROPHONE", "STORAGE", "CAMERA", "CONTACTS", "CALENDAR", "PHONE", "SENSORS", "SMS"]
const WHAT = {"LOCATION": "Let apps see where this headset is", "MICROPHONE": "Let apps record sound from the microphone",
	"STORAGE": "Let apps read and write your photos, videos and files"}

var plugin = null
var data = {}        # package -> {GROUP: 0|1|2}
var mock = false

func _init(p):
	plugin = p
	mock = p == null
	refresh()

func refresh():
	if plugin == null:
		return
	var r = JSON.parse(str(plugin.getAppPermissionsJson()))
	if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
		data = r.result

# 0 = not asked, 1 = asked but off, 2 = allowed
func state(pkg: String, group: String) -> int:
	if mock and not data.has(pkg):
		data[pkg] = _fake(pkg)
	var d = data.get(pkg, null)
	if typeof(d) != TYPE_DICTIONARY:
		return 0
	return int(d.get(group, 0))

func _fake(pkg: String) -> Dictionary:
	var h = abs(pkg.hash())
	return {"LOCATION": 2 if h % 3 == 0 else (1 if h % 3 == 1 else 0), "MICROPHONE": 2 if h % 2 == 0 else 1,
		"STORAGE": 2 if h % 5 != 0 else 0, "CAMERA": 0, "CONTACTS": 0, "CALENDAR": 0, "PHONE": 0, "SENSORS": 0, "SMS": 0}

func asked(pkg: String, group: String) -> bool:
	return state(pkg, group) > 0

func allowed(pkg: String, group: String) -> bool:
	return state(pkg, group) == 2

# "N of M apps allowed" for one group over a list of packages
func summary(group: String, pkgs: Array) -> String:
	var m = 0
	var n = 0
	for p in pkgs:
		var s = state(p, group)
		if s > 0:
			m += 1
			if s == 2:
				n += 1
	return "%d of %d apps allowed" % [n, m]

func asking(group: String, pkgs: Array) -> Array:
	var out = []
	for p in pkgs:
		if state(p, group) > 0:
			out.append(p)
	return out

# Tries to change one group. Returns "ok", "no_adb" (needs the local adbd, see the notes), "not_asked" or "failed".
func set_allowed(pkg: String, group: String, on: bool) -> String:
	if mock:
		if state(pkg, group) == 0:
			return "not_asked"
		data[pkg][group] = 2 if on else 1
		return "ok"
	var r = str(plugin.setAppPermission(pkg, group, on))
	refresh()
	return r

static func explain(code: String) -> String:
	match code:
		"no_adb":
			return "Android only lets the system shell change app permissions, and Horizon Classic reaches it through the headset's local adb port (the same one silent uninstall uses). That port isn't open here. Use Android's App info screen instead."
		"not_asked":
			return "This app doesn't ask for that permission."
		_:
			return "Android refused the change (apps built for old Android versions can have fixed permissions). Use Android's App info screen instead."
