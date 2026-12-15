extends Reference

# Runs the browser test suite on the headset: starts the local test server (BrowserTestServer.gd), opens the suite in a
# tab, and saves a report file (engine info + every test result) that can be pulled with adb or read in Files:
#   /sdcard/OldUI-Go/browser_test_report.json   (and a copy in the app's own folder)
# The page runs its automatic tests by itself; the buttons on it (pop-up, download, full screen, typing) need a real tap.
# A report from a PC is NOT a report from the Go: the file says which user agent produced it.

const Server = preload("res://scripts/BrowserTestServer.gd")

var win = null
var server = null
var running = false
var waiting_report = false
var _last_seq = -1
var _wait_t = 0.0

func start(w) -> bool:
	win = w
	server = Server.new()
	if not server.start():
		win._set_status("Test server couldn't start: " + server.last_error)
		return false
	running = true
	win._new_tab(server.base_url() + "index.html")
	win._set_status("Test suite running. When it says Done, open the menu and tap Save test report.")
	return true

func stop():
	running = false
	if server != null:
		server.stop()
	server = null

func tick(delta: float):
	if server != null:
		server.poll()
	if waiting_report:
		_wait_t += delta
		var r = win.web.bridge.js_result()
		if int(r["seq"]) != _last_seq:
			waiting_report = false
			_write(str(r["value"]))
		elif _wait_t > 6.0:
			waiting_report = false
			win._set_status("The test page didn't answer. Is the test suite the open tab?")

# asks the page for its results; the answer arrives a moment later (see tick)
func request_report():
	if not running or win.web == null or not win.web.on:
		win._set_status("Start the tests first (menu > Run browser tests).")
		return
	_last_seq = int(win.web.bridge.js_result()["seq"])
	_wait_t = 0.0
	waiting_report = true
	win.web.bridge.eval_js("JSON.stringify(window.__results||null)")

func _write(raw: String):
	# the plugin hands back a JSON-encoded string, so the page's own JSON arrives quoted: decode twice
	var once = JSON.parse(raw)
	var results = null
	if once.error == OK and typeof(once.result) == TYPE_STRING:
		var twice = JSON.parse(once.result)
		results = twice.result if twice.error == OK else null
	if results == null:
		win._set_status("The test page returned nothing usable yet.")
		return
	var report = {"saved": OS.get_datetime(), "device": {"os": OS.get_name(), "model": OS.get_model_name()}, "engine": win.web.bridge.engine_info(), "plugin_state": win.web.state, "pictures_per_second": win.web.fps, "results": results}
	var text = JSON.print(report, "  ")
	var paths = ["user://browser_test_report.json"]
	if OS.get_name() == "Android":
		var d = Directory.new()
		d.make_dir_recursive("/sdcard/OldUI-Go")
		paths.append("/sdcard/OldUI-Go/browser_test_report.json")
	var saved = []
	for p in paths:
		var f = File.new()
		if f.open(p, File.WRITE) == OK:
			f.store_string(text)
			f.close()
			saved.append(p)
	var s = results.get("summary", {})
	win._set_status("Report saved (" + str(s.get("pass", 0)) + " pass, " + str(s.get("fail", 0)) + " fail): " + (saved[saved.size() - 1] if saved.size() > 0 else "nowhere"))
	last_report = text

var last_report = ""
