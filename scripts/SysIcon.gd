extends Reference
# Icons of Horizon Classic's own system apps (Store, Settings, Files, Camera, Browser, Explore, Diagnostics, Recovery) for places that
# list apps next to the dock: Explore, the dock's pinned/recent apps. v47, v49 and v50 each use the same tile as their dock.
# The six dock apps use the dock tile image of the current style; the others (Diagnostics, Recovery) are a gradient with a glyph.

const UIStyle = preload("res://scripts/UIStyle.gd")
const V49S = preload("res://scripts/DockV49.gd")
const UIKit = preload("res://scripts/UIKit.gd")
const LibraryV50 = preload("res://scripts/LibraryV50.gd")

const DOCK = {
	"store": ["store", "res://ui/v47/dock_store.png"], "files": ["files", "res://ui/v47/dock_files.png"],
	"gallery": ["camera", "res://ui/v47/dock_camera.png"], "browser": ["browser", "res://ui/v47/dock_browser.png"],
	"settings": ["settings", "res://ui/v47/dock_settings.png"], "events": ["events", "res://ui/v47/dock_explore.png"],
}

static func has(id: String) -> bool:
	return DOCK.has(id) or LibraryV50.BUILTIN.has(id)

# the dock draws Profile itself (DockProfilePin), so it is not one of the dock's gradient + glyph tiles
static func is_composite(id: String) -> bool:
	return (not DOCK.has(id)) and LibraryV50.BUILTIN.has(id) and id != "profile"

# a rounded square. px = 0: fills its parent (dock buttons); px > 0: that size, the caller sets rect_position
static func build(id: String, px: int = 0) -> Control:
	var root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if px > 0:                       # a fixed size (Explore): the caller sets rect_position
		root.rect_min_size = Vector2(px, px)
		root.rect_size = Vector2(px, px)
	else:
		root.anchor_right = 1.0
		root.anchor_bottom = 1.0
	if DOCK.has(id):
		var d = DOCK[id]
		var tr = TextureRect.new()
		tr.texture = load(V49S.tile_path(d[0], d[1]))
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.material = UIKit.rounded_material(0.16)
		tr.anchor_right = 1.0
		tr.anchor_bottom = 1.0
		root.add_child(tr)
	elif LibraryV50.BUILTIN.has(id):
		var b = LibraryV50.BUILTIN[id]
		var bg = TextureRect.new()
		bg.texture = LibraryV50._grad(b[0], b[1])
		bg.expand = true
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.material = UIKit.rounded_material(0.16)
		bg.anchor_right = 1.0
		bg.anchor_bottom = 1.0
		root.add_child(bg)
		var g = TextureRect.new()
		g.texture = load(str(b[2]))
		g.expand = true
		g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.anchor_left = 0.25
		g.anchor_top = 0.25
		g.anchor_right = 0.75
		g.anchor_bottom = 0.75
		root.add_child(g)
	return root
