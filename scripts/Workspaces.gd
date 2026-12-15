extends Reference

# Saved workspaces: which windows are open, where they are, their sizes, and what the launcher is showing.
# Built-in templates can be loaded but not changed; your own can be saved, renamed, loaded and deleted.
# (The Browser will join these once it is a window.)

const PATH = "user://workspaces.cfg"
const BUILTIN = [
	["Media", "Camera with Files beside the Library", {"launcher": true, "files": true, "gallery": true, "browser": false}, "three", "apps"],
	["Settings", "Settings in the middle, Files on one side", {"launcher": true, "files": true, "gallery": false, "browser": false}, "side", "settings"],
	["Single", "Just the Library, centred", {"launcher": true, "files": false, "gallery": false, "browser": false}, "single", "apps"],
]

var main = null

func setup(m):
	main = m

func names() -> Array:
	var c = ConfigFile.new()
	c.load(PATH)
	return Array(c.get_sections())

func exists(n: String) -> bool:
	return n in names()

func save_current(n: String) -> bool:
	n = n.strip_edges()
	if n == "" or main == null or main.windows == null:
		return false
	var wm = main.windows
	var c = ConfigFile.new()
	c.load(PATH)
	if c.has_section(n):
		c.erase_section(n)
	c.set_value(n, "page", main._launcher_page)
	c.set_value(n, "layout", wm.layout)
	c.set_value(n, "focus", wm.focus_id)
	for id in wm.APP_WINS:
		var w = wm.wins[id]
		c.set_value(n, id, [wm.open[id], w["yaw"], w["y"], w["dist"], w["size"]])
	return c.save(PATH) == OK

func delete(n: String):
	var c = ConfigFile.new()
	c.load(PATH)
	if c.has_section(n):
		c.erase_section(n)
		c.save(PATH)

func rename(old: String, new_name: String) -> bool:
	new_name = new_name.strip_edges()
	var c = ConfigFile.new()
	c.load(PATH)
	if new_name == "" or not c.has_section(old) or c.has_section(new_name):
		return false
	for k in c.get_section_keys(old):
		c.set_value(new_name, k, c.get_value(old, k))
	c.erase_section(old)
	return c.save(PATH) == OK

func load_saved(n: String) -> bool:
	var c = ConfigFile.new()
	if c.load(PATH) != OK or not c.has_section(n) or main == null or main.windows == null:
		return false
	var wm = main.windows
	main._on_Tab_pressed(str(c.get_value(n, "page", "apps")))
	for id in wm.APP_WINS:
		var v = c.get_value(n, id, null)
		if typeof(v) == TYPE_ARRAY and v.size() == 5:
			wm.open[id] = bool(v[0])
			var w = wm.wins[id]
			w["yaw"] = float(v[1]); w["y"] = clamp(float(v[2]), 0.3, 3.2)
			w["dist"] = clamp(float(v[3]), wm.DIST_MIN, wm.DIST_MAX)
			w["size"] = clamp(float(v[4]), wm.SIZE_MIN, wm.SIZE_MAX)
			w.erase("max_pose")
	wm.layout = "free"
	var f = str(c.get_value(n, "focus", "launcher"))
	wm.focus_id = f if wm.open.get(f, false) else "launcher"
	wm.apply_visibility(false)
	return true

func load_builtin(i: int):
	if main == null or main.windows == null or i < 0 or i >= BUILTIN.size():
		return
	var b = BUILTIN[i]
	var wm = main.windows
	main._on_Tab_pressed(b[4])
	for id in wm.APP_WINS:
		wm.open[id] = bool(b[2].get(id, false))
	wm.focus_id = "launcher"
	wm.apply_visibility(false)
	wm.set_layout(b[3])
