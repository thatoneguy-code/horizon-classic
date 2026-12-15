extends Node

# Input debug overlay: a small head-locked panel that shows what the controller / pointer is really doing.
# Off by default. Switch it on in Settings > System > Developer. It has no collision, so rays pass through it.
# It is drawn on top of everything (no depth test) and only renders while it is switched on.

const UIKit = preload("res://scripts/UIKit.gd")

const VW = 760
const VH = 560
const LOG_LINES = 9

var main = null
var hub = null
var vp = null
var label = null
var meshes = []
var enabled = false
var _t = 0.0

func setup(m, h):
	main = m
	hub = h
	name = "DebugOverlay"
	vp = Viewport.new()
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.transparent_bg = true
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	add_child(vp)
	var bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.add_stylebox_override("panel", UIKit.flat(Color(0, 0, 0, 0.82), 18))
	vp.add_child(bg)
	label = Label.new()
	label.rect_position = Vector2(16, 12)
	label.rect_size = Vector2(VW - 32, VH - 24)
	label.add_font_override("font", UIKit.font("f_small"))
	label.add_color_override("font_color", Color(0.75, 1.0, 0.8, 1))
	label.autowrap = false
	label.clip_text = true
	vp.add_child(label)
	for cam in [main.camera, main.fallback_camera]:
		if cam:
			meshes.append(_make_quad(cam))
	var on = false
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		on = bool(cfg.get_value("debug", "overlay", false))
	set_enabled(on, false)

func _make_quad(cam):
	var mi = MeshInstance.new()
	var q = QuadMesh.new()
	q.size = Vector2(0.6, 0.6 * VH / VW)
	mi.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_unshaded = true
	mat.flags_transparent = true
	mat.flags_no_depth_test = true
	mat.render_priority = 20
	mat.albedo_texture = vp.get_texture()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	mi.translation = Vector3(-0.2, -0.17, -0.85)
	mi.visible = false
	cam.add_child(mi)
	return mi

func set_enabled(on: bool, save: bool = true):
	enabled = on
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS if on else Viewport.UPDATE_DISABLED
	for m in meshes:
		if is_instance_valid(m):
			m.visible = on
	if save:
		var cfg = ConfigFile.new()
		cfg.load("user://settings.cfg")
		cfg.set_value("debug", "overlay", on)
		cfg.save("user://settings.cfg")
		hub.log_event("DBG", "overlay " + ("on" if on else "off"))
	_refresh()

func _process(delta):
	if not enabled:
		return
	_t += delta
	if _t >= 0.1:
		_t = 0.0
		_refresh()

func _refresh():
	if label == null or hub == null:
		return
	var out = hub.status_lines()
	out.append("-- last events --")
	var n = hub.lines.size()
	for i in range(max(0, n - LOG_LINES), n):
		out.append(hub.lines[i])
	label.text = PoolStringArray(out).join("\n")
