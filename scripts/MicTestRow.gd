extends Node

# Stage Z.4: "Microphone test" row on the Experimental page. Asks the Java side (MicTest.java, plain AudioRecord) to record
# 3 seconds from the headset microphone and shows what came in. One question only: does the Go let this app read its mic?
# The recording is also saved as /sdcard/OldUI-Go/mic-test.wav so it can be pulled with adb and listened to.

const UIKit = preload("res://scripts/UIKit.gd")
const PluginHas = preload("res://scripts/PluginHas.gd")

var main = null
var value = null
var busy = false
var asking = false      # waiting for the answer to Android's microphone question
var _t = 0.0

static func add(h):
	var row = UIKit.row("Microphone test", "Tap, allow the microphone if Android asks, tap again and talk for 3 seconds. Saves /sdcard/OldUI-Go/mic-test.wav")
	var me = load("res://scripts/MicTestRow.gd").new()
	me.main = h.main
	me.value = UIKit.add_value(row, "Not tested")
	row.add_child(me)
	row.connect("pressed", me, "tap")
	h.col.add_child(row)

func _plugin():
	var am = main.app_manager if main != null else null
	return am.app_plugin if am != null else null

func tap():
	if busy:
		return
	var p = _plugin()
	if p == null:
		value.text = "Headset only"
		return
	if not PluginHas.has(p, "micStart"):
		value.text = "Re-export the APK first"
		main.notify("system", "Microphone test needs the new APK", "This build of the app was exported before the test was added. Export the APK again and install it.", "")
		return
	if not bool(p.call("micPermission")):
		p.call("micAsk")
		asking = true
		_t = 0.0
		value.text = "Allow it in the window that opens"
		return
	var err = str(p.call("micStart"))
	if err != "":
		value.text = err
		return
	busy = true
	_t = 0.0
	value.text = "Recording... talk now"

func _process(d):
	if asking and not busy:
		_t += d
		if _t >= 0.5:
			_t = 0.0
			var pp = _plugin()
			if pp != null and bool(pp.call("micPermission")):
				asking = false
				value.text = "Allowed. Tap to test"
		return
	if not busy:
		return
	_t += d
	if _t < 0.1:
		return
	_t = 0.0
	var p = _plugin()
	if p == null:
		busy = false
		return
	var f = str(p.call("micStatus")).split("|")
	if f.size() < 8:
		return
	if f[0] == "recording":
		value.text = "Level " + str(int(float(f[4]) * 100.0)) + "%   best " + str(int(float(f[2]) * 100.0)) + "%"
		return
	busy = false
	var peak = float(f[2])
	var avg = float(f[3])
	var msg = ""
	if f[0] == "error":
		value.text = "Failed (details in the notice)"
		msg = "The microphone could not be read: " + f[7] + "   Report: /sdcard/OldUI-Go/mic-test-log.txt"
	elif peak < 0.004:
		value.text = "Only silence"
		msg = "The mic opened (" + f[1] + ") but every sample was silent (best level " + str(peak) + "). Either nothing was said, or the headset blocks the mic for apps."
	else:
		value.text = "Works: " + f[1]
		msg = "Heard sound through " + f[1] + ": best level " + str(stepify(peak, 0.001)) + ", average " + str(stepify(avg, 0.001)) + ". Saved " + f[6]
	main.notify("system", "Microphone test", msg, "")
