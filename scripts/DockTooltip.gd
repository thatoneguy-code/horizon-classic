extends Reference

# Stage Z (v50 only): the small name label that appears above a dock button the pointer rests on, like Quest v50
# (V06 11.7-12.5 s: about 0.3 s after the pointer enters a tile, a dark rounded label with the app's name, centred
# above the tile). A tiny viewport on a quad hung on the dock panel, no collision, redraws only while visible.
# The name is the button's hint_tooltip (the dock already sets one for every button).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")
const PX_PER_M = 800.0
const SIZE = Vector2(320, 56)
const DELAY = 0.3

var dock = null
var vp = null
var mesh = null
var _bg = null
var _lbl = null
var _token = 0
var _over = null
const NAMES = {"BtnApps": "App Library", "AvatarBtn": "Profile", "BellBtn": "Notifications", "BtnStore": "Store",
	"BtnGallery": "Camera", "BtnFileExplorer": "Files", "BtnSettings": "Settings", "BtnBrowser": "Browser",
	"TimeBtn": "", "BatteryBtn": "", "WifiBtn": ""}

func build(dock_controller):
	dock = dock_controller
	var panel = dock.main.dock_panel
	if panel == null:
		return
	vp = Viewport.new()
	vp.name = "DockTooltipViewport"
	vp.size = SIZE
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.transparent_bg = true
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	_bg = Panel.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(_bg)
	_lbl = UIKit.label("", "f_small", Color(1, 1, 1, 1))
	_lbl.align = Label.ALIGN_CENTER
	_lbl.valign = Label.VALIGN_CENTER
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(_lbl)
	mesh = MeshInstance.new()
	mesh.name = "DockTooltip"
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

# connects every visible dock button once (safe to call after each rebuild)
func wire(buttons: Array):
	for b in buttons:
		if b.has_meta("dock_tt"):
			continue
		b.set_meta("dock_tt", true)
		b.connect("mouse_entered", self, "_enter", [b])
		b.connect("mouse_exited", self, "_exit", [b])

static func text_for(b) -> String:
	if NAMES.has(str(b.name)):
		return NAMES[str(b.name)]
	return str(b.hint_tooltip)

func _enter(b):
	if not UIStyle.is_v50() or not is_instance_valid(b):
		return
	var t = text_for(b)
	if t == "":
		return
	_over = b
	_token += 1
	var my = _token
	yield(dock.main.get_tree().create_timer(DELAY), "timeout")
	if my != _token or _over != b or not is_instance_valid(b) or not b.is_visible_in_tree():
		return
	show_for(b, t)

func _exit(b):
	if _over == b:
		_over = null
	_token += 1
	hide()

func show_for(b, t: String):
	if mesh == null:
		return
	_lbl.text = t
	var font = _lbl.get_font("font")
	var w = clamp((font.get_string_size(t).x if font else t.length() * 11.0) + 28, 70, SIZE.x)
	_bg.rect_position = Vector2((SIZE.x - w) * 0.5, 6)
	_bg.rect_size = Vector2(w, SIZE.y - 12)
	_bg.add_stylebox_override("panel", UIKit.flat(Color(0.06, 0.08, 0.1, 0.96), 10))
	_lbl.rect_position = _bg.rect_position
	_lbl.rect_size = _bg.rect_size
	var r = b.get_global_rect()
	var vpw = dock.main.get_node("DockViewport").size.x
	var x_px = r.position.x + r.size.x * 0.5
	var top = dock.DOCK_H / (2.0 * PX_PER_M)
	mesh.translation = Vector3((x_px - vpw * 0.5) / PX_PER_M, top + SIZE.y / (2.0 * PX_PER_M) - 0.002, 0.004)
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	mesh.visible = true

func hide():
	if mesh == null:
		return
	mesh.visible = false
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED

func shown_text() -> String:
	return _lbl.text if mesh != null and mesh.visible else ""
