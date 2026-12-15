extends Reference

# Settings > System > Menu Lab (Stage YZ.5). Tools for finding out, on the real headset, how much of a "universal menu" the Oculus Go
# allows an ordinary app to do: see volume and system broadcasts while another app is in front, bring OldUI-Go forward, resume /
# quit / restart the other app, draw an overlay. Every test writes to a readable log; nothing here changes what any button does.
# Not on the headset the page says so and shows the layout only.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Cats = preload("res://scripts/SettingsCats.gd")
const ApiS = preload("res://scripts/MenuLabApi.gd")

const PAGES = ["menulab"]
const MINUTES = [5, 15, 60, 240]
const FRONT = ["Launch intent (same as the return watcher)", "moveTaskToFront", "Home intent", "PendingIntent"]
const NOTES = [
	["The menu card opened over the app and looked fine", "Menu opened fine"],
	["The other app kept its place after Resume", "App kept its place"],
	["The other app restarted from the beginning after Resume", "App restarted"],
	["The screen went black or froze", "Black screen / frozen"],
	["The other app's sound kept playing while Horizon Classic was in front", "Sound kept playing"],
	["I saw the blue overlay box over the other app", "Saw the overlay"],
	["I did NOT see the overlay box", "No overlay"],
	["Quit really closed the other app", "Quit worked"],
	["Quit did nothing, the app is still there", "Quit did nothing"]]

var API = ApiS.new()
var _h = null
var _msg = ""
var _minutes_idx = 1
var _test_sec = 10

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, id: String):
	_h = h
	page(h)

func _rebuild():
	if _h and is_instance_valid(_h):
		_h.show_page("menulab")

func page(h):
	var live = API.available()
	var st = API.status() if live else {}
	var pkg = str(st.get("package", "aaa.oculusgodotlauncher.app"))
	if not live:
		h._note("Menu Lab can't run here. " + API.why_not() + " The layout is shown so you can see it.", Color(0.95, 0.75, 0.35, 1))
	h._note("What this is for: finding out how close Horizon Classic can get to Meta's own app menu on the original Oculus Go. Start the probe, open another app from Horizon Classic (YouTube VR, say), press buttons or run a test, come back, and read the log below. The log is also a file you can copy to a PC. Nothing here consumes or changes a controller button.")

	h.col.add_child(UIKit.section("The probe"))
	h.col.add_child(UIKit.row("Probe service", _running_text(st), false))
	var names = []
	for m in MINUTES:
		names.append(str(m) + " minutes")
	h.col.add_child(Cats.dropdown_row(h, "Run for", "It stops itself", names, _minutes_idx, self, "_pick_minutes"))
	if bool(st.get("running", false)):
		h.col.add_child(Cats.button_row(h, "Stop the probe", "", "Stop", self, "_stop"))
	else:
		h.col.add_child(Cats.button_row(h, "Start the probe", "Listens for volume and system broadcasts, follows which app is in front", "Start", self, "_start"))
	h.col.add_child(UIKit.row("Usage access", "Allowed" if bool(st.get("usageAccess", false)) else "Not allowed: the front app can't be followed (Settings > Startup and Return)", false))
	h.col.add_child(UIKit.row("System log (READ_LOGS)", "Allowed" if bool(st.get("readLogs", false)) else "Not allowed (optional, see the PC commands below)", false))
	h.col.add_child(UIKit.row("Accessibility probe", "On" if bool(st.get("a11y", false)) else "Off (optional, see the PC commands below)", false))
	h.col.add_child(UIKit.row("Draw over other apps", "Allowed" if bool(st.get("overlay", false)) else "Not allowed (optional, only for the overlay test)", false))
	h.col.add_child(UIKit.row("Last app seen in front", str(st.get("lastApp", "")) if str(st.get("lastApp", "")) != "" else "None yet", false))

	h.col.add_child(UIKit.section("Open the menu from a trigger"))
	h.col.add_child(h.SYS.switch_row(h, "Open the menu on a trigger", "When a trigger fires, Horizon Classic comes forward with the Resume / Quit card", API.flag("menu_on_trigger"), self, "_on_menu_trigger"))
	h.col.add_child(h.SYS.switch_row(h, "Trigger: Meta's menu comes up", "When you press the Meta button in an app and Meta's own menu appears, Horizon Classic comes forward with the card. Needs the probe running and Usage access", API.flag("trig_home", true), self, "_on_trig_home"))
	h.col.add_child(h.SYS.switch_row(h, "Trigger: the return watcher", "If 'Return to Horizon Classic' (Startup and Return) brings you back while the app is still running, the card opens instead of the plain Library", API.flag("trig_return", true), self, "_on_trig_return"))
	h.col.add_child(h.SYS.switch_row(h, "Trigger: volume pattern", "Press the volume rocker down, up, down, up within about 2 seconds", API.flag("trig_volume", true), self, "_on_trig_volume"))
	h.col.add_child(h.SYS.switch_row(h, "Read the system log", "Needs the READ_LOGS command below. Logs what the system says when buttons are pressed", API.flag("trig_logcat", true), self, "_on_trig_logcat"))
	h.col.add_child(h.SYS.switch_row(h, "Trigger: Oculus button seen in the system log", "Opens the card when the system log shows the exit dialog being requested. Meta's menu still appears", API.flag("trig_logcat_menu"), self, "_on_trig_logcat_menu"))
	h.col.add_child(h.SYS.switch_row(h, "Trigger: volume keys through accessibility", "Needs the accessibility probe switched on from a PC", API.flag("trig_a11y"), self, "_on_trig_a11y"))
	h.col.add_child(Cats.dropdown_row(h, "How Horizon Classic comes forward", "Four ways Android allows; the test tells you which one works", FRONT, int(API.opt("front_variant", "0")), self, "_pick_front"))
	h.col.add_child(Cats.button_row(h, "Show the menu card now", "Opens it for the last app seen, no trigger needed", "Show", self, "_preview"))

	h.col.add_child(UIKit.section("Tests (start the probe, open another app first)"))
	h._note("Each test starts after " + str(_test_sec) + " seconds, so you have time to open the other app. The last app seen in front is the one that is tested.")
	h.col.add_child(Cats.button_row(h, "Bring Horizon Classic forward", "Does it come up over the running app? How fast? What happens to the app?", "Test", self, "_test", ["front"]))
	h.col.add_child(Cats.button_row(h, "Resume the app", "Launches it again from the front", "Test", self, "_test", ["resume"]))
	h.col.add_child(Cats.button_row(h, "Quit the app", "Asks Android to end it, then reads back whether it is gone", "Test", self, "_test", ["quit"]))
	h.col.add_child(Cats.button_row(h, "Restart the app", "Quit, wait, launch", "Test", self, "_test", ["restart"]))
	h.col.add_child(Cats.button_row(h, "Draw a box over the app", "Needs the overlay command below. A blue box for 8 seconds", "Test", self, "_test", ["overlay"]))
	h.col.add_child(Cats.button_row(h, "Whole cycle", "Front, resume, front, quit, resume, front, about a minute, hands-free", "Test", self, "_test", ["cycle"]))
	h.col.add_child(Cats.button_row(h, "Is the debug bridge reachable?", "Checks the headset's own local debug port. Only needed to compare quitting methods", "Check", self, "_bridge"))
	h.col.add_child(Cats.button_row(h, "Force-stop through the debug bridge", "Only works if the check above says yes", "Test", self, "_bridge_stop"))

	h.col.add_child(UIKit.section("What did you see? (writes a line into the log)"))
	for n in NOTES:
		h.col.add_child(Cats.button_row(h, n[1], "", "Log it", self, "_note", [n[0]]))

	h.col.add_child(UIKit.section("Log"))
	var lines = API.log_text(24).strip_edges()
	if lines == "":
		h.col.add_child(UIKit.row("Nothing logged yet", "", false))
	else:
		h._note(lines, Color(0.8, 0.84, 0.9, 1))
	h.col.add_child(Cats.button_row(h, "Refresh the log", "", "Refresh", self, "_rebuild"))
	h.col.add_child(Cats.button_row(h, "Clear the log", "", "Clear", self, "_clear"))
	if _msg != "":
		h._note(_msg, Color(0.55, 0.85, 0.6, 1))

	h.col.add_child(UIKit.section("Optional PC commands"))
	h._note("The whole log as a file (open PowerShell):")
	h._note("adb pull " + str(st.get("logPath", "/sdcard/OldUI-Go/menulab.log")) + " $env:USERPROFILE\\Desktop\\menulab.log", Color(0.85, 0.9, 1, 1))
	h._note("Let the probe read the system log (it can then see what the system says when the Oculus button is pressed). Run once, then start the probe again:")
	h._note("adb shell pm grant " + pkg + " android.permission.READ_LOGS", Color(0.85, 0.9, 1, 1))
	h._note("Let the overlay test draw over apps:")
	h._note("adb shell appops set " + pkg + " SYSTEM_ALERT_WINDOW allow", Color(0.85, 0.9, 1, 1))
	h._note("Switch the accessibility probe on (it only logs; to switch it off again, run the second command):")
	h._note("adb shell settings put secure enabled_accessibility_services " + str(st.get("a11yComponent", pkg + "/com.godot.game.MenuLabAccessibility")) + "; adb shell settings put secure accessibility_enabled 1", Color(0.85, 0.9, 1, 1))
	h._note("adb shell settings put secure enabled_accessibility_services \"\"", Color(0.85, 0.9, 1, 1))
	h._note("Extra broadcast names to listen for can be put in /sdcard/OldUI-Go/menulab_actions.txt, one per line, then restart the probe.")

func _running_text(st: Dictionary) -> String:
	if bool(st.get("running", false)):
		return "Running, " + str(int(st.get("secondsLeft", 0))) + " seconds left"
	return "Stopped"

func _pick_minutes(i):
	_minutes_idx = int(clamp(i, 0, MINUTES.size() - 1))
	_rebuild()

func _start():
	API.start(int(MINUTES[_minutes_idx]))
	_msg = "Probe started for " + str(MINUTES[_minutes_idx]) + " minutes. Open another app now."
	_rebuild()

func _stop():
	API.stop()
	_msg = "Probe stopped."
	_rebuild()

func _test(name):
	API.test(name, "", _test_sec, int(API.opt("front_variant", "0")))
	_msg = "Test '" + str(name) + "' starts in " + str(_test_sec) + " seconds. Open the other app now."
	_rebuild()

func _bridge():
	_msg = "Debug bridge: " + API.bridge_probe()
	_rebuild()

func _bridge_stop():
	var pkg = str(API.status().get("lastApp", ""))
	_msg = "Force-stop " + pkg + ": " + (API.bridge_stop(pkg) if pkg != "" else "no app known")
	_rebuild()

func _note(text):
	API.note(str(text))
	_msg = "Logged."
	_rebuild()

func _clear():
	API.clear_log()
	_msg = "Log cleared."
	_rebuild()

func _preview():
	if _h and _h.main:
		_h.main.open_session_card(str(API.status().get("lastApp", "")), "Show the menu card now", false)

func _pick_front(i):
	API.set_opt("front_variant", int(i))
	_rebuild()

func _on_menu_trigger(on):
	API.set_opt("menu_on_trigger", 1 if on else 0)

func _on_trig_volume(on):
	API.set_opt("trig_volume", 1 if on else 0)

func _on_trig_logcat(on):
	API.set_opt("trig_logcat", 1 if on else 0)

func _on_trig_logcat_menu(on):
	API.set_opt("trig_logcat_menu", 1 if on else 0)

func _on_trig_home(on):
	API.set_opt("trig_home", 1 if on else 0)

func _on_trig_return(on):
	API.set_opt("trig_return", 1 if on else 0)

func _on_trig_a11y(on):
	API.set_opt("trig_a11y", 1 if on else 0)

# tests only (PC rig): attach a stand-in for the Java side
func debug_use_fake():
	var f = load("res://scripts/MenuLabFake.gd").new()
	API.use_fake(f)
	return f
