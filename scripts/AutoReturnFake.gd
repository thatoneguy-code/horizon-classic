extends Reference

# Tests only: behaves like the Java plugin methods used by AutoReturn.gd, so the Settings page can be exercised on a PC.
# Never used on the headset (AutoReturn.plugin() returns the real singleton there).

var access = false
var can_grant = false
var has_screen = true
var startup = true
var auto_return = true
var delay = 5
var boots = 0
var last_boot = 0
var logtxt = ""
var calls = []

func setAutoOptions(s, r, d):
	calls.append("setAutoOptions")
	startup = s
	auto_return = r
	delay = d

func getAutoStatus():
	calls.append("getAutoStatus")
	return JSON.print({"usageAccess": access, "startup": startup, "autoReturn": auto_return, "delay": delay, "lastBootMs": last_boot, "bootCount": boots, "lastReturnMs": 0, "returns": 0, "sdk": 25, "package": "aaa.oculusgodotlauncher.app"})

func grantUsageAccess():
	calls.append("grantUsageAccess")
	if can_grant:
		access = true
		return "ok"
	return "denied"

func openUsageAccessSettings():
	calls.append("openUsageAccessSettings")
	return "ok" if has_screen else "missing"

func testReturn(sec):
	calls.append("testReturn")

func getReturnLog():
	return logtxt

func clearReturnLog():
	calls.append("clearReturnLog")
	logtxt = ""
