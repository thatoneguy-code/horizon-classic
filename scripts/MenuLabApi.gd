extends Reference

# Stage YZ.5: OldUI-Go's side of the Menu Lab and the session menu. The work happens in Java (MenuLabService, AppLaunch), in its own
# process, because Godot is paused while another app is in front. This file only calls it and reads answers back.
# On a PC there is no Java side; tests attach a stand-in with use_fake().

const PluginHas = preload("res://scripts/PluginHas.gd")

var _fake = null

func use_fake(f):
	_fake = f

func plugin():
	if _fake != null:
		return _fake
	if OS.get_name() == "Android" and Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

func available() -> bool:
	var p = plugin()
	return PluginHas.has(p, "menuLabStatus")

func why_not() -> String:
	return PluginHas.why_not(plugin(), "menuLabStatus")

func _json(raw) -> Dictionary:
	if raw == null:
		return {}
	var r = JSON.parse(str(raw))
	if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
		return r.result
	return {}

func status() -> Dictionary:
	var p = plugin()
	return {} if p == null else _json(p.call("menuLabStatus"))

func start(minutes: int):
	var p = plugin()
	if p != null:
		p.call("menuLabStart", minutes)

func stop():
	var p = plugin()
	if p != null:
		p.call("menuLabStop")

func log_text(lines: int = 30) -> String:
	var p = plugin()
	return "" if p == null else str(p.call("menuLabLog", lines))

func clear_log():
	var p = plugin()
	if p != null:
		p.call("menuLabClear")

func note(text: String):
	var p = plugin()
	if p != null:
		p.call("menuLabNote", text)

func set_opt(key: String, value):
	var p = plugin()
	if p != null:
		p.call("menuLabSet", key, str(value))

func opt(key: String, def: String = "") -> String:
	var p = plugin()
	return def if p == null else str(p.call("menuLabGet", key, def))

func flag(key: String, def: bool = false) -> bool:
	return opt(key, "1" if def else "0") == "1"

func test(name: String, pkg: String, sec: int, variant: int):
	var p = plugin()
	if p != null:
		p.call("menuLabTest", name, pkg, sec, variant)

func pending() -> Dictionary:
	var p = plugin()
	return {} if p == null else _json(p.call("menuLabPending"))

func clear_pending():
	var p = plugin()
	if p != null:
		p.call("menuLabClearPending")

func bridge_probe() -> String:
	var p = plugin()
	return "no plugin" if p == null else str(p.call("menuLabBridgeProbe"))

func bridge_stop(pkg: String) -> String:
	var p = plugin()
	return "no plugin" if p == null else str(p.call("menuLabBridgeStop", pkg))

# --- the actions behind the session menu ---
func resume(pkg: String) -> String:
	var p = plugin()
	return "no plugin" if p == null else str(p.call("menuResume", pkg))

func quit(pkg: String) -> String:
	var p = plugin()
	return "no plugin" if p == null else str(p.call("menuQuit", pkg))

func restart(pkg: String) -> String:
	var p = plugin()
	return "no plugin" if p == null else str(p.call("menuRestart", pkg))

func details(pkg: String) -> Dictionary:
	var p = plugin()
	return {} if p == null else _json(p.call("getAppDetailsJson", pkg))

func open_android_info(pkg: String):
	var p = plugin()
	if p != null:
		p.call("launchAppInfo", pkg)

# "Dec 13, 01:22:05" style time is not needed here; the log lines carry their own clock
func when_text(ms: int) -> String:
	return "" if ms <= 0 else str(ms)
