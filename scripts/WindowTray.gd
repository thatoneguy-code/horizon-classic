extends Reference

# Minimised windows wait here, as small buttons above the dock. Tap one to bring that window back exactly as you
# left it (same size, place and contents). Empty tray = hidden, no drawing, no collision.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

const W_PX = 1000
const H_PX = 72
const PX_PER_M = 1000.0

var wm = null
var vp = null
var mesh = null
var body = null
var shape = null
var row = null
var _sig = ""

func build(wm_, dock_node: Spatial, dock_quad: Vector2):
	wm = wm_
	vp = Viewport.new()
	vp.name = "TrayViewport"
	vp.size = Vector2(W_PX, H_PX)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.transparent_bg = true
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	var root = Control.new()
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(root)
	row = HBoxContainer.new()
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.alignment = BoxContainer.ALIGN_CENTER
	row.add_constant_override("separation", 12)
	root.add_child(row)
	mesh = MeshInstance.new()
	mesh.name = "WindowTray"
	var q = QuadMesh.new()
	q.size = Vector2(W_PX / PX_PER_M, H_PX / PX_PER_M)
	mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	mesh.material_override = mat
	mesh.translation = Vector3(0, dock_quad.y * 0.5 + 0.075, 0.004)
	mesh.visible = false
	dock_node.add_child(mesh)
	mesh.add_child(vp)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = mesh
	shape = CollisionShape.new()
	shape.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(q.size.x * 0.5, q.size.y * 0.5, 0.01)
	shape.shape = bx
	shape.disabled = true
	body.add_child(shape)

# ids: window ids that are minimised, in the order they were minimised
func refresh(ids: Array, titles: Dictionary):
	var sig = PoolStringArray(ids).join(",")
	for id in ids:
		sig += "|" + str(titles.get(id, id))
	if sig == _sig:
		return
	_sig = sig
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	for id in ids:
		var b = Button.new()
		b.text = str(titles.get(id, id))
		b.focus_mode = Control.FOCUS_NONE
		b.rect_min_size = Vector2(170, 60)
		b.clip_text = true
		UIKit.style_button(b, OTheme.c("window_bar"), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 30)
		b.add_color_override("font_color", OTheme.c("text"))
		b.add_color_override("font_color_hover", OTheme.c("text"))
		b.add_color_override("font_color_pressed", OTheme.c("text"))
		b.connect("pressed", wm, "restore", [id])
		row.add_child(b)
	var on = not ids.empty()
	mesh.visible = on
	shape.disabled = not on
