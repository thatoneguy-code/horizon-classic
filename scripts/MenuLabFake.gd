extends Reference

# Tests only (PC rig): answers like the Java plugin methods used by MenuLabApi.gd. Never used on the headset.
var running = false
var last_app = "com.google.android.youtube.vr"
var opts = {}
var logtxt = "12:00:01.100 [service] started, pid 1234, runs 900 s, usage access true, system log false, menu on trigger false\n12:00:01.140 [input] 3 input devices:\n12:00:05.200 [fg] com.google.android.youtube.vr came to the FRONT, pid 4321\n12:00:09.800 [volume] stream 3 8 -> 7 DOWN  in front: com.google.android.youtube.vr\n12:00:10.100 [volume] stream 3 7 -> 8 UP  in front: com.google.android.youtube.vr\n"
var calls = []

func menuLabStatus():
	calls.append("menuLabStatus")
	return JSON.print({"running": running, "secondsLeft": 800 if running else 0, "usageAccess": true, "readLogs": false, "a11y": false, "overlay": false,
		"logPath": "/sdcard/OldUI-Go/menulab.log", "lastApp": last_app, "package": "aaa.oculusgodotlauncher.app", "a11yComponent": "aaa.oculusgodotlauncher.app/com.godot.game.MenuLabAccessibility", "sdk": 25})

func menuLabStart(m):
	calls.append("menuLabStart " + str(m))
	running = true

func menuLabStop():
	calls.append("menuLabStop")
	running = false

func menuLabLog(n):
	return logtxt

func menuLabClear():
	logtxt = ""

func menuLabNote(t):
	calls.append("note " + str(t))
	logtxt += "12:01:00.000 [YOU] " + str(t) + "\n"

func menuLabSet(k, v):
	opts[k] = v

func menuLabGet(k, d):
	return opts.get(k, d)

func menuLabTest(n, p, s, v):
	calls.append("test " + str(n) + " " + str(p) + " " + str(s) + " " + str(v))

func menuLabPending():
	return ""

func menuLabClearPending():
	pass

func menuLabBridgeProbe():
	calls.append("bridgeProbe")
	return "no_adb"

func menuLabBridgeStop(p):
	calls.append("bridgeStop " + str(p))
	return "no_adb"

func menuResume(p):
	calls.append("resume " + str(p))
	return "sent"

func menuQuit(p):
	calls.append("quit " + str(p))
	return "sent"

func menuRestart(p):
	calls.append("restart " + str(p))
	return "sent"

func launchAppInfo(p):
	calls.append("androidInfo " + str(p))
	return "ok"

func getAppDetailsJson(p):
	return JSON.print({"ok": true, "package": p, "name": "YouTube VR", "version": "1.38.5", "version_code": 138500, "apk_bytes": 152043520, "permissions_total": 14,
		"first_install": 1700000000000, "last_update": 1750000000000, "installer": "com.oculus.vrshell", "target_sdk": 25, "system": false, "groups": {"LOCATION": 0, "MICROPHONE": 2, "STORAGE": 2}})
