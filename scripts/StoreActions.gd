extends Reference

# Stage YX.2: what happens when you press the Store's buttons: Get / Resume / Pause / Cancel / Install / Start / Uninstall.
# It owns the download manager (StoreDownloader), the bundled and local-file paths (StoreBundled / StoreLocal), Android's
# installer hand-off (StoreInstall), the compatibility check, and the download ledger. The Store window and the product
# page only ask it questions (view()) and call its actions; nothing here touches Settings.

const Bundled = preload("res://scripts/StoreBundled.gd")
const Local = preload("res://scripts/StoreLocal.gd")
const Installer = preload("res://scripts/StoreInstall.gd")
const Ledger = preload("res://scripts/StoreLedger.gd")
const DlS = preload("res://scripts/StoreDownloader.gd")

var core = null            # StoreCore
var _h = null              # the Store window (has main, visible, page_id, show_page)
var dl = null              # StoreDownloader node
var ledger = Ledger.new()
var _dl_id = ""            # the app the Store is busy with
var _dl_path = ""
var _dl_state = ""         # "", downloading, ready, failed, bad_hash, too_new, checking, installing, install_failed, done
var _dl_msg = ""
var _dl_code = ""
var _inst = null
var _bundle = null
var _timer = null
var _confirm = false
var _confirm_t = 0
var _status_row = null

func attach(c, window):
	core = c
	_h = window
	dl = DlS.new()
	dl.name = "StoreDownloader"
	window.add_child(dl)
	dl.connect("changed", self, "_on_job")

func user_dir() -> String:
	return "/sdcard/OldUI-Go/store" if OS.get_name() == "Android" else "user://store"

func _target_path(a) -> String:
	return user_dir() + "/" + str(a["id"]) + ".apk"

func src_url(a) -> String:
	return str(a.get("apk_url", ""))

func has_source(a) -> bool:
	return Bundled.available(a) or Local.is_local(a) or (src_url(a) != "" and dl_url_ok(src_url(a)))

# https anywhere, or plain http only on this device / your own home network (for testing your own apps from a PC)
func dl_url_ok(url: String) -> bool:
	if url.begins_with("https://"):
		return true
	for p in ["http://localhost", "http://127.", "http://10.", "http://192.168."]:
		if url.begins_with(p):
			return true
	if url.begins_with("http://172."):
		var second = int(url.substr(11).split(".")[0])
		return second >= 16 and second <= 31
	return false

func open_source_page(id):
	var a = core.entry(str(id))
	if a != null:
		core.source.open_page(a)

# ---------------- compatibility (before anything is downloaded) ----------------
# {blocking, lines:[[text, kind]]} kind: ok | warn | bad. Only what the catalog or the APK's manifest really says.
func compat(a) -> Dictionary:
	var lines = []
	var blocking = false
	var have = Bundled.device_sdk()
	var need = int(a.get("min_sdk", 0))
	if need > 0:
		if need > have:
			blocking = true
			lines.append(["Needs Android API " + str(need) + " or newer. This headset has API " + str(have) + ", so Android would refuse to install it.", "bad"])
		else:
			lines.append(["Needs Android API " + str(need) + " or newer; this headset has API " + str(have) + ".", "ok"])
	var abis = a.get("abis", [])
	if typeof(abis) == TYPE_ARRAY and not abis.empty():
		if "arm64-v8a" in abis or "armeabi-v7a" in abis:
			lines.append(["Built for this headset's processor (" + PoolStringArray(abis).join(", ") + ").", "ok"])
		else:
			blocking = true
			lines.append(["Built only for " + PoolStringArray(abis).join(", ") + ". The Go's processor can't run that.", "bad"])
	var c = str(a.get("compat", "untested"))
	if c == "incompatible" and not blocking:
		lines.append(["Known not to work on the Go.", "bad"])
	return {"blocking": blocking, "lines": lines}

# ---------------- state shown on the product page ----------------
func mine(a) -> bool:
	return _dl_id == str(a["id"])

func file_ready(a) -> bool:
	return File.new().file_exists(_target_path(a))

# [phase, title, detail, 0..1 progress or -1]
func view(a) -> Array:
	if a == null:
		return ["idle", "", "", -1.0]
	var id = str(a["id"])
	var st = _dl_state if mine(a) else ""
	var inst_txt = core.installed_text(a)
	if st == "" or st == "done":
		if inst_txt != "" and str(a.get("package", "")) != "":
			return ["installed", inst_txt, "", -1.0]
	if st == "downloading":
		return _downloading_view(a)
	if st == "ready":
		return ["ready", "Downloaded and checked", _dl_msg, 1.0]
	if st == "failed":
		return ["failed", "Download failed", _dl_msg, -1.0]
	if st == "bad_hash":
		return ["failed", "The file doesn't match its checksum", "It was deleted. It isn't the exact build this entry expects.", -1.0]
	if st == "too_new":
		return ["incompatible", "Can't be installed on this headset", _dl_msg, -1.0]
	if st == "checking":
		return ["checking", "Asking Android if this headset can take it", _dl_msg, -1.0]
	if st == "installing":
		return ["installing", "Waiting for Android's installer", _dl_msg, -1.0]
	if st == "install_failed":
		return ["install_failed", "Android can't install this file", _dl_msg, -1.0]
	if st == "done":
		return ["done", "Install finished", _dl_msg, -1.0]
	var rep = compat(a)
	if rep["blocking"]:
		return ["incompatible", "Can't be installed on this headset", str(rep["lines"][0][0]), -1.0]
	if Local.is_local(a):
		return ["idle", "", "", -1.0]
	if file_ready(a):
		return ["ready", "Downloaded earlier and still here", "Checked when it was saved.", 1.0]
	if Bundled.available(a):
		return ["idle", "", "", -1.0]
	var part = dl.partial_bytes(_target_path(a)) if dl != null else 0
	if part > 0:
		return ["partial", "Download paused", "%.1f MB saved so far. Resume continues where it stopped." % (part / 1048576.0), -1.0]
	if not has_source(a):
		return ["no_source", "No download here", "This entry has no verified direct download. Use the developer's page in More Info.", -1.0]
	return ["idle", "", "", -1.0]

func _downloading_view(a) -> Array:
	if _bundle != null:
		return ["downloading", "Copying the package that came with Horizon Classic", _bundle.text(), _bundle.progress]
	var j = dl.job if dl != null else {}
	var s = str(j.get("state", "connecting"))
	var got = float(j.get("bytes", 0))
	var tot = float(j.get("total", 0))
	var frac = (got / tot) if tot > 0 else -1.0
	var title = "Connecting..."
	if s == "downloading":
		title = "Downloading"
	elif s == "verifying":
		title = "Checking the file"
	elif s == "retrying":
		title = "Connection interrupted. Trying again (" + str(int(j.get("attempt", 1))) + " of 4)"
	var d = ""
	if tot > 0:
		d = "%.1f of %.1f MB" % [got / 1048576.0, tot / 1048576.0]
	elif got > 0:
		d = "%.1f MB so far" % (got / 1048576.0)
	var sp = float(j.get("speed", 0))
	if s == "downloading" and sp > 1024 and tot > 0:
		d += "  ·  %.1f MB/s  ·  about %s left" % [sp / 1048576.0, _eta((tot - got) / sp)]
	if s == "retrying":
		d = str(j.get("message", ""))
	return ["downloading", title, d, frac]

func _eta(sec: float) -> String:
	if sec < 90:
		return str(int(ceil(sec))) + " s"
	return str(int(ceil(sec / 60.0))) + " min"

# [label, method, args] for the blue button at the bottom of the product page ("" method = disabled)
func primary(a) -> Array:
	if a == null:
		return ["Get", "", []]
	var v = view(a)
	match str(v[0]):
		"installed":
			return ["Start", "_launch", [a]]
		"downloading":
			return ["Working...", "", []]
		"ready":
			return ["Tap again to install" if confirm_armed() else "Install", "install_pressed", []]
		"failed":
			return ["Try again", "get_app", [str(a["id"])]]
		"checking":
			return ["Checking...", "", []]
		"installing":
			return ["Check again", "recheck", []]
		"install_failed":
			return ["Try again", "do_install", []]
		"incompatible":
			return ["Can't install here", "", []]
		"partial":
			return ["Resume", "get_app", [str(a["id"])]]
		"no_source":
			return ["No download here", "", []]
		"done":
			return ["Start", "_launch", [a]]
	if Local.is_local(a):
		return ["Find and check", "get_app", [str(a["id"])]]
	return ["Get", "get_app", [str(a["id"])]]

# ---------------- getting a file ----------------
func get_app(id):
	var a = core.entry(str(id))
	if a == null:
		return
	if _dl_state == "downloading" and _dl_id == str(id):
		return                                   # already on it: a second press does nothing
	if dl.is_active() and dl.active_id() != str(id):
		_h._note("Another download is running (" + str(core.entry(dl.active_id())["name"]) + "). Wait for it, or pause it first.")
		return
	_confirm = false
	if Local.is_local(a):
		_bundle = Local.new()
		_bundle.start(self, a)
		_start_progress()
		_changed()
		return
	if Bundled.is_bundled(a) and Bundled.available(a):
		_bundle = Bundled.new()
		_bundle.start(self, a)
		_start_progress()
		_changed()
		return
	var rep = compat(a)
	if rep["blocking"]:
		_fail_state("This headset can't run it: " + str(rep["lines"][0][0]), "")
		_dl_id = str(id)
		_changed()
		return
	var url = src_url(a)
	if url == "" or not core.url_ok(url):
		_dl_id = str(id)
		_fail_state("This entry has no verified direct download. Open the developer's page from More Info.", "no_source")
		_changed()
		return
	_dl_id = str(id)
	_dl_path = _target_path(a)
	_dl_state = "downloading"
	_dl_msg = ""
	_dl_code = ""
	var r = dl.start(str(id), url, _dl_path, str(a.get("sha256", "")), int(a.get("size_bytes", 0)))
	if r == "bad":
		_fail_state("Couldn't start the download.", "bad")
	_changed()

func _fail_state(msg: String, code: String):
	_dl_state = "failed"
	_dl_msg = msg
	_dl_code = code

func _on_job(st):
	var a = core.entry(dl.job_id)
	if a == null:
		return
	var s = str(st.get("state", ""))
	if s == "done":
		_dl_id = str(a["id"])
		_dl_path = str(st.get("path", _dl_path))
		_dl_state = "ready"
		_dl_msg = ("Reused the file you already had. " if bool(st.get("cached", false)) else ("Resumed and finished. " if bool(st.get("resumed", false)) else "")) + "SHA-256 " + str(st.get("sha256", "")).substr(0, 16) + "..." + (" matches the catalog." if str(a.get("sha256", "")) != "" else " recorded (the catalog has none to compare).")
		ledger.record_download(a, st)
		if core.main() != null and core.main().get("notifications") and core.main().notifications:
			core.main().notifications.post("download", "Download ready", str(a["name"]), "tab:store")
	elif s == "failed":
		_dl_id = str(a["id"])
		_dl_state = "failed"
		_dl_code = str(st.get("code", ""))
		_dl_msg = str(st.get("message", ""))
		if _dl_code == "bad_hash":
			_dl_state = "bad_hash"
	elif s == "cancelled":
		if _dl_id == str(a["id"]):
			_dl_state = ""
	_changed()

func pause():
	if dl != null and dl.is_active():
		dl.cancel(false)
	if _bundle != null:
		_bundle.cancel()
		_bundle = null
		_stop_progress()
		_dl_state = ""
		_changed()

func cancel_download():
	if _bundle != null:
		pause()
		return
	if dl != null and dl.is_active():
		dl.cancel(true)
	elif _dl_id != "":
		var a = core.entry(_dl_id)
		if a != null:
			dl.discard_partial(_target_path(a))
	_dl_state = ""
	_changed()

func delete_file(id):
	var a = core.entry(str(id))
	if a == null:
		return
	var d = Directory.new()
	d.remove(_target_path(a))
	dl.discard_partial(_target_path(a))
	ledger.forget(str(id))
	if _dl_id == str(id):
		_dl_state = ""
		_dl_msg = ""
	_changed()

func start_over(id):
	var a = core.entry(str(id))
	if a != null:
		dl.discard_partial(_target_path(a))
	_dl_state = ""
	get_app(id)

# ---------------- installing ----------------
func install_pressed():
	if _confirm and OS.get_ticks_msec() - _confirm_t < 8000:
		_confirm = false
		do_install()
	else:
		_confirm = true
		_confirm_t = OS.get_ticks_msec()
		if _h != null and is_instance_valid(_h):
			_h.show_page(_h.page_id)      # the button and the note change, so rebuild the page

func confirm_armed() -> bool:
	return _confirm and OS.get_ticks_msec() - _confirm_t < 8000

func do_install():
	var a = core.entry(_dl_id)
	if a != null:
		_dl_path = _target_path(a) if _dl_path == "" else _dl_path
		ledger.record_install_handoff(str(a["id"]))
	if Installer.supported():
		_inst = Installer.new()
		_inst.begin(self, _dl_path, str(a.get("package", "")) if a else "")
		return
	var r = Bundled.install(_dl_path)
	_dl_state = r[0]
	_dl_msg = r[1]
	_changed()

# The Go has no Security page, and Android's own "install blocked" pop-up can't be pressed in VR. So: one tap here flips
# Android's "Unknown sources" switch through the headset's own debug bridge (same one the Files app installs with).
# Installing still asks Android's confirmation screen afterwards. Falls back to opening Android's settings page.
func allow_installs():
	var p = Installer.plugin()
	if p == null:
		_dl_msg = "The app manager part of this build isn't loaded. " + Installer.methods_seen()
		_changed()
		return
	# don't trust has_method alone: try the call, and only explain if nothing came back
	var r0 = p.call("allowUnknownSources")
	if r0 == null:
		_dl_msg = "The app on this headset didn't answer allowUnknownSources (version " + str(load("res://scripts/SettingsPages.gd").OLDUI_VERSION) + "). " + Installer.methods_seen()
		_changed()
		return
	var r = str(r0)
	if r == "ok":
		_dl_state = "ready"
		_dl_code = ""
		_dl_msg = "Unknown sources is on now. Tap Install."
	elif r == "no_adb":
		_dl_msg = "The headset's debug bridge isn't reachable, so the switch can't be flipped from here. On a PC with the headset plugged in, run:  adb shell settings put global install_non_market_apps 1   then tap Try again. (Installing from the Files app doesn't need this.)"
	else:
		_dl_msg = "Android didn't accept the change. On a PC with the headset plugged in, run:  adb shell settings put global install_non_market_apps 1   then tap Try again."
	_changed()

# Opens the Android page where OldUI-Go is allowed to install apps (the page the blocked pop-up's Settings button leads to),
# as a normal screen. Works on any headset that has such a page; says which page it found.
func open_install_settings():
	var p = Installer.plugin()
	if p == null:
		_dl_msg = "The app manager part of this build isn't loaded. " + Installer.methods_seen()
		_changed()
		return
	var r0 = p.call("openInstallPermissionSettings")
	if r0 == null:
		_dl_msg = "The app on this headset didn't answer openInstallPermissionSettings (version " + str(load("res://scripts/SettingsPages.gd").OLDUI_VERSION) + "). " + Installer.methods_seen()
		_changed()
		return
	var r = str(r0)
	match r:
		"per_app":
			_dl_msg = "Android's \"Install unknown apps\" page is open. Switch on \"Allow from this source\" for Horizon Classic, go back, then tap Try again."
		"security":
			_dl_msg = "Android's Security page is open. Switch on \"Unknown sources\", go back, then tap Try again."
		"app_info":
			_dl_msg = "This headset has no install-permission page, so Android's App info page opened instead. Look for an install permission there; if there isn't one, use Allow with debug bridge."
		"settings":
			_dl_msg = "This headset has no install-permission page; its main Settings opened. If you can't find the switch there, use Allow with debug bridge."
		_:
			_dl_msg = "Android's settings couldn't be opened. Use Allow with debug bridge."
	_changed()

func uninstall_installed():
	var a = core.entry(_dl_id)
	var pk = str(a.get("package", "")) if a else ""
	if pk != "" and Installer.plugin() != null:
		Installer.plugin().call("uninstallViaSystem", pk)
		_dl_state = "ready"
		_dl_msg = "Android's uninstall screen is open. When it's done, tap Install again."
		_changed()

func uninstall_app(a):
	var pk = str(a.get("package", ""))
	if pk != "" and Installer.plugin() != null:
		Installer.plugin().call("uninstallViaSystem", pk)

func _launch(a):
	if not Bundled.launch(core.main(), str(a.get("package", ""))):
		_dl_id = str(a["id"])
		_fail_state("Opening apps only works on the headset.", "")
		_changed()

func recheck():
	var m = core.main()
	if m.app_manager and m.app_manager.has_method("refresh_app_list"):
		m.app_manager.refresh_app_list()
	var a = core.entry(_dl_id)
	if a != null and core.installed_text(a) != "":
		_dl_state = "done"
		_dl_msg = "Installed. It's in the Library."
	_changed()

func on_resume():
	if _dl_state == "installing" and _h != null and is_instance_valid(_h) and _h.visible:
		recheck()

# ---------------- plumbing shared with StoreBundled / StoreLocal / StoreInstall ----------------
func node():
	return _h

func changed():
	_changed()

func update_install_text():
	var row = _status_row
	if row and is_instance_valid(row):
		var sub = row.get_node_or_null("Detail")
		if sub:
			sub.text = _dl_msg

func _changed():
	if _h != null and is_instance_valid(_h):
		_h.store_changed()

func _start_progress():
	_stop_progress()
	_timer = Timer.new()
	_timer.wait_time = 0.4
	_timer.connect("timeout", self, "_progress_tick")
	_h.add_child(_timer)
	_timer.start()

func _stop_progress():
	if _timer and is_instance_valid(_timer):
		_timer.stop()
		_timer.queue_free()
	_timer = null

func _progress_tick():
	_h.store_progress()

# StoreBundled / StoreLocal finished or failed
func bundled_done():
	_bundle = null
