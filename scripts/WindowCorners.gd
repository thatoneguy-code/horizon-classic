extends Reference
# Stage YZ item 3: resize handles like Quest v47-v50 - a white corner bracket appears on whichever corner the pointer is on (blue while resizing).
# Four corner handles per resizable window (top-left, top-right, bottom-left, bottom-right). The hit areas sit just
# outside the window so they never steal clicks from the close / minimise buttons or the content.

const HandleBodyS = preload("res://scripts/HandleBody.gd")
const CurveS = preload("res://scripts/WindowCurve.gd")
const VIS = 0.11
const BLUE = Color(0.1, 0.42, 1.0, 1.0)

static func _texture(flip_x: bool, flip_y: bool) -> ImageTexture:
	var n = 64
	var th = 9
	var arm = 36
	var im = Image.new()
	im.create(n, n, false, Image.FORMAT_RGBA8)
	im.lock()
	for y in range(n):
		for x in range(n):
			var on = (x < th and y < arm) or (y < th and x < arm)
			# rounded elbow: cut the very corner pixel row a little
			im.set_pixel(x, y, Color(1, 1, 1, 1) if on else Color(1, 1, 1, 0))
	im.unlock()
	if flip_x:
		im.flip_x()
	if flip_y:
		im.flip_y()
	var tex = ImageTexture.new()
	tex.create_from_image(im, Texture.FLAG_FILTER)
	return tex

# the window quad is q (metres at size 1); bottom_extra = the shared bar under the window
static func build(wm, id: String, bottom_extra: float):
	var w = wm.wins[id]
	var q = w["quad"]
	for sx in [-1, 1]:
		for sy in [-1, 1]:     # sy -1 = top corner, +1 = bottom corner (matches mesh v)
			var cx = sx * (q.x * 0.5) + sx * 0.03
			var cy = (q.y * 0.5 + 0.03) if sy < 0 else (-q.y * 0.5 - bottom_extra - 0.03)
			var body = StaticBody.new()
			body.set_script(HandleBodyS)
			body.wm = wm
			body.win_id = id
			body.kind = "resize"
			body.corner = Vector2(sx, sy)
			body.translation = Vector3(cx, cy, 0.003)
			var mi = MeshInstance.new()
			var qm = QuadMesh.new()
			qm.size = Vector2(VIS, VIS)
			var m = SpatialMaterial.new()
			m.flags_unshaded = true
			m.flags_transparent = true
			m.params_cull_mode = SpatialMaterial.CULL_DISABLED
			m.albedo_texture = _texture(sx > 0, sy > 0)
			m.albedo_color = Color(1, 1, 1, 0.95)      # white at rest and on hover; HandleBody._tint turns it BLUE while resizing
			mi.mesh = qm
			mi.material_override = m
			mi.visible = false
			body.add_child(mi)
			body.visual = mi
			var cs = CollisionShape.new()
			var bx = BoxShape.new()
			bx.extents = Vector3(0.045, 0.045, 0.02)
			cs.shape = bx
			body.add_child(cs)
			w["node"].add_child(body)
			w["corners"].append(body)

# follow the window's bend: corners hang on the curved surface
static func set_curve(w, level: int):
	set_curve_r(w, CurveS.radius(level))

# r = the exact local radius the window mesh was built with (0 = flat)
static func set_curve_r(w, r: float):
	for c in w["corners"]:
		if c and is_instance_valid(c):
			var p = c.translation
			c.translation = Vector3(p.x, p.y, 0.003 + CurveS.sag(abs(p.x), r))
