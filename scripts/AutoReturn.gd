extends Reference

# Stage YX.3: OldUI-Go's side of "start when the headset starts" and "come back when an app closes".
# The real work happens in Java (AutoReturn.java, ReturnWatchService.java), because Godot stops running while another app is in
# front. This script keeps the options in settings.cfg, hands them to the Java side, and reads the status back for Settings.
# On a PC there is no Java side: the options are still saved (and sent when the file runs on the headset) and the page says so.

const CFG = "user://settings.cfg"
const SECTION = "autoreturn"
const DELAYS = [3, 5, 10, 20, 30]
const DEFAULT_PKG = "aaa.oculusgodotlauncher.app"
const FakeS = preload("res://scripts/AutoReturnFake.gd")

var startup = true
var auto_return = true
var delay = 5
var _fake = null          # tests only: a stand-in for the Java plugin

func load_options():
	var cfg = ConfigFile.new()
	cfg.load(CFG)
	startup = bool(cfg.get_value(SECTION, "startup", true))
	auto_return = bool(cfg.get_value(SECTION, "return", true))
	delay = int(cfg.get_value(SECTION, "delay", 5))
	if not (delay in DELAYS):
		delay = 5

func save_options():
	var cfg = ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value(SECTION, "startup", startup)
	cfg.set_value(SECTION, "return", auto_return)
	cfg.set_value(SECTION, "delay", delay)
	cfg.save(CFG)

func use_fake(f):
	_fake = f

func plugin():
	if _fake != null:
		return _fake
	if OS.get_name() == "Android" and Engine.has_singleton("AppManagerPlugin"):
		return Engine.get_singleton("AppManagerPlugin")
	return null

func available() -> bool:
	return plugin() != null

# called once at startup and after every change
func sync():
	var p = plugin()
	if p != null:
		p.call("setAutoOptions", startup, auto_return, delay)

func set_startup(on: bool):
	startup = on
	save_options()
	sync()

func set_return(on: bool):
	auto_return = on
	save_options()
	sync()

func set_delay(sec: int):
	delay = sec
	save_options()
	sync()

# status read back from Java: usageAccess, startup, autoReturn, delay, lastBootMs, bootCount, lastReturnMs, returns, sdk, package
func status() -> Dictionary:
	var p = plugin()
	if p == null:
		return {}
	var r = JSON.parse(str(p.call("getAutoStatus")))
	if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
		return r.result
	return {}

func package_name() -> String:
	var st = status()
	return str(st.get("package", DEFAULT_PKG))

# the exact line to run on a PC when the headset won't allow Usage access by itself
func adb_command() -> String:
	return "adb shell appops set " + package_name() + " GET_USAGE_STATS allow"

# Grants Usage access as far as this headset allows. Returns a sentence for the person.
func allow_usage_access() -> String:
	var p = plugin()
	if p == null:
		return "This only works on the headset."
	if str(p.call("grantUsageAccess")) == "ok":
		return "Usage access is allowed."
	if str(p.call("openUsageAccessSettings")) == "ok":
		return "Opened the Usage access screen. Turn on Horizon Classic there, then come back."
	return "This headset can't allow it from here. Run the command below on your PC instead."

func test_return(sec: int = 8) -> String:
	var p = plugin()
	if p == null:
		return "This only works on the headset."
	p.call("testReturn", sec)
	return "In " + str(sec) + " seconds Horizon Classic will jump to the front. Open another app now to see it."

func log_text() -> String:
	var p = plugin()
	return "" if p == null else str(p.call("getReturnLog"))

func clear_log():
	var p = plugin()
	if p != null:
		p.call("clearReturnLog")

# "Dec 13, 01:22" from epoch milliseconds, in the headset's own time zone
func when(ms: int) -> String:
	if ms <= 0:
		return ""
	var bias = int(OS.get_time_zone_info().get("bias", 0))
	var d = OS.get_datetime_from_unix_time(ms / 1000 + bias * 60)
	var mon = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][int(d["month"]) - 1]
	return "%s %d, %02d:%02d" % [mon, int(d["day"]), int(d["hour"]), int(d["minute"])]
