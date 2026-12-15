extends Spatial

const FilesV47 = preload("res://scripts/FilesV47.gd")
var v47 = null

# File browser: folders first, file sizes, APK install, safe delete.
# Gaze clicks via InteractivePanel3D (same as apps panel).

const OTheme = preload("res://scripts/OTheme.gd")
const VIDEO_EXTENSIONS = ["mp4", "mkv", "avi", "webm", "ogv", "mov", "m4v"]
const ROW_H = 64
const FilesToolsS = preload("res://scripts/FilesTools.gd")
var tools = null
# Top-level Android media folders — never delete these (even if empty)
const PROTECTED_TOP_NAMES = [
	"download", "downloads", "dcim", "android", "movies", "music",
	"pictures", "alarms", "notifications", "podcasts", "ringtones",
	"documents", "audiobooks", "movies", "loomi", "oculus"
]

onready var file_list = $BrowserViewport/FileUI/ScrollContainer/FileList
onready var path_label = $BrowserViewport/FileUI/Header/PathLabel
onready var back_btn = $BrowserViewport/FileUI/Header/BackBtn
onready var status_label = $BrowserViewport/FileUI/StatusLabel
onready var scroll = $BrowserViewport/FileUI/ScrollContainer
onready var file_ui = $BrowserViewport/FileUI

const RECENTS = "recents://"          # the "Recents" place: files opened from this window, newest first
const RECENT_FILE = "user://files_recent.json"
var recents = []
var current_path = ""
var files_data = []
var app_plugin = null
var feedback_label = null

var pending_action = ""
var pending_path = ""
var pending_name = ""
var pending_is_dir = false

var confirm_panel = null
var confirm_label = null
var btn_confirm_yes = null
var btn_confirm_no = null

func _ready():
	if Engine.has_singleton("AppManagerPlugin"):
		app_plugin = Engine.get_singleton("AppManagerPlugin")
	# Scroll child must NOT expand vertically — breaks gaze hit-rects
	if file_list:
		file_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		file_list.size_flags_vertical = 0
	if status_label:
		status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg = file_ui.get_node_or_null("Background")
	if bg:
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_btn.connect("pressed", self, "_on_back_pressed")
	back_btn.rect_min_size = Vector2(100, 48)
	back_btn.text = Language.translate("FILES_BACK")
	Language.connect("language_changed", self, "_on_language_changed")
	_build_feedback_bar()
	_build_confirm_panel()
	tools = FilesToolsS.new()
	tools.attach(self)
	v47 = FilesV47.new()
	v47.attach(self)
	for hb in file_ui.get_node("Header").get_children():
		if hb is Button and hb != back_btn:
			FilesV47.style_tool(hb)
	_load_recents()
	if OS.get_name() == "Android":
		current_path = "/sdcard/"
	else:
		current_path = "user://"
	_refresh_directory()

func _load_recents():
	var f = File.new()
	if f.open(RECENT_FILE, File.READ) == OK:
		var d = parse_json(f.get_as_text())
		f.close()
		if typeof(d) == TYPE_ARRAY:
			recents = d

func note_recent(path: String):
	recents.erase(path)
	recents.push_front(path)
	while recents.size() > 40:
		recents.pop_back()
	var f = File.new()
	if f.open(RECENT_FILE, File.WRITE) == OK:
		f.store_string(to_json(recents))
		f.close()

func _show_recents():
	files_data.clear()
	var keep = []
	for p in recents:
		if File.new().file_exists(p):
			keep.append(p)
			if tools and tools.filter != "" and p.get_file().to_lower().find(tools.filter.to_lower()) < 0:
				continue
			files_data.append({"name": p.get_file(), "is_dir": false, "path": p, "size": _file_size(p), "dir": p.get_base_dir()})
	recents = keep
	_update_file_list_ui()
	if tools:
		tools.on_refreshed()
	if v47:
		v47.refreshed()

func _build_feedback_bar():
	if scroll:
		scroll.margin_bottom = -42
	feedback_label = Label.new()
	feedback_label.name = "FeedbackLabel"
	feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_label.anchor_left = 0.0
	feedback_label.anchor_top = 1.0
	feedback_label.anchor_right = 1.0
	feedback_label.anchor_bottom = 1.0
	feedback_label.margin_left = 12
	feedback_label.margin_right = -12
	feedback_label.margin_top = -38
	feedback_label.margin_bottom = -6
	feedback_label.align = Label.ALIGN_CENTER
	feedback_label.valign = Label.VALIGN_CENTER
	feedback_label.clip_text = true
	feedback_label.add_color_override("font_color", Color(0.75, 0.9, 1.0, 1))
	file_ui.add_child(feedback_label)

func _on_language_changed(_locale):
	if back_btn:
		back_btn.text = Language.translate("FILES_BACK")
	_update_confirm_labels()
	if visible:
		_update_file_list_ui()

func _build_confirm_panel():
	confirm_panel = Panel.new()
	confirm_panel.name = "ConfirmPanel"
	confirm_panel.visible = false
	confirm_panel.anchor_right = 1.0
	confirm_panel.anchor_bottom = 1.0
	confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var dim = ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0, 0, 0, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_panel.add_child(dim)

	var box = PanelContainer.new()
	box.anchor_left = 0.5
	box.anchor_top = 0.5
	box.anchor_right = 0.5
	box.anchor_bottom = 0.5
	box.margin_left = -340
	box.margin_top = -150
	box.margin_right = 340
	box.margin_bottom = 150
	confirm_panel.add_child(box)

	var pad = MarginContainer.new()
	pad.set("custom_constants/margin_left", 24)
	pad.set("custom_constants/margin_right", 24)
	pad.set("custom_constants/margin_top", 24)
	pad.set("custom_constants/margin_bottom", 24)
	box.add_child(pad)

	var inner = VBoxContainer.new()
	inner.set("custom_constants/separation", 20)
	pad.add_child(inner)

	confirm_label = Label.new()
	confirm_label.align = Label.ALIGN_CENTER
	confirm_label.autowrap = true
	confirm_label.rect_min_size = Vector2(600, 90)
	inner.add_child(confirm_label)

	var hbox = HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGN_CENTER
	hbox.set("custom_constants/separation", 24)
	inner.add_child(hbox)

	btn_confirm_yes = Button.new()
	btn_confirm_yes.rect_min_size = Vector2(220, 56)
	btn_confirm_yes.connect("pressed", self, "_on_confirm_yes")
	hbox.add_child(btn_confirm_yes)

	btn_confirm_no = Button.new()
	btn_confirm_no.rect_min_size = Vector2(180, 56)
	btn_confirm_no.connect("pressed", self, "_on_confirm_no")
	hbox.add_child(btn_confirm_no)

	file_ui.add_child(confirm_panel)
	_update_confirm_labels()

func _update_confirm_labels():
	if btn_confirm_yes:
		btn_confirm_yes.text = Language.translate("FILES_CONFIRM_YES")
	if btn_confirm_no:
		btn_confirm_no.text = Language.translate("FILES_CONFIRM_NO")

func _refresh_directory():
	if current_path == RECENTS:
		_show_recents()
		return
	files_data.clear()
	var dir = Directory.new()
	var err = dir.open(current_path)
	if err != OK:
		print("[FileExplorer] Failed to open: ", current_path, " err=", err)
		var m0 = get_parent()
		if OS.get_name() == "Android" and m0 and m0.get("envm") and not m0.envm.storage_readable():
			m0.envm.request_storage(true)
			_show_status("Horizon Classic can't read the headset's storage yet.\nAccept the permission prompt, or run once:\nadb shell pm grant " + m0.envm.PKG + " android.permission.WRITE_EXTERNAL_STORAGE\nthen open Files again.")
		else:
			_show_status(Language.translate("DIR_ERROR"))
		path_label.text = current_path
		_clear_list()
		return
	dir.list_dir_begin(true, true)
	var file_name = dir.get_next()
	while file_name != "":
		var is_dir = dir.current_is_dir()
		var full = _join(current_path, file_name)
		if tools and tools.filter != "" and file_name.to_lower().find(tools.filter.to_lower()) < 0:
			file_name = dir.get_next()
			continue
		var entry = {
			"name": file_name,
			"is_dir": is_dir,
			"path": full + ("/" if is_dir else ""),
			"size": 0
		}
		if not is_dir:
			entry["size"] = _file_size(full)
		if tools and tools.sort_mode() in ["newest", "oldest"]:
			entry["mtime"] = File.new().get_modified_time(full)
		if is_dir:
			entry["count"] = _dir_count(full)
			entry["empty"] = entry["count"] == 0
		files_data.append(entry)
		file_name = dir.get_next()
	dir.list_dir_end()
	files_data.sort_custom(self, "_sort_entries")
	_update_file_list_ui()
	if tools:
		tools.on_refreshed()
	if v47:
		v47.refreshed()

# "user://" must keep both slashes (rstrip would turn it into "user:/x")
func _join(dir_path: String, name: String) -> String:
	if dir_path.ends_with("://"):
		return dir_path + name
	return dir_path.rstrip("/") + "/" + name

func _file_size(path: String) -> int:
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return 0
	var n = f.get_len()
	f.close()
	return int(n)

func _dir_is_empty(path: String) -> bool:
	var dir = Directory.new()
	if dir.open(path) != OK:
		return false
	dir.list_dir_begin(true, true)
	var n = dir.get_next()
	dir.list_dir_end()
	return n == ""

# how many things are inside (counted up to 999: some folders on the headset hold thousands)
func _dir_count(path: String) -> int:
	var dir = Directory.new()
	if dir.open(path) != OK:
		return 0
	dir.list_dir_begin(true, true)
	var n = 0
	while dir.get_next() != "" and n < 999:
		n += 1
	dir.list_dir_end()
	return n

func _sort_entries(a, b):
	# Folders first, then files; A–Z within each group
	if a["is_dir"] != b["is_dir"]:
		return a["is_dir"]
	var mode = tools.sort_mode() if tools else "name"
	if mode == "newest" and current_path == RECENTS:
		return false
	if mode == "size" and not a["is_dir"] and a["size"] != b["size"]:
		return a["size"] > b["size"]
	if mode == "newest" and a.get("mtime", 0) != b.get("mtime", 0):
		return a.get("mtime", 0) > b.get("mtime", 0)
	if mode == "oldest" and a.get("mtime", 0) != b.get("mtime", 0):
		return a.get("mtime", 0) < b.get("mtime", 0)
	if mode == "smallest" and not a["is_dir"] and a["size"] != b["size"]:
		return a["size"] < b["size"]
	return a["name"].to_lower() < b["name"].to_lower()

func _clear_list():
	for child in file_list.get_children():
		child.queue_free()

func _file_kind(info) -> String:
	if info["is_dir"]:
		return "dir"
	var ext = info["name"].get_extension().to_lower()
	if ext == "apk":
		return "apk"
	if VIDEO_EXTENSIONS.has(ext):
		return "video"
	return "file"

func _kind_badge(kind: String) -> String:
	# ASCII badges — emoji fonts are unreliable on Oculus Go GLES2
	if kind == "dir":
		return "[DIR]"
	if kind == "apk":
		return "[APK]"
	if kind == "video":
		return "[VID]"
	return "[FILE]"

func _fmt_size(bytes_n: int) -> String:
	if bytes_n <= 0:
		return ""
	var mb = float(bytes_n) / 1048576.0
	if mb >= 1.0:
		return "%.1f MB" % mb
	var kb = float(bytes_n) / 1024.0
	if kb >= 1.0:
		return "%.0f KB" % kb
	return str(bytes_n) + " B"

func _update_file_list_ui():
	_clear_list()
	path_label.text = "Recents" if current_path == RECENTS else current_path
	_set_columns()
	if files_data.empty() and current_path == RECENTS:
		_show_status("No recent files yet.\nFiles you open from here appear in this list.")
		return
	if files_data.empty():
		var m1 = get_parent()
		if OS.get_name() == "Android" and current_path.begins_with("/sdcard") and m1 and m1.get("envm") and not m1.envm.storage_readable():
			m1.envm.request_storage(true)
			_show_status("This looks empty because Horizon Classic can't read the headset's storage yet.\nAccept the permission prompt, or run once:\nadb shell pm grant " + m1.envm.PKG + " android.permission.WRITE_EXTERNAL_STORAGE\nthen open Files again.")
		else:
			_show_status(Language.translate("DIR_EMPTY"))
		return
	_hide_status()
	for info in files_data:
		_add_row(info)

func _set_columns():
	var w = file_ui.rect_size.x - (FilesV47.NAV_W + 48)
	file_list.columns = int(clamp(floor(w / 300.0), 1, 4))

func _add_row(info):
	# v47 row (FilesV47.row): glyph, name, size, Install for APKs, three-dot menu (Rename, Copy, Move, Delete)
	var kind = _file_kind(info)
	var meta_text = ""
	if kind == "dir":
		var c = int(info.get("count", 0))
		meta_text = "Empty" if c == 0 else (str(c) + " item" + ("" if c == 1 else "s") if c < 999 else "999+ items")
	else:
		meta_text = _fmt_size(int(info.get("size", 0)))
	file_list.add_child(FilesV47.row(self, info, kind, meta_text))

func _storage_parent(path: String) -> String:
	return path.rstrip("/").get_base_dir()

func _is_protected_top_folder(info) -> bool:
	if not info["is_dir"]:
		return false
	var parent = _storage_parent(info["path"])
	# Only protect well-known names at storage root (e.g. /sdcard/Download)
	if parent != "/sdcard" and parent != "/storage/emulated/0" and parent != "/mnt/sdcard":
		return false
	var n = str(info["name"]).to_lower()
	return PROTECTED_TOP_NAMES.has(n)

func _can_delete(info) -> bool:
	var p = str(info["path"]).rstrip("/")
	if p == "/sdcard" or p == "/storage/emulated/0" or p == "/mnt/sdcard" or p == "/storage":
		return false
	if OS.get_name() != "Android":
		return str(info["path"]).begins_with("user://")
	if not (str(info["path"]).begins_with("/sdcard/") \
			or str(info["path"]).begins_with("/storage/") \
			or str(info["path"]).begins_with("/mnt/sdcard/")):
		return false
	if info["is_dir"]:
		# Never delete system/top media folders; only empty user folders
		if _is_protected_top_folder(info):
			return false
		return bool(info.get("empty", false))
	# Regular files OK
	return true

func _show_status(text: String):
	if status_label:
		status_label.text = text
		status_label.visible = true
	if feedback_label:
		feedback_label.text = ""

func _hide_status():
	if status_label:
		status_label.visible = false

func _show_feedback(text: String):
	_hide_status()
	if feedback_label:
		feedback_label.text = text

func _on_back_pressed():
	if current_path == RECENTS:
		current_path = "/sdcard/" if OS.get_name() == "Android" else "user://"
		_refresh_directory()
		return
	if current_path == "/sdcard/" or current_path == "user://" or current_path == "/":
		return
	var parent_path = current_path.rstrip("/").get_base_dir()
	if parent_path == "" or parent_path == ".":
		parent_path = "/"
	if not parent_path.ends_with("/"):
		parent_path += "/"
	current_path = parent_path
	_refresh_directory()

func _on_entry_pressed(info):
	var kind = _file_kind(info)
	if kind != "dir":
		note_recent(str(info["path"]))
	if kind == "dir":
		current_path = info["path"]
		_refresh_directory()
	elif kind == "apk":
		_ask_install(info)
	elif kind == "video":
		_play_video(info)
	elif tools and tools.actions:
		tools.actions.open(info)
	else:
		_show_feedback(Language.translate("FILES_HINT_FILE") % info["name"])

const VIDEO_MIME = {"mp4": "video/mp4", "mkv": "video/x-matroska", "avi": "video/x-msvideo", "webm": "video/webm",
	"ogv": "video/ogg", "mov": "video/quicktime", "m4v": "video/x-m4v"}

# .ogv plays in the built-in player; Godot 3.2.2 can't play the others, so the file is handed to a video player app (VLC from the Store works)
var video_overlay = null

func _play_video(info):
	if load("res://scripts/VideoOverlay.gd").can_play(str(info["name"])):
		if video_overlay == null:
			video_overlay = load("res://scripts/VideoOverlay.gd").new()
			file_ui.add_child(video_overlay)
		video_overlay.play(str(info["path"]))
		return
	if not Engine.has_singleton("AppManagerPlugin"):
		_show_feedback("Videos open in a player app on the headset. Not available in the PC preview.")
		return
	var ext = str(info["name"]).get_extension().to_lower()
	var r = str(Engine.get_singleton("AppManagerPlugin").call("openFileWithSystem", str(info["path"]), VIDEO_MIME.get(ext, "video/*")))
	if r == "ok":
		return
	var msgs = {"no_app": "No video player is installed. Install a video player app (for example VLC) first.",
		"bad_path": "Videos can only be opened from shared storage (/sdcard).",
		"missing": "That file isn't there any more."}
	_show_feedback(str(msgs.get(r, "Couldn't open the video (" + r + ").")))

func _ask_install(info):
	pending_action = "install"
	pending_path = info["path"]
	pending_name = info["name"]
	pending_is_dir = false
	if confirm_label:
		confirm_label.text = Language.translate("FILES_CONFIRM_INSTALL") % info["name"]
	if btn_confirm_yes:
		btn_confirm_yes.text = Language.translate("FILES_CONFIRM_INSTALL_YES")
	if btn_confirm_no:
		btn_confirm_no.text = Language.translate("FILES_CONFIRM_NO")
	if confirm_panel:
		confirm_panel.visible = true

func _ask_delete(info):
	if not _can_delete(info):
		_show_feedback(Language.translate("FILES_DELETE_PROTECTED"))
		return
	pending_action = "delete"
	pending_path = info["path"]
	pending_name = info["name"]
	pending_is_dir = info["is_dir"]
	if confirm_label:
		if pending_is_dir:
			confirm_label.text = Language.translate("FILES_CONFIRM_DELETE_EMPTY_DIR") % info["name"]
		else:
			confirm_label.text = Language.translate("FILES_CONFIRM_DELETE") % info["name"]
	if btn_confirm_yes:
		btn_confirm_yes.text = Language.translate("FILES_CONFIRM_DELETE_YES")
	if btn_confirm_no:
		btn_confirm_no.text = Language.translate("FILES_CONFIRM_NO")
	if confirm_panel:
		confirm_panel.visible = true

func _on_confirm_no():
	pending_action = ""
	pending_path = ""
	pending_name = ""
	pending_is_dir = false
	if confirm_panel:
		confirm_panel.visible = false
	_update_confirm_labels()

func _on_confirm_yes():
	var action = pending_action
	var path = pending_path
	var name = pending_name
	_on_confirm_no()
	if action == "" or path == "":
		return
	if action == "install":
		_do_install(path, name)
	elif action == "delete":
		_do_delete(path, name)

func _do_install(path, name):
	print("[FileExplorer] Install APK: ", path)
	if OS.get_name() != "Android" or app_plugin == null:
		_show_feedback(Language.translate("FILES_INSTALL_NO_PLUGIN"))
		return
	_show_feedback(Language.translate("FILES_INSTALLING") % name)
	yield(get_tree(), "idle_frame")
	var result = str(app_plugin.call("installApkFromPath", path))
	print("[FileExplorer] install result=", result)
	if result == "ok":
		_show_feedback(Language.translate("FILES_INSTALL_OK") % name)
		var scene = get_tree().current_scene
		if scene:
			var am = scene.get("app_manager")
			if am != null and am.has_method("refresh_app_list"):
				am.refresh_app_list()
	elif result == "bad_path":
		_show_feedback(Language.translate("FILES_BAD_PATH"))
	else:
		_show_feedback(Language.translate("FILES_INSTALL_FAIL") % name)

func _do_delete(path, name):
	print("[FileExplorer] Delete: ", path)
	if OS.get_name() != "Android":
		var err = OK
		if path.ends_with("/") or Directory.new().dir_exists(path):
			# Only empty dirs allowed
			if not _dir_is_empty(path):
				_show_feedback(Language.translate("FILES_DELETE_PROTECTED"))
				return
			err = Directory.new().remove(path)
		else:
			err = Directory.new().remove(path)
		if err == OK:
			_show_feedback(Language.translate("FILES_DELETE_OK") % name)
			_refresh_directory()
		else:
			_show_feedback(Language.translate("FILES_DELETE_FAIL") % name)
		return
	if app_plugin == null:
		_show_feedback(Language.translate("FILES_INSTALL_NO_PLUGIN"))
		return
	# Re-check emptiness for dirs right before delete
	if path.ends_with("/") or Directory.new().dir_exists(path):
		if not _dir_is_empty(path.rstrip("/")):
			_show_feedback(Language.translate("FILES_DELETE_PROTECTED"))
			return
	_show_feedback(Language.translate("FILES_DELETING") % name)
	yield(get_tree(), "idle_frame")
	var result = str(app_plugin.call("deleteStoragePath", path))
	print("[FileExplorer] delete result=", result)
	if result == "ok":
		_show_feedback(Language.translate("FILES_DELETE_OK") % name)
		_refresh_directory()
	elif result == "bad_path":
		_show_feedback(Language.translate("FILES_BAD_PATH"))
	else:
		_show_feedback(Language.translate("FILES_DELETE_FAIL") % name)

func apply_theme():
	var bgr = file_ui.get_node_or_null("Background")
	if bgr:
		bgr.color = Color(OTheme.c("bg").r, OTheme.c("bg").g, OTheme.c("bg").b, 1.0)
	path_label.add_color_override("font_color", OTheme.c("text"))
	if status_label:
		status_label.add_color_override("font_color", OTheme.c("text_dim"))
	if feedback_label:
		feedback_label.add_color_override("font_color", Color(0.75, 0.9, 1.0, 1) if OTheme.is_dark() else Color(0.0, 0.35, 0.65, 1))
	_update_file_list_ui()

func on_theme_changed():
	apply_theme()

func show_file_explorer():
	apply_theme()
	visible = true
	_on_confirm_no()
	_refresh_directory()

func hide_file_explorer():
	_on_confirm_no()
	visible = false

# minimise keeps everything; this only stops sound/video so it does not play behind your back
func pause_media():
	if video_overlay != null and video_overlay.visible and video_overlay.player.is_playing() and not video_overlay.player.paused:
		video_overlay._on_play()

# close (not minimise): stop the video, forget the folder you were in, free the row buttons
func on_close():
	if video_overlay != null and video_overlay.visible:
		video_overlay._on_close()
	_on_confirm_no()
	visible = false
	if OS.get_name() == "Android":
		current_path = "/sdcard/"
	else:
		current_path = "user://"
	for c in file_list.get_children():
		file_list.remove_child(c)
		c.queue_free()

func clear_path():
	if OS.get_name() == "Android":
		current_path = "/sdcard/"
	else:
		current_path = "user://"
	_refresh_directory()
