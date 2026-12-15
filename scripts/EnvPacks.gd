extends Reference

# Installing, replacing, backing up and removing environments from inside the headset (no ADB, no rebuild).
#
# Layout:  user://environments/<id>.scn  + <id>.json (manifest) + <id>.jpg|png (thumbnail)
#          user://environments/_backups/<id>/<timestamp>/<files>      (last KEEP_BACKUPS kept)
# A file in user://environments wins over a bundled one with the same id, so replacing a bundled environment
# is just installing a new one; removing it brings the bundled one back.
# Inboxes (looked at only when asked): user://import, /sdcard/OldUI-Go/import, /sdcard/Download

const EnvManagerLegacy = preload("res://scripts/EnvManager.gd")
const Validator = preload("res://scripts/EnvValidator.gd")
const INSTALL_DIR = "user://environments"
const BACKUP_DIR = "user://environments/_backups"
const INBOXES = ["user://import", "/sdcard/OldUI-Go/import", "/sdcard/Download"]
const KEEP_BACKUPS = 5
const THUMB_EXTS = ["jpg", "jpeg", "png"]

var envm = null

func _init(e = null):
	envm = e

static func sanitize_id(s: String) -> String:
	var t = s.to_lower().replace(" ", "-").replace("_", "-")
	var out = ""
	for i in range(t.length()):
		var c = t[i]
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "-":
			out += c
	while out.find("--") >= 0:
		out = out.replace("--", "-")
	return out.strip_edges().trim_prefix("-").trim_suffix("-")

static func read_json(path: String) -> Dictionary:
	var f = File.new()
	if not f.file_exists(path) or f.open(path, File.READ) != OK:
		return {}
	var r = JSON.parse(f.get_as_text())
	f.close()
	if r.error == OK and typeof(r.result) == TYPE_DICTIONARY:
		return r.result
	return {}

static func write_json(path: String, d: Dictionary) -> bool:
	var f = File.new()
	if f.open(path, File.WRITE) != OK:
		return false
	f.store_string(JSON.print(d, "  "))
	f.close()
	return true

static func sibling(path: String, ext: String) -> String:
	return path.get_basename() + "." + ext

static func thumb_next_to(path: String) -> String:
	var f = File.new()
	for e in THUMB_EXTS:
		if f.file_exists(sibling(path, e)):
			return sibling(path, e)
	return ""

# ---- what is waiting in the inboxes ------------------------------------------------------------------
func inbox_items() -> Array:
	var out = []
	for dir_path in INBOXES:
		var d = Directory.new()
		if d.open(dir_path) != OK:
			continue
		d.list_dir_begin(true)
		var fn = d.get_next()
		while fn != "":
			if not d.current_is_dir() and fn.get_extension().to_lower() in ["scn", "tscn"]:
				var p = dir_path + "/" + fn
				var mf = read_json(sibling(p, "json"))
				var id = sanitize_id(str(mf.get("id", fn.get_basename())))
				var f = File.new()
				var mb = 0.0
				if f.open(p, File.READ) == OK:
					mb = f.get_len() / 1048576.0
					f.close()
				out.append({"id": id, "file": fn, "path": p, "mb": mb, "name": str(mf.get("name", "")), "has_manifest": not mf.empty(), "thumb": thumb_next_to(p), "dir": dir_path})
			fn = d.get_next()
		d.list_dir_end()
	return out

# ---- install / replace --------------------------------------------------------------------------------
# meta may carry name/description/author/version/license/source/id; the file's own manifest fills the gaps.
func install(scn_path: String, meta: Dictionary = {}, thumb_path: String = "") -> Dictionary:
	var res = {"ok": false, "id": "", "errors": [], "warnings": [], "replaced": false, "backup": "", "stats": {}}
	var mf = read_json(sibling(scn_path, "json"))
	for k in meta:
		mf[k] = meta[k]
	var id = sanitize_id(str(mf.get("id", scn_path.get_file().get_basename())))
	if id == "" or id.begins_with("_"):
		res["errors"].append("The file name doesn't make a usable environment id.")
		return res
	res["id"] = id
	var v = Validator.validate(scn_path)
	res["errors"] = v["errors"]
	res["warnings"] = v["warnings"]
	res["stats"] = v["stats"]
	if not v["ok"]:
		return res            # nothing was touched
	var dir = Directory.new()
	dir.make_dir_recursive(INSTALL_DIR)
	var dest = INSTALL_DIR + "/" + id + ".scn"
	if dir.file_exists(dest):
		var b = backup(id)
		res["replaced"] = true
		res["backup"] = b
		if b == "":
			res["errors"].append("Couldn't back up the current version, so nothing was replaced.")
			return res
	var tmp = dest + ".part"
	if dir.copy(scn_path, tmp) != OK:
		res["errors"].append("Couldn't copy the file (is the headset's storage full?).")
		dir.remove(tmp)
		return res
	if dir.file_exists(dest):
		dir.remove(dest)
	if dir.rename(tmp, dest) != OK:
		res["errors"].append("Couldn't save the environment.")
		return res
	var st = v["stats"]
	var out_mf = {"format": 1, "id": id, "name": str(mf.get("name", id.replace("-", " ").capitalize())),
		"description": str(mf.get("description", "")), "author": str(mf.get("author", "")), "version": str(mf.get("version", "")),
		"license": str(mf.get("license", "")), "source": str(mf.get("source", "")),
		"tris": int(st.get("tris", 0)), "file_mb": st.get("file_mb", 0.0), "installed": OS.get_unix_time()}
	if typeof(mf.get("spawn", null)) == TYPE_DICTIONARY:
		out_mf["spawn"] = mf["spawn"]        # where the viewer stands (see EnvManager.spawn_for)
	write_json(INSTALL_DIR + "/" + id + ".json", out_mf)
	var tp = thumb_path if thumb_path != "" else thumb_next_to(scn_path)
	if tp != "":
		for e in THUMB_EXTS:
			dir.remove(INSTALL_DIR + "/" + id + "." + e)
		dir.copy(tp, INSTALL_DIR + "/" + id + "." + tp.get_extension().to_lower())
	if envm:
		envm.scan()
	res["ok"] = true
	return res

# ---- backups ------------------------------------------------------------------------------------------
func _stamp() -> String:
	var t = OS.get_datetime()
	return "%04d%02d%02d-%02d%02d%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]

# copies the installed files of id into _backups/<id>/<stamp>/. Returns the stamp, "" on failure.
func backup(id: String) -> String:
	var d = Directory.new()
	var base = INSTALL_DIR + "/" + id
	if not d.file_exists(base + ".scn"):
		return ""
	var stamp = _stamp()
	var dst = BACKUP_DIR + "/" + id + "/" + stamp
	var n = 2
	while d.dir_exists(dst):
		dst = BACKUP_DIR + "/" + id + "/" + stamp + "-" + str(n)
		n += 1
	if d.make_dir_recursive(dst) != OK:
		return ""
	for ext in ["scn", "json", "jpg", "jpeg", "png"]:
		if d.file_exists(base + "." + ext):
			if d.copy(base + "." + ext, dst + "/" + id + "." + ext) != OK:
				return ""
	_prune(id)
	return dst.get_file()

func backups(id: String) -> Array:
	var out = []
	var d = Directory.new()
	if d.open(BACKUP_DIR + "/" + id) != OK:
		return out
	d.list_dir_begin(true)
	var fn = d.get_next()
	while fn != "":
		if d.current_is_dir():
			out.append(fn)
		fn = d.get_next()
	d.list_dir_end()
	out.sort()
	out.invert()     # newest first
	return out

func _prune(id: String):
	var all = backups(id)
	while all.size() > KEEP_BACKUPS:
		_rm_dir(BACKUP_DIR + "/" + id + "/" + all[all.size() - 1])
		all.pop_back()

func _rm_dir(p: String):
	var d = Directory.new()
	if d.open(p) != OK:
		return
	d.list_dir_begin(true)
	var fn = d.get_next()
	while fn != "":
		if not d.current_is_dir():
			d.remove(fn)
		fn = d.get_next()
	d.list_dir_end()
	d.remove(p)

# puts an older version back (the current one is backed up first, so a restore can be undone too)
func restore(id: String, stamp: String) -> Dictionary:
	var res = {"ok": false, "errors": []}
	var src = BACKUP_DIR + "/" + id + "/" + stamp
	var d = Directory.new()
	if not d.file_exists(src + "/" + id + ".scn"):
		res["errors"].append("That backup is gone.")
		return res
	var v = Validator.validate(src + "/" + id + ".scn")
	if not v["ok"]:
		res["errors"] = v["errors"]
		return res
	if d.file_exists(INSTALL_DIR + "/" + id + ".scn") and backup(id) == "":
		res["errors"].append("Couldn't back up the current version first.")
		return res
	for ext in ["scn", "json", "jpg", "jpeg", "png"]:
		d.remove(INSTALL_DIR + "/" + id + "." + ext)
		if d.file_exists(src + "/" + id + "." + ext):
			d.copy(src + "/" + id + "." + ext, INSTALL_DIR + "/" + id + "." + ext)
	if envm:
		envm.scan()
	res["ok"] = true
	return res

# removes the installed copy (backed up first). A bundled environment with the same id, if any, comes back.
func remove(id: String) -> bool:
	var d = Directory.new()
	if not d.file_exists(INSTALL_DIR + "/" + id + ".scn"):
		return false
	if backup(id) == "":
		return false
	for ext in ["scn", "json", "jpg", "jpeg", "png"]:
		d.remove(INSTALL_DIR + "/" + id + "." + ext)
	if envm:
		envm.scan()
	return true

# ---- export: copy an environment (bundled or installed) out as a pack folder you can edit and re-import ----
# Writes <export dir>/<id>/<id>.scn + .json + .jpg. Returns {ok, dir, error}.
func export_pack(id: String) -> Dictionary:
	var res = {"ok": false, "dir": "", "error": ""}
	if envm == null or not envm.is_installed(id):
		res["error"] = "That environment isn't installed."
		return res
	var base = "/sdcard/OldUI-Go/export" if OS.get_name() == "Android" else "user://export"
	var dest = base + "/" + id
	var d = Directory.new()
	if d.make_dir_recursive(dest) != OK:
		res["error"] = "Couldn't create " + dest + " (storage access?)."
		return res
	var src = envm.path_for(id)
	if d.copy(src, dest + "/" + id + ".scn") != OK:
		res["error"] = "Couldn't copy the scene file (storage full or no access)."
		return res
	var e = envm.entry(id)
	var mf = {"format": 1, "id": id, "name": str(e["name"]) if e != null else id, "description": str(e.get("desc", "")) if e != null else "",
		"author": str(e.get("author", "")) if e != null else "", "version": str(e.get("version", "")) if e != null else "",
		"license": str(e.get("license", "")) if e != null else "", "source": str(e.get("source", "")) if e != null else ""}
	write_json(dest + "/" + id + ".json", mf)
	var tp = thumb_next_to(src)
	if tp == "":
		var rp = "res://res/thumbs/thumb_env_" + id + ".jpg"
		if File.new().file_exists(rp):
			tp = rp
	if tp != "":
		d.copy(tp, dest + "/" + id + "." + tp.get_extension().to_lower())
	res["ok"] = true
	res["dir"] = dest
	return res

# ---- startup environment: keep the last one, a random favorite, or the next favorite each start ----
const STARTUP_MODES = ["keep", "random", "cycle"]
const STARTUP_NAMES = {"keep": "Keep the last one", "random": "Random favorite", "cycle": "Next favorite"}

static func startup_mode() -> String:
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	var m = str(cf.get_value("environments", "startup", "keep"))
	return m if m in STARTUP_MODES else "keep"

static func next_startup_mode() -> String:
	var m = STARTUP_MODES[(STARTUP_MODES.find(startup_mode()) + 1) % STARTUP_MODES.size()]
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("environments", "startup", m)
	cf.save("user://settings.cfg")
	return m

# the background style to start with ("" = leave what was saved). Only installed favorites are considered.
func startup_style(current: String) -> String:
	var mode = startup_mode()
	if mode == "keep" or envm == null:
		return ""
	envm.scan()
	var favs = []
	for f in favorites():
		if envm.is_installed(f) and envm.is_builtin(f):
			favs.append(f)
	if favs.empty():
		return ""
	var pick = ""
	if mode == "random":
		var rng = RandomNumberGenerator.new()
		rng.randomize()
		pick = favs[rng.randi() % favs.size()]
	else:
		var cf = ConfigFile.new()
		cf.load("user://settings.cfg")
		var last = str(cf.get_value("environments", "last_cycle", ""))
		var i = favs.find(last)
		pick = favs[(i + 1) % favs.size()]
		cf.set_value("environments", "last_cycle", pick)
		cf.save("user://settings.cfg")
	return envm.style_for(pick)

# ---- favorites ----------------------------------------------------------------------------------------
static func favorites() -> Array:
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	var out = []
	for f in Array(cf.get_value("environments", "favorites", [])):
		var id = str(f)
		if EnvManagerLegacy.LEGACY_IDS.has(id):
			id = EnvManagerLegacy.LEGACY_IDS[id]
		if not (id in EnvManagerLegacy.REMOVED_IDS) and not (id in out):
			out.append(id)
	return out

# the picker shows only the environments that are really in use (Desert Trance, Bubbles and anything you installed);
# this switch brings back the whole Meta reference collection and the plain built-in backgrounds
static func show_all() -> bool:
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	return bool(cf.get_value("environments", "show_all", false))

static func set_show_all(on: bool):
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("environments", "show_all", on)
	cf.save("user://settings.cfg")

static func is_favorite(id: String) -> bool:
	return id in favorites()

static func toggle_favorite(id: String) -> bool:
	var cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	var f = Array(cf.get_value("environments", "favorites", []))
	var on = not (id in f)
	if on:
		f.append(id)
	else:
		f.erase(id)
	cf.set_value("environments", "favorites", f)
	cf.save("user://settings.cfg")
	return on
