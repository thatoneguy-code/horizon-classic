extends Reference
# Settings > Personalization > Manage environments: import, replace, back up, restore and remove environments
# from inside the headset. Pages: "envmanage" (list + import) and "envitem" (one environment).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Packs = preload("res://scripts/EnvPacks.gd")
const Validator = preload("res://scripts/EnvValidator.gd")

const PAGES = ["envmanage", "envitem"]
var item_id = ""
var result_lines = []      # what the last import/restore did, shown at the top of the page
var result_bad = false
var _h = null
var _items = []            # inbox listing for the current page

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, id: String):
	_h = h
	if id == "envmanage":
		_page_list(h)
	else:
		_page_item(h)

func _packs():
	return Packs.new(_h.main.envm)

func _show_result(h):
	if result_lines.empty():
		return
	for l in result_lines:
		h._note(l, Color(1, 0.55, 0.5, 1) if result_bad else Color(0.5, 0.85, 0.55, 1))

func _page_list(h):
	var envm = h.main.envm
	_show_result(h)
	h.col.add_child(UIKit.section("Import environments"))
	h._note("Put an environment's .scn (plus optional <name>.json and <name>.jpg) in one of these folders, then tap Look for files. No computer needed if you downloaded it on the headset: Downloads is checked too.")
	h._note("Folders: " + PoolStringArray(Packs.INBOXES).join("   "))
	var look = UIKit.row("Look for files", "Checks the folders above")
	UIKit.add_chevron(look)
	look.connect("pressed", self, "_look")
	h.col.add_child(look)
	_items = _packs().inbox_items()
	if _items.empty():
		h._note("Nothing waiting right now. (If you just copied a file, tap Look for files again.)")
	for i in range(_items.size()):
		var it = _items[i]
		var title = ("Replace " if envm.is_installed(it["id"]) else "Import ") + (it["name"] if it["name"] != "" else it["file"])
		var sub = "%.1f MB   id: %s   %s" % [it["mb"], it["id"], it["dir"]]
		var r = UIKit.row(title, sub)
		UIKit.add_value(r, "Check and install")
		r.connect("pressed", self, "_import", [i])
		h.col.add_child(r)
	h.col.add_child(UIKit.section("Your environments"))
	var ids = _all_ids(envm)
	for id in ids:
		var e = envm.entry(id)
		var nm = e["name"] if e != null else id
		var tag = "Bundled"
		if envm.is_override(id):
			tag = "Replaced by your copy"
		elif envm.is_user_installed(id):
			tag = "Installed by you"
		elif not envm.is_builtin(id):
			tag = "Found on storage"
		var sub = tag + (("   " + _k(int(e["tris"])) + " triangles") if e != null and int(e["tris"]) > 0 else "")
		if Packs.is_favorite(id):
			nm = "* " + nm
		var r2 = UIKit.row(nm, sub)
		UIKit.add_chevron(r2)
		r2.connect("pressed", self, "_open_item", [id])
		h.col.add_child(r2)

func _all_ids(envm) -> Array:
	var ids = []
	for id in envm.builtin_ids():
		ids.append(id)
	for id in envm.found.keys():
		if not (id in ids):
			ids.append(id)
	var extra = envm.custom.keys()
	extra.sort()
	for id in extra:
		if not (id in ids):
			ids.append(id)
	return ids

func _look():
	_h.show_page("envmanage")

func _open_item(id):
	item_id = id
	result_lines = []
	_h.show_page("envitem")

func _import(i):
	if i >= _items.size():
		return
	var it = _items[i]
	var r = _packs().install(it["path"], {}, it["thumb"])
	_report(r, it["file"])
	_h.show_page("envmanage")

func _report(r: Dictionary, label: String):
	result_lines = []
	result_bad = not r["ok"]
	if r["ok"]:
		result_lines.append("Installed " + label + " as '" + r["id"] + "'." + (" The old version was backed up." if r["replaced"] else ""))
		var sm = Validator.summary(r)
		if sm != "":
			result_lines.append(sm)
		for w in r["warnings"]:
			result_lines.append("Note: " + w)
		_reload_if_current(r["id"])
	else:
		result_lines.append("Not imported: " + label + ". Nothing was changed.")
		for e in r["errors"]:
			result_lines.append(e)

# if the environment that just changed is the one on screen, show the new one
func _reload_if_current(id):
	var m = _h.main
	if m.current_background == m.envm.style_for(id):
		m.set_background_style(m.envm.style_for(id))

func _page_item(h):
	var main = h.main
	var envm = main.envm
	var id = item_id
	var e = envm.entry(id)
	if e == null and not envm.is_installed(id):
		h._note("That environment isn't installed any more.")
		var bk = UIKit.row("Back to the list", "")
		bk.connect("pressed", h, "show_page", ["envmanage"])
		h.col.add_child(bk)
		return
	_show_result(h)
	var nm = e["name"] if e != null else id
	h.col.add_child(UIKit.section(nm))
	if e != null and e.has("desc"):
		h._note(str(e["desc"]))
	var lines = []
	var path = envm.path_for(id)
	lines.append("File: " + path)
	if e != null:
		for k in ["author", "version", "license", "source"]:
			if e.has(k):
				lines.append(k.capitalize() + ": " + str(e[k]))
	for l in lines:
		h._note(l)
	var use = UIKit.row("Use this environment", "Switch the background now" if envm.is_installed(id) else "Not installed", envm.is_installed(id))
	use.connect("pressed", self, "_use", [id])
	h.col.add_child(use)
	var fav = Packs.is_favorite(id)
	var fr = UIKit.row("Remove from favorites" if fav else "Add to favorites", "Favorites are listed first in Personalization")
	fr.connect("pressed", self, "_fav", [id])
	h.col.add_child(fr)
	# replacement waiting in an inbox with the same id
	for it in _packs().inbox_items():
		if it["id"] == id:
			var rp = UIKit.row("Replace with " + it["file"], "%.1f MB from %s. The current version is backed up first." % [it["mb"], it["dir"]])
			rp.connect("pressed", self, "_replace", [it["path"], it["thumb"], it["file"]])
			h.col.add_child(rp)
	if envm.is_user_installed(id):
		var rm = UIKit.row("Remove my copy" + (" (bundled version comes back)" if envm.is_builtin(id) else ""), "Backed up first, so it can be restored")
		rm.connect("pressed", self, "_remove", [id])
		h.col.add_child(rm)
	var baks = _packs().backups(id)
	if baks.size() > 0:
		h.col.add_child(UIKit.section("Backups (newest first)"))
		for b in baks:
			var br = UIKit.row("Restore " + _nice_stamp(b), "Puts this version back. The current one is backed up first.")
			br.connect("pressed", self, "_restore", [id, b])
			h.col.add_child(br)
	var ex = UIKit.row("Export as a pack", "Copies the scene, manifest and thumbnail to " + ("/sdcard/OldUI-Go/export/" + id if OS.get_name() == "Android" else "user://export/" + id) + " so you can edit it and import it back")
	ex.connect("pressed", self, "_export", [id])
	h.col.add_child(ex)
	var back = UIKit.row("Back to the list", "")
	back.connect("pressed", h, "show_page", ["envmanage"])
	h.col.add_child(back)

func _export(id):
	var r = _packs().export_pack(id)
	result_bad = not r["ok"]
	result_lines = ["Exported to " + r["dir"]] if r["ok"] else ["Couldn't export: " + r["error"]]
	_h.show_page("envitem")

func _nice_stamp(s: String) -> String:
	if s.length() >= 15:
		return s.substr(0, 4) + "-" + s.substr(4, 2) + "-" + s.substr(6, 2) + " " + s.substr(9, 2) + ":" + s.substr(11, 2)
	return s

func _use(id):
	var m = _h.main
	result_lines = []
	m.set_background_style(m.envm.style_for(id))
	_h.show_page("envitem")

func _fav(id):
	Packs.toggle_favorite(id)
	_h.show_page("envitem")

func _replace(path, thumb, label):
	var r = _packs().install(path, {}, thumb)
	_report(r, label)
	_h.show_page("envitem")

func _remove(id):
	var m = _h.main
	var was_current = m.current_background == m.envm.style_for(id)
	var ok = _packs().remove(id)
	result_bad = not ok
	result_lines = ["Removed. A backup was kept." if ok else "Couldn't remove it (backup failed, so nothing was deleted)."]
	if ok and was_current:
		if m.envm.is_installed(id):
			m.set_background_style(m.envm.style_for(id))      # the bundled one takes over
		else:
			m.set_background_style("dome")
	_h.show_page("envitem" if m.envm.is_installed(id) else "envmanage")

func _restore(id, stamp):
	var r = _packs().restore(id, stamp)
	result_bad = not r["ok"]
	result_lines = ["Restored " + _nice_stamp(stamp) + "."] if r["ok"] else ["Couldn't restore: " + PoolStringArray(r["errors"]).join(" ")]
	if r["ok"]:
		_reload_if_current(id)
	_h.show_page("envitem")

static func _k(n: int) -> String:
	return Validator._k(n)
