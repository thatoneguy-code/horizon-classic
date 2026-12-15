extends Spatial

# The Store as its own application window (registered with the WindowManager as "store"). It has its own viewport, its
# own navigation (categories, filters, search, wishlist, "Your apps", product pages) and its own downloads. It is NOT a
# Settings page: it shares no code path with SettingsPages, and Settings no longer has a Store page.
# StoreCore holds the logic, StoreLayout draws the Quest v47 Store look, StoreActions does downloads/installs.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const OSK = preload("res://scripts/OnScreenKeyboard.gd")
const EmojiLabelS = preload("res://scripts/EmojiLabel.gd")
const CoreS = preload("res://scripts/StoreCore.gd")

const VW = 1440
const VH = 866

var main = null
var vp = null
var ui = null
var panel_mesh = null
var body = null
var bg = null
var root_holder = null
var core = CoreS.new()
var page_id = "store"
var col = null              # where the current page's rows are added (StoreLayout sets it)
var _root = null
var kb_overlay = null
var kb_text = null
var kb = null

func setup(m):
	main = m
	name = "StoreWindow"
	visible = false
	_build()
	core.attach(self)

func _build():
	vp = Viewport.new()
	vp.name = "StoreViewport"
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp)
	ui = Control.new()
	ui.anchor_right = 1.0
	ui.anchor_bottom = 1.0
	ui.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(ui)
	bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bg)
	root_holder = Control.new()
	root_holder.name = "Pages"
	root_holder.anchor_right = 1.0
	root_holder.anchor_bottom = 1.0
	ui.add_child(root_holder)
	_build_keyboard()
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = Vector2(1.8, 1.0825)
	panel_mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	panel_mesh.material_override = mat
	panel_mesh.translation = Vector3(0, 1.55, -1)
	add_child(panel_mesh)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	panel_mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = panel_mesh
	var cs = CollisionShape.new()
	cs.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(0.9, 0.54125, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	apply_theme()

# ---------- pages (the same calls StoreLayout / StoreCore make on their host) ----------
func show_page(id: String):
	_drop_root()
	page_id = id
	core.status.a = null
	core.status._fill = null
	core.build(self, id)

func use_custom_root(root: Control, content_col: VBoxContainer):
	_drop_root()
	_root = root
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root_holder.add_child(root)
	col = content_col

func _drop_root():
	if _root != null and is_instance_valid(_root):
		root_holder.remove_child(_root)
		_root.queue_free()
	_root = null

func _note(msg: String):
	if col == null:
		return
	var l = UIKit.label(msg, "f_small", OTheme.c("text_dim"))
	l.autowrap = true
	col.add_child(l)

# StoreActions / StoreSource tell the window that something changed
func store_changed():
	if visible:
		core.state_changed()

func store_progress():
	if visible:
		core.progress_only()

# ---------- search keyboard ----------
func _build_keyboard():
	kb_overlay = Panel.new()
	kb_overlay.anchor_right = 1.0
	kb_overlay.anchor_bottom = 1.0
	kb_overlay.visible = false
	ui.add_child(kb_overlay)
	kb_text = UIKit.label("", "f_body", OTheme.c("text"))
	kb_text.rect_position = Vector2(40, 30)
	kb_text.rect_size = Vector2(VW - 80, 60)
	kb_overlay.add_child(kb_text)
	kb = OSK.new()
	kb.rect_position = Vector2(40, 120)
	kb.build(VW - 80)
	kb.connect("text_changed", self, "_kb_changed")
	kb.connect("done", self, "_kb_done")
	kb_overlay.add_child(kb)

func open_search(current: String):
	kb.set_text(current)
	EmojiLabelS.set_text(kb_text, current, "|")
	kb_overlay.visible = true

func _kb_changed(t):
	core.search = t
	EmojiLabelS.set_text(kb_text, t, "|")

func _kb_done():
	kb_overlay.visible = false
	core.set_search(core.search)

# ---------- window lifecycle (same calls the WindowManager makes on every app window) ----------
func open_window():
	visible = true
	if not core._loaded:
		core._load()
	# Library "See details" sets the product first and then opens the window: show that product, not the listing
	# (the listing clears the product, which left a blank page)
	show_page("store_app" if core.detail_id != "" else "store")

func close_window():
	if main and main.windows:
		main.windows.chrome_close("store")

func on_hide():
	visible = false
	kb_overlay.visible = false

# X (close, not minimise): forget the search, the open product and the category so the next start is the Store home
func release():
	core.search = ""
	core.detail_id = ""
	core.detail_section = "summary"
	core.category = "Games"
	core.genre = "All"
	core.compat_filter = "All"
	page_id = "store"
	if kb_text != null:
		kb_text.text = "|"

func on_resume():
	core.on_resume()

func apply_theme():
	if bg == null:
		return
	var bsb = UIKit.flat(OTheme.c("bg"), 28)
	bsb.corner_radius_bottom_left = 0
	bsb.corner_radius_bottom_right = 0
	bg.add_stylebox_override("panel", bsb)
	var bc = OTheme.c("bg")
	kb_overlay.add_stylebox_override("panel", UIKit.flat(Color(bc.r, bc.g, bc.b, 1.0), 28))
	kb_text.add_color_override("font_color", OTheme.c("text"))
	if visible:
		show_page(page_id)

func on_theme_changed():
	apply_theme()
