extends Control
const OTheme = preload("res://scripts/OTheme.gd")

const UIKit = preload("res://scripts/UIKit.gd")
const TileTexS = preload("res://scripts/TileTex.gd")
const SysApps = preload("res://scripts/SystemApps.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const OnScreenKeyboardS = preload("res://scripts/OnScreenKeyboard.gd")
const EmojiLabelS = preload("res://scripts/EmojiLabel.gd")
const AppMenuS = preload("res://scripts/AppMenu.gd")
const AppPanelsS = preload("res://scripts/AppPanels.gd")
const AppLocksS = preload("res://scripts/AppLocks.gd")
const LibV49S = preload("res://scripts/LibraryV49.gd")
const LibV50S = preload("res://scripts/LibraryV50.gd")
const PluginHasS = preload("res://scripts/PluginHas.gd")
var lib49 = LibV49S.new()
var lib50 = LibV50S.new()
const AppPermsS = preload("res://scripts/AppPermsData.gd")

signal apps_changed
signal open_own_requested(id)
signal pin_toggled(package_name, make_pinned)
signal library_wanted     # a locked app was opened from the dock: show the Library so the PIN pad is visible
signal permissions_changed
signal store_details_requested(package_name, display_name)   # "See Details" on a Library tile: the Store product page
signal app_permissions_requested(package_name, display_name)   # "Permissions": that app's page in Settings

const MAX_PINS = 7
var tile_tex = TileTexS.new()
var pinned_packages = []   # kept in sync by MainLauncher (same array object)
var locks = AppLocksS.new()      # app locks (PIN) - Settings > Apps > App Locks and the "..." menu
var perms = null                 # permission state per app, created once the plugin is known
var menu = AppMenuS.new(self)
var panels = AppPanelsS.new(self)

var sort_mode = 0      # 0 = recent, 1 = A-Z
var show_system = true   # setting: system apps (Android system apps + Horizon Classic's own) are listed in the Library by default
var filter_mode = 0    # 0 = all (user apps), 1 = VR, 2 = games, 3 = other apps, 4 = system apps
const FILTER_NAMES = ["All", "VR", "Games", "Apps", "System"]
const FILTER_MENU = ["All apps", "VR apps", "Games", "Other apps", "System apps"]
var sort_btn = null
var filter_btn = null
var search_btn = null
var search_text = ""

onready var app_scroll = $ScrollContainer
onready var btn_icons = get_node_or_null("ViewBar/BtnIcons")
onready var btn_list = get_node_or_null("ViewBar/BtnList")
onready var view_bar = get_node_or_null("ViewBar")
onready var count_label = get_node_or_null("ViewBar/CountLabel")

# PC-only sample list (the headset gets the real list from the Java plugin). "system" / "game" mimic the plugin's real fields.
var mock_apps = [
	{"name": "Oculus Browser", "package": "com.oculus.browser", "type": "GO", "system": true},
	{"name": "Netflix VR", "package": "com.netflix.mediaclient", "type": "GEAR", "system": false},
	{"name": "YouTube VR", "package": "com.google.android.youtube.vr", "type": "GO", "system": false},
	{"name": "Oculus TV", "package": "com.oculus.tv", "type": "GO", "system": true},
	{"name": "Firefox Reality", "package": "org.mozilla.firefox_reality", "type": "GO", "system": false},
	{"name": "VLC Media Player", "package": "org.videolan.vlc", "type": "APP", "system": false},
	{"name": "Key Mapper", "package": "io.github.sds100.keymapper", "type": "APP", "system": false},
	{"name": "Sample Game (mock)", "package": "mock.sample.game", "type": "APP", "system": false, "game": true},
	{"name": "Horizon Classic (this launcher)", "package": "aaa.oculusgodotlauncher.app", "type": "APP", "system": false}
]

var default_icon_tex = preload("res://icon.png")
var app_plugin = null
var apps_data = []
var view_mode = "icons"  # "icons" | "list"
var last_launched = {}  # package -> unix timestamp
var usage_last = {}     # package -> unix seconds Android says it was last in front (any way it was opened; needs Usage access)
var usage_access = false
var usage_known = false # the Java side answered (an APK older than the scripts can't)
var app_container = null
var grid_columns = 4
var icon_cell_size = Vector2(320, 320)
var _layout_ready = false

const GRID_GAP = 16
const LIST_ROW_HEIGHT = 80
const LIST_ICON_SIZE = Vector2(64, 64)
const TARGET_CELL = 300
const MIN_COLS = 3
const MAX_COLS = 4
# Always reserve vertical-scrollbar width — when it appears Godot shrinks the
# content area and an over-wide grid gets clipped on the right.
const SCROLLBAR_RESERVE = 36
# Which packages are system / tool entries lives in SystemApps.gd (the registry), not here.

func _ready():
	Language.connect("language_changed", self, "_on_language_changed")
	_resolve_plugin()
	_load_settings()
	_setup_view_buttons()
	rect_clip_content = true
	if app_scroll:
		UIKit.style_scroll(app_scroll)
		app_scroll.rect_clip_content = true
		app_scroll.scroll_horizontal_enabled = false
		app_scroll.scroll_vertical_enabled = true
		app_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		app_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	app_container = app_scroll.get_node_or_null("GridContainer")
	if app_container == null:
		app_container = app_scroll.get_node_or_null("ListContainer")
	call_deferred("_refresh_after_layout")

func _refresh_after_layout():
	# Wait until VBox/Scroll have real sizes before measuring cells
	yield(get_tree(), "idle_frame")
	yield(get_tree(), "idle_frame")
	_layout_ready = true
	refresh_app_list()

func _notification(what):
	if what == NOTIFICATION_RESIZED and _layout_ready:
		_relayout_if_needed()

func _relayout_if_needed():
	if view_mode != "icons" or not _layout_ready:
		return
	if app_scroll == null or app_scroll.rect_size.x < 400:
		return
	var prev_cols = grid_columns
	var prev_cell = icon_cell_size
	_compute_grid_metrics()
	# Ignore tiny width jitter from scrollbar show/hide (avoids rebuild loops)
	if prev_cols != grid_columns or abs(prev_cell.x - icon_cell_size.x) > 8.0:
		if app_container and is_instance_valid(app_container) and app_container.get_class() == "GridContainer":
			app_container.columns = grid_columns
			app_container.set("custom_constants/hseparation", GRID_GAP)
			app_container.set("custom_constants/vseparation", GRID_GAP)
		if apps_data.size() > 0:
			_rebuild_ui()

func _scroll_inner_width() -> float:
	var w = 0.0
	if app_scroll and is_instance_valid(app_scroll):
		w = app_scroll.rect_size.x
		var vsb = app_scroll.get_v_scrollbar()
		if vsb and vsb.visible and vsb.rect_size.x > 0.0:
			w -= vsb.rect_size.x
		else:
			w -= float(SCROLLBAR_RESERVE)
	if w < 400.0:
		w = rect_size.x - float(SCROLLBAR_RESERVE)
	if w < 400.0:
		w = 1360.0
	return w

func _compute_grid_metrics():
	var avail_w = _scroll_inner_width()
	var cols = int(floor(float(avail_w + GRID_GAP) / float(TARGET_CELL + GRID_GAP)))
	cols = int(clamp(cols, MIN_COLS, MAX_COLS))
	var forced = int(Experimental.get_val("lib_cols"))
	if forced >= 2:
		cols = forced   # Experimental Lab > Library columns
	# Fill the usable width (scroll area minus scrollbar), not the raw rect
	var cell = int(floor(float(avail_w - float(GRID_GAP) * float(cols - 1)) / float(cols)))
	if cell < 120:
		cell = 120
	while cols > 1 and (cell * cols + GRID_GAP * (cols - 1)) > int(avail_w):
		cell -= 1
	grid_columns = cols
	icon_cell_size = Vector2(cell, cell)
	print("[AppMgr] Grid layout cols=", cols, " cell=", cell, " avail_w=", avail_w)

func _resolve_plugin():
	if Engine.has_singleton("AppManagerPlugin"):
		app_plugin = Engine.get_singleton("AppManagerPlugin")
		print("[AppMgr] Loaded AppManagerPlugin singleton.")
	else:
		app_plugin = null
		print("[AppMgr] AppManagerPlugin singleton not found yet.")
	perms = AppPermsS.new(app_plugin)

func _on_language_changed(_locale):
	_update_view_button_labels()
	_rebuild_ui()

func _load_settings():
	var config = ConfigFile.new()
	var err = config.load("user://settings.cfg")
	if err == OK:
		view_mode = config.get_value("apps", "view_mode", "icons")
		show_system = bool(config.get_value("apps", "show_system", true))
		# Settings > Personalization > App Library: the filter and sort the Library opens with
		sort_mode = int(config.get_value("apps", "default_sort", 0))
		filter_mode = int(config.get_value("apps", "default_filter", 0))
		var json_str = config.get_value("apps", "last_launched", "{}")
		var parse_result = JSON.parse(json_str)
		if parse_result.error == OK and typeof(parse_result.result) == TYPE_DICTIONARY:
			last_launched = parse_result.result
		else:
			last_launched = {}
	# The Quest has no list view: always use the grid
	view_mode = "icons"

func set_show_system(on: bool):
	show_system = on
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("apps", "show_system", on)
	config.save("user://settings.cfg")
	_rebuild_ui()
	emit_signal("apps_changed")

# OldUI-Go's own applications as Library entries (role "system", own = true). Opening one opens that part of the launcher.
func _add_own_apps():
	for o in SysApps.OWN:
		if str(o["id"]) == "launcher":
			continue     # the Library doesn't list itself
		apps_data.append({"name": str(o["name"]), "package": "oldui:" + str(o["id"]), "type": "APP", "icon": "",
			"role": SysApps.ROLE_SYSTEM, "why": "Horizon Classic application (" + str(o["where"]) + ")", "own": true, "version": "",
			"no_library": str(o["id"]) == "profile", "always": str(o["id"]) == "events"})   # Profile lives on the dock and in Settings, not as a Library tile

func _save_view_mode():
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("apps", "view_mode", view_mode)
	config.save("user://settings.cfg")

func _save_last_launched():
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("apps", "last_launched", JSON.print(last_launched))
	config.save("user://settings.cfg")

func _setup_view_buttons():
	if btn_icons:
		btn_icons.toggle_mode = true
		btn_icons.rect_min_size = Vector2(140, 44)
		if not btn_icons.is_connected("pressed", self, "_on_view_icons_pressed"):
			btn_icons.connect("pressed", self, "_on_view_icons_pressed")
	if btn_list:
		btn_list.toggle_mode = true
		btn_list.rect_min_size = Vector2(140, 44)
		if not btn_list.is_connected("pressed", self, "_on_view_list_pressed"):
			btn_list.connect("pressed", self, "_on_view_list_pressed")
	_ensure_count_label()
	_style_header()
	_update_view_button_labels()
	_sync_view_button_state()

func _ensure_count_label():
	if count_label != null and is_instance_valid(count_label):
		return
	if view_bar == null:
		return
	var spacer = Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_bar.add_child(spacer)
	count_label = Label.new()
	count_label.name = "CountLabel"
	count_label.valign = Label.VALIGN_CENTER
	count_label.add_color_override("font_color", Color(0.75, 0.8, 0.9, 1))
	view_bar.add_child(count_label)

func _update_view_button_labels():
	if btn_icons:
		btn_icons.text = Language.translate("VIEW_ICONS")
	if btn_list:
		btn_list.text = Language.translate("VIEW_LIST")
	_update_count_label()

func _update_count_label():
	if count_label:
		count_label.text = Language.translate("APP_COUNT") % user_app_count()
	_refresh_header_buttons()

func _sync_view_button_state():
	if btn_icons:
		btn_icons.pressed = (view_mode == "icons")
	if btn_list:
		btn_list.pressed = (view_mode == "list")

func _on_view_icons_pressed():
	if view_mode == "icons":
		_sync_view_button_state()
		return
	view_mode = "icons"
	_save_view_mode()
	_sync_view_button_state()
	_ensure_container()
	_rebuild_ui()

func _on_view_list_pressed():
	if view_mode == "list":
		_sync_view_button_state()
		return
	view_mode = "list"
	_save_view_mode()
	_sync_view_button_state()
	_ensure_container()
	_rebuild_ui()

func _ensure_container():
	var want_grid = (view_mode == "icons")
	if want_grid:
		_compute_grid_metrics()
	if app_container != null and is_instance_valid(app_container):
		var is_grid = app_container.get_class() == "GridContainer"
		if want_grid == is_grid:
			if is_grid:
				app_container.columns = grid_columns
				app_container.set("custom_constants/hseparation", GRID_GAP)
				app_container.set("custom_constants/vseparation", GRID_GAP)
				app_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				app_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			return
		_clear_container()
		app_container.queue_free()
		app_container = null

	if want_grid:
		var grid = GridContainer.new()
		grid.name = "GridContainer"
		grid.columns = grid_columns
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = 0
		grid.set("custom_constants/hseparation", GRID_GAP)
		grid.set("custom_constants/vseparation", GRID_GAP)
		app_scroll.add_child(grid)
		app_container = grid
	else:
		var vbox = VBoxContainer.new()
		vbox.name = "ListContainer"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.size_flags_vertical = 0
		vbox.set("custom_constants/separation", 8)
		app_scroll.add_child(vbox)
		app_container = vbox

func refresh_app_list():
	if _icon_cache.size() > 150:
		_icon_cache.clear()
	if app_plugin == null:
		_resolve_plugin()

	apps_data.clear()
	if app_plugin:
		_load_plugin_apps()
	elif OS.get_name() == "Android":
		push_warning("AppManagerPlugin is not available. Showing empty list.")
		print("[AppMgr] Plugin missing — skip pm fallback on device.")
	else:
		_load_mock_apps()

	_add_own_apps()
	read_usage()
	_ensure_container()
	_rebuild_ui()

func _load_plugin_apps():
	var json_str = str(app_plugin.getInstalledAppsJson())
	print("[AppMgr] Apps JSON length: ", json_str.length())
	if json_str.length() == 0:
		print("[AppMgr] Plugin returned empty string.")
		return
	var parse_result = JSON.parse(json_str)
	if parse_result.error == OK and typeof(parse_result.result) == TYPE_ARRAY:
		for app in parse_result.result:
			if typeof(app) != TYPE_DICTIONARY:
				continue
			var pkg = str(app.get("package", ""))
			var app_name = str(app.get("name", "Unknown"))
			var role = SysApps.role_of(app)
			if role == SysApps.ROLE_TOOL:
				continue
			var entry = {
				"name": app_name,
				"package": pkg,
				"type": str(app.get("type", "APP")),
				"icon": str(app.get("icon", "")),
				"role": role,
				"why": SysApps.reason(app),
				"version": str(app.get("version", "")),
			}
			apps_data.append(entry)
		print("[AppMgr] Loaded ", apps_data.size(), " apps from plugin.")
		# Stage Z.6: "<app> was updated" notices (call_deferred: the launcher's notification centre may not exist yet at the first load)
		call_deferred("_check_app_updates")
	else:
		push_error("Failed to parse installed apps JSON: " + str(parse_result.error_string))
		print("[AppMgr] JSON parse failed: ", parse_result.error_string)

func _check_app_updates():
	var m = get_tree().root.get_node_or_null("MainLauncher") if is_inside_tree() else null
	if m == null:
		m = get_tree().current_scene if is_inside_tree() else null
	if m != null:
		load("res://scripts/AppUpdates.gd").check(apps_data, m)

# kept for older callers: true for entries that must never be shown anywhere (registry "tool" role)
func _is_hidden_launcher(pkg, app_name):
	return SysApps.role_of({"package": pkg, "name": app_name, "system": false}) == SysApps.ROLE_TOOL

func _load_mock_apps():
	for app in mock_apps:
		var m = {"name": app.get("name", "Unknown"), "package": app.get("package", ""), "type": app.get("type", "APP"), "icon": "",
			"system": bool(app.get("system", false)), "game": bool(app.get("game", false))}
		var mrole = SysApps.role_of(m)
		if mrole == SysApps.ROLE_TOOL:
			continue
		m["role"] = mrole
		m["why"] = SysApps.reason(m)
		apps_data.append(m)

func _is_vr_type(t) -> bool:
	return t == "GO" or t == "GEAR" or t == "QUEST"

func _matches_filter(a) -> bool:
	if a.get("no_library", false):
		return false
	var role = str(a.get("role", SysApps.ROLE_USER))
	# system apps: in "All" and "System" while the setting is on (default), only in "System" when it is off
	var is_sys = role == SysApps.ROLE_SYSTEM
	if filter_mode == 4:
		if not is_sys:
			return false
	elif is_sys and not ((show_system or a.get("always", false)) and filter_mode == 0):
		return false      # "always": Explore stays in the Library's "All" view even with system apps hidden
	if search_text != "" and String(a.get("name", "")).to_lower().find(search_text.to_lower()) == -1:
		return false
	if filter_mode == 1:
		return role == SysApps.ROLE_VR
	if filter_mode == 2:
		return role == SysApps.ROLE_GAME
	if filter_mode == 3:
		return role == SysApps.ROLE_USER
	return true

# how many apps the Library header counts: everything listed in the current view family
# the installed app with this package (user or system), or null: used by the Store to show "Installed"
func installed_by_package(pkg: String):
	if pkg == "":
		return null
	for a in apps_data:
		if a.get("package", "") == pkg:
			return a
	return null

func user_app_count() -> int:
	var n = 0
	for a in apps_data:
		if a.get("no_library", false):
			continue
		var r = str(a.get("role", SysApps.ROLE_USER))
		if SysApps.is_listed(r) or ((show_system or a.get("always", false)) and r == SysApps.ROLE_SYSTEM):
			n += 1
	return n

# Android system apps only (not OldUI-Go's own entries)
func android_system_count() -> int:
	var n = 0
	for a in apps_data:
		if str(a.get("role", "")) == SysApps.ROLE_SYSTEM and not a.get("own", false):
			n += 1
	return n

func system_app_count() -> int:
	var n = 0
	for a in apps_data:
		if str(a.get("role", "")) == SysApps.ROLE_SYSTEM and not a.get("no_library", false):
			n += 1
	return n

func _sorted_apps() -> Array:
	var list = []
	for a in apps_data:
		if _matches_filter(a):
			list.append(a)
	if sort_mode == 1:
		list.sort_custom(self, "_cmp_name_asc")
	elif sort_mode == 2:
		list.sort_custom(self, "_cmp_name_desc")
	else:
		list.sort_custom(self, "_cmp_last_launched")
	return list

func clear_recents():
	last_launched.clear()
	_save_last_launched()
	_rebuild_ui()

# when an app was last used: opened from OldUI-Go, or in front according to Android's usage statistics, whichever is newer
func _last_used(pkg) -> float:
	return max(float(last_launched.get(pkg, 0)), float(usage_last.get(pkg, 0)))

# Android's list of lately used apps (Usage access is the same permission the return watcher uses). Returns true when it changed.
func read_usage() -> bool:
	if app_plugin == null or not PluginHasS.has(app_plugin, "recentUsageJson"):
		usage_known = false
		return false
	return _apply_usage(str(app_plugin.call("recentUsageJson")))

func _apply_usage(raw: String) -> bool:
	var r = JSON.parse(raw)
	if r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
		return false
	usage_known = true
	usage_access = bool(r.result.get("access", false))
	var fresh = {}
	var arr = r.result.get("apps", [])
	if typeof(arr) == TYPE_ARRAY:
		for e in arr:
			if typeof(e) == TYPE_DICTIONARY:
				fresh[str(e.get("p", ""))] = float(e.get("t", 0)) / 1000.0
	var changed = fresh != usage_last
	usage_last = fresh
	return changed

# test hook (PC rig): feed an answer as the Java side would give it
func debug_usage(raw: String):
	if _apply_usage(raw):
		_rebuild_ui()

func refresh_usage():
	if read_usage():
		_rebuild_ui()
	emit_signal("apps_changed")   # the dock rebuilds its recents every time we come back, even if the list looks the same

# one dictionary of counts for the Settings readout: where the recents list loses apps (headset diagnosis)
func recents_report(pinned: Array) -> Dictionary:
	var by_us = 0
	var by_us_installed = 0
	var by_usage_installed = 0
	var by_usage_system = 0
	for a in apps_data:
		var pkg = a.get("package", "")
		var rr = str(a.get("role", SysApps.ROLE_USER))
		if last_launched.has(pkg):
			by_us_installed += 1
		if usage_last.has(pkg):
			if rr == SysApps.ROLE_SYSTEM:
				by_usage_system += 1
			else:
				by_usage_installed += 1
	by_us = last_launched.size()
	var cand = get_recent_apps(12)
	var not_pinned = 0
	for a in cand:
		if not (str(a.get("package", "")) in pinned):
			not_pinned += 1
	return {"apps": apps_data.size(), "ours": by_us, "ours_installed": by_us_installed, "usage": usage_last.size(), "usage_installed": by_usage_installed, "usage_system": by_usage_system, "candidates": cand.size(), "not_pinned": not_pinned}

func get_recent_apps(max_count: int) -> Array:
	var out = []
	var list = apps_data.duplicate()
	list.sort_custom(self, "_cmp_last_launched")
	for a in list:
		var pkg = a.get("package", "")
		var rr = str(a.get("role", SysApps.ROLE_USER))
		if rr == SysApps.ROLE_TOOL:
			continue
		var by_us = last_launched.has(pkg)
		# apps seen only through Android's usage list are limited to ordinary apps (not Oculus/Android system packages)
		var by_usage = usage_last.has(pkg) and rr != SysApps.ROLE_SYSTEM
		if not (by_us or by_usage):
			continue
		out.append(a)
		if out.size() >= max_count:
			break
	return out

func _cmp_name_asc(a, b) -> bool:
	return String(a.get("name", "")).to_lower() < String(b.get("name", "")).to_lower()

func _cmp_name_desc(a, b) -> bool:
	return String(a.get("name", "")).to_lower() > String(b.get("name", "")).to_lower()

func _cmp_last_launched(a, b) -> bool:
	var ta = _last_used(a.get("package", ""))
	var tb = _last_used(b.get("package", ""))
	if ta != tb:
		return ta > tb
	return String(a.get("name", "")).to_lower() < String(b.get("name", "")).to_lower()

func _clear_container():
	if app_container == null or not is_instance_valid(app_container):
		return
	for child in app_container.get_children():
		child.queue_free()

var _built_sig = ""

# which apps the current filter / search lets through (names in order): a search that changes nothing needs no rebuild
func _match_sig() -> String:
	var out = []
	for a in apps_data:
		if _matches_filter(a):
			out.append(str(a.get("package", "")))
	return view_mode + "|" + PoolStringArray(out).join(",")

func _rebuild_ui():
	_built_sig = _match_sig()
	if app_container == null or not is_instance_valid(app_container):
		_ensure_container()
	if view_mode == "icons":
		_compute_grid_metrics()
		if app_container and app_container.get_class() == "GridContainer":
			app_container.columns = grid_columns
			app_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			app_container.size_flags_vertical = 0
	_clear_container()
	_update_count_label()
	if apps_data.size() == 0:
		_show_no_apps_label(Language.translate("NO_APPS"))
		return

	var sorted = _sorted_apps()
	if sorted.empty():
		_show_no_apps_label("No system apps found" if filter_mode == 4 else ("Nothing matches '" + search_text + "'" if search_text != "" else "No apps in this view"))
		_update_count_label()
		return
	for app in sorted:
		if view_mode == "list":
			_create_list_row(app["name"], app["package"], app["type"], app["icon"])
		else:
			_create_icon_button(app["name"], app["package"], app["type"], app["icon"])
	if view_mode == "icons":
		lib49.add_more_tile(self)
	emit_signal("apps_changed")

func _show_no_apps_label(msg: String):
	if app_container == null:
		return
	var label = Label.new()
	label.text = msg
	label.align = Label.ALIGN_CENTER
	app_container.add_child(label)
	EmojiLabelS.message(label, msg)      # Nothing matches '😀': draws the emoji (a label can't)

var _icon_cache = {}   # icon text hash -> texture: the Library is rebuilt on every sort/filter/search, so decode each icon only once

func get_texture_from_base64(base64_str: String) -> ImageTexture:
	if base64_str == "":
		return null
	var ck = base64_str.hash()
	if _icon_cache.has(ck):
		return _icon_cache[ck]
	var image = Image.new()
	var bytes = Marshalls.base64_to_raw(base64_str)
	var err = image.load_jpg_from_buffer(bytes)
	if err != OK:
		err = image.load_png_from_buffer(bytes)
	if err == OK:
		var tex = ImageTexture.new()
		tex.create_from_image(image)
		_icon_cache[ck] = tex
		return tex
	print("[AppMgr] Failed to decode icon, err=", err)
	return null

func _resolve_icon(base64_icon: String) -> Texture:
	return get_texture_from_base64(base64_icon)

func _badge_color(type: String) -> Color:
	if type == "GO":
		return Color("5b6472")
	elif type == "GEAR":
		return Color("5b6472")
	elif type == "QUEST":
		return Color("5b6472")
	return Color("6a7380")

func _tile_index(display_name: String) -> int:
	var known = {"store": 0, "explore": 1, "tv": 2, "browser": 3, "events": 4, "settings": 5, "files": 6, "file viewer": 7, "scoreboards": 8, "move": 9, "guide": 10}
	var key = display_name.to_lower().strip_edges()
	if known.has(key):
		return known[key]
	var h = display_name.hash()
	if h < 0:
		h = -h
	return h % 11

func _tile_style(idx: int, tint: Color = Color(1, 1, 1, 1)) -> StyleBoxTexture:
	var sb = StyleBoxTexture.new()
	sb.texture = tile_tex.get_tex("res://ui/tiles/tile_" + str(idx) + ".png")
	sb.modulate_color = tint
	sb.margin_left = tile_tex.margin_px()
	sb.margin_right = tile_tex.margin_px()
	sb.margin_top = tile_tex.margin_px()
	sb.margin_bottom = tile_tex.margin_px()
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

func _focus_ring() -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(3)
	s.border_color = Color(1, 1, 1, 0.95)
	s.set_corner_radius_all(OTheme.rad(18))
	return s

func _apply_card_styles(btn: Button, display_name: String = ""):
	var idx = _tile_index(display_name)
	btn.add_stylebox_override("normal", _tile_style(idx, Color(0.88, 0.88, 0.88, 1)))
	btn.add_stylebox_override("hover", _tile_style(idx, Color(1, 1, 1, 1)))
	btn.add_stylebox_override("pressed", _tile_style(idx, Color(0.72, 0.72, 0.72, 1)))
	btn.add_stylebox_override("focus", _focus_ring())
	btn.add_stylebox_override("disabled", _tile_style(idx, Color(0.6, 0.6, 0.6, 1)))

func _make_badge(type: String) -> PanelContainer:
	var badge_container = PanelContainer.new()
	var badge_style = StyleBoxFlat.new()
	badge_style.content_margin_left = 8
	badge_style.content_margin_right = 8
	badge_style.content_margin_top = 3
	badge_style.content_margin_bottom = 3
	badge_style.corner_radius_top_left = 6
	badge_style.corner_radius_top_right = 6
	badge_style.corner_radius_bottom_left = 6
	badge_style.corner_radius_bottom_right = 6
	badge_style.bg_color = _badge_color(type)
	badge_container.add_stylebox_override("panel", badge_style)
	badge_container.mouse_filter = Control.MOUSE_FILTER_PASS
	badge_container.rect_min_size = Vector2(52, 24)

	var badge_label = Label.new()
	badge_label.text = type
	badge_label.align = Label.ALIGN_CENTER
	badge_label.valign = Label.VALIGN_CENTER
	badge_label.add_color_override("font_color", Color(1, 1, 1, 1))
	badge_container.add_child(badge_label)
	return badge_container

func _add_app_icon(parent: Control, display_name: String, type: String, base64_icon: String, fill: bool):
	var tex = _resolve_icon(base64_icon)
	var icon_size = int(parent.rect_min_size.y * 0.46)
	if tex != null:
		var icon_rect = TextureRect.new()
		if fill:
			icon_rect.anchor_top = 0.5
			icon_rect.anchor_bottom = 0.5
			icon_rect.margin_top = -icon_size / 2
			icon_rect.margin_bottom = icon_size / 2
			icon_rect.margin_left = 22
			icon_rect.margin_right = 22 + icon_size
		else:
			icon_rect.rect_min_size = LIST_ICON_SIZE
		icon_rect.expand = true
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_rect.texture = tex
		icon_rect.material = UIKit.rounded_material(0.16)
		parent.add_child(icon_rect)
		return

	var initial = "?"
	if display_name.length() > 0:
		initial = display_name.substr(0, 1).to_upper()
	if fill:
		# Quest style: a plain white glyph on the gradient tile
		var glyph = Label.new()
		glyph.text = initial
		glyph.align = Label.ALIGN_CENTER
		glyph.valign = Label.VALIGN_CENTER
		glyph.add_font_override("font", load("res://ui/fonts/f_letter.tres"))
		glyph.add_color_override("font_color", Color(1, 1, 1, 1))
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glyph.anchor_top = 0.5
		glyph.anchor_bottom = 0.5
		glyph.margin_top = -icon_size / 2
		glyph.margin_bottom = icon_size / 2
		glyph.margin_left = 22
		glyph.margin_right = 22 + icon_size
		parent.add_child(glyph)
		return

	var placeholder = Panel.new()
	var ph_style = StyleBoxFlat.new()
	ph_style.bg_color = Color(1, 1, 1, 0.22)
	ph_style.set_corner_radius_all(OTheme.rad(14))
	placeholder.add_stylebox_override("panel", ph_style)
	placeholder.mouse_filter = Control.MOUSE_FILTER_PASS
	placeholder.rect_min_size = LIST_ICON_SIZE
	parent.add_child(placeholder)
	var letter = Label.new()
	letter.text = initial
	letter.align = Label.ALIGN_CENTER
	letter.valign = Label.VALIGN_CENTER
	letter.add_color_override("font_color", Color(1, 1, 1, 0.95))
	letter.mouse_filter = Control.MOUSE_FILTER_PASS
	letter.anchor_right = 1.0
	letter.anchor_bottom = 1.0
	placeholder.add_child(letter)

func _create_icon_button(display_name: String, package_name: String, type: String, base64_icon: String):
	# every UI style uses the same tiles now (gradient + glyph for built-in apps, blurred icon art for the others); the
	# width/height ratio follows the style
	app_container.add_child(lib50.build_tile(self, display_name, package_name, base64_icon, LibV49S.ratio()))

func _create_list_row(display_name: String, package_name: String, type: String, base64_icon: String):
	var btn = Button.new()
	btn.rect_min_size = Vector2(0, LIST_ROW_HEIGHT)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = ""
	_apply_card_styles(btn, display_name)
	btn.connect("pressed", self, "_on_app_pressed", [display_name, package_name])

	var margin = MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.set("custom_constants/margin_left", 12)
	margin.set("custom_constants/margin_right", 12)
	margin.set("custom_constants/margin_top", 8)
	margin.set("custom_constants/margin_bottom", 8)
	btn.add_child(margin)

	var hbox = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.set("custom_constants/separation", 14)
	margin.add_child(hbox)

	_add_app_icon(hbox, display_name, type, base64_icon, false)

	var name_label = Label.new()
	name_label.text = display_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.valign = Label.VALIGN_CENTER
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_child(name_label)

	hbox.add_child(_make_badge(type))
	hbox.add_child(_make_more_button(display_name, package_name, false))
	app_container.add_child(btn)

func _on_app_pressed(display_name: String, package_name: String):
	if menu.allow_launch(display_name, package_name):
		_launch_unlocked(display_name, package_name)

# small padlock on the corner of a locked app's tile
func _add_lock_badge(btn: Control, pkg: String):
	if not locks.is_locked(pkg):
		return
	var ic = UIKit.icon("res://ui/v47/g_lock.png", 26, false)
	ic.name = "LockBadge"
	ic.modulate = Color(1, 1, 1, 0.92)
	ic.anchor_top = 1.0
	ic.anchor_bottom = 1.0
	ic.margin_left = 10
	ic.margin_right = 36
	ic.margin_top = -36
	ic.margin_bottom = -10
	btn.add_child(ic)

func perms_changed():
	emit_signal("permissions_changed")

func _launch_unlocked(display_name: String, package_name: String):
	if package_name.begins_with("oldui:"):
		last_launched[package_name] = OS.get_unix_time()
		_save_last_launched()
		emit_signal("open_own_requested", package_name.substr(6))
		return
	if _is_hidden_launcher(package_name, display_name):
		print("[AppMgr] Ignoring launch of self/legacy package")
		return
	print("[AppMgr] Launching app: ", display_name, " (", package_name, ")")
	last_launched[package_name] = OS.get_unix_time()
	_save_last_launched()
	_rebuild_ui()

	if app_plugin:
		app_plugin.launchApp(package_name)
	elif OS.get_name() == "Android":
		var args = ["-p", package_name, "-c", "android.intent.category.LAUNCHER", "1"]
		var err = OS.execute("monkey", args, false)
		if err != OK:
			push_error("Failed to launch APK: " + str(err))
	else:
		var info_box = AcceptDialog.new()
		info_box.window_title = Language.translate("MOCK_LAUNCH_TITLE")
		info_box.dialog_text = Language.translate("MOCK_LAUNCH") % [display_name, package_name]
		add_child(info_box)
		info_box.popup_centered()

func _pill_style(bg: Color) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = OTheme.remap(bg)
	sb.set_corner_radius_all(OTheme.rad(12))
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _style_header():
	if view_bar == null:
		return
	view_bar.rect_min_size = Vector2(0, 56)
	if btn_icons:
		btn_icons.visible = false
	if btn_list:
		btn_list.visible = false
	var old_spacer = view_bar.get_node_or_null("Spacer")
	if old_spacer:
		old_spacer.visible = false
	if view_bar.get_node_or_null("TitleLabel") == null:
		var title = Label.new()
		title.name = "TitleLabel"
		title.text = "Apps"
		title.valign = Label.VALIGN_CENTER
		title.add_font_override("font", load("res://ui/fonts/f_title.tres"))
		title.add_color_override("font_color", OTheme.c("text"))
		view_bar.add_child(title)
		view_bar.move_child(title, 0)
		var spacer = Control.new()
		spacer.name = "HeaderSpacer"
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view_bar.add_child(spacer)
		view_bar.move_child(spacer, 1)
	_ensure_quick_row()
	lib49.restyle_header(self)
	lib50.restyle_header(self)
	if view_bar.get_node_or_null("SortBtn") == null:
		search_btn = _search_button()
		search_btn.connect("pressed", self, "_on_search_pressed")
		view_bar.add_child(search_btn)
		view_bar.move_child(search_btn, 2)
		sort_btn = _cycler("SortBtn")
		sort_btn.connect("pressed", self, "_on_sort_pressed")
		view_bar.add_child(sort_btn)
		view_bar.move_child(sort_btn, 3)
		filter_btn = _cycler("FilterBtn")
		filter_btn.connect("pressed", self, "_on_filter_pressed")
		view_bar.add_child(filter_btn)
		view_bar.move_child(filter_btn, 4)
	if count_label:
		count_label.visible = false
		view_bar.move_child(count_label, 2)
		count_label.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
		count_label.add_color_override("font_color", OTheme.c("text"))
		count_label.valign = Label.VALIGN_CENTER
		count_label.rect_min_size = Vector2(0, 48)
		count_label.size_flags_vertical = Control.SIZE_FILL
	for b in [btn_icons, btn_list]:
		if b:
			b.rect_min_size = Vector2(110, 48)
			b.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
			b.add_stylebox_override("hover", _pill_style(Color(0.30, 0.31, 0.32, 1)))
			b.add_stylebox_override("pressed", _pill_style(Color(0.40, 0.41, 0.43, 1)))
			b.add_stylebox_override("focus", _pill_style(Color(0.30, 0.31, 0.32, 1)))

# v47 Library: a row of the built-in apps (glyph over a label) between the header and the app grid
const QUICK = [["Store", "res://ui/v47/g_bag.png", "store"], ["Browser", "res://ui/icons/icon_browser.png", "browser"],
	["Explore", "res://ui/v47/g_compass.png", "events"], ["Files", "res://ui/v47/g_folder.png", "files"], ["Camera", "res://ui/v47/g_camera.png", "gallery"],
	["Settings", "res://ui/v47/g_gear.png", "settings"]]

func _ensure_quick_row():
	var box = get_node_or_null("QuickRow")
	if box != null:
		return
	box = HBoxContainer.new()
	box.name = "QuickRow"
	box.rect_min_size = Vector2(0, 104)
	box.add_constant_override("separation", 0)
	for q in QUICK:
		var b = Button.new()
		b.name = "Quick" + q[0]
		b.text = ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.rect_min_size = Vector2(0, 100)
		b.focus_mode = Control.FOCUS_NONE
		b.add_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_stylebox_override("hover", UIKit.flat(OTheme.c("overlay_hover"), 14))
		b.add_stylebox_override("pressed", UIKit.flat(OTheme.c("overlay_pressed"), 14))
		var ic = UIKit.icon(q[1], 34)
		ic.anchor_left = 0.5
		ic.anchor_right = 0.5
		ic.margin_left = -17
		ic.margin_right = 17
		ic.margin_top = 14
		ic.margin_bottom = 48
		b.add_child(ic)
		var l = UIKit.label(q[0], "f_label", OTheme.c("text"))
		l.anchor_right = 1.0
		l.margin_top = 58
		l.margin_bottom = 88
		l.align = Label.ALIGN_CENTER
		b.add_child(l)
		b.connect("pressed", self, "emit_signal", ["open_own_requested", q[2]])
		box.add_child(b)
	add_child(box)
	move_child(box, 1)

func _cycler(btn_name: String) -> Button:
	var b = Button.new()
	b.name = btn_name
	b.rect_min_size = Vector2(190, 48)
	b.align = Button.ALIGN_LEFT
	b.clip_text = true
	b.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
	b.add_stylebox_override("hover", _pill_style(Color(0.30, 0.31, 0.32, 1)))
	b.add_stylebox_override("pressed", _pill_style(Color(0.40, 0.41, 0.43, 1)))
	b.add_stylebox_override("focus", _pill_style(Color(0.30, 0.31, 0.32, 1)))
	var chev = TextureRect.new()
	chev.texture = load("res://ui/icons/icon_chevron.png")
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chev.anchor_left = 1.0
	chev.anchor_right = 1.0
	chev.anchor_top = 0.5
	chev.anchor_bottom = 0.5
	chev.margin_left = -38
	chev.margin_right = -14
	chev.margin_top = -12
	chev.margin_bottom = 12
	b.add_child(chev)
	return b

func _search_button() -> Button:
	var b = Button.new()
	b.name = "SearchBtn"
	b.rect_min_size = Vector2(56, 48)
	b.focus_mode = Control.FOCUS_NONE
	var ic = TextureRect.new()
	ic.texture = load("res://ui/icons/icon_search.png")
	ic.expand = true
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.anchor_left = 0.5
	ic.anchor_right = 0.5
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = -15
	ic.margin_right = 15
	ic.margin_top = -15
	ic.margin_bottom = 15
	b.add_child(ic)
	b.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
	b.add_stylebox_override("hover", _pill_style(Color(0.30, 0.31, 0.32, 1)))
	b.add_stylebox_override("pressed", _pill_style(Color(0.40, 0.41, 0.43, 1)))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _refresh_header_buttons():
	if sort_btn:
		sort_btn.text = LibV50S.SORTS[sort_mode] if sort_mode < LibV50S.SORTS.size() else "Recent"
	if filter_btn:
		var n = 0
		for a in apps_data:
			if _matches_filter(a):
				n += 1
		filter_btn.text = ("Installed" if (filter_mode == 0 and LibV50S.on()) else FILTER_NAMES[filter_mode]) + " (" + str(n) + ")"

func _on_sort_pressed():
	_show_dropdown(sort_btn, LibV50S.SORTS if LibV50S.on() else ["Recent", "A-Z"], sort_mode, "_pick_sort")

func _on_filter_pressed():
	var opts = FILTER_MENU
	if LibV50S.on():
		# v50 lists the count of each view, "All (91)", "Installed (38)" (V10 6 s)
		opts = []
		var keep = filter_mode
		for i in range(FILTER_MENU.size()):
			filter_mode = i
			var n = 0
			for a in apps_data:
				if _matches_filter(a):
					n += 1
			opts.append(str(FILTER_MENU[i]) + " (" + str(n) + ")")
		filter_mode = keep
	_show_dropdown(filter_btn, opts, filter_mode, "_pick_filter")

func _pick_sort(i: int):
	_close_app_menu()
	sort_mode = i
	_rebuild_ui()

func _pick_filter(i: int):
	_close_app_menu()
	filter_mode = i
	_rebuild_ui()

# drop-down list under a header button (our own list: the stock PopupMenu does not take pointer clicks reliably)
func _show_dropdown(anchor: Control, options: Array, current: int, method: String):
	_close_app_menu()
	var host = get_parent()
	if host == null or anchor == null:
		return
	var overlay = Control.new()
	overlay.name = "AppMenuOverlay"
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.connect("gui_input", self, "_on_menu_overlay_input")
	var menu = Panel.new()
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(OTheme.rad(18))
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 16
	menu.add_stylebox_override("panel", st)
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 10
	vb.margin_right = -10
	vb.margin_top = 10
	vb.margin_bottom = -10
	vb.add_constant_override("separation", 4)
	menu.add_child(vb)
	for i in range(options.size()):
		var b = _menu_item(("  " if i != current else "> ") + str(options[i]))
		b.focus_mode = Control.FOCUS_NONE
		LibV50S.style_menu_item(b, i == current)
		b.connect("pressed", self, method, [i])
		vb.add_child(b)
	var rect = anchor.get_global_rect()
	var mw = max(rect.size.x, 260)
	var mh = 20 + options.size() * 62
	menu.rect_size = Vector2(mw, mh)
	var origin = host.get_global_rect().position
	var pos = rect.position - origin
	menu.rect_position = Vector2(clamp(pos.x + rect.size.x - mw, 10, max(10, host.rect_size.x - mw - 10)), pos.y + rect.size.y + 8)
	overlay.add_child(menu)
	host.add_child(overlay)

# ---------------- search: type with the on-screen keyboard, the grid filters as you type ----------------
func _on_search_pressed():
	var host = get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("AppSearchOverlay")
	if old:
		_close_search()
		return
	_close_app_menu()
	var box = Panel.new()
	box.name = "AppSearchOverlay"
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(OTheme.rad(22))
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 18
	box.add_stylebox_override("panel", st)
	var w = min(host.rect_size.x - 80, 940)
	var h = 96            # Stage Z.4: just the text line; the keyboard is its own window now
	box.rect_size = Vector2(w, h)
	box.rect_position = Vector2((host.rect_size.x - w) * 0.5, host.rect_size.y - h - 24)
	var field = Label.new()
	field.name = "Field"
	EmojiLabelS.set_text(field, "Search apps" if search_text == "" else search_text)
	field.rect_position = Vector2(30, 16)
	field.rect_size = Vector2(w - 130, 48)
	field.valign = Label.VALIGN_CENTER
	field.add_font_override("font", load("res://ui/fonts/f_body.tres"))
	field.add_color_override("font_color", OTheme.c("text") if search_text != "" else OTheme.c("text_dim"))
	box.add_child(field)
	# the X: clears what you searched for and closes the search (Library showed the old search with no way out)
	var xb = Button.new()
	xb.name = "ClearX"
	xb.text = "X"
	xb.focus_mode = Control.FOCUS_NONE
	xb.rect_position = Vector2(w - 84, 16)
	xb.rect_size = Vector2(56, 56)
	xb.add_font_override("font", load("res://ui/fonts/f_body.tres"))
	xb.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
	xb.add_stylebox_override("hover", _pill_style(Color(0.30, 0.31, 0.32, 1)))
	xb.add_stylebox_override("pressed", _pill_style(Color(0.40, 0.41, 0.43, 1)))
	xb.add_stylebox_override("focus", StyleBoxEmpty.new())
	xb.connect("pressed", self, "_clear_search")
	box.add_child(xb)
	var kb = OnScreenKeyboardS.new()
	kb.rect_position = Vector2(20, 76)
	kb.build(w - 40)
	kb.text = search_text
	kb.connect("text_changed", self, "_search_changed", [field])
	kb.connect("done", self, "_close_search")
	box.add_child(kb)
	host.add_child(box)

var _search_gen = 0

func _search_changed(t: String, field: Label):
	search_text = t
	EmojiLabelS.set_text(field, "Search apps" if t == "" else t)
	field.add_color_override("font_color", OTheme.c("text") if t != "" else OTheme.c("text_dim"))
	_refresh_search_btn()
	# rebuilding the whole grid on every key press is slow on the headset: wait until typing pauses (a pointer types about one
	# letter a second, so a short wait rebuilt the grid after every letter), and skip it when the same apps are showing anyway
	_search_gen += 1
	var gen = _search_gen
	yield(get_tree().create_timer(0.8), "timeout")
	if gen == _search_gen and is_inside_tree() and _match_sig() != _built_sig:
		_rebuild_ui()
		var g = get_viewport().get_meta("vp_gov") if get_viewport() != null and get_viewport().has_meta("vp_gov") else null
		if g != null:
			g.wake_vp(get_viewport(), 0.3)      # show the filtered grid now, not at the next slow refresh

func _clear_search():
	search_text = ""
	_search_gen += 1
	_close_search()
	_refresh_search_btn()
	if _match_sig() != _built_sig:
		_rebuild_ui()

# the search button is lit while a search is filtering the grid
func _refresh_search_btn():
	if search_btn != null and is_instance_valid(search_btn):
		var on = search_text != ""
		var c = Color(0.0, 0.35, 0.85, 1) if on else Color(0.215, 0.22, 0.23, 1)
		search_btn.add_stylebox_override("normal", _pill_style(c))

# X (close, not minimise): the next start is a clean Library (no search, default sort and filter)
func release_library():
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	var ds = int(config.get_value("apps", "default_sort", 0))
	var df = int(config.get_value("apps", "default_filter", 0))
	var had = search_text != "" or sort_mode != ds or filter_mode != df
	search_text = ""
	_search_gen += 1
	_close_search()
	sort_mode = ds
	filter_mode = df
	_refresh_search_btn()
	_refresh_header_buttons()
	if had and apps_data.size() > 0 and app_container != null and is_instance_valid(app_container):
		_rebuild_ui()

func _close_search():
	var host = get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("AppSearchOverlay")
	if old:
		host.remove_child(old)
		old.queue_free()
	_refresh_search_btn()

# ---------------- pin menu ("..." on every app) ----------------
func find_app(pkg: String):
	for a in apps_data:
		if a.get("package", "") == pkg:
			return a
	return null

func is_pinned(pkg: String) -> bool:
	return pkg in pinned_packages

func _make_more_button(display_name: String, package_name: String, on_tile: bool) -> Button:
	var b = Button.new()
	b.flat = true
	b.icon = load("res://ui/icons/icon_more.png")
	b.align = Button.ALIGN_CENTER
	b.hint_tooltip = "More options"
	b.rect_min_size = Vector2(48, 48)
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var hover = StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.22) if OTheme.is_dark() else Color(0, 0, 0, 0.14)
	hover.set_corner_radius_all(24)
	b.add_stylebox_override("hover", hover)
	var pressed = StyleBoxFlat.new()
	pressed.bg_color = Color(1, 1, 1, 0.36) if OTheme.is_dark() else Color(0, 0, 0, 0.24)
	pressed.set_corner_radius_all(24)
	b.add_stylebox_override("pressed", pressed)
	if on_tile:
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.margin_left = -56
		b.margin_right = -8
		b.margin_top = 8
		b.margin_bottom = 56
	b.connect("pressed", self, "_on_more_pressed", [display_name, package_name, b])
	return b

func _on_more_pressed(display_name: String, package_name: String, anchor: Control):
	_show_app_menu(display_name, package_name, anchor.get_global_rect())

func _close_app_menu():
	var host = get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("AppMenuOverlay")
	if old:
		host.remove_child(old)
		old.queue_free()

func _on_menu_overlay_input(ev):
	if ev is InputEventMouseButton and ev.pressed:
		_close_app_menu()

func _menu_item(text: String, enabled: bool = true) -> Button:
	var b = Button.new()
	b.text = text
	b.align = Button.ALIGN_LEFT
	b.rect_min_size = Vector2(0, 58)
	b.disabled = not enabled
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("disabled", StyleBoxEmpty.new())
	var hv = StyleBoxFlat.new()
	hv.bg_color = OTheme.c("overlay_hover")
	hv.set_corner_radius_all(OTheme.rad(12))
	hv.content_margin_left = 18
	b.add_stylebox_override("hover", hv)
	var pr = StyleBoxFlat.new()
	pr.bg_color = OTheme.c("overlay_pressed")
	pr.set_corner_radius_all(OTheme.rad(12))
	pr.content_margin_left = 18
	b.add_stylebox_override("pressed", pr)
	b.add_color_override("font_color_disabled", Color(OTheme.c("text").r, OTheme.c("text").g, OTheme.c("text").b, 0.38))
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, OTheme.c("text"))
	return b

func _show_app_menu(display_name: String, package_name: String, rect: Rect2):
	menu.show_menu(display_name, package_name, rect)

# Called by the shell when Light/Dark changes: restyle the header controls that are built once.
# UI style (v47 / v49) changed
func apply_ui_style():
	lib49.restyle_header(self)
	lib50.restyle_header(self)
	_rebuild_ui()

func apply_theme():
	var title = view_bar.get_node_or_null("TitleLabel") if view_bar else null
	if title:
		title.add_color_override("font_color", OTheme.c("text"))
	for b in [sort_btn, filter_btn, search_btn]:
		if b and is_instance_valid(b):
			b.add_stylebox_override("normal", _pill_style(Color(0.215, 0.22, 0.23, 1)))
			b.add_stylebox_override("hover", _pill_style(Color(0.30, 0.31, 0.32, 1)))
			b.add_stylebox_override("pressed", _pill_style(Color(0.40, 0.41, 0.43, 1)))
			b.add_stylebox_override("focus", _pill_style(Color(0.30, 0.31, 0.32, 1)))
