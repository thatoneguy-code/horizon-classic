extends Node

# Environment manager: the catalog of all 22 Meta-Homes environments, where their files may live,
# loading them as the 3D background, and the selector data used by Personalization.
#
# No environment files ship with OldUI-Go. A card is "Installed" only if the file really exists.
#
# Runtime-loadable files: Godot 3.2.2 can only import .glb in the editor (checked: PackedSceneGLTF
# does not exist at runtime), so a .glb must be imported into res://environments and the APK rebuilt.
# A packed .scn (see tools/convert_environment.gd) can instead be copied to the headset and loaded at runtime,
# which also keeps large environments out of the APK.

const PKG = "aaa.oculusgodotlauncher.app"
# Every place an environment may live. /sdcard needs the storage permission on Android 6+ (this build asks for it);
# the app's own external folder (Android/data/<package>/files) never needs it.
# Order matters: the first hit wins, so anything you install (user://) replaces a bundled environment with the same id
# without a rebuild, and removing it brings the bundled one back.
const SEARCH_DIRS = [
	"user://environments",
	"/sdcard/OldUI-Go/environments",
	"/storage/emulated/0/OldUI-Go/environments",
	"/sdcard/Android/data/aaa.oculusgodotlauncher.app/files/environments",
	"res://environments",
]
const REPORT_PATHS = ["/sdcard/OldUI-Go/envdiag.txt", "/sdcard/Android/data/aaa.oculusgodotlauncher.app/files/envdiag.txt", "user://envdiag.txt"]
const EXTS = ["scn", "res", "tscn", "glb", "gltf", "obj"]
const WARN_MB = 120.0
const Experimental = preload("res://scripts/Experimental.gd")

# id, name, category (main | later), v47 note, triangles, original GLB MB (from the Meta-Homes catalog)
# v47 notes only say what a source says: "in v47" (named in the v47 release notes), "before v47"
# (a source dates it earlier), a later version tag, or "" when history is unknown.
const CATALOG = [
	["desert-terrace", "Desert Terrace", "main", "In Quest v47", 388700, 137.9],
	["space-station", "Space Station", "Meta Quest Home environment. Supplied by the developer.", "In Quest v47", 376181, 79.7],
	["winter-lodge", "Winter Lodge", "A timber lodge on a snowy mountain at dusk. Supplied by the developer.", 213329, 15.3, "classic"],
	["abstraction", "Abstraction", "later", "Added in v49", 100552, 36.5],
	["polar-village", "Polar Village", "Meta Quest Home environment. Supplied by the developer.", "Added in v49", 549111, 204.0],
	["futurescape", "Futurescape", "Meta Quest Home environment. Supplied by the developer.", "Added in v55", 542405, 180.6],
	["blue-hill-gold-mine", "Blue Hill Gold Mine", "Meta Quest Home environment. Supplied by the developer.", "Added in v60", 675264, 344.1],
	["storybook", "Storybook", "Meta Quest Home environment. Supplied by the developer. Heavily reduced to fit the Go (small textures are 256 px).", "Added in v60", 850670, 75.5],
	["lakeside-peak", "Lakeside Peak", "later", "Added in v60", 454241, 878.9],
]

# Environments that ship inside the app (res://environments). id, name, description, triangles, size MB, kind.
# "original" = made for OldUI-Go from code (tools/gen_envs.gd), free to redistribute with it.
# "classic" = Desert Trance / Bubbles, converted from files the developer supplied (Meta-origin artwork). Bundled at the developer's request;
# their redistribution status is the developer's responsibility and is NOT asserted here.
const BUILTIN = [
	["desert-trance", "Desert Trance", "A desert canyon at sunset with palm trees. Supplied by the developer.", 147703, 27.5, "classic"],
	["bubbles", "Bubbles", "Soft floating bubbles on a calm backdrop. Supplied by the developer.", 55776, 1.1, "classic"],
	["classic-home", "Classic Home", "The dark, open loft with a cherry-blossom view. Supplied by the developer.", 104882, 13.4, "classic"],
	["winter-lodge", "Winter Lodge", "A timber lodge on a snowy mountain at dusk. Supplied by the developer.", 140262, 14.6, "classic"],
	["abstraction", "Abstraction", "Soft colourful ribbons and fog. Supplied by the developer.", 100510, 5.4, "classic"],
	["quest-dome", "Quest Dome", "Meta Quest Home environment. Supplied by the developer.", 188280, 9.3, "classic"],
	["space-station", "Space Station", "Meta Quest Home environment. Supplied by the developer.", 220642, 13.5, "classic"],
	["cascadia", "Cascadia", "Meta Quest Home environment. Supplied by the developer.", 185000, 33.8, "classic"],
	["crystal-atrium", "Crystal Atrium", "Meta Quest Home environment. Supplied by the developer.", 214955, 29.6, "classic"],
	["mogu-hall", "Mogu Hall", "Meta Quest Home environment. Supplied by the developer.", 156364, 24.7, "classic"],
	["cyber-city", "Cyber City", "Meta Quest Home environment. Supplied by the developer. Heavy: 403k triangles, may drop frames on the Go (not tested there).", 403315, 23.6, "classic"],
	["polar-village", "Polar Village", "Meta Quest Home environment. Supplied by the developer. Heavy: 373k triangles, may drop frames on the Go (not tested there).", 373329, 35.4, "classic"],
	["paradiso", "Paradiso", "A wooden treehouse lounge with a view out to the sea. Supplied by the developer (converted for the Go: 175k triangles, small textures 256 px).", 175174, 20.5, "classic"],
	["futurescape", "Futurescape", "Meta Quest Home environment. Supplied by the developer.", 256009, 28.4, "classic"],
	["blue-hill-gold-mine", "Blue Hill Gold Mine", "Meta Quest Home environment. Supplied by the developer. Heavy: 504k triangles, may drop frames on the Go (not tested there).", 504637, 39.5, "classic"],
	["studio", "Studio", "Meta Quest Home environment. Supplied by the developer.", 228260, 23.9, "classic"],
	["mountain-study", "Mountain Study", "Meta Quest Home environment. Supplied by the developer.", 163293, 22.6, "classic"],
]

var main = null
var manifests = {}    # id -> parsed <id>.json next to the active file (name, description, author, license...)
var found = {}        # id -> path
var custom = {}       # basename -> path, for files that are not in the catalog
var last_error = ""
var last_warning = ""
var last_load = {}   # what the last load did: style, ok, ms, error (shown in Recovery)
var model_root = null
var brightness = 1.0   # 0.3 .. 1.2, multiplies every material colour of the loaded environment
var motion = true      # gentle drifting of floating things (only environments listed in AMBIENT)
var _bob = []          # [node, base_y, speed, phase, amount]
var _t = 0.0

# environments whose objects float: they drift slowly (cheap: a few dozen transforms)
const AMBIENT = ["bubbles"]

# Earlier builds called Desert Trance "classic-home", and a copy of that file may still sit on the headset under the old
# name. The real Classic Home is its own environment now, so a file called classic-home.scn that is byte-for-byte the
# size of the old Desert Trance file is read as Desert Trance; any other classic-home.scn is the real Classic Home.
const LEGACY_IDS = {}
const OLD_DESERT_TRANCE_BYTES = 27512942

# the six placeholder environments were removed in Stage X: a saved choice of one of them becomes Desert Trance
const REMOVED_IDS = ["neon-grid", "sunny-meadow", "aurora-peaks", "orbit-deck", "cozy-loft", "desert-dusk"]

static func legacy_style(style: String) -> String:
	for old in LEGACY_IDS:
		if style == "env_" + old:
			return "env_" + LEGACY_IDS[old]
	for old2 in REMOVED_IDS:
		if style == "env_" + old2:
			return "env_desert-trance"
	return style

func setup(main_node):
	main = main_node
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		brightness = clamp(float(cfg.get_value("environment", "brightness", 1.0)), 0.3, 1.2)
		motion = bool(cfg.get_value("environment", "motion", true))
	scan()
	# Android 6+: ask for storage access at run time (nothing used to), then look again once it is granted
	if OS.get_name() == "Android" and not storage_readable():
		request_storage()
		poll_after_permission()
	write_report()
	set_process(false)   # only the floating-bubbles drift needs a per-frame update (turned on in _setup_motion)

# after asking for permission: re-scan every 1.5 s for up to a minute, so cards appear as soon as access is granted
var _poll_left = 0
var _told = false
func poll_after_permission():
	_poll_left = 40
	var t = get_node_or_null("PermPoll")
	if t == null:
		t = Timer.new()
		t.name = "PermPoll"
		t.wait_time = 1.5
		t.connect("timeout", self, "_poll_tick")
		add_child(t)
	t.start()

func _poll_tick():
	_poll_left -= 1
	if storage_readable():
		scan()
		write_report()
		_poll_left = 0
		if main and main.get("settings_pages") and main.settings_pages.visible and main.settings_pages.page_id in ["personalization", "envdiag"]:
			main.settings_pages.show_page(main.settings_pages.page_id)
	if _poll_left <= 0:
		var t = get_node_or_null("PermPoll")
		if t:
			t.stop()
		if not storage_readable() and not _told and main and main.get("notifications") and main.notifications:
			_told = true
			main.notifications.post("env", "Storage access needed", "Horizon Classic can't read the headset's storage, so environments, Files and Camera look empty. Tap for the fix.", "page:envdiag")

const EnvDiagS = preload("res://scripts/EnvDiag.gd")
var diag = EnvDiagS.new()
func write_report() -> Array:
	return diag.write(self)

func _save_env():
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("environment", "brightness", brightness)
	cfg.set_value("environment", "motion", motion)
	cfg.save("user://settings.cfg")

func set_brightness(v: float):
	brightness = clamp(v, 0.3, 1.2)
	_apply_brightness()
	_save_env()

func _bright_pct(v):
	set_brightness(float(v) / 100.0)

func set_motion(on: bool):
	motion = on
	_save_env()
	set_process(on and not _bob.empty())
	if not on:
		_rest()

func _apply_brightness():
	if model_root == null or not is_instance_valid(model_root):
		return
	_walk_mats(model_root)
	if sky_on and main and main.get("world_env") != null:
		main.world_env.environment.background_energy = brightness

func _walk_mats(n):
	for c in n.get_children():
		_walk_mats(c)
	if n is MeshInstance and n.mesh:
		for i in range(n.mesh.get_surface_count()):
			var m = n.get_surface_material(i)
			if m == null:
				m = n.mesh.surface_get_material(i)
			if m is SpatialMaterial:
				m.albedo_color = Color(brightness, brightness, brightness, 1)

# a thumbnail for the selector: a bundled one, or <id>.jpg / .png next to the environment file
func thumb_for(id: String):
	var rp = "res://res/thumbs/thumb_env_" + id + ".jpg"
	# the pictures that ship with the app win for the built-in maps: an old thumbnail left on the headset
	# (/sdcard/OldUI-Go/environments/<id>.jpg from an earlier build) must not replace them
	if is_builtin(id):
		for ie0 in ["png", "jpg"]:
			var ip0 = "res://res/env_icons/" + id + "." + ie0
			if ResourceLoader.exists(ip0):
				return load(ip0)
	for d in SEARCH_DIRS:
		if d.begins_with("res://"):
			continue
		for ext in ["jpg", "jpeg", "png"]:
			var fp = d + "/" + id + "." + ext
			if _thumb_cache.has(fp):
				return _thumb_cache[fp]
			var f = File.new()
			if f.file_exists(fp):
				var img = Image.new()
				var le = img.load(fp)
				if le == OK:
					var t = ImageTexture.new()
					t.create_from_image(img, Texture.FLAG_FILTER)
					_thumb_cache[fp] = t
					return t
				thumb_errors[id] = "couldn't decode " + fp.get_file() + " (" + err_name(le) + ")"
	# YZ.7: the icon slot. Drop res/env_icons/<id>.png (or .jpg), re-open the project in Godot, export: it replaces the render thumbnail.
	for ie in ["png", "jpg"]:
		var ip = "res://res/env_icons/" + id + "." + ie
		if ResourceLoader.exists(ip):
			return load(ip)
	if ResourceLoader.exists(rp):
		return load(rp)
	return null

var thumb_errors = {}

func _rest():
	for b in _bob:
		if is_instance_valid(b[0]):
			b[0].translation.y = b[1]

func _setup_motion(node, id: String):
	_bob.clear()
	set_process(false)
	if not (id in AMBIENT):
		return
	var i = 0
	for c in node.get_children():
		if c is Spatial:
			# deterministic spread so it looks the same every time
			var ph = float((i * 37) % 100) / 100.0 * TAU
			_bob.append([c, c.translation.y, 0.25 + float((i * 13) % 10) * 0.03, ph, 0.12 + float((i * 7) % 5) * 0.04])
			i += 1
	set_process(motion and not _bob.empty())

func _process(delta):
	if _bob.empty() or not motion or model_root == null or not is_instance_valid(model_root):
		return
	if Experimental.is_on("perf_mode"):
		return
	_t += delta
	for b in _bob:
		if is_instance_valid(b[0]):
			b[0].translation.y = b[1] + sin(_t * b[2] + b[3]) * b[4]

func catalog_ids(category: String) -> Array:
	var out = []
	for e in CATALOG:
		if e[2] == category:
			out.append(e[0])
	return out

func builtin_ids() -> Array:
	var out = []
	for b in BUILTIN:
		out.append(b[0])
	return out

func builtin(id: String):
	for b in BUILTIN:
		if b[0] == id:
			return {"id": b[0], "name": b[1], "desc": b[2], "tris": b[3], "mb": b[4], "kind": b[5]}
	return null

func is_builtin(id: String) -> bool:
	return builtin(id) != null

func entry(id: String):
	var e = null
	var bi = builtin(id)
	if bi != null:
		e = {"id": id, "name": bi["name"], "category": "builtin", "note": "Built in", "tris": bi["tris"], "mb": bi["mb"], "desc": bi["desc"]}
	else:
		for c in CATALOG:
			if c[0] == id:
				e = {"id": c[0], "name": c[1], "category": c[2], "note": c[3], "tris": c[4], "mb": c[5]}
				break
	var mf = manifests.get(id, null)
	if e == null and mf == null:
		return null
	if e == null:
		e = {"id": id, "name": id.replace("-", " ").capitalize(), "category": "custom", "note": "Installed by you", "tris": 0, "mb": 0.0}
	if mf != null:
		if str(mf.get("name", "")) != "":
			e["name"] = str(mf["name"])
		if str(mf.get("description", "")) != "":
			e["desc"] = str(mf["description"])
		else:
			e.erase("desc")      # the bundled description belongs to the old file, not to this replacement
		if int(mf.get("tris", 0)) > 0:
			e["tris"] = int(mf["tris"])
		if float(mf.get("file_mb", 0)) > 0:
			e["mb"] = float(mf["file_mb"])
		for k in ["author", "license", "version", "source"]:
			if str(mf.get(k, "")) != "":
				e[k] = str(mf[k])
	return e

# true when a copy the user installed hides a bundled environment with the same id
func is_override(id: String) -> bool:
	return is_builtin(id) and found.has(id) and not found[id].begins_with("res://")

func is_user_installed(id: String) -> bool:
	return path_for(id).begins_with("user://environments/")

func style_for(id: String) -> String:
	return "env_" + id

func id_from_style(style: String) -> String:
	return style.substr(4) if style.begins_with("env_") else ""

func display_name(style: String) -> String:
	var id = id_from_style(style)
	var e = entry(id)
	if e != null:
		return e["name"]
	return id.replace("_", " ").replace("-", " ").capitalize()

func is_installed(id: String) -> bool:
	return found.has(id) or custom.has(id)

func installed_count() -> int:
	var n = 0
	for e in CATALOG:
		if found.has(e[0]) and not is_builtin(e[0]):
			n += 1
	return n

func path_for(id: String) -> String:
	if found.has(id):
		return found[id]
	return custom.get(id, "")

var scan_log = []      # one entry per search dir: what really happened (shown in the diagnostics page)
var perm_asked = false
var perm_note = ""
var _thumb_cache = {}

# does this look like it is a place that is only readable with the Android storage permission?
func _needs_storage(dir_path: String) -> bool:
	return dir_path.begins_with("/sdcard") or dir_path.begins_with("/storage")

func scan():
	_thumb_cache.clear()
	thumb_errors.clear()
	found.clear()
	custom.clear()
	scan_log = []
	var ids = {}
	for e in CATALOG:
		ids[e[0]] = true
	for b in BUILTIN:
		ids[b[0]] = true
	# Horizon Classic: the maps that ship inside the app are the maintained copies, so they win. An old copy left on the headset
	# (an earlier download of the same map, a stale Classic Home that is really Desert Trance...) must not replace them: that is
	# what made Storybook fail to load and fall back to Desert Trance. Custom environments with other names are untouched.
	for b2 in BUILTIN:
		var rp0 = "res://environments/" + str(b2[0]) + ".scn"
		if ResourceLoader.exists(rp0):
			found[str(b2[0])] = rp0
	for dir_path in SEARCH_DIRS:
		var info = {"dir": dir_path, "open": "", "files": [], "skipped": ""}
		scan_log.append(info)
		if not (OS.get_name() == "Android") and dir_path.begins_with("/storage"):
			info["skipped"] = "Android only"
			continue
		var dir = Directory.new()
		var oe = dir.open(dir_path)
		if oe != OK:
			info["open"] = "can't open (" + err_name(oe) + ")"
			continue
		info["open"] = "ok"
		dir.list_dir_begin(true)
		var fn = dir.get_next()
		while fn != "":
			if not dir.current_is_dir():
				var real = fn
				if real.ends_with(".import"):
					real = real.substr(0, real.length() - 7)
				var ext = real.get_extension().to_lower()
				var base = real.get_basename().to_lower().replace(" ", "-").replace("_", "-")
				if base == "classic-home" and ext == "scn" and not dir_path.begins_with("res://") and _bytes_of(dir_path + "/" + real) == OLD_DESERT_TRANCE_BYTES:
					base = "desert-trance"
				var p = dir_path + "/" + real
				var rec = {"name": fn, "base": base, "ext": ext, "result": ""}
				if ext in EXTS:
					if ids.has(base):
						if not found.has(base):
							found[base] = p
							rec["result"] = "installed as " + base
						elif found[base] == p:
							rec["result"] = "installed as " + base
						else:
							rec["result"] = ("import record, same environment as above" if fn.ends_with(".import") else "ignored: already found at " + found[base].get_base_dir())
					elif not custom.has(base):
						custom[base] = p
						rec["result"] = "custom environment (name isn't in the catalog)"
					else:
						rec["result"] = "import record, same environment as above" if fn.ends_with(".import") else "ignored: duplicate name"
				elif ext in ["jpg", "jpeg", "png"]:
					rec["result"] = ("thumbnail for " + base) if ids.has(base) or custom.has(base) else "image (not matching an environment)"
				else:
					rec["result"] = "ignored: ." + ext + " isn't a scene file"
				info["files"].append(rec)
			fn = dir.get_next()
		dir.list_dir_end()
		if info["files"].empty():
			info["open"] = "ok, but the folder looks empty" + (" (or storage permission is missing)" if _needs_storage(dir_path) else "")
	_load_manifests()

func _load_manifests():
	manifests.clear()
	var pk = load("res://scripts/EnvPacks.gd")
	var all = found.duplicate()
	for k in custom:
		all[k] = custom[k]
	for id in all:
		var mf = pk.read_json(pk.sibling(all[id], "json"))
		if not mf.empty():
			manifests[id] = mf

func err_name(e: int) -> String:
	if e == ERR_INVALID_PARAMETER:
		return "folder doesn't exist"
	var names = {ERR_FILE_NOT_FOUND: "not found", ERR_FILE_NO_PERMISSION: "no permission", ERR_FILE_CANT_OPEN: "can't open",
		ERR_FILE_BAD_PATH: "bad path", ERR_CANT_OPEN: "can't open", ERR_INVALID_PARAMETER: "invalid", ERR_DOES_NOT_EXIST: "doesn't exist", ERR_UNAUTHORIZED: "unauthorized"}
	return str(names.get(e, "error")) + " " + str(e)

# ---- Android storage access -------------------------------------------------------------------------
# Android 6+ (the Go runs 7.1.1) makes an app ask for storage access at run time, even when the manifest declares it.
# Before this stage nothing ever asked, so /sdcard looked empty from inside the app.
func request_storage(extra: bool = false) -> bool:
	if OS.get_name() != "Android":
		perm_note = "Not Android: no permission needed"
		return true
	perm_asked = true
	var ok = false
	perm_note = ""
	# request_permissions() asks for every dangerous permission the manifest declares (WRITE_EXTERNAL_STORAGE is one)
	if OS.has_method("request_permissions"):
		ok = bool(OS.request_permissions())
		perm_note = "Asked Android for the manifest permissions (result " + str(ok) + ")"
	if extra and OS.has_method("request_permission"):
		for nm in ["WRITE_EXTERNAL_STORAGE", "android.permission.WRITE_EXTERNAL_STORAGE"]:
			var r = OS.request_permission(nm)
			perm_note += "; asked for " + nm.get_file() + " (" + str(r) + ")"
			ok = ok or bool(r)
	if not OS.has_method("request_permissions") and not OS.has_method("request_permission"):
		perm_note = "This engine build can't ask for permissions at run time"
	return ok

func granted_list() -> Array:
	if OS.has_method("get_granted_permissions"):
		return Array(OS.get_granted_permissions())
	return []

# true when shared storage can really be read right now (a test, not a guess)
func storage_readable() -> bool:
	if OS.get_name() != "Android":
		return true
	var d = Directory.new()
	if d.open("/sdcard") != OK:
		return false
	d.list_dir_begin(true)
	var n = d.get_next()
	d.list_dir_end()
	return n != ""

func _notification(what):
	# coming back to the app (for example after the Android permission prompt): look again
	if what == MainLoop.NOTIFICATION_APP_RESUMED and main:
		scan()
		write_report()

# name -> path map in the old env_<name> form (the legacy dropdown uses it)
func legacy_paths() -> Dictionary:
	var out = {}
	for id in found.keys():
		out[style_for(id)] = found[id]
	for id in custom.keys():
		out[style_for(id)] = custom[id]
	return out

func _bytes_of(path: String) -> int:
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return -1
	var n = f.get_len()
	f.close()
	return n

func file_mb(path: String) -> float:
	var f = File.new()
	if path.begins_with("/") and f.open(path, File.READ) == OK:
		var n = f.get_len()
		f.close()
		return n / 1048576.0
	return 0.0

func install_hint(id: String) -> String:
	return "Copy " + id + ".scn to /sdcard/OldUI-Go/environments/ on the headset, or import " + id + ".glb into the project's environments folder and rebuild."

func clear_model():
	cancel_loading()
	sky_on = false
	_bob.clear()
	set_process(false)
	if model_root and is_instance_valid(model_root):
		model_root.queue_free()
	model_root = null

const Fix = preload("res://scripts/EnvFix.gd")
const StripS = preload("res://scripts/EnvStrip.gd")

# Some environments carry their sky as one panorama picture that is only used on the ground skirt mesh; the converted
# file has no sky mesh at all, so the sky showed as the black clear colour. {id: [node that holds the panorama,
# yaw in degrees that lines the sky up with that mesh (measured: sky and mesh agree at the skirt's edge)]}
const SKY = {"desert-trance": ["DMP_4k_01", 250.0]}
var sky_on = false
var fix_stats = {}       # what the last load repaired (shown in Environment diagnostics)

# fixes that need the whole model: far things pulled inside the camera range (see EnvFix.gd)
func _apply_sky(node, id: String):
	sky_on = false
	if not SKY.has(id) or main == null or main.get("world_env") == null:
		return
	var holder = node.find_node(SKY[id][0], true, false)
	if holder == null or not (holder is MeshInstance) or holder.mesh == null or holder.mesh.get_surface_count() == 0:
		return
	var m = holder.mesh.surface_get_material(0)
	if not (m is SpatialMaterial) or m.albedo_texture == null:
		return
	var sky = PanoramaSky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.panorama = m.albedo_texture
	var e = main.world_env.environment
	e.background_sky = sky
	e.background_sky_orientation = Basis(Vector3(0, 1, 0), deg2rad(SKY[id][1]))
	e.background_mode = Environment.BG_SKY
	e.background_energy = clamp(brightness, 0.3, 1.2)
	sky_on = true

# Bubbles is exactly how the developer wants it, so the repairs never touch it
const KEEP_AS_IS = ["bubbles"]
const RepeatS = preload("res://scripts/EnvRepeat.gd")

# Where the viewer stands, per environment. The headset camera sits at the origin, so an environment whose floor is not
# at y = 0 under the origin can be moved here, or by a pack manifest (<id>.json "spawn": {"x","y","z","yaw"}, which wins).
# Measured with tools/spawnscan.gd: every environment shipped so far has its floor at y = 0 at the origin. (Winter Lodge's
# real problem was a hole in the floor under the origin, left by the first conversion; see tools/glb_prep.py SPAWN_R.)
const SPAWN = {}

# spawn = where the viewer stands IN THE MODEL'S OWN COORDINATES (x, floor y, z) and which way they face (yaw, degrees, 0 = toward -Z,
# positive turns left). The model is moved and turned so that spot lands on the origin, facing -Z.
func spawn_for(id: String) -> Transform:
	var sp = {}
	if manifests.has(id) and typeof(manifests[id].get("spawn", null)) == TYPE_DICTIONARY:
		sp = manifests[id]["spawn"]
	elif SPAWN.has(id):
		sp = SPAWN[id]
	if sp.empty():
		return Transform.IDENTITY
	var p = Vector3(float(sp.get("x", 0.0)), float(sp.get("y", 0.0)), float(sp.get("z", 0.0)))
	return Transform(Basis(Vector3(0, 1, 0), -deg2rad(float(sp.get("yaw", 0.0)))), Vector3.ZERO) * Transform(Basis(), -p)

# moves the loaded model so the viewer stands on its floor (called before far_fit so that uses the right eye point)
func _place_model(node, id: String):
	var xf = spawn_for(id)
	if node is Spatial and xf != Transform.IDENTITY:
		node.transform = xf * node.transform

func _fit_far(node, id: String):
	fix_stats = {"scaled": 0, "sky": 0, "alpha": 0, "repeat": RepeatS.apply(node, id)}
	if id in KEEP_AS_IS:
		return
	if node is Spatial:
		var st = Fix.far_fit(node, Fix.EYE, not (id in ["abstraction", "bubbles", "classic-home", "desert-trance"]))     # works in world space (the model's own transform, incl. the spawn move, is included)
		fix_stats["scaled"] = st["scaled"]
		fix_stats["sky"] = st["sky"]

# all at once (the old non-sliced path)
func _fit_alpha_now(node, id: String):
	if id in KEEP_AS_IS:
		return
	var cache = {}
	for job in Fix.alpha_jobs(node):
		if Fix.fix_alpha(job, cache, Fix.is_far(job[0])):
			fix_stats["alpha"] += 1

func _unshade(node):
	for c in node.get_children():
		if c is Light or c is Camera:
			c.queue_free()
		else:
			_unshade(c)
	if node is MeshInstance and node.mesh:
		for i in range(node.mesh.get_surface_count()):
			var m = node.get_surface_material(i)
			if m == null:
				m = node.mesh.surface_get_material(i)
			if m is SpatialMaterial:
				var d = m.duplicate()
				d.flags_unshaded = true
				node.set_surface_material(i, d)

# Loads the model for a style name ("env_<id>") under the main scene. Returns true on success.
func show_model(style: String) -> bool:
	last_error = ""
	last_warning = ""
	last_load = {"style": style, "ok": false, "ms": 0, "error": ""}
	var t0 = OS.get_ticks_msec()
	var ok = _show_model(style)
	last_load["ok"] = ok
	last_load["ms"] = OS.get_ticks_msec() - t0
	last_load["error"] = last_error
	if not ok and last_error != "" and last_error != "Not installed" and main and main.notifications:
		main.notifications.post("env", "Couldn't load " + display_name(style), last_error, "page:personalization")
	return ok

# ---- background loading: the file is read a little each frame instead of freezing the headset ----
const LOAD_BUDGET_US = 3000      # time slice per frame spent loading
var loading = false
var _load_token = 0

# Starts loading in slices across frames. Returns false only when it can't even start (not installed, safe mode...).
# When the slices finish the model is added; on failure the launcher falls back to the dome background.
func show_model_async(style: String) -> bool:
	last_error = ""
	last_warning = ""
	last_load = {"style": style, "ok": false, "ms": 0, "error": ""}
	if main and main.get("recovery") and main.recovery.safe_mode():
		last_error = "Safe mode is on, so 3D environments are skipped"
		last_load["error"] = last_error
		return false
	var id = id_from_style(style)
	if not is_installed(id):
		scan()
	var path = path_for(id)
	if path == "":
		last_error = "Not installed"
		last_load["error"] = last_error
		return false
	if path.begins_with("/") and not File.new().file_exists(path):
		last_error = path.get_file() + " is listed but can't be opened now (storage access lost?)"
		last_load["error"] = last_error
		return false
	var mb = file_mb(path)
	if mb > WARN_MB:
		last_warning = "This file is %d MB and may load slowly or run out of memory on the Oculus Go." % int(mb)
	var ldr = ResourceLoader.load_interactive(path)
	if ldr == null:
		return show_model(style)          # loader unavailable for this file: old all-at-once path
	_load_token += 1
	loading = true
	_load_slices(ldr, path, id, style, _load_token)
	return true

func _load_slices(ldr, path: String, id: String, style: String, token: int):
	var t0 = OS.get_ticks_msec()
	var slices = 0
	var err = OK
	while true:
		var t = OS.get_ticks_usec()
		while OS.get_ticks_usec() - t < LOAD_BUDGET_US:
			err = ldr.poll()
			if err != OK:
				break
		slices += 1
		if err != OK:
			break
		yield(main.get_tree(), "idle_frame")
		if token != _load_token or not is_instance_valid(main):
			return                           # another environment was picked meanwhile
	if token != _load_token:
		return
	loading = false
	if err != ERR_FILE_EOF:
		last_error = "Couldn't load " + path.get_file() + ": " + diag.header_ok(path)
		last_load["error"] = last_error
		_after_async_fail(style)
		return
	yield(main.get_tree(), "idle_frame")
	if token != _load_token:
		return
	var res = ldr.get_resource()
	var node = null
	if res is PackedScene:
		node = res.instance()
	elif res is Mesh:
		node = MeshInstance.new()
		node.mesh = res
	if node == null:
		last_error = path.get_file() + " isn't a loadable 3D scene"
		last_load["error"] = last_error
		_after_async_fail(style)
		return
	node.name = "EnvironmentModel"
	StripS.apply(node, id)
	_unshade(node)
	_place_model(node, id)
	_fit_far(node, id)
	yield(main.get_tree(), "idle_frame")
	if token != _load_token:
		node.queue_free()
		return
	# see-through pictures: a few surfaces per frame so the headset never stalls
	var jobs = Fix.alpha_jobs(node) if not (id in KEEP_AS_IS) else []
	var cache = {}
	var ji = 0
	while ji < jobs.size():
		var tj = OS.get_ticks_usec()
		while ji < jobs.size() and OS.get_ticks_usec() - tj < LOAD_BUDGET_US:
			if Fix.fix_alpha(jobs[ji], cache, Fix.is_far(jobs[ji][0])):
				fix_stats["alpha"] += 1
			ji += 1
		yield(main.get_tree(), "idle_frame")
		if token != _load_token:
			node.queue_free()
			return
	main.add_child(node)
	model_root = node
	_apply_brightness()
	_apply_sky(node, id)
	_setup_motion(node, id)
	last_load["ok"] = true
	last_load["ms"] = OS.get_ticks_msec() - t0
	last_load["slices"] = slices

func _after_async_fail(style: String):
	if main and main.notifications:
		main.notifications.post("env", "Couldn't load " + display_name(style), last_error, "page:personalization")
	if main and main.current_background == style:
		# YZ.7: a map that fails to load falls back to Desert Trance, not the plain dome panorama (dome only if that fails too)
		main.set_background_style("env_desert-trance" if style != "env_desert-trance" else "dome")

func cancel_loading():
	_load_token += 1
	loading = false

func _show_model(style: String) -> bool:
	if main and main.get("recovery") and main.recovery.safe_mode():
		last_error = "Safe mode is on, so 3D environments are skipped"
		return false
	var id = id_from_style(style)
	if not is_installed(id):
		scan()
	var path = path_for(id)
	if path == "":
		last_error = "Not installed"
		return false
	var mb = file_mb(path)
	if mb > WARN_MB:
		last_warning = "This file is %d MB and may load slowly or run out of memory on the Oculus Go." % int(mb)
	if path.begins_with("/") and not File.new().file_exists(path):
		last_error = path.get_file() + " is listed but can't be opened now (storage access lost?)"
		return false
	var res = load(path)
	if res == null:
		last_error = "Couldn't load " + path.get_file() + ": " + diag.header_ok(path)
		return false
	var node = null
	if res is PackedScene:
		node = res.instance()
	elif res is Mesh:
		node = MeshInstance.new()
		node.mesh = res
	if node == null:
		last_error = path.get_file() + " isn't a loadable 3D scene"
		return false
	node.name = "EnvironmentModel"
	StripS.apply(node, id)
	_unshade(node)
	_place_model(node, id)
	_fit_far(node, id)
	_fit_alpha_now(node, id)
	main.add_child(node)
	model_root = node
	_apply_brightness()
	_apply_sky(node, id)
	_setup_motion(node, id)
	return true

# test hooks (PC rig): list the loaded model's mesh pieces and hide/show one
func debug_list() -> Array:
	var out = []
	var todo = [model_root] if model_root else []
	while not todo.empty():
		var n = todo.pop_back()
		for c in n.get_children():
			todo.append(c)
		if n is MeshInstance and n.mesh:
			var bb = n.get_transformed_aabb()
			out.append("%s tris=%d pos=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f) vis=%s" % [n.name, _tri_count(n.mesh), bb.position.x, bb.position.y, bb.position.z, bb.size.x, bb.size.y, bb.size.z, str(n.visible)])
	return out

func _tri_count(m) -> int:
	var t = 0
	for s in range(m.get_surface_count()):
		var arr = m.surface_get_arrays(s)
		t += arr[Mesh.ARRAY_INDEX].size() / 3 if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size() / 3
	return t

func debug_hide(piece_name: String, hide: bool = true) -> int:
	var hit = 0
	var todo = [model_root] if model_root else []
	while not todo.empty():
		var n = todo.pop_back()
		for c in n.get_children():
			todo.append(c)
		if n is MeshInstance and String(n.name).begins_with(piece_name):
			n.visible = not hide
			hit += 1
	return hit
