extends Reference

# Settings > System > Startup and Return (Stage YX.3).
# Two options that make OldUI-Go behave like the Quest's own home: it opens when the headset starts, and it comes back when an
# app you opened from it is closed. Both are carried out by Android-side code (see AutoReturn.java), because Godot is paused
# while another app is in front. On a PC the options are saved but nothing can happen, and the page says so.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Cats = preload("res://scripts/SettingsCats.gd")
const AutoReturnS = preload("res://scripts/AutoReturn.gd")

const PAGES = ["startup"]
var AR = AutoReturnS.new()
var _h = null
var _msg = ""

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, id: String):
	_h = h
	AR.load_options()
	page_startup(h)

func _rebuild():
	if _h and is_instance_valid(_h):
		_h.show_page("startup")

func page_startup(h):
	var st = AR.status()
	var live = AR.available()
	if not live:
		h._note("You are not on the headset, so nothing here can run. The options are saved and take effect when this build runs on an Oculus Go.", Color(0.95, 0.75, 0.35, 1))

	h.col.add_child(UIKit.section("When the headset starts"))
	h.col.add_child(h.SYS.switch_row(h, "Open Horizon Classic when the headset starts", "Skip the Oculus home after the headset boots", AR.startup, self, "_on_startup"))
	h.col.add_child(UIKit.row("Last startup signal", _boot_text(st, live), false))
	h._note("When the headset boots, Horizon Classic opens and tries up to three times, because the Oculus home can start after it. Android only tells an app about a restart after the app has been opened by hand once since it was installed or updated, so after installing a new build, open Horizon Classic once yourself.")

	h.col.add_child(UIKit.section("When an app closes"))
	h.col.add_child(h.SYS.switch_row(h, "Return to Horizon Classic when an app closes", "Come back after you leave an app opened from here", AR.auto_return, self, "_on_return"))
	var idx = AR.DELAYS.find(AR.delay)
	var names = []
	for d in AR.DELAYS:
		names.append(str(d) + " seconds")
	h.col.add_child(Cats.dropdown_row(h, "Wait before returning", "How long the Oculus home stays up first", names, idx, self, "_pick_delay"))
	h.col.add_child(UIKit.row("Usage access", _access_text(st, live), false))
	if live and not bool(st.get("usageAccess", false)):
		h.col.add_child(Cats.button_row(h, "Allow usage access", "Lets Horizon Classic see which app is in front", "Allow", self, "_allow"))
		h._note("If Allow doesn't work, run this on your PC with the headset connected:")
		h._note(AR.adb_command(), Color(0.85, 0.9, 1, 1))
	h._note("Only apps you open from Horizon Classic are watched. After you leave one, Horizon Classic comes back once the Oculus home has been in front for the wait above. A crash or force-close brings it back in about a second whatever the wait is. Usage access only shows which app is open, never what you do in it.")
	h.col.add_child(Cats.button_row(h, "Test the return", "In 8 seconds Horizon Classic jumps to the front", "Start", self, "_test"))

	h.col.add_child(UIKit.section("What it did"))
	var logtxt = AR.log_text().strip_edges()
	if not live:
		h.col.add_child(UIKit.row("Return log", "Empty on a PC.", false))
	elif logtxt == "":
		h.col.add_child(UIKit.row("Return log", "Nothing yet", false))
	else:
		var lines = logtxt.split("\n")
		var from = int(max(0, lines.size() - 10))
		var shown = PoolStringArray(Array(lines).slice(from, lines.size() - 1)).join("\n")
		h._note(shown, Color(0.8, 0.84, 0.9, 1))
		h.col.add_child(Cats.button_row(h, "Clear log", "", "Clear", self, "_clear"))
	if _msg != "":
		h._note(_msg, Color(0.55, 0.85, 0.6, 1))
	h._note("Limits: the Oculus button menu looks the same as an app that has closed, so with a short wait it can pull you back to Horizon Classic. If that happens, raise the wait or turn the option off. Apps that open other apps are left alone. Without usage access nothing is returned.")

func _boot_text(st: Dictionary, live: bool) -> String:
	if not live:
		return "Only the headset can tell."
	var t = int(st.get("lastBootMs", 0))
	if t <= 0:
		return "None received since Horizon Classic was installed"
	return AR.when(t) + "  (" + str(int(st.get("bootCount", 0))) + " total)"

func _access_text(st: Dictionary, live: bool) -> String:
	if not live:
		return "Only the headset can tell."
	return "Allowed." if bool(st.get("usageAccess", false)) else "Not allowed yet, so nothing is returned"

func _on_startup(on):
	AR.set_startup(bool(on))
	_msg = ""

func _on_return(on):
	AR.set_return(bool(on))
	_msg = ""

func _pick_delay(i):
	AR.set_delay(int(AR.DELAYS[int(clamp(i, 0, AR.DELAYS.size() - 1))]))
	_msg = ""
	_rebuild()

func _allow():
	_msg = AR.allow_usage_access()
	_rebuild()

func _test():
	_msg = AR.test_return(8)
	_rebuild()

func _clear():
	AR.clear_log()
	_msg = "Log cleared."
	_rebuild()

# tests only (PC rig): attach a stand-in for the Java side so the page can be exercised without a headset
func debug_use_fake():
	var f = load("res://scripts/AutoReturnFake.gd").new()
	AR.use_fake(f)
	return f
