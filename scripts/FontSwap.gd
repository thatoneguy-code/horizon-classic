extends Reference

# The interface font.
#
# Meta says its headsets use "Optimistic Display" for everything on the device. That font belongs to Meta and is not
# published under a licence that lets OldUI-Go ship it, so the app ships Onest (SIL Open Font License), the closest
# openly licensed match found in a side-by-side comparison with the v47 screenshots (see OLDUI-GO-V47-SPEC.md).
#
# If you have your own licensed copy of the real font (or any font you prefer), put its files in
#   /sdcard/OldUI-Go/fonts/        (or user://fonts/)
# with the weight in the file name, for example  MyFont-Regular.ttf, MyFont-Medium.ttf, MyFont-SemiBold.ttf,
# MyFont-Bold.ttf (.otf works too). Missing weights fall back to the nearest one you supplied. Restart OldUI-Go.

const DIRS = ["/sdcard/OldUI-Go/fonts", "user://fonts"]
const FONTS = ["f_title", "f_head", "f_name", "f_body", "f_small", "f_tiny", "f_bar", "f_dock", "f_dock_reg",
	"f_time", "f_ampm", "f_letter", "f_label"]
const ORDER = ["Regular", "Medium", "SemiBold", "Bold"]
const STATE = {"active": "", "files": {}}

static func _find() -> Dictionary:
	var out = {}
	for d in DIRS:
		var dir = Directory.new()
		if dir.open(d) != OK:
			continue
		dir.list_dir_begin(true, true)
		var f = dir.get_next()
		while f != "":
			var low = f.to_lower()
			if low.ends_with(".ttf") or low.ends_with(".otf"):
				var w = ""
				if low.find("semibold") >= 0 or low.find("semi-bold") >= 0 or low.find("demibold") >= 0:
					w = "SemiBold"
				elif low.find("medium") >= 0:
					w = "Medium"
				elif low.find("bold") >= 0:
					w = "Bold"
				elif low.find("regular") >= 0 or low.find("book") >= 0 or low.find("text") >= 0:
					w = "Regular"
				if w != "" and not out.has(w):
					out[w] = d + "/" + f
			f = dir.get_next()
		dir.list_dir_end()
		if not out.empty():
			break
	return out

static func _nearest(files: Dictionary, want: String) -> String:
	if files.has(want):
		return files[want]
	var i = ORDER.find(want)
	for step in range(1, ORDER.size()):
		for j in [i - step, i + step]:
			if j >= 0 and j < ORDER.size() and files.has(ORDER[j]):
				return files[ORDER[j]]
	return ""

# Called once at start-up. Returns the name of the font folder used, or "" for the built-in Onest.
static func apply() -> String:
	var files = _find()
	STATE["files"] = files
	if files.empty():
		return ""
	var cache = {}
	for n in FONTS:
		var res = load("res://ui/fonts/" + n + ".tres")
		if res == null or res.font_data == null:
			continue
		var weight = "Regular"
		for w in ORDER:
			if res.font_data.font_path.ends_with("-" + w + ".ttf"):
				weight = w
		var path = _nearest(files, weight)
		if path == "":
			continue
		if not cache.has(path):
			var fd = DynamicFontData.new()
			fd.font_path = path
			cache[path] = fd
		res.font_data = cache[path]
	STATE["active"] = files.values()[0].get_base_dir()
	print("[Font] using fonts from ", STATE["active"], " ", files.keys())
	return STATE["active"]

static func description() -> String:
	if STATE["active"] != "":
		return "Your font from " + str(STATE["active"]) + " (" + PoolStringArray(STATE["files"].keys()).join(", ") + ")"
	return "Onest (built in). Put a licensed font in /sdcard/OldUI-Go/fonts to use it instead."
