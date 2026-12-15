extends Reference

# OldUI-Go Store, the application's own logic (Stage YX.2: no longer a Settings page). It knows the catalog
# (res/store_catalog.json plus an optional /sdcard/OldUI-Go/store/catalog.json), what the person is looking at (category,
# search, filters, product), the wishlist, and hands every download / install question to StoreActions. The window
# (StoreWindow.gd) draws it with StoreLayout.gd (the Quest v47 Store look) and StoreStatus.gd (the status card).
# Nothing is bundled or redistributed by the catalog itself; it only lists what developers publish.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Bundled = preload("res://scripts/StoreBundled.gd")
const Local = preload("res://scripts/StoreLocal.gd")
const LayoutS = preload("res://scripts/StoreLayout.gd")
const ActionsS = preload("res://scripts/StoreActions.gd")
const StatusS = preload("res://scripts/StoreStatus.gd")
const SourceS = preload("res://scripts/StoreSource.gd")
const CatalogData = preload("res://scripts/StoreCatalogData.gd")

const CATS = ["Games", "Apps", "Entertainment", "Wishlist"]
const SECTION_OF = {"Games": "Games", "Classic VR": "Games", "Entertainment": "Entertainment", "Media": "Entertainment",
	"Productivity": "Apps", "Utilities": "Apps", "Browsers": "Apps", "Community": "Apps"}
const COMPAT = {"confirmed": ["Works on Go", Color(0.35, 0.8, 0.45, 1)], "reported": ["Reported to work", Color(0.55, 0.78, 0.95, 1)],
	"untested": ["Not tested", Color(0.85, 0.75, 0.4, 1)], "incompatible": ["Doesn't work on Go", Color(0.9, 0.45, 0.45, 1)]}

# Per headset: the Oculus Go is the one being tested (every listing counts as tested there unless the catalog says it does
# not work); the Gear VR has not been tested.
const GREEN = Color(0.35, 0.8, 0.45, 1)
const AMBER = Color(0.85, 0.75, 0.4, 1)
const COMPAT_FILTERS = [["All", "All"], ["go_tested", "Oculus Go: Tested"], ["gear_untested", "Gear VR: Not tested"]]

func go_status(a) -> Array:
	if str(a.get("compat", "")) == "incompatible":
		return COMPAT["incompatible"]
	return ["Tested", GREEN]

func gear_status(a) -> Array:
	return ["Not tested", AMBER]

func compat_label(k: String) -> String:
	for f in COMPAT_FILTERS:
		if f[0] == k:
			return f[1]
	return "All"

func compat_match(a) -> bool:
	if compat_filter == "go_tested":
		return go_status(a)[0] == "Tested"
	if compat_filter == "gear_untested":
		return gear_status(a)[0] == "Not tested"
	return true

var layout = null
var act = ActionsS.new()
var status = StatusS.new()
var source = SourceS.new()
var apps = []
var category = "Games"
var genre = "All"
var search = ""
var compat_filter = "All"
var detail_id = ""
var detail_section = "summary"
var _h = null              # the Store window
var _loaded = false

func attach(window):
	_h = window
	act.attach(self, window)
	source.attach(self, window)
	layout = LayoutS.new(self)

func main():
	return _h.main if _h else null

func user_dir() -> String:
	return act.user_dir()

func _load():
	apps = []
	var by_id = {}
	for p in ["res://res/store_catalog.json", user_dir() + "/catalog.json"]:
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

# Library "..." > See Details: the product page for an installed app. A catalog app opens its own page; any other app gets a
# page built from what Android knows about it (it never shows in the Store's lists).
func show_installed(pkg: String, display_name: String, rec):
	if not _loaded:
		_load()
	var id = ""
	for a in apps:
		if str(a.get("package", "")) == pkg:
			id = str(a["id"])
			break
	if id == "":
		id = "inst:" + pkg
		if entry(id) == null:
			apps.append(_unlisted_entry(id, pkg, display_name, rec))
	detail_id = id
	detail_section = "summary"
	act._confirm = false

# Stage Z.6: an app that was installed from outside the Store (sideloaded) still gets a real product page: its own icon (the
# Library's picture), its real name, version, size and dates from Android, and a clear "Not supported by the Store" notice.
# It never shows in the Store's lists (hidden).
func _unlisted_entry(id: String, pkg: String, display_name: String, rec) -> Dictionary:
	var ver = str(rec.get("version", "")) if rec != null else ""
	var info = {}
	var am = main().app_manager if main() != null else null
	if am != null and am.app_plugin != null:
		var r = JSON.parse(str(am.app_plugin.getAppDetailsJson(pkg)))
		if r.error == OK and typeof(r.result) == TYPE_DICTIONARY and r.result.get("ok", false):
			info = r.result
	if ver == "":
		ver = str(info.get("version", ""))
	var inst = str(info.get("installer", ""))
	var name2 = str(info.get("name", "")).strip_edges()
	if name2 == "":
		name2 = display_name.strip_edges()
	if name2 == "" and rec != null:
		name2 = str(rec.get("name", "")).strip_edges()
	if name2 == "":
		name2 = pkg.split(".")[pkg.split(".").size() - 1]
	var bytes = float(info.get("apk_bytes", 0))
	var lines = ["Everything on this page (name, icon, version, size) comes from Android, not from the Store."]
	if info.has("last_update"):
		var d = OS.get_datetime_from_unix_time(int(float(info["last_update"]) / 1000.0))
		lines.append("Last updated %04d-%02d-%02d." % [d["year"], d["month"], d["day"]])
	return {"id": id, "name": name2, "category": "Apps", "developer": "Not from the Store (installed by you)", "version": ver,
		"size_mb": stepify(bytes / 1048576.0, 0.1) if bytes > 0.0 else 0, "min_sdk": int(info.get("min_sdk", 0)),
		"summary": pkg, "description": PoolStringArray(lines).join("\n\n"), "unofficial": true,
		"installer": inst if inst != "" else "sideloaded", "compat": "confirmed", "package": pkg, "hidden": true}

func is_env(a) -> bool:
	return str(a.get("kind", "app")) == "env"

# installed on this headset? Asks Android (by package). Returns "" if not, else a short status.
func installed_text(a) -> String:
	var m = main()
	if m == null or m.app_manager == null:
		return ""
	var inst = m.app_manager.installed_by_package(str(a.get("package", "")))
	if inst == null:
		return ""
	var have = str(inst.get("version", ""))
	var cat = str(a.get("version", ""))
	if have != "" and cat != "" and have != cat:
		return "Installed (v" + have + "). Catalog lists v" + cat
	return "Installed" + ((" (v" + have + ")") if have != "" else "")

func entry(id: String):
	for a in apps:
		if a["id"] == id:
			return a
	return null

func src_url(a) -> String:
	return act.src_url(a)

func url_ok(url: String) -> bool:
	return act.dl_url_ok(url)

# builds the page the window asks for: "store" (listing) or "store_app" (product)
func build(window, id: String):
	_h = window
	if not _loaded:
		_load()
	if id == "store":
		detail_section = "summary"
		layout.build_listing(window)
	else:
		page_app(window)

static func section_of(a) -> String:
	return SECTION_OF.get(str(a.get("category", "")), "Apps")

# environments are not sold in the Store on the Quest: they live in Settings > Personalization > Virtual Environment
func _matches(a) -> bool:
	if is_env(a) or a.get("hidden", false):
		return false
	if category == "Wishlist":
		if not (str(a["id"]) in wishlist()):
			return false
	elif category != "All" and search == "" and section_of(a) != category:
		return false
	if genre != "All" and str(a.get("category", "")) != genre:
		return false
	if not compat_match(a):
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

# artwork only if you put <id>.jpg / .png in the store folder or in res/store_art (none is bundled)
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
	# no artwork of its own: use the icon Android has for the app when it is installed (the same picture the Library shows)
	return _installed_icon(id)

func _installed_icon(id: String):
	var a = entry(id)
	var m = main()
	if a == null or m == null or m.app_manager == null:
		return null
	var pk = str(a.get("package", ""))
	if pk == "":
		return null
	for d in m.app_manager.apps_data:
		if str(d.get("package", "")) == pk:
			var b64 = str(d.get("icon", ""))
			if b64 != "":
				return m.app_manager._resolve_icon(b64)
	return null

func _open(id):
	detail_id = id
	detail_section = "summary"
	act._confirm = false
	_h.show_page("store_app")

func _back():
	detail_id = ""
	_h.show_page("store")

func _open_search():
	_h.open_search(search)

func set_search(txt: String):
	search = txt
	_h.show_page("store")

# ---------------- product page ----------------
func page_app(h):
	var a = entry(detail_id)
	if a == null:
		h._note("That app isn't in the catalog any more.")
		return
	layout.build_detail(h, a)
	if detail_section == "more":
		layout.more_info(h.col, a, more_notes(a))
		source.add_rows(h.col, a)
		return
	status.build(h.col, a, act)

func more_notes(a) -> Array:
	var notes = []
	var c = COMPAT.get(a.get("compat", "untested"), COMPAT["untested"])
	if str(a.get("compat_note", "")) != "":
		notes.append(["Oculus Go: " + str(a["compat_note"]), OTheme.c("text_dim")])
	for l in act.compat(a)["lines"]:
		notes.append([str(l[0]), status.COLORS.get(str(l[1]), OTheme.c("text_dim"))])
	if Local.is_local(a):
		notes.append(["This app is too big to travel inside Horizon Classic. It uses the APK file you already have on this headset: put " + str(Local.names_for(a)[0]) + " in " + user_dir() + " or in Download. Horizon Classic only reads it to check it and never copies, changes or deletes it. Installing goes through Android's own installer, where you confirm.", OTheme.c("text_dim")])
	elif Bundled.available(a):
		notes.append(["The package comes inside Horizon Classic: it is copied out, checked, and installed with Android's own installer (you confirm there).", OTheme.c("text_dim")])
	elif act.has_source(a):
		notes.append(["Downloaded over HTTPS from the developer's own address, saved as " + user_dir() + "/" + str(a["id"]) + ".apk, checked, and only then handed to Android's installer (you confirm there). An interrupted download can be resumed.", OTheme.c("text_dim")])
	notes.append(["Checked against the catalog's SHA-256 before install." if str(a.get("sha256", "")) != "" else "The catalog has no checksum for this file; it is still checked to be a complete Android app.", OTheme.c("text_dim")])
	return notes

# called by the window when a job or install state changed
func state_changed():
	if _h.page_id == "store_app":
		if status.a != null and status.refresh():
			return
		_h.show_page("store_app")
	elif _h.page_id == "store":
		_h.show_page("store")

func progress_only():
	if _h.page_id == "store_app" and status.a != null:
		status.refresh()

func _launch(a):
	act._launch(a)

func primary_action(a) -> Array:
	return act.primary(a)

func on_resume():
	act.on_resume()

# test hooks for the PC rig
func _debug_view(cat: String, section: String, id: String = ""):
	category = cat
	detail_section = section
	if id != "":
		detail_id = id
		_h.show_page("store_app")
	else:
		_h.show_page("store")

func _debug_state(id, state: String, code: String, msg: String):
	act._dl_id = str(id)
	act._dl_state = state
	act._dl_code = code
	act._dl_msg = msg
	_h.show_page("store_app")
