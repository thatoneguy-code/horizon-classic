extends Reference

# Settings > Storage > Media: one list of the videos and photos on the headset, with quick links.
# Videos: .ogv plays in the built-in player; mp4/mkv/etc open in a player app (see FileExplorer._play_video).
# The scan is shallow and capped so it stays quick.

const UIKit = preload("res://scripts/UIKit.gd")
const VIDEO_EXT = ["mp4", "mkv", "avi", "webm", "ogv", "mov", "m4v"]
const IMAGE_EXT = ["jpg", "jpeg", "png", "webp"]
const ANDROID_ROOTS = ["/sdcard/Movies", "/sdcard/DCIM", "/sdcard/Download", "/sdcard/Oculus/VideoShots", "/sdcard/Pictures"]
const PC_ROOTS = ["user://media", "user://screenshots"]
const MAX_DEPTH = 2
const MAX_VISIT = 600
const MAX_SHOWN = 30

var _h = null
var _videos = []
var _photos = 0
var _visited = 0

func has_page(id: String) -> bool:
	return id == "media"

func roots() -> Array:
	return ANDROID_ROOTS if OS.get_name() == "Android" else PC_ROOTS

func scan() -> Dictionary:
	_videos = []
	_photos = 0
	_visited = 0
	for r in roots():
		_walk(r, 0)
	_videos.sort_custom(self, "_newest_first")
	return {"videos": _videos, "photos": _photos, "capped": _visited >= MAX_VISIT}

func _newest_first(a, b):
	return a["t"] > b["t"]

func _walk(dir: String, depth: int):
	var d = Directory.new()
	if d.open(dir) != OK:
		return
	d.list_dir_begin(true, true)
	var n = d.get_next()
	while n != "" and _visited < MAX_VISIT:
		_visited += 1
		var p = dir.plus_file(n)
		if d.current_is_dir():
			if depth < MAX_DEPTH and not n.begins_with("."):
				_walk(p, depth + 1)
		else:
			var ext = n.get_extension().to_lower()
			if ext in VIDEO_EXT:
				var f = File.new()
				var size = 0
				if f.open(p, File.READ) == OK:
					size = f.get_len()
					f.close()
				_videos.append({"name": n, "path": p, "size": size, "t": f.get_modified_time(p)})
			elif ext in IMAGE_EXT:
				_photos += 1
		n = d.get_next()
	d.list_dir_end()

func _mb(b) -> String:
	return "%.1f MB" % (float(b) / 1048576.0)

func build(h, id: String):
	_h = h
	var r = scan()
	h.col.add_child(UIKit.section("Photos"))
	var g = UIKit.row("Open Camera", str(r["photos"]) + (" photo found" if r["photos"] == 1 else " photos found"))
	UIKit.add_chevron(g)
	g.connect("pressed", h, "_call_main_arg", ["_on_Tab_pressed", "gallery"])
	h.col.add_child(g)
	h.col.add_child(UIKit.section("Videos"))
	var vids = r["videos"]
	if vids.empty():
		h._note("No videos found in " + PoolStringArray(roots()).join(", ") + ".")
	for i in range(min(vids.size(), MAX_SHOWN)):
		var v = vids[i]
		var ogv = v["name"].get_extension().to_lower() == "ogv"
		var row = UIKit.row(v["name"], _mb(v["size"]) + ("  -  plays here" if ogv else "  -  opens in a player app"))
		UIKit.add_chevron(row)
		row.connect("pressed", self, "_play", [i])
		h.col.add_child(row)
	if vids.size() > MAX_SHOWN:
		h._note("Showing the newest " + str(MAX_SHOWN) + " of " + str(vids.size()) + ". Use Files for the rest.")
	if r["capped"]:
		h._note("The scan stopped early to stay quick, so some files may be missing here.")
	h._note("Only Ogg Theora (.ogv) videos play inside Horizon Classic. Other formats need a video player app such as VLC.")
	var f = UIKit.row("Open Files", "Browse everything")
	UIKit.add_chevron(f)
	f.connect("pressed", h, "_call_main_arg", ["_on_Tab_pressed", "files"])
	h.col.add_child(f)

func _play(i: int):
	if _h == null or _h.main == null or i >= _videos.size():
		return
	var m = _h.main
	m._on_Tab_pressed("files")
	if m.file_explorer_instance:
		m.file_explorer_instance._play_video(_videos[i])
