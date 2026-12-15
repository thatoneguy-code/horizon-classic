extends Reference

# Saves the launcher's 2D UI (the content viewport) as a PNG. It does not capture the 3D environment or other
# apps - on a Go the VR compositor owns those. Android: /sdcard/Pictures/OldUI-Go/ so the Gallery can find it.

const ANDROID_DIR = "/sdcard/Pictures/OldUI-Go"
const PC_DIR = "user://screenshots"

static func target_dir() -> String:
	return ANDROID_DIR if OS.get_name() == "Android" else PC_DIR

# One viewport as an Image, the right way up (null when it has nothing to give).
static func grab(viewport):
	if viewport == null:
		return null
	var img = viewport.get_texture().get_data()
	if img == null or img.is_empty():
		return null
	# a viewport drawn onto a 3D quad is v-flipped already; others come out upside down
	if not viewport.render_target_v_flip:
		img.flip_y()
	return img

static func stamp(prefix: String, ext: String) -> String:
	var t = OS.get_datetime()
	return "%s-%04d%02d%02d-%02d%02d%02d.%s" % [prefix, t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"], ext]

# Saves an Image into the screenshot folder. Returns {"ok", "path", "error"}.
static func save_image(img, dir: String = "") -> Dictionary:
	if img == null:
		return {"ok": false, "path": "", "error": "The screen was empty."}
	if dir == "":
		dir = target_dir()
	var d = Directory.new()
	if d.make_dir_recursive(dir) != OK and not d.dir_exists(dir):
		return {"ok": false, "path": "", "error": "Could not create " + dir + " (storage permission?)."}
	var path = dir.plus_file(stamp("screenshot", "png"))
	var err = img.save_png(path)
	if err != OK:
		return {"ok": false, "path": path, "error": "Could not save the picture (error %d)." % err}
	return {"ok": true, "path": path, "error": ""}

# Returns {"ok": bool, "path": String, "error": String}
static func take(viewport) -> Dictionary:
	if viewport == null:
		return {"ok": false, "path": "", "error": "No screen to capture."}
	var img = viewport.get_texture().get_data()
	if img == null or img.is_empty():
		return {"ok": false, "path": "", "error": "The screen was empty."}
	# a viewport drawn onto a 3D quad is v-flipped already; others come out upside down
	if not viewport.render_target_v_flip:
		img.flip_y()
	var dir = target_dir()
	var d = Directory.new()
	if d.make_dir_recursive(dir) != OK and not d.dir_exists(dir):
		return {"ok": false, "path": "", "error": "Could not create " + dir + " (storage permission?)."}
	var t = OS.get_datetime()
	var name = "screenshot-%04d%02d%02d-%02d%02d%02d.png" % [t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]
	var path = dir.plus_file(name)
	var err = img.save_png(path)
	if err != OK:
		return {"ok": false, "path": path, "error": "Could not save the picture (error %d)." % err}
	return {"ok": true, "path": path, "error": ""}
