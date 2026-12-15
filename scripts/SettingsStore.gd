extends Reference

# OldUI-Go Store: browse a catalog (res/store_catalog.json + an optional user catalog), open the developer's page,
# download an APK from an https address, check its SHA-256 when the catalog has one, and install only after you confirm.
# Nothing is bundled or redistributed, and the catalog only holds apps the developer publishes. Install needs the headset.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const OnScreenKeyboardS = preload("res://scripts/OnScreenKeyboard.gd")
const EnvPacksS = preload("res://scripts/EnvPacks.gd")
const Bundled = preload("res://scripts/StoreBundled.gd")
const Local = preload("res://scripts/StoreLocal.gd")
const Installer = preload("res://scripts/StoreInstall.gd")
const LayoutS = preload("res://scripts/StoreLayout.gd")
var layout = null
const CatalogData = preload("res://scripts/StoreCatalogData.gd")

const PAGES = ["store", "store_app"]
# the v47 Store's own sections (Games, Apps, Entertainment, Wishlist); a catalog entry's "category" is its genre
const CATS = ["Games", "Apps", "Entertainment", "Wishlist"]
const SECTION_OF = {"Games": "Games", "Classic VR": "Games", "Entertainment": "Entertainment", "Media": "Entertainment",
	"Productivity": "Apps", "Utilities": "Apps", "Browsers": "Apps", "Community": "Apps"}
var genre = "All"
var detail_section = "summary"
const COMPAT = {"confirmed": ["Works on Go", Color(0.35, 0.8, 0.45, 1)], "reported": ["Reported to work", Color(0.55, 0.78, 0.95, 1)], "untested": ["Not tested", Color(0.85, 0.75, 0.4, 1)], "incompatible": ["Doesn't work on Go", Color(0.9, 0.45, 0.45, 1)]}

var apps = []
var category = "Games"
var search = ""
var compat_filter = "All"
var detail_id = ""
var _h = null
var _loaded = false
var _dl = null            # HTTPRequest while downloading
var _dl_id = ""
var _dl_path = ""
var _dl_state = ""        # "", downloading, ready, bad_hash, failed, checking, installing, install_failed, done
var _dl_msg = ""
var _dl_code = ""        # why an install failed: signature, abi, storage, too_new, downgrade, android ...
var _inst = null         # StoreInstall while Android is checking / installing
var _timer = null
var _confirm_t = 0
var _confirm = false
var _bundle = null        # StoreBundled while an app that travels inside the build is being copied out
var _status_row = null

func has_page(id: String) -> bool:
	return id in PAGES

func user_dir() -> String:
	return "/sdcard/OldUI-Go/store" if OS.get_name() == "Android" else "user://store"

func _load():
	apps = []
	var by_id = {}
	var paths = ["res://res/store_catalog.json", user_dir() + "/catalog.json"]
	for p in paths:
		var f = File.new()
		var txt = ""
		if f.open(p, File.READ) == OK:
			txt = f.get_as_text()
			f.close()
		elif p.begins_with("res://"):
			txt = CatalogData.json()      # the same catalog as a script: a plain .json isn't always exported with the app
		else:
			continue
		var r = JSON.parse(txt)
		if r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
			continue
		for a in r.result.get("apps", []):
			if typeof(a) == TYPE_DICTIONARY and a.has("id") and a.has("name"):
				if not by_id.has(a["id"]):
					apps.append(a)
					by_id[a["id"]] = a
				else:
					for k in a:
						by_id[a["id"]][k] = a[k]
	_loaded = true

func is_env(a) -> bool:
	return str(a.get("kind", "app")) == "env"

# installed on this headset? app: by Android package. environment: a scene file really exists. Returns "" if not, else a short status.
func installed_text(a) -> String:
	var m = _h.main if _h else null
	if m == null:
		return ""
	if is_env(a):
		if bool(a.get("builtin", false)):
			return "Included with OldUI-Go"
		return "Installed" if (m.envm.is_installed(str(a["id"]))) else ""
	var inst = m.app_manager.installed_by_package(str(a.get("package", ""))) if m.app_manager else null
	if inst == null:
		return ""
	var have = str(inst.get("version", ""))
	var cat = str(a.get("version", ""))
	if have != "" and cat != "" and have != cat:
		return "Installed (v" + have + "). Catalog lists v" + cat
	return "Installed" + ((" (v" + have + ")") if have != "" else "")

func _target_path(a) -> String:
	if is_env(a):
		return "user://environments/" + str(a["id"]) + ".scn"
	return user_dir() + "/" + str(a["id"]) + ".apk"

func _src_url(a) -> String:
	return str(a.get("env_url", "")) if is_env(a) else str(a.get("apk_url", ""))

func entry(id: String):
	for a in apps:
		if a["id"] == id:
			return a
	return null

func build(h, id: String):
	_h = h
	if not _loaded:
		_load()
	if layout == null:
		layout = LayoutS.new(self)
	if id == "store":
		detail_section = "summary"
		layout.build_listing(h)
	else:
		page_app(h)

static func section_of(a) -> String:
	return SECTION_OF.get(str(a.get("category", "")), "Apps")

# environments are not sold in the Store on the Quest: they live in Settings > Personalization > Virtual Environment
func _matches(a) -> bool:
	if is_env(a):
		return false
	if category == "Wishlist":
		if not (str(a["id"]) in wishlist()):
			return false
	elif category != "All" and search == "" and section_of(a) != category:
		return false
	if genre != "All" and str(a.get("category", "")) != genre:
		return false
	if compat_filter != "All" and a.get("compat", "untested") != compat_filter:
		return false
	if search != "":
		var s = search.to_lower()
		if a["name"].to_lower().find(s) < 0 and str(a.get("summary", "")).to_lower().find(s) < 0 and str(a.get("developer", "")).to_lower().find(s) < 0:
			return false
	return true

# ---- wishlist (kept on this headset, settings.cfg [store] wishlist) ----
func wishlist() -> Array:
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	return Array(cfg.get_value("store", "wishlist", []))

func toggle_wishlist(id: String):
	var w = wishlist()
	if id in w:
		w.erase(id)
	else:
		w.append(id)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("store", "wishlist", w)
	cfg.save("user://settings.cfg")
	_h.show_page(_h.page_id)

func _color_for(id: String) -> Color:
	return Color.from_hsv(float(id.hash() % 360) / 360.0, 0.4 if OTheme.is_dark() else 0.3, 0.45 if OTheme.is_dark() else 0.8)

# artwork only if you put <id>.jpg / .png in the store folder (no artwork is bundled)
func _art_for(id: String):
	for ext in ["jpg", "png"]:
		var p = user_dir() + "/" + id + "." + ext
		var f = File.new()
		if f.file_exists(p):
			var img = Image.new()
			if img.load(p) == OK:
				var t = ImageTexture.new()
				t.create_from_image(img, Texture.FLAG_FILTER)
				return t
	for ext2 in ["jpg", "png"]:
		var rp = "res://res/store_art/" + id + "." + ext2
		if ResourceLoader.exists(rp):
			return load(rp)
	# an environment that is installed or bundled already has a thumbnail
	if _h != null and _h.main != null and _h.main.envm != null and _h.main.envm.is_installed(id):
		return _h.main.envm.thumb_for(id)
	return null

func _set_cat(c):
	category = c
	_h.show_page("store")

func _set_compat(c):
	compat_filter = c
	_h.show_page("store")

func _open(id):
	detail_id = id
	detail_section = "summary"
	_confirm = false
	_h.show_page("store_app")

func _open_search():
	var host = _h.get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("StoreSearchOverlay")
	if old:
		old.queue_free()
	var o = Panel.new()
	o.name = "StoreSearchOverlay"
	o.anchor_right = 1.0
	o.anchor_bottom = 1.0
	o.add_stylebox_override("panel", UIKit.flat(OTheme.c("bg"), 0))
	var t = UIKit.label(search + "|", "f_body", OTheme.c("text"))
	t.rect_position = Vector2(40, 30)
	t.rect_size = Vector2(1200, 60)
	o.add_child(t)
	var kb = OnScreenKeyboardS.new()
	kb.rect_position = Vector2(40, 120)
	kb.build(1280)
	kb.set_text(search)
	kb.connect("text_changed", self, "_search_typed", [t])
	kb.connect("done", self, "_search_done", [o])
	o.add_child(kb)
	host.add_child(o)

func _search_typed(txt, lab):
	search = txt
	lab.text = txt + "|"

func _search_done(o):
	o.queue_free()
	_h.show_page("store")

# ---------- detail ----------
func page_app(h):
	var a = entry(detail_id)
	if a == null:
		h._note("That app isn't in the catalog any more.")
		return
	layout.build_detail(h, a)
	var url = _src_url(a)
	var in_build = Bundled.available(a)
	var is_local = Local.is_local(a)
	if detail_section == "more":
		var notes = []
		var c = COMPAT.get(a.get("compat", "untested"), COMPAT["untested"])
		if str(a.get("compat_note", "")) != "":
			notes.append(["Oculus Go: " + str(a["compat_note"]), OTheme.c("text_dim")])
		if not is_env(a) and a.get("compat", "untested") in ["untested", "incompatible"]:
			notes.append(["Heads up: nobody has confirmed this works on the Oculus Go (Android 7.1.1, head tracking only, no hand tracking). It may not start or may run badly.", Color(1, 0.8, 0.4, 1)])
		if Bundled.is_bundled(a) and Bundled.too_new(a):
			notes.append(["This app needs Android API " + str(a.get("min_sdk", "?")) + " and this headset has API " + str(Bundled.device_sdk()) + ", so Android won't install it here.", Color(1, 0.8, 0.4, 1)])
		if is_local:
			notes.append(["This app is too big to travel inside OldUI-Go. It uses the APK file you already have on this headset: put " + str(Local.names_for(a)[0]) + " in " + user_dir() + " or in Download. OldUI-Go only reads it to check it and never copies, changes or deletes it. Installing goes through Android's own installer, where you confirm.", OTheme.c("text_dim")])
		elif in_build:
			notes.append(["The package comes inside OldUI-Go: it is copied out, checked, and installed with Android's own installer (you confirm there).", OTheme.c("text_dim")])
		notes.append(["Checked against the catalog's SHA-256 before install." if str(a.get("sha256", "")) != "" else "The catalog has no checksum for this file, so it cannot be verified.", OTheme.c("text_dim")])
		if str(a.get("source_url", "")) != "":
			notes.append(["Developer's page: " + str(a["source_url"]), OTheme.c("text_dim")])
		layout.more_info(h.col, a, notes)
		return
	if not in_build and not is_local and (url == "" or not url_ok(url)):
		h._note("This catalog entry has no direct download. Open the developer's page (More Info), download the APK there, and install it from Files.")
		return
	var mine = (_dl_id == a["id"])
	var st = _dl_state if mine else ""
	if st == "downloading":
		_status_row = UIKit.row("Downloading...", _progress_text(), false)
		h.col.add_child(_status_row)
		var cx = UIKit.row("Cancel download", "Stops and removes the partial file")
		cx.connect("pressed", self, "_cancel_download")
		h.col.add_child(cx)
	elif st == "ready" and is_env(a):
		var ru = UIKit.row("Use " + a["name"] + " now", "Downloaded and checked. Switches the background.")
		ru.connect("pressed", self, "_use_env", [a["id"]])
		h.col.add_child(ru)
	elif st == "ready":
		var armed = _confirm and OS.get_ticks_msec() - _confirm_t < 8000
		var r = UIKit.row("Tap again to install " + a["name"] if armed else "Install " + a["name"], ("Found " + _dl_path if Local.is_local(a) else "Downloaded to " + _dl_path.get_file()) + ". Installing changes your headset.")
		r.connect("pressed", self, "_install_pressed")
		h.col.add_child(r)
		if _dl_msg != "":
			h._note(_dl_msg)
	elif st == "bad_hash":
		h.col.add_child(UIKit.row("The file doesn't match its checksum", ("Your file was left alone. It isn't the exact build this entry expects." if is_local else "It was deleted. Try again, or use the developer's page."), false))
		_dl_row(h, a, "Download again")
	elif st == "failed":
		h.col.add_child(UIKit.row("Download failed", _dl_msg, false))
		_dl_row(h, a, "Try again")
	elif st == "done" and is_env(a):
		h.col.add_child(UIKit.row("Environment installed", _dl_msg, false))
		var ru2 = UIKit.row("Use " + a["name"] + " now", "Switches the background.")
		ru2.connect("pressed", self, "_use_env", [a["id"]])
		h.col.add_child(ru2)
	elif st == "too_new":
		h.col.add_child(UIKit.row("This app can't be installed on this headset", "The file is saved and checked, but it needs Android API " + str(a.get("min_sdk", "?")) + " or newer and this headset has API " + str(Bundled.device_sdk()) + ". Android would refuse it. A build with a lower minSdkVersion is needed.", false))
	elif st == "checking":
		_status_row = UIKit.row("Checking the file", _dl_msg, false)
		h.col.add_child(_status_row)
	elif st == "install_failed":
		h.col.add_child(UIKit.row("Android can't install this file", "Nothing was changed on your headset", false))
		h._note(_dl_msg)
		if _dl_code == "signature":
			var un = UIKit.row("Uninstall the installed copy", "Opens Android's uninstall screen (its saved data is lost)")
			un.connect("pressed", self, "_uninstall_installed")
			h.col.add_child(un)
		var again = UIKit.row("Try again", "Runs the checks and the install again")
		again.connect("pressed", self, "_do_install")
		h.col.add_child(again)
	elif st == "installing":
		_status_row = UIKit.row("Waiting for Android's installer", _dl_msg, false)
		h.col.add_child(_status_row)
		var chk = UIKit.row("Check again", "Looks for the app on this headset")
		chk.connect("pressed", self, "_recheck")
		h.col.add_child(chk)
	elif st == "done":
		h.col.add_child(UIKit.row("Install finished", _dl_msg, false))
	else:
		_dl_row(h, a, "Download again" if (is_env(a) and installed_text(a) != "") else "Download")
		# a downloaded environment pack can be removed again (the ones built into the app can't)
		if is_env(a) and h.main.envm.path_for(str(a["id"])).begins_with("user://"):
			var rm = UIKit.row("Remove " + a["name"], "Deletes the downloaded file from this headset")
			rm.connect("pressed", self, "_remove_env", [a["id"]])
			h.col.add_child(rm)

# the blue button at the bottom of the product page: [label, method ("" = disabled), args]
func primary_action(a) -> Array:
	if installed_text(a) != "" and str(a.get("package", "")) != "":
		return ["Start", "_launch_app", [a]]
	var mine = (_dl_id == a["id"])
	var st = _dl_state if mine else ""
	if st == "downloading":
		return ["Working...", "", []]
	if st == "ready":
		return ["Install", "_install_pressed", []]
	if st == "checking":
		return ["Checking...", "", []]
	if st == "install_failed":
		return ["Install", "_install_pressed", []]
	if st == "installing":
		return ["Check again", "_recheck", []]
	if st == "too_new":
		return ["Can't install here", "", []]
	if Local.is_local(a):
		return ["Find and check", "_start_download", [a["id"]]]
	if Bundled.available(a) or (_src_url(a) != "" and url_ok(_src_url(a))):
		return ["Get", "_start_download", [a["id"]]]
	return ["Not available", "", []]

func _remove_env(id):
	var m = _h.main
	if m.current_background == m.envm.style_for(id):
		m.set_background_style("dome")
	EnvPacksS.new(m.envm).remove(str(id))
	_dl_state = ""
	_h.show_page("store_app")

# https anywhere, or plain http only on this device / your own home network (for testing your own apps from a PC)
func url_ok(url: String) -> bool:
	if url.begins_with("https://"):
		return true
	for p in ["http://localhost", "http://127.", "http://10.", "http://192.168."]:
		if url.begins_with(p):
			return true
	if url.begins_with("http://172."):
		var second = int(url.substr(11).split(".")[0])
		return second >= 16 and second <= 31
	return false

func _dl_row(h, a, label: String):
	var sz = (" (" + str(a["size_mb"]) + " MB)") if float(a.get("size_mb", 0)) > 0 else ""
	if Local.is_local(a):
		var lr = UIKit.row("Find and check " + a["name"] + sz, "Looks for the APK in " + user_dir() + " or Download and verifies it. Your file isn't changed.")
		lr.connect("pressed", self, "_start_download", [a["id"]])
		h.col.add_child(lr)
		return
	var r = UIKit.row(label + " " + a["name"] + sz, ("Saves it inside OldUI-Go; it appears in Personalization." if is_env(a) else "Saves the APK to " + user_dir() + ". Nothing is installed until you confirm."))
	r.connect("pressed", self, "_start_download", [a["id"]])
	h.col.add_child(r)

func _back():
	detail_id = ""
	_h.show_page("store")

func _open_source(a):
	var u = str(a.get("source_url", ""))
	if u == "":
		return
	var m = _h.main
	m._on_Tab_pressed("browser")
	m.browser_instance.navigate(u)

func _start_download(id):
	var a = entry(id)
	if a == null or _dl_state == "downloading":
		return
	if Local.is_local(a):
		_bundle = Local.new()
		_bundle.start(self, a)
		_start_progress()
		_h.show_page("store_app")
		return
	if Bundled.is_bundled(a) and Bundled.available(a):
		_bundle = Bundled.new()
		_bundle.start(self, a)
		_start_progress()
		_h.show_page("store_app")
		return
	var d = Directory.new()
	d.make_dir_recursive("user://environments/_incoming" if is_env(a) else user_dir())
	_dl_id = id
	_dl_path = ("user://environments/_incoming/" + id + ".scn") if is_env(a) else _target_path(a)
	_dl_state = "downloading"
	_dl_msg = ""
	if _dl and is_instance_valid(_dl):
		_dl.queue_free()
	_dl = HTTPRequest.new()
	_dl.download_file = _dl_path
	_dl.download_chunk_size = 65536
	_dl.body_size_limit = 400 * 1024 * 1024
	_dl.connect("request_completed", self, "_dl_done", [id])
	_h.main.add_child(_dl)
	_start_progress()
	var err = _dl.request(_src_url(a), ["User-Agent: OldUI-Go-Store"])
	if err != OK:
		_dl_state = "failed"
		_dl_msg = "Couldn't start the download (error " + str(err) + "). Check Wi-Fi."
	_h.show_page("store_app")

const NET_ERRORS = {
	1: "The download was cut off (size didn't match). Try again.",
	2: "Couldn't connect to the server. Check Wi-Fi.",
	3: "Couldn't find that server. Check Wi-Fi, or the address may have moved.",
	4: "The connection dropped. Try again.",
	5: "The secure (HTTPS) connection failed. The headset may not trust this site's certificate, or its date/time is wrong. Check Settings > Time zone.",
	6: "The server didn't answer.",
	7: "The file is bigger than the allowed size.",
	8: "The request failed. Try again.",
	9: "Couldn't save the file. Allow storage access (Settings > Personalization > Environment diagnostics) and try again.",
	10: "Writing the file failed. Is the headset's storage full?",
	11: "Too many redirects."}

func net_error(result: int, code: int) -> String:
	if result == HTTPRequest.RESULT_SUCCESS and code >= 400:
		return "The server answered " + str(code) + (" (file not found - the link may be out of date)." if code == 404 else ".")
	return NET_ERRORS.get(result, "Download failed (result " + str(result) + ").")

func _dl_done(result, code, headers, body, id):
	var a = entry(id)
	_stop_progress()
	if result != HTTPRequest.RESULT_SUCCESS or code >= 400:
		_dl_state = "failed"
		_dl_msg = net_error(result, code)
		var d0 = Directory.new()
		if d0.file_exists(_dl_path):
			d0.remove(_dl_path)
	else:
		var want = str(a.get("sha256", "")).to_lower() if a else ""
		if want != "":
			var f = File.new()
			var got = f.get_sha256(_dl_path) if f.file_exists(_dl_path) else ""
			if got != want:
				var d = Directory.new()
				d.remove(_dl_path)
				_dl_state = "bad_hash"
			else:
				_dl_state = "ready"
		else:
			_dl_state = "ready"
		if _dl_state == "ready" and a and is_env(a):
			_finish_env(a)
	if _h and _h.main.get("notifications") and _h.main.notifications:
		_h.main.notifications.post("download", "Download " + ("ready" if _dl_state == "ready" else "failed"), (a["name"] if a else id), "page:store_app")
	if _h and is_instance_valid(_h) and _h.visible and _h.page_id == "store_app":
		_h.show_page("store_app")

# a downloaded environment goes through the same checks and backup as any import (EnvPacks / EnvValidator)
func _finish_env(a):
	var m = _h.main
	var pk = EnvPacksS.new(m.envm)
	var meta = {"id": str(a["id"]), "name": str(a["name"]), "description": str(a.get("description", a.get("summary", ""))),
		"author": str(a.get("developer", "")), "version": str(a.get("version", "")), "license": str(a.get("license", "")), "source": str(a.get("source_url", ""))}
	var r = pk.install(_dl_path, meta)
	Directory.new().remove(_dl_path)
	if not r["ok"]:
		_dl_state = "failed"
		_dl_msg = "Not installed: " + PoolStringArray(r["errors"]).join(" ") + " The download was deleted."
		return
	_dl_path = EnvPacksS.INSTALL_DIR + "/" + r["id"] + ".scn"
	_dl_state = "done"
	_dl_msg = "Saved." + (" The previous version was backed up." if r["replaced"] else "") + " It's in Settings > Personalization."
	if not r["warnings"].empty():
		_dl_msg += " Note: " + PoolStringArray(r["warnings"]).join(" ")

func _use_env(id):
	var m = _h.main
	m.set_background_style(m.envm.style_for(id))
	_h.show_page("store_app")

func _progress_text() -> String:
	if _bundle != null and _dl_state == "downloading":
		return _bundle.text() + (". Reading only." if _bundle.owns_file == false else ". Copying the package that came with OldUI-Go.")
	if _dl == null or not is_instance_valid(_dl):
		return "Starting..."
	var got = _dl.get_downloaded_bytes()
	var total = _dl.get_body_size()
	if total > 0:
		return "%.1f of %.1f MB (%d%%). You can leave this page; it keeps going." % [got / 1048576.0, total / 1048576.0, int(100.0 * got / total)]
	return "%.1f MB so far. You can leave this page; it keeps going." % (got / 1048576.0)

func _start_progress():
	_stop_progress()
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.connect("timeout", self, "_progress_tick")
	_h.main.add_child(_timer)
	_timer.start()

func _stop_progress():
	if _timer and is_instance_valid(_timer):
		_timer.stop()
		_timer.queue_free()
	_timer = null

func _progress_tick():
	if _status_row and is_instance_valid(_status_row) and _dl_state == "downloading":
		var sub = _status_row.get_node_or_null("Subtitle")
		if sub:
			sub.text = _progress_text()

func _cancel_download():
	if _bundle != null:
		_bundle.cancel()
		_bundle = null
	if _dl and is_instance_valid(_dl):
		_dl.cancel_request()
		_dl.queue_free()
	_dl = null
	_stop_progress()
	var d = Directory.new()
	if _dl_path != "" and d.file_exists(_dl_path):
		d.remove(_dl_path)
	_dl_state = ""
	_h.show_page("store_app")

func _install_pressed():
	if _confirm and OS.get_ticks_msec() - _confirm_t < 8000:
		_confirm = false
		_do_install()
	else:
		_confirm = true
		_confirm_t = OS.get_ticks_msec()
		_h.show_page("store_app")

func _uninstall_installed():
	var a = entry(_dl_id)
	var pk = str(a.get("package", "")) if a else ""
	if pk != "" and Installer.plugin() != null:
		Installer.plugin().call("uninstallViaSystem", pk)
		_dl_state = "ready"
		_dl_msg = "Android's uninstall screen is open. When it's done, tap Install again."
		_h.show_page("store_app")

func _do_install():
	var m = _h.main
	if Installer.supported():
		var a = entry(_dl_id)
		_inst = Installer.new()
		_inst.begin(self, _dl_path, str(a.get("package", "")) if a else "")
		return
	var r = Bundled.install(_dl_path)
	_dl_state = r[0]
	_dl_msg = r[1]
	if r[0] == "installing":
		m.notify("install", "Installer opened", str(entry(_dl_id)["name"]), "page:store_app")
	_h.show_page("store_app")

func _launch_app(a):
	var m = _h.main
	if not Bundled.launch(m, str(a.get("package", ""))):
		_dl_id = str(a["id"])
		_dl_state = "failed"
		_dl_msg = "Opening apps only works on the headset."
		_h.show_page("store_app")

# after Android's installer: look again, and show the page with the app marked Installed
func _recheck():
	var m = _h.main
	if m.app_manager and m.app_manager.has_method("refresh_app_list"):
		m.app_manager.refresh_app_list()
	var a = entry(_dl_id)
	if a != null and installed_text(a) != "":
		_dl_state = "done"
		_dl_msg = "Installed. It's in the Library."
	_h.show_page("store_app")

# MainLauncher calls this when the launcher comes back to the front (for example after Android's installer)
func on_resume():
	if _dl_state == "installing" and _h != null and is_instance_valid(_h) and _h.visible and _h.page_id == "store_app":
		_recheck()

func file_there() -> bool:
	return File.new().file_exists(_dl_path)

# test hook for the PC rig (shows a page state without a headset)
func _debug_state(id, state: String, code: String, msg: String):
	_dl_id = str(id)
	_dl_state = state
	_dl_code = code
	_dl_msg = msg
	_h.show_page("store_app")
