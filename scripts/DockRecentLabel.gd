extends Reference

# The small "Recent apps" label (underlined) that floats above the recent-apps section of the dock while the pointer
# is on one of those icons, like the Quest's universal menu. A tiny viewport on a quad that hangs on the dock panel;
# it has no collision, so it never takes pointer input, and it only redraws while it is visible.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const PX_PER_M = 800.0
const SIZE = Vector2(240, 60)

var dock = null
var vp = null
var mesh = null
var _lbl = null
var _line = null
var _bg = null

func build(dock_controller):
	dock = dock_controller
	var panel = dock.main.dock_panel
	if panel == null:
		return
	vp = Viewport.new()
	vp.name = "RecentLabelViewport"
	vp.size = SIZE
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.transparent_bg = true
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	_bg = Panel.new()
	_bg.rect_size = SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(_bg)
	_lbl = UIKit.label("Recent apps", "f_small", OTheme.c("dock_text"))
	_lbl.rect_size = Vector2(SIZE.x, 40)
	_lbl.rect_position = Vector2(0, 4)
	_lbl.align = Label.ALIGN_CENTER
	_lbl.valign = Label.VALIGN_CENTER
	vp.add_child(_lbl)
	_line = ColorRect.new()
	_line.rect_position = Vector2(46, 44)
	_line.rect_size = Vector2(SIZE.x - 92, 2)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(_line)
	mesh = MeshInstance.new()
	mesh.name = "RecentLabel"
	var q = QuadMesh.new()
	q.size = SIZE / PX_PER_M
	mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	mesh.material_override = mat
	mesh.visible = false
	panel.add_child(mesh)
	mesh.add_child(vp)
	restyle()

func restyle():
	if _bg == null:
		return
	_bg.add_stylebox_override("panel", UIKit.pill_box(OTheme.c("dock_bar"), 22))
	_bg.rect_size = Vector2(SIZE.x, 52)
	_lbl.add_color_override("font_color", OTheme.c("dock_text"))
	_line.color = OTheme.c("dock_text")

# x_px: horizontal centre of the recent-apps section in dock pixels, vp_w: the dock viewport's width in pixels
func show_at(x_px: float, vp_w: float):
	if mesh == null:
		return
	var top = dock.DOCK_H / (2.0 * PX_PER_M)
	mesh.translation = Vector3((x_px - vp_w * 0.5) / PX_PER_M, top + SIZE.y / (2.0 * PX_PER_M) + 0.004, 0.004)
	restyle()
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	mesh.visible = true

func hide():
	if mesh == null:
		return
	mesh.visible = false
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
