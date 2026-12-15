extends Reference

# File actions for the Files window: a "More" dialog per item (info, rename, copy, move, delete), a clipboard with
# "Paste here", and a storage line. Nothing here deletes without the explorer's own confirm. fe is FileExplorer.gd.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const CHUNK = 1048576
const BAR_H = 48

var fe = null
var tools = null
var tree = preload("res://scripts/FilesTree.gd").new()
var clip = {}                # {path, name, is_dir, mode: "copy"|"move"}
var bar = null
var store_lab = null
var paste_btn = null
var clear_btn = null
var _dlg = null
var _busy = false
var _store_text = ""
var _store_t = -100000

func attach(f, t):
	tree.attach(self)
	fe = f
	tools = t
	if fe.scroll:
		fe.scroll.margin_bottom = -42 - BAR_H
	bar = HBoxContainer.new()
	bar.name = "FilesBar"
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.margin_left = 10
	bar.margin_right = -10
	bar.margin_top = -(42 + BAR_H)
	bar.margin_bottom = -42
	bar.add_constant_override("separation", 10)
	store_lab = UIKit.label("", "f_small", Color(0.72, 0.74, 0.78, 1))
	store_lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store_lab.valign = Label.VALIGN_CENTER
	store_lab.clip_text = true
	bar.add_child(store_lab)
	paste_btn = Button.new()
	paste_btn.rect_min_size = Vector2(300, BAR_H - 4)
	paste_btn.focus_mode = Control.FOCUS_NONE
	paste_btn.clip_text = true
	paste_btn.visible = false
	paste_btn.connect("pressed", self, "paste")
	bar.add_child(paste_btn)
	clear_btn = Button.new()
	clear_btn.text = "Cancel"
	clear_btn.rect_min_size = Vector2(110, BAR_H - 4)
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.visible = false
	clear_btn.connect("pressed", self, "clear_clip")
	bar.add_child(clear_btn)
	fe.file_ui.add_child(bar)

# called after every directory listing
func refreshed():
	if bar == null:
		return
	var now = OS.get_ticks_msec()
	if _store_text == "" or now - _store_t > 20000:
		_store_t = now
		_store_text = _storage_line()
	store_lab.text = _store_text
	var has = not clip.empty()
	paste_btn.visible = has
	clear_btn.visible = has
	if has:
		paste_btn.text = ("Move" if clip["mode"] == "move" else "Copy") + " here: " + clip["name"]

func _storage_line() -> String:
	var m = fe.get_parent()
	if m and m.get("settings_pages") and m.settings_pages.has_method("storage_summary"):
		var s = m.settings_pages.storage_summary()
		if s != "Storage unavailable":
			return "Headset storage: " + s
	return ""

# ---- the dialog ----
func open(info):
	close()
	var is_dir = bool(info["is_dir"])
	var path = str(info["path"]).rstrip("/")
	var protected = fe._is_protected_top_folder(info)
	_dlg = Control.new()
	_dlg.anchor_right = 1.0
	_dlg.anchor_bottom = 1.0
	_dlg.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	_dlg.add_child(dim)
	var box = Panel.new()
	box.add_stylebox_override("panel", UIKit.dialog_style())
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.margin_left = -430
	box.margin_right = 430
	box.margin_top = -250
	box.margin_bottom = 250
	_dlg.add_child(box)
	var title = UIKit.label(info["name"], "f_name", Color(1, 1, 1, 1))
	title.anchor_right = 1.0
	title.margin_left = 30
	title.margin_right = -30
	title.margin_top = 22
	title.margin_bottom = 66
	title.clip_text = true
	box.add_child(title)
	var det = UIKit.label(PoolStringArray(details(path, is_dir)).join("\n"), "f_small", Color(0.78, 0.8, 0.85, 1))
	det.anchor_right = 1.0
	det.margin_left = 30
	det.margin_right = -30
	det.margin_top = 74
	det.margin_bottom = 250
	det.autowrap = true
	box.add_child(det)
	var names = ["Rename", "Copy", "Move", "Delete"]
	var x0 = 30
	for i in range(names.size()):
		var b = Button.new()
		b.text = names[i]
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.margin_left = 30 + i * 200
		b.margin_right = b.margin_left + 190
		b.margin_top = -170
		b.margin_bottom = -106
		b.focus_mode = Control.FOCUS_NONE
		UIKit.dialog_button(b, false, i == 3)
		var off = false
		if i == 0 or i == 2:
			off = protected
		if i == 3:
			off = not fe._can_delete(info)
		b.disabled = off
		b.connect("pressed", self, "_choose", [i, info])
		box.add_child(b)
	if not is_dir and _is_picture(path):
		var pb = Button.new()
		pb.text = "Use as profile picture"
		pb.anchor_top = 1.0
		pb.anchor_bottom = 1.0
		pb.margin_left = 30
		pb.margin_right = 400
		pb.margin_top = -250
		pb.margin_bottom = -190
		pb.focus_mode = Control.FOCUS_NONE
		UIKit.dialog_button(pb, false)
		pb.connect("pressed", self, "_use_picture", [path])
		box.add_child(pb)
	var close_b = Button.new()
	close_b.text = "Close"
	close_b.anchor_left = 0.5
	close_b.anchor_right = 0.5
	close_b.anchor_top = 1.0
	close_b.anchor_bottom = 1.0
	close_b.margin_left = -140
	close_b.margin_right = 140
	close_b.margin_top = -86
	close_b.margin_bottom = -22
	UIKit.dialog_button(close_b, true)
	close_b.connect("pressed", self, "close")
	box.add_child(close_b)
	if is_dir:
		var note = UIKit.label("Folders can be copied (up to 3000 files), renamed and moved.", "f_small", Color(0.72, 0.74, 0.78, 1))
		note.anchor_right = 1.0
		note.margin_left = 30
		note.margin_right = -30
		note.margin_top = 250
		note.margin_bottom = 290
		note.autowrap = true
		box.add_child(note)
	fe.file_ui.add_child(_dlg)

static func _is_picture(path: String) -> bool:
	var e = path.get_extension().to_lower()
	return e == "png" or e == "jpg" or e == "jpeg"

# walk up from the Files node to the launcher (the node that owns the profile)
func _launcher():
	var n = fe
	while n != null:
		if n.get("profile") != null:
			return n
		n = n.get_parent()
	return null

# Files > More > Use as profile picture: the same picture the Profile page and the dock show
func _use_picture(path: String):
	close()
	var m = _launcher()
	if m == null:
		fe._show_feedback("Couldn't reach the profile from here.")
		return
	if m.profile.set_custom_from(path):
		fe._show_feedback("Profile picture changed. It is shown in the dock and on the Profile page.")
	else:
		fe._show_feedback("Couldn't use that picture. Pick a PNG or JPG that isn't too large.")

func close():
	if _dlg and is_instance_valid(_dlg):
		_dlg.get_parent().remove_child(_dlg)
		_dlg.queue_free()
	_dlg = null

func details(path: String, is_dir: bool) -> Array:
	var out = ["Path: " + path]
	if is_dir:
		var d = Directory.new()
		var n = 0
		if d.open(path) == OK:
			d.list_dir_begin(true, true)
			var f = d.get_next()
			while f != "":
				n += 1
				f = d.get_next()
			d.list_dir_end()
		out.append("Folder, " + str(n) + " item" + ("" if n == 1 else "s"))
	else:
		var f2 = File.new()
		out.append("Size: " + fe._fmt_size(fe._file_size(path)) + ("  (" + str(fe._file_size(path)) + " bytes)"))
		var mt = f2.get_modified_time(path)
		if mt > 0:
			var dt = OS.get_datetime_from_unix_time(mt)
			out.append("Modified: %04d-%02d-%02d %02d:%02d (UTC)" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]])
		out.append("Type: ." + path.get_extension().to_lower() if path.get_extension() != "" else "Type: file")
	return out

func _choose(i: int, info):
	var path = str(info["path"]).rstrip("/")
	close()
	if i == 0:
		tools.start_rename(info)
	elif i == 1 or i == 2:
		clip = {"path": path, "name": info["name"], "is_dir": bool(info["is_dir"]), "mode": "copy" if i == 1 else "move"}
		fe._show_feedback(("Copied " if i == 1 else "Cut ") + info["name"] + ". Open the destination folder and tap the button at the bottom.")
		refreshed()
	else:
		fe._ask_delete(info)

func clear_clip():
	clip = {}
	refreshed()

# ---- operations ----
func valid_name(n: String) -> String:
	if n == "" or n == "." or n == "..":
		return "That name can't be used"
	for c in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
		if n.find(c) >= 0:
			return "Names can't contain " + c
	return ""

func rename_item(info, new_name: String):
	var bad = valid_name(new_name)
	if bad != "":
		fe._show_feedback(bad)
		return
	var path = str(info["path"]).rstrip("/") if not str(info["path"]).ends_with("://") else str(info["path"])
	var dest = fe._join(path.get_base_dir(), new_name)
	if new_name == info["name"]:
		return
	var d = Directory.new()
	if d.file_exists(dest) or d.dir_exists(dest):
		fe._show_feedback("\"" + new_name + "\" already exists here")
		return
	var err = d.rename(path, dest)
	if err == OK:
		fe._show_feedback("Renamed to " + new_name)
		if not clip.empty() and clip["path"] == path:
			clip = {}
	else:
		fe._show_feedback("Couldn't rename (error " + str(err) + ")")
	fe._refresh_directory()

func unique_dest(dir_path: String, name: String, is_dir: bool) -> String:
	var d = Directory.new()
	var base = name.get_basename() if not is_dir else name
	var ext = ("." + name.get_extension()) if (not is_dir and name.get_extension() != "") else ""
	var cand = fe._join(dir_path, name)
	var n = 2
	while d.file_exists(cand) or d.dir_exists(cand):
		cand = fe._join(dir_path, base + " " + str(n) + ext)
		n += 1
	return cand

func paste():
	if clip.empty() or _busy:
		return
	var src = str(clip["path"])
	var dir_to = fe.current_path
	if not dir_to.ends_with("://"):
		dir_to = dir_to.rstrip("/")
	if dir_to == "":
		dir_to = "/"
	if clip["is_dir"] and (dir_to + "/").begins_with(src + "/"):
		fe._show_feedback("A folder can't be put inside itself")
		return
	if src.get_base_dir() == dir_to and clip["mode"] == "move":
		fe._show_feedback("It is already in this folder")
		return
	var dest = unique_dest(dir_to, clip["name"], clip["is_dir"])
	_busy = true
	if clip["mode"] == "move":
		var d = Directory.new()
		var err = d.rename(src, dest)
		if err != OK:
			# different volume: copy, then remove the original only after the copy is complete
			var ok = false
			if clip["is_dir"]:
				ok = yield(tree.copy_tree(src, dest), "completed")
			else:
				ok = yield(copy_file(src, dest), "completed")
			if ok:
				err = tree.remove_tree(src) if clip["is_dir"] else d.remove(src)
			else:
				err = ERR_CANT_CREATE
		_busy = false
		if err == OK:
			fe._show_feedback("Moved " + clip["name"])
			clip = {}
		else:
			fe._show_feedback("Couldn't move it (error " + str(err) + ")")
	else:
		var ok2 = false
		if clip["is_dir"]:
			ok2 = yield(tree.copy_tree(src, dest), "completed")
		else:
			ok2 = yield(copy_file(src, dest), "completed")
		_busy = false
		fe._show_feedback(("Copied to " + dest.get_file()) if ok2 else "Copy failed - too big, not enough space or no access. Nothing partial was left behind.")
	fe._refresh_directory()

# chunked copy that keeps the UI alive; removes the partial file if anything goes wrong. Returns true on success.
# (always yields once first, so callers can always do:  var ok = yield(copy_file(a, b), "completed"))
func copy_file(src: String, dest: String):
	yield(fe.get_tree(), "idle_frame")
	var fi = File.new()
	if fi.open(src, File.READ) != OK:
		return false
	var fo = File.new()
	if fo.open(dest, File.WRITE) != OK:
		fi.close()
		return false
	var total = fi.get_len()
	var done = 0
	var ok = true
	while done < total:
		var chunk = fi.get_buffer(int(min(CHUNK, total - done)))
		if chunk.size() == 0:
			ok = false
			break
		fo.store_buffer(chunk)
		done += chunk.size()
		if total > 4 * CHUNK:
			fe._show_feedback("Copying... %d%%" % int(100.0 * done / total))
			yield(fe.get_tree(), "idle_frame")
	fi.close()
	fo.close()
	if ok:
		var chk = File.new()
		ok = chk.open(dest, File.READ) == OK and chk.get_len() == total
		chk.close()
	if not ok:
		Directory.new().remove(dest)
	return ok
