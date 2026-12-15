extends Reference

# Environment diagnostics: says exactly what the launcher can and can't see, per folder and per file, why a file was
# accepted or rejected, whether its thumbnail decodes and whether the scene really loads. The same report is written to
# /sdcard/OldUI-Go/envdiag.txt (pull it with: adb pull /sdcard/OldUI-Go/envdiag.txt).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

const PAGES = ["envdiag"]
var load_tests = {}     # id -> text of the last real load test
var _h = null
var _busy = false

func has_page(id: String) -> bool:
	return id in PAGES

# ---- the report -----------------------------------------------------------------------------------------
func header_ok(path: String) -> String:
	var f = File.new()
	var e = f.open(path, File.READ)
	if e != OK:
		return "can't read file (" + _err(e) + ")"
	var n = f.get_len()
	var head = f.get_buffer(4).get_string_from_ascii() if n >= 4 else ""
	f.close()
	var mb = "%.1f MB" % (n / 1048576.0)
	if n == 0:
		return mb + ", EMPTY FILE (the copy probably failed)"
	if path.get_extension().to_lower() in ["scn", "res"]:
		if head == "RSRC" or head == "RSCC":
			return mb + ", valid Godot header"
		return mb + ", NOT a Godot binary resource (header '" + head + "')"
	return mb

func _err(e: int) -> String:
	return "error " + str(e) + (" no permission" if e == ERR_FILE_NO_PERMISSION else (" not found" if e == ERR_FILE_NOT_FOUND else ""))

func thumb_state(envm, id: String) -> String:
	var t = envm.thumb_for(id)
	if t != null:
		return "ok %dx%d" % [t.get_width(), t.get_height()]
	if envm.thumb_errors.has(id):
		return "FAILED: " + envm.thumb_errors[id]
	return "none found (a letter tile is used)"

func report(envm) -> String:
	var L = []
	L.append("Horizon Classic environment report")
	L.append("Platform: " + OS.get_name() + "   user dir: " + OS.get_user_data_dir())
	var gp = envm.granted_list()
	L.append("Permissions granted: " + (PoolStringArray(gp).join(", ") if not gp.empty() else "(none reported)"))
	L.append("Shared storage readable: " + ("yes" if envm.storage_readable() else "NO - the app can't see /sdcard"))
	L.append("Permission request: " + (envm.perm_note if envm.perm_note != "" else "not needed / not made"))
	L.append("")
	L.append("Folders searched:")
	for info in envm.scan_log:
		if info["skipped"] != "":
			L.append("  - " + info["dir"] + "  (skipped: " + info["skipped"] + ")")
			continue
		L.append("  - " + info["dir"] + "  " + info["open"])
		for rec in info["files"]:
			L.append("      " + rec["name"] + "  ->  " + rec["result"])
	L.append("")
	L.append("Installed environments: " + str(envm.installed_count()) + " of 22, custom: " + str(envm.custom.size()))
	var ids = envm.found.keys() + envm.custom.keys()
	ids.sort()
	for id in ids:
		var p = envm.path_for(id)
		L.append("  " + id + "   " + p)
		L.append("      file: " + header_ok(p))
		L.append("      thumbnail: " + thumb_state(envm, id))
		L.append("      load test: " + load_tests.get(id, "not run yet"))
	var ll = envm.last_load
	if not ll.empty():
		L.append("")
		L.append("Last real load: " + str(ll.get("style", "")) + "  " + ("ok in %d ms" % ll["ms"] if ll.get("ok", false) else "FAILED: " + str(ll.get("error", ""))))
		if not envm.fix_stats.empty():
			L.append("Load-time repairs: " + str(envm.fix_stats["scaled"]) + " far objects pulled inside the camera range (" + str(envm.fix_stats["sky"]) + " of them sky), " + str(envm.fix_stats["alpha"]) + " see-through surfaces fixed, sky panorama " + ("on" if envm.sky_on else "off"))
	return PoolStringArray(L).join("\n")

# writes the report where adb can reach it; returns the paths that worked
func write(envm) -> Array:
	var txt = report(envm)
	var ok = []
	for p in envm.REPORT_PATHS:
		if p.begins_with("/") and OS.get_name() != "Android":
			continue
		var d = Directory.new()
		d.make_dir_recursive(p.get_base_dir())
		var f = File.new()
		if f.open(p, File.WRITE) == OK:
			f.store_string(txt)
			f.close()
			ok.append(p)
	return ok

# actually loads the scene (what the launcher does when you pick the card), counts what is in it, then frees it
func test_load(envm, id: String) -> String:
	var p = envm.path_for(id)
	if p == "":
		return "not installed"
	var t0 = OS.get_ticks_msec()
	var res = load(p)
	var ms = OS.get_ticks_msec() - t0
	if res == null:
		return "FAILED: load() returned nothing (%d ms)" % ms
	var out = "loaded in %d ms (%s)" % [ms, res.get_class()]
	if res is PackedScene:
		var n = res.instance()
		if n == null:
			return out + ", but couldn't be instanced"
		var c = _count(n)
		out += ", %d meshes, %d triangles" % [c[0], c[1]]
		n.free()
	return out

func _count(n) -> Array:
	var m = 0
	var tr = 0
	if n is MeshInstance and n.mesh:
		m = 1
		for i in range(n.mesh.get_surface_count()):
			var arr = n.mesh.surface_get_arrays(i)
			if arr.size() > 8 and arr[8] != null:
				tr += arr[8].size() / 3
			elif arr.size() > 0 and arr[0] != null:
				tr += arr[0].size() / 3
	for c in n.get_children():
		var r = _count(c)
		m += r[0]
		tr += r[1]
	return [m, tr]

# ---- the page ---------------------------------------------------------------------------------------------
func build(h, id: String):
	_h = h
	var envm = h.main.envm
	envm.scan()
	h._note("What Horizon Classic can see, file by file. Nothing here is guessed: each line is a real check done just now.")
	h.col.add_child(UIKit.section("Summary"))
	var android = OS.get_name() == "Android"
	var readable = envm.storage_readable()
	_status(h, "Storage access", "Needed to read /sdcard/OldUI-Go/environments on Android 6+", "Granted" if readable else "Missing", readable)
	var any_dir = false
	for info in envm.scan_log:
		if info["files"].size() > 0:
			any_dir = true
	_status(h, "Environment folder", "Found files in at least one search folder", "Found" if any_dir else "Empty / unreadable", any_dir)
	var n = envm.installed_count() + envm.custom.size()
	_status(h, "Environments recognised", str(envm.installed_count()) + " from the catalog, " + str(envm.custom.size()) + " custom", str(n), n > 0)
	var th_ok = 0
	for k in envm.found.keys() + envm.custom.keys():
		if envm.thumb_for(k) != null:
			th_ok += 1
	_status(h, "Thumbnails", "Optional pictures that decoded (a letter tile is used when missing)", str(th_ok) + " of " + str(n), true)
	if android and not readable:
		h.col.add_child(UIKit.section("Fix"))
		h._note("Tap Allow storage access and accept the prompt. If no prompt appears, run this once in PowerShell, then reopen Horizon Classic:", Color(1, 0.8, 0.4, 1))
		h._note("adb shell pm grant " + envm.PKG + " android.permission.WRITE_EXTERNAL_STORAGE", Color(1, 1, 1, 1))
	h.col.add_child(UIKit.section("Actions"))
	_action(h, "Allow storage access", "Asks Android for permission to read the headset's storage", "_do_perm")
	_action(h, "Scan again", "Looks through every folder again", "_do_scan")
	_action(h, "Test-load installed environments", "Really loads each one and reports time and size (can take a few seconds)", "_do_test")
	_action(h, "Save report file", "Writes envdiag.txt so you can adb pull it", "_do_save")
	h.col.add_child(UIKit.section("Report"))
	var panel = Panel.new()
	panel.add_stylebox_override("panel", UIKit.flat(UIKit.card(), 16))
	var l = UIKit.label(report(envm), "f_small", Color(0.9, 0.92, 0.95, 1))
	l.autowrap = true
	l.anchor_right = 1.0
	l.margin_left = 20
	l.margin_right = -20
	l.margin_top = 16
	panel.add_child(l)
	var lines = report(envm).split("\n").size()
	panel.rect_min_size = Vector2(0, 34 + lines * 30)
	h.col.add_child(panel)

func _status(h, title: String, sub: String, value: String, good: bool):
	var r = UIKit.row(title, sub, false)
	var v = UIKit.add_value(r, value)
	v.add_color_override("font_color", Color(0.45, 0.85, 0.5, 1) if good else Color(1, 0.6, 0.4, 1))
	h.col.add_child(r)

func _action(h, title: String, sub: String, method: String):
	var r = UIKit.row(title, sub)
	r.connect("pressed", self, method)
	h.col.add_child(r)

func _do_perm():
	var envm = _h.main.envm
	envm.request_storage(true)
	envm.poll_after_permission()
	_h.status_msg = "Permission requested. Accept the prompt, then this page refreshes."
	_h.show_page("envdiag")

func _do_scan():
	_h.show_page("envdiag")

func _do_save():
	var w = write(_h.main.envm)
	_h.status_msg = ("Saved: " + PoolStringArray(w).join("  ")) if not w.empty() else "Couldn't write the report file (no writable folder)"
	_h.show_page("envdiag")

func _do_test():
	if _busy:
		return
	_busy = true
	var envm = _h.main.envm
	_h.status_msg = "Testing..."
	var ids = envm.found.keys() + envm.custom.keys()
	ids.sort()
	for id in ids:
		load_tests[id] = test_load(envm, id)
	_busy = false
	write(envm)
	_h.show_page("envdiag")
