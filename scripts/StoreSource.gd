extends Reference

# Stage YX.2: the "Source" part of a product's More Info page: what the catalog says about the link (and when it was
# checked), a button that opens the developer's page, and a button that checks the download link RIGHT NOW from this
# headset (it asks the server, saves nothing, and says plainly whether the link opens, what it serves and how big it is).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const STATUS_TEXT = {"verified": "Verified: the file was downloaded and checked", "tag_exists": "The project and its release tags exist; no direct file link verified",
	"page_listed": "The project page exists; no file was checked", "unchecked": "Not verified: the build machine couldn't reach this site", "broken": "Broken: the link did not work"}

var core = null
var win = null
var results = {}          # url -> {ok, text}
var _checking = ""
var _req = null
var _timer = null
var _tick = 0

func attach(c, window):
	core = c
	win = window

func add_rows(col: Control, a):
	col.add_child(UIKit.section("Source"))
	var sc = a.get("source_check", {})
	if typeof(sc) == TYPE_DICTIONARY and not sc.empty():
		var s = str(sc.get("status", ""))
		var t = UIKit.label(str(STATUS_TEXT.get(s, s)) + " (checked " + str(sc.get("date", "")) + ")", "f_small", Color(0.35, 0.8, 0.45, 1) if s == "verified" else Color(1, 0.8, 0.4, 1))
		t.autowrap = true
		col.add_child(t)
		var how = UIKit.label(str(sc.get("how", "")), "f_tiny", OTheme.c("text_dim"))
		how.autowrap = true
		col.add_child(how)
	if str(a.get("source_url", "")) != "":
		var r = UIKit.row("Open the developer's page", str(a["source_url"]))
		UIKit.add_chevron(r)
		r.connect("pressed", self, "open_page", [a])
		col.add_child(r)
	var url = str(a.get("apk_url", ""))
	if url == "":
		var l = UIKit.label("No direct download link is listed for this app, so there is nothing to check.", "f_tiny", OTheme.c("text_dim"))
		l.autowrap = true
		col.add_child(l)
		return
	var chk = UIKit.row("Check the download link now" if _checking != url else "Checking...", url, _checking != url)
	if _checking != url:
		UIKit.add_chevron(chk)
		chk.connect("pressed", self, "check", [url])
	col.add_child(chk)
	if results.has(url):
		var rr = results[url]
		var l2 = UIKit.label(str(rr["text"]), "f_small", Color(0.35, 0.8, 0.45, 1) if rr["ok"] else Color(0.9, 0.45, 0.45, 1))
		l2.autowrap = true
		col.add_child(l2)

func open_page(a):
	var m = core.main()
	var u = str(a.get("source_url", ""))
	if m == null or u == "":
		return
	m._on_Tab_pressed("browser")
	m.browser_instance.navigate(u)

func check(url: String):
	if _checking != "":
		return
	_checking = url
	var P = Engine.get_singleton("AppManagerPlugin") if Engine.has_singleton("AppManagerPlugin") else null
	if P != null and P.has_method("probeStart"):
		P.call("probeStart", url)
		_timer = Timer.new()
		_timer.wait_time = 0.4
		_timer.connect("timeout", self, "_poll", [url])
		win.add_child(_timer)
		_timer.start()
	else:
		_req = HTTPRequest.new()
		_req.max_redirects = 8
		_req.connect("request_completed", self, "_done_gd", [url])
		win.add_child(_req)
		var err = _req.request(url, ["Range: bytes=0-0", "User-Agent: OldUI-Go-Store"])
		if err != OK:
			_finish(url, false, "Couldn't start the request (error " + str(err) + ").")
			return
	win.show_page("store_app")

func _poll(url: String):
	_tick += 1
	var P = Engine.get_singleton("AppManagerPlugin")
	var raw = str(P.call("probeResult", url))
	if raw == "" and _tick < 80:
		return
	_timer.stop()
	_timer.queue_free()
	_timer = null
	var r = JSON.parse(raw)
	if raw == "" or r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
		_finish(url, false, "No answer from the server.")
		return
	var d = r.result
	if bool(d.get("ok", false)):
		var ln = float(d.get("length", -1))
		_finish(url, true, "The link opens (HTTP " + str(int(d.get("code", 0))) + ", served by " + str(d.get("host", "")) + (", " + ("%.1f MB" % (ln / 1048576.0)) if ln > 0 else "") + (", " + str(d.get("type", "")) if str(d.get("type", "")) != "" else "") + ").")
	else:
		_finish(url, false, "The link did not work: " + str(d.get("detail", "")) + " (HTTP " + str(int(d.get("code", 0))) + ")")

func _done_gd(result, code, headers, body, url):
	if _req != null:
		_req.queue_free()
		_req = null
	if result == HTTPRequest.RESULT_SUCCESS and (code == 200 or code == 206):
		_finish(url, true, "The link opens (HTTP " + str(code) + ").")
	elif result == HTTPRequest.RESULT_SUCCESS:
		_finish(url, false, "The link did not work: the server answered " + str(code) + ".")
	else:
		_finish(url, false, "The link could not be reached (request error " + str(result) + ").")

func _finish(url: String, ok: bool, text: String):
	results[url] = {"ok": ok, "text": text}
	_checking = ""
	if win != null and is_instance_valid(win):
		win.show_page("store_app")
