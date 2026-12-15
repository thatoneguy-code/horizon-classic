extends Reference

# Experimental features registry.
#
# Two groups, kept apart on purpose:
#   META      - features that exist in Meta's own Experimental page (names taken from reference screenshots).
#               Only "Display theme" works on Oculus Go; the rest are listed as unavailable, not faked.
#   OLDUI     - OldUI-Go additions. Every one of these changes real behaviour and is saved.
#
# State is stored in user://settings.cfg under [experimental].

const PATH = "user://settings.cfg"

# id, title, description, default
const OLDUI = [
	["recents", "Recent apps in dock", "Show your last used apps on the right of the dock", true],
	["clock24", "24-hour clock", "Show the dock clock as 13:05 instead of 1:05 PM", false],
	["battery_percent", "Battery percentage in dock", "Show the battery level number next to the battery icon", true],
	["hover_sounds", "Hover sounds", "Play a soft tick when you point at a button", true],
	["transitions", "Smooth transitions", "Panels ease in when they open instead of appearing at once", true],
	["keep_windows", "Keep windows open", "Launcher, Files and Camera stay open side by side (up to 3) until you close or minimise them", true],
	["remember_windows", "Remember window positions", "Keep where you put the dock and windows after you restart", true],
	["snap", "Window snapping", "Windows click into the centre, left and right positions when you drop them close", true],
	["reverse_push", "Reverse window push and pull", "While you hold a window's bar, swiping your thumb back toward you makes the window bigger (and further away) and swiping forward makes it smaller. Turn OFF for the opposite", true],
	["lock_windows", "Lock windows in place", "Hides the move and resize handles so a window can't be dragged by accident", false],
	["follow_head", "Follow-head windows", "When you turn far away from your windows they swing round to face you again", false],
	["dock_autohide", "Auto-hide dock", "The dock hides until you look down at it", false],
	["back_dock", "Back button opens / closes the dock", "Pressing the controller Back button hides the dock, and again brings it back (like the Meta button on the Quest). Off: Back does what Android does, which closes the launcher", true],
	["clock_seconds", "Clock seconds", "Show seconds on the dock clock", false],
	["clock_date", "Date on the clock", "Show the day and date beside the clock", false],
	["ui_msaa", "Sharper UI edges (2x MSAA)", "Anti-aliases the 2D window surfaces. Off by default: it changed nothing in PC screenshots and costs GPU time on the Go", false],
	["debug_console", "Debug key console", "A hidden panel behind you that logs controller buttons every frame. Leave off unless you are debugging the controllers", false],
	["webview", "Real web browser (WebView)", "The Browser window runs real web pages through Android's WebView: JavaScript, modern HTML and CSS, video, audio. Needs the browser plugin in the build; the reader (text and links only) stays as the fallback. Off = reader only", true],
	["perf_mode", "Performance mode", "Turns off anti-aliasing on the menus and the window open animation. The speed-up has not been measured on the Go yet", false],
]

# Number / choice settings (stored in [experimental_vals]): id -> default
const VALS = {"anim_speed": 1.0, "window_alpha": 100, "lib_cols": 0, "dock_height": 0, "ui_style": 47}

# Meta Experimental rows seen in the Quest reference that the Oculus Go cannot do.
const META_UNAVAILABLE = [
	["Say \"Hey Facebook\"", "Needs Meta's voice service"],
	["Display brightness compensation", "Needs the Quest display"],
	["Advanced camera settings", "The Oculus Go has no cameras"],
	["Room setup", "The Oculus Go has no room setup (3DoF)"],
]

static func _cfg() -> ConfigFile:
	var c = ConfigFile.new()
	c.load(PATH)
	return c

static func default_for(id: String) -> bool:
	for f in OLDUI:
		if f[0] == id:
			return f[3]
	return false

# cached so per-frame / per-hover checks never touch the disk
const CACHE = {"loaded": false, "v": {}, "safe": false, "vals": {}}

static func _load():
	var c = _cfg()
	for f in OLDUI:
		CACHE["v"][f[0]] = bool(c.get_value("experimental", f[0], f[3]))
	CACHE["safe"] = bool(c.get_value("recovery", "safe_mode", false))
	for k in VALS:
		CACHE["vals"][k] = c.get_value("experimental_vals", k, VALS[k])
	CACHE["loaded"] = true

# Safe mode switches off the things that most often cause trouble
const SAFE_OFF = ["transitions", "remember_windows", "hover_sounds", "webview"]

static func reload():
	CACHE["loaded"] = false

static func get_val(id: String):
	if not CACHE["loaded"]:
		_load()
	return CACHE["vals"].get(id, VALS.get(id, 0))

static func set_val(id: String, v):
	if not CACHE["loaded"]:
		_load()
	CACHE["vals"][id] = v
	var c = _cfg()
	c.set_value("experimental_vals", id, v)
	c.save(PATH)

static func reset_all():
	var c = _cfg()
	if c.has_section("experimental"):
		c.erase_section("experimental")
	if c.has_section("experimental_vals"):
		c.erase_section("experimental_vals")
	c.save(PATH)
	CACHE["loaded"] = false

static func is_on(id: String) -> bool:
	if not CACHE["loaded"]:
		_load()
	if id in SAFE_OFF and CACHE["safe"]:
		return false
	if id == "transitions" and bool(CACHE["v"].get("perf_mode", false)):
		return false
	return bool(CACHE["v"].get(id, default_for(id)))

static func set_on(id: String, on: bool):
	if not CACHE["loaded"]:
		_load()
	CACHE["v"][id] = on
	var c = _cfg()
	c.set_value("experimental", id, on)
	c.save(PATH)
