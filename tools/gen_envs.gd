extends SceneTree
# Builds OldUI-Go's own, redistributable 3D environments from code (all original: no Meta assets, no downloaded art).
#   godot --path <project> -s tools/gen_envs.gd [-- neon-grid sunny-meadow ...]
# Writes res://environments/<id>.scn. Low triangle counts, vertex colours and a couple of tiny textures, unshaded:
# built for the Oculus Go (Adreno 530) and for a small APK.

const OUT = "res://environments/"
const IDS = ["neon-grid", "sunny-meadow", "aurora-peaks", "orbit-deck", "cozy-loft", "desert-dusk"]
var rng = RandomNumberGenerator.new()

# eye position, yaw (deg), pitch (deg) used for each environment's selector thumbnail
const THUMB_CAM = {
	"neon-grid": [Vector3(0, 1.5, 0), 0.0, 6.0],
	"sunny-meadow": [Vector3(0, 1.5, 0), 120.0, 8.0],
	"aurora-peaks": [Vector3(0, 1.5, 0), 0.0, 14.0],
	"orbit-deck": [Vector3(0, 1.5, 0), -42.0, 6.0],
	"cozy-loft": [Vector3(0.8, 1.5, 2.4), 18.0, 0.0],
	"desert-dusk": [Vector3(0, 1.5, 0), 120.0, 6.0],
}

func _initialize():
	_run()

func _run():
	var want = IDS
	var args = Array(OS.get_cmdline_args())
	var make_thumbs = args.has("--thumbs")
	var i = args.find("--")
	if i >= 0 and args.size() > i + 1:
		want = []
		for a in args.slice(i + 1, args.size() - 1):
			if not a.begins_with("--"):
				want.append(a)
		if want.empty():
			want = IDS
	for id in want:
		rng.seed = id.hash()
		var root = call("env_" + id.replace("-", "_"))
		root.name = id
		_own(root, root)
		var ps = PackedScene.new()
		ps.pack(root)
		var err = ResourceSaver.save(OUT + id + ".scn", ps, ResourceSaver.FLAG_COMPRESS)
		var tris = _count(root)
		print("[GEN] ", id, " save=", err, " triangles=", tris)
		root.free()
		if make_thumbs:
			yield(_thumb(id), "completed")
	quit()

func _thumb(id: String):
	var scene = load(OUT + id + ".scn").instance()
	var vp = Viewport.new()
	vp.size = Vector2(1024, 576)   # rendered 2x and shrunk: MSAA is unreliable on the software renderer
	vp.msaa = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	vp.render_target_v_flip = true
	var cam = Camera.new()
	cam.fov = 85
	cam.far = 600
	cam.current = true
	vp.add_child(scene)
	vp.add_child(cam)
	get_root().add_child(vp)
	var c = THUMB_CAM[id]
	cam.global_transform = Transform(Basis(Vector3(0, 1, 0), deg2rad(c[1])) * Basis(Vector3(1, 0, 0), deg2rad(c[2])), c[0])
	for k in range(30):
		yield(self, "idle_frame")
	var img = vp.get_texture().get_data()
	img.convert(Image.FORMAT_RGB8)
	img.resize(512, 288, Image.INTERPOLATE_LANCZOS)
	img.lock()
	print("[GEN] thumb px ", img.get_size(), img.get_pixel(256, 20), img.get_pixel(256, 250))
	img.unlock()
	img.save_png("res://res/thumbs/thumb_env_" + id + ".png")
	# JPG isn't writable from Godot 3.2.2 scripts; the png is converted afterwards (see tools/README)
	vp.queue_free()
	yield(self, "idle_frame")

func _own(n, owner):
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)

func _count(n) -> int:
	var t = 0
	if n is MeshInstance and n.mesh:
		for s in range(n.mesh.get_surface_count()):
			var a = n.mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_INDEX] != null:
				t += a[Mesh.ARRAY_INDEX].size() / 3
			elif a[Mesh.ARRAY_VERTEX] != null:
				t += a[Mesh.ARRAY_VERTEX].size() / 3
	for c in n.get_children():
		t += _count(c)
	return t

# ---------- helpers ----------
func vc_mat(add: bool = false) -> SpatialMaterial:
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.vertex_color_use_as_albedo = true
	m.params_cull_mode = SpatialMaterial.CULL_DISABLED
	if add:
		m.flags_transparent = true
		m.params_blend_mode = SpatialMaterial.BLEND_MODE_ADD
		m.flags_do_not_receive_shadows = true
	return m

func mesh_node(st: SurfaceTool, mat) -> MeshInstance:
	var mi = MeshInstance.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	return mi

func grad(stops: Array, t: float) -> Color:
	t = clamp(t, 0.0, 1.0)
	for i in range(stops.size() - 1):
		if t <= stops[i + 1][0]:
			var a = stops[i]
			var b = stops[i + 1]
			var k = (t - a[0]) / max(0.0001, b[0] - a[0])
			return a[1].linear_interpolate(b[1], k)
	return stops[stops.size() - 1][1]

# sky dome: colour depends on height (t = 0 straight down .. 1 straight up)
func sky(stops: Array, radius: float = 400.0) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = 40
	var segs = 36
	for r in range(rings):
		for s in range(segs):
			var quad = []
			for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a1 = PI * float(r + d[0]) / rings
				var a2 = TAU * float(s + d[1]) / segs
				var p = Vector3(sin(a1) * cos(a2), cos(a1), sin(a1) * sin(a2))
				quad.append([p * radius, grad(stops, (p.y + 1.0) * 0.5)])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.add_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	return mesh_node(st, vc_mat())

# small camera-facing-the-centre quads scattered on the sky
func stars(n: int, min_s: float, max_s: float, color: Color, min_y: float = -0.05, radius: float = 380.0) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(n):
		var y = rng.randf_range(min_y, 1.0)
		var a = rng.randf() * TAU
		var rr = sqrt(max(0.0, 1.0 - y * y))
		var dir = Vector3(cos(a) * rr, y, sin(a) * rr)
		var up = Vector3.UP if abs(dir.y) < 0.99 else Vector3.RIGHT
		var right = dir.cross(up).normalized()
		var upv = right.cross(dir).normalized()
		var sz = rng.randf_range(min_s, max_s)
		var c = color
		c.a = 1.0
		c = c.linear_interpolate(Color(1, 1, 1, 1), rng.randf() * 0.4)
		c = c * rng.randf_range(0.55, 1.0)
		c.a = 1.0
		var center = dir * radius
		var pts = [center - right * sz - upv * sz, center + right * sz - upv * sz, center + right * sz + upv * sz, center - right * sz + upv * sz]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_color(c)
			st.add_vertex(pts[idx])
	return mesh_node(st, vc_mat())

# flat disc facing the viewer direction (sun / moon)
func disc(dir: Vector3, size: float, color: Color, dist: float = 370.0, seg: int = 40) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d = dir.normalized()
	var up = Vector3.UP if abs(d.y) < 0.99 else Vector3.RIGHT
	var right = d.cross(up).normalized()
	var upv = right.cross(d).normalized()
	var c0 = d * dist
	for i in range(seg):
		var a = TAU * i / seg
		var b = TAU * (i + 1) / seg
		st.add_color(color)
		st.add_vertex(c0)
		st.add_color(color)
		st.add_vertex(c0 + (right * cos(a) + upv * sin(a)) * size)
		st.add_color(color)
		st.add_vertex(c0 + (right * cos(b) + upv * sin(b)) * size)
	return mesh_node(st, vc_mat())

# terrain: height_fn(x, z) -> metres, colour_fn(x, z, h, slope) -> Color. Flat shaded, one colour per face.
func terrain(half: float, cells: int, height_fn: FuncRef, colour_fn: FuncRef) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step = half * 2.0 / cells
	var hs = []
	for j in range(cells + 1):
		var row = []
		for i in range(cells + 1):
			row.append(height_fn.call_func(-half + i * step, -half + j * step))
		hs.append(row)
	for j in range(cells):
		for i in range(cells):
			var x0 = -half + i * step
			var z0 = -half + j * step
			var p00 = Vector3(x0, hs[j][i], z0)
			var p10 = Vector3(x0 + step, hs[j][i + 1], z0)
			var p01 = Vector3(x0, hs[j + 1][i], z0 + step)
			var p11 = Vector3(x0 + step, hs[j + 1][i + 1], z0 + step)
			var tris = [[p00, p10, p11], [p00, p11, p01]]
			if (i + j) % 2 == 1:
				tris = [[p00, p10, p01], [p10, p11, p01]]
			for t in tris:
				var cen = (t[0] + t[1] + t[2]) / 3.0
				var nrm = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
				var col = colour_fn.call_func(cen.x, cen.z, cen.y, 1.0 - abs(nrm.y))
				for v in t:
					st.add_color(col)
					st.add_vertex(v)
	return mesh_node(st, vc_mat())

func cone(pos: Vector3, r: float, h: float, col: Color, seg: int = 7, tilt: float = 0.0) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top = Vector3(0, h, 0)
	for i in range(seg):
		var a = TAU * i / seg
		var b = TAU * (i + 1) / seg
		var shade = 0.78 + 0.22 * cos(a)
		var c = Color(col.r * shade, col.g * shade, col.b * shade, 1)
		var p0 = Vector3(cos(a) * r, 0, sin(a) * r)
		var p1 = Vector3(cos(b) * r, 0, sin(b) * r)
		for v in [p0, p1, top]:
			st.add_color(c)
			st.add_vertex(v)
	var mi = mesh_node(st, vc_mat())
	mi.translation = pos
	mi.rotation.z = tilt
	return mi

func box(pos: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h = size * 0.5
	var faces = [
		[Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), 0.86],
		[Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), 0.7],
		[Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), 0.78],
		[Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), 0.92],
		[Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z), 1.0],
		[Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z), 0.55],
	]
	for f in faces:
		var c = Color(col.r * f[4], col.g * f[4], col.b * f[4], 1)
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_color(c)
			st.add_vertex(f[idx])
	var mi = mesh_node(st, vc_mat())
	mi.translation = pos
	mi.rotation.y = yaw
	return mi

# flat ring / disc on the floor at height y
func ring(y: float, r_in: float, r_out: float, col: Color, seg: int = 64, col_out = null) -> MeshInstance:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var co = col if col_out == null else col_out
	for i in range(seg):
		var a = TAU * i / seg
		var b = TAU * (i + 1) / seg
		var q = [Vector3(cos(a) * r_in, y, sin(a) * r_in), Vector3(cos(a) * r_out, y, sin(a) * r_out), Vector3(cos(b) * r_out, y, sin(b) * r_out), Vector3(cos(b) * r_in, y, sin(b) * r_in)]
		var cs = [col, co, co, col]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_color(cs[idx])
			st.add_vertex(q[idx])
	return mesh_node(st, vc_mat())

func tex_mat(img: Image, uv_scale: float) -> SpatialMaterial:
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_REPEAT | Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.albedo_texture = t
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1)
	m.params_cull_mode = SpatialMaterial.CULL_DISABLED
	return m

func plane(half: float, y: float, mat) -> MeshInstance:
	var pm = PlaneMesh.new()
	pm.size = Vector2(half * 2, half * 2)
	var mi = MeshInstance.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.translation.y = y
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	return mi

# ---------- the environments ----------
func env_neon_grid() -> Spatial:
	var root = Spatial.new()
	root.add_child(sky([[0.0, Color(0.05, 0.0, 0.12)], [0.46, Color(0.9, 0.2, 0.55)], [0.52, Color(1.0, 0.55, 0.25)], [0.6, Color(0.45, 0.1, 0.6)], [0.85, Color(0.1, 0.03, 0.3)], [1.0, Color(0.02, 0.0, 0.1)]]))
	root.add_child(stars(260, 0.5, 1.1, Color(0.8, 0.7, 1.0), 0.25))
	# retro sun with cut-out stripes
	var sun = disc(Vector3(0, 0.2, -1), 60.0, Color(1.0, 0.8, 0.25), 360.0)
	root.add_child(sun)
	# grid floor
	var img = Image.new()
	img.create(256, 256, true, Image.FORMAT_RGB8)
	img.fill(Color(0.06, 0.0, 0.14))
	img.lock()
	for k in range(256):
		for w in range(14):
			var glow = 1.0 - abs(w - 6.5) / 7.5
			var a = Color(0.1, 0.95, 1.0) * (0.25 + 0.75 * glow)
			var b = Color(1.0, 0.25, 0.85) * (0.25 + 0.75 * glow)
			img.set_pixel(k, w, a)
			img.set_pixel(w, k, b)
	img.unlock()
	img.generate_mipmaps()
	var floor_mat = tex_mat(img, 100.0)
	root.add_child(plane(240.0, 0.0, floor_mat))
	# distant mountains ring
	var noise = OpenSimplexNoise.new()
	noise.seed = 7
	noise.period = 18.0
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = 72
	for i in range(n):
		var a = TAU * i / n
		var b = TAU * (i + 1) / n
		var ha = 14.0 + 26.0 * abs(noise.get_noise_1d(i * 3.1))
		var hb = 14.0 + 26.0 * abs(noise.get_noise_1d((i + 1) * 3.1))
		var r = 250.0
		var pa = Vector3(cos(a) * r, 0, sin(a) * r)
		var pb = Vector3(cos(b) * r, 0, sin(b) * r)
		var pm = (pa + pb) * 0.5 + Vector3(0, max(ha, hb) + 6.0, 0)
		var dark = Color(0.12, 0.02, 0.25)
		var rim = Color(0.9, 0.25, 0.7)
		for v in [[pa, dark], [pb, dark], [pm, rim]]:
			st.add_color(v[1])
			st.add_vertex(v[0])
	root.add_child(mesh_node(st, vc_mat()))
	return root

func env_sunny_meadow() -> Spatial:
	var root = Spatial.new()
	root.add_child(sky([[0.0, Color(0.72, 0.85, 0.95)], [0.5, Color(0.8, 0.9, 0.98)], [0.62, Color(0.5, 0.74, 0.96)], [1.0, Color(0.2, 0.46, 0.85)]]))
	root.add_child(disc(Vector3(0.5, 0.55, -0.7), 22.0, Color(1.0, 0.97, 0.8), 360.0))
	var noise = OpenSimplexNoise.new()
	noise.seed = 11
	noise.octaves = 3
	noise.period = 38.0
	var hf = funcref(self, "_meadow_h")
	self.set_meta("noise", noise)
	var cf = funcref(self, "_meadow_c")
	root.add_child(terrain(150.0, 60, hf, cf))
	# clouds: flattened clusters of low-poly blobs
	var cloud_mat = SpatialMaterial.new()
	cloud_mat.flags_unshaded = true
	cloud_mat.albedo_color = Color(0.99, 0.99, 1.0)
	for i in range(14):
		var a = rng.randf() * TAU
		var dist = rng.randf_range(90.0, 220.0)
		var cl = Spatial.new()
		cl.translation = Vector3(cos(a) * dist, rng.randf_range(45.0, 90.0), sin(a) * dist)
		for k in range(4):
			var sm = SphereMesh.new()
			sm.radial_segments = 8
			sm.rings = 4
			var b = MeshInstance.new()
			b.mesh = sm
			b.material_override = cloud_mat
			b.translation = Vector3(rng.randf_range(-10, 10), rng.randf_range(0, 3), rng.randf_range(-5, 5))
			b.scale = Vector3(rng.randf_range(9, 15), rng.randf_range(3, 5), rng.randf_range(5, 8))
			b.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
			cl.add_child(b)
		root.add_child(cl)
	# trees
	for i in range(46):
		var a2 = rng.randf() * TAU
		var d2 = rng.randf_range(9.0, 75.0)
		var x = cos(a2) * d2
		var z = sin(a2) * d2
		var y = _meadow_h(x, z)
		var s = rng.randf_range(0.8, 1.7)
		root.add_child(cone(Vector3(x, y, z), 0.18 * s, 1.2 * s, Color(0.42, 0.28, 0.16), 5))
		root.add_child(cone(Vector3(x, y + 0.9 * s, z), 0.95 * s, 2.4 * s, Color(0.2, 0.55, 0.25), 7))
		root.add_child(cone(Vector3(x, y + 2.0 * s, z), 0.7 * s, 1.8 * s, Color(0.25, 0.62, 0.3), 7))
	return root

func _meadow_h(x: float, z: float) -> float:
	var nz = get_meta("noise")
	var d = Vector2(x, z).length()
	var flat = smoothstep(4.0, 22.0, d)
	return nz.get_noise_2d(x, z) * 9.0 * flat + (d * d) * 0.00055 * flat

func _meadow_c(x: float, z: float, h: float, slope: float) -> Color:
	var t = clamp(h / 9.0 + 0.4, 0.0, 1.0)
	var base = Color(0.3, 0.62, 0.28).linear_interpolate(Color(0.55, 0.78, 0.35), t)
	if slope > 0.35:
		base = base.linear_interpolate(Color(0.45, 0.4, 0.3), 0.5)
	return base * (0.92 + 0.16 * fmod(abs(x * 12.9898 + z * 78.233), 1.0))

func env_aurora_peaks() -> Spatial:
	var root = Spatial.new()
	root.add_child(sky([[0.0, Color(0.03, 0.06, 0.12)], [0.5, Color(0.05, 0.1, 0.2)], [0.7, Color(0.03, 0.05, 0.16)], [1.0, Color(0.01, 0.01, 0.07)]]))
	root.add_child(stars(420, 0.35, 0.95, Color(0.85, 0.92, 1.0), 0.1))
	root.add_child(disc(Vector3(-0.4, 0.45, -0.8), 14.0, Color(0.92, 0.95, 1.0), 360.0))
	# aurora ribbons (additive)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rb in range(3):
		var base_a = -0.9 + rb * 0.9
		var segs = 48
		for i in range(segs):
			var a = base_a + 1.6 * i / segs
			var b = base_a + 1.6 * (i + 1) / segs
			var wob_a = sin(a * 3.0 + rb) * 14.0
			var wob_b = sin(b * 3.0 + rb) * 14.0
			var ra = 260.0
			var pa = Vector3(sin(a) * ra, 95.0 + wob_a + rb * 14.0, -cos(a) * ra)
			var pb = Vector3(sin(b) * ra, 95.0 + wob_b + rb * 14.0, -cos(b) * ra)
			var hh = 60.0 + 20.0 * sin(a * 5.0 + rb * 2.0)
			var hh2 = 60.0 + 20.0 * sin(b * 5.0 + rb * 2.0)
			var low = Color(0.2, 1.0, 0.55, 0.0)
			var mid = Color(0.25, 1.0, 0.65, 0.8)
			var high = Color(0.55, 0.3, 0.9, 0.0)
			var quad = [[pa, mid], [pb, mid], [pb + Vector3(0, hh2, 0), high], [pa + Vector3(0, hh, 0), high]]
			var quad_low = [[pa - Vector3(0, 40, 0), low], [pb - Vector3(0, 40, 0), low], [pb, mid], [pa, mid]]
			for q in [quad, quad_low]:
				for idx in [0, 1, 2, 0, 2, 3]:
					st.add_color(q[idx][1])
					st.add_vertex(q[idx][0])
	root.add_child(mesh_node(st, vc_mat(true)))
	# frozen lake + snowy peaks
	root.add_child(ring(0.0, 0.0, 120.0, Color(0.55, 0.72, 0.85), 48, Color(0.35, 0.5, 0.68)))
	var nz = OpenSimplexNoise.new()
	nz.seed = 5
	nz.octaves = 4
	nz.period = 45.0
	set_meta("noise", nz)
	root.add_child(terrain(260.0, 90, funcref(self, "_peaks_h"), funcref(self, "_peaks_c")))
	return root

func _peaks_h(x: float, z: float) -> float:
	var nz = get_meta("noise")
	var d = Vector2(x, z).length()
	var ridge = 1.0 - abs(nz.get_noise_2d(x, z))
	var rise = smoothstep(105.0, 215.0, d)
	return -0.2 + rise * (ridge * ridge * 62.0)

func _peaks_c(x: float, z: float, h: float, slope: float) -> Color:
	if h < 0.5:
		return Color(0.55, 0.72, 0.85)
	var snow = clamp((h - 20.0) / 35.0, 0.0, 1.0)
	var rock = Color(0.18, 0.22, 0.32).linear_interpolate(Color(0.35, 0.4, 0.5), clamp(h / 40.0, 0, 1))
	var c = rock.linear_interpolate(Color(0.9, 0.95, 1.0), snow * (1.0 - slope * 0.8))
	return c

func env_orbit_deck() -> Spatial:
	var root = Spatial.new()
	root.add_child(sky([[0.0, Color(0.0, 0.0, 0.03)], [0.5, Color(0.02, 0.02, 0.08)], [1.0, Color(0.0, 0.0, 0.04)]]))
	root.add_child(stars(900, 0.3, 0.9, Color(0.9, 0.9, 1.0), -1.0))
	# nebula blobs
	for i in range(7):
		var dir = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.8), rng.randf_range(-1, 1)).normalized()
		var col = [Color(0.5, 0.15, 0.7, 0.18), Color(0.1, 0.35, 0.8, 0.16), Color(0.8, 0.2, 0.4, 0.14)][i % 3]
		var blob = disc(dir, rng.randf_range(40, 90), col, 350.0, 24)
		blob.material_override = vc_mat(true)
		root.add_child(blob)
	# planet
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = 28
	var segs = 40
	for r in range(rings):
		for s in range(segs):
			var quad = []
			for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a1 = PI * float(r + d[0]) / rings
				var a2 = TAU * float(s + d[1]) / segs
				var p = Vector3(sin(a1) * cos(a2), cos(a1), sin(a1) * sin(a2))
				var band = 0.5 + 0.5 * sin(p.y * 14.0 + sin(p.x * 5.0) * 0.8)
				var col = Color(0.15, 0.3, 0.65).linear_interpolate(Color(0.85, 0.6, 0.35), band)
				col = col * (0.55 + 0.45 * clamp(p.x * 0.6 + p.y * 0.2 + 0.5, 0, 1))
				quad.append([p * 60.0, col])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.add_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	var planet = mesh_node(st, vc_mat())
	planet.translation = Vector3(120, 5, -150)
	root.add_child(planet)
	# the deck: dark disc with glowing rings and rail posts
	root.add_child(ring(0.0, 0.0, 6.0, Color(0.1, 0.11, 0.15), 64, Color(0.07, 0.08, 0.11)))
	root.add_child(ring(0.01, 5.7, 5.85, Color(0.1, 0.8, 1.0), 64))
	root.add_child(ring(0.01, 3.2, 3.28, Color(0.1, 0.8, 1.0), 64))
	root.add_child(ring(0.01, 1.2, 1.26, Color(0.4, 0.6, 1.0), 48))
	root.add_child(ring(-0.4, 5.9, 6.4, Color(0.05, 0.06, 0.09), 64, Color(0.02, 0.02, 0.04)))
	for i in range(16):
		var a = TAU * i / 16
		root.add_child(box(Vector3(cos(a) * 5.85, 0.5, sin(a) * 5.85), Vector3(0.07, 1.0, 0.07), Color(0.6, 0.65, 0.75)))
	root.add_child(ring(1.0, 5.8, 5.9, Color(0.75, 0.8, 0.9), 64))
	return root

func env_cozy_loft() -> Spatial:
	var root = Spatial.new()
	var W = 8.0
	var D = 7.0
	var H = 3.2
	var wood = Image.new()
	wood.create(128, 128, true, Image.FORMAT_RGB8)
	wood.lock()
	for y in range(128):
		for x in range(128):
			var plank = int(x / 16)
			var base = 0.5 + 0.12 * fmod(plank * 0.37, 1.0)
			var grain = 0.04 * sin(y * 0.4 + plank * 3.0)
			var edge = 0.6 if (x % 16) == 0 else 1.0
			wood.set_pixel(x, y, Color(0.62 * (base + grain) * edge, 0.4 * (base + grain) * edge, 0.24 * (base + grain) * edge))
	wood.unlock()
	var fl = plane(1.0, 0.0, tex_mat(wood, 5.0))
	fl.scale = Vector3(W * 0.5, 1, D * 0.5)
	root.add_child(fl)
	# walls (back wall has a window cut-out made of 4 boxes)
	var wall = Color(0.93, 0.86, 0.76)
	root.add_child(box(Vector3(0, H * 0.5, D * 0.5), Vector3(W, H, 0.1), wall.darkened(0.12)))                     # behind the user
	root.add_child(box(Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.1, H, D), wall.darkened(0.05)))
	root.add_child(box(Vector3(W * 0.5, H * 0.5, 0), Vector3(0.1, H, D), wall.darkened(0.05)))
	root.add_child(box(Vector3(0, H, 0), Vector3(W, 0.1, D), Color(0.85, 0.78, 0.68)))
	var fz = -D * 0.5
	root.add_child(box(Vector3(-2.6, H * 0.5, fz), Vector3(2.8, H, 0.1), wall))
	root.add_child(box(Vector3(2.6, H * 0.5, fz), Vector3(2.8, H, 0.1), wall))
	root.add_child(box(Vector3(0, 0.45, fz), Vector3(2.4, 0.9, 0.1), wall))
	root.add_child(box(Vector3(0, H - 0.3, fz), Vector3(2.4, 0.6, 0.1), wall))
	# the view outside the window: dusk sky + distant city lights
	root.add_child(sky([[0.0, Color(0.95, 0.5, 0.35)], [0.48, Color(0.98, 0.62, 0.4)], [0.56, Color(0.55, 0.35, 0.6)], [1.0, Color(0.1, 0.12, 0.3)]], 300.0))
	for i in range(60):
		var bx = rng.randf_range(-60, 60)
		var bh = rng.randf_range(4, 22)
		root.add_child(box(Vector3(bx, bh * 0.5 - 1.0, rng.randf_range(-90, -40)), Vector3(rng.randf_range(3, 7), bh, 4), Color(0.17, 0.14, 0.26)))
	# furniture
	var sofa = Color(0.35, 0.45, 0.55)
	root.add_child(box(Vector3(-2.2, 0.28, 1.7), Vector3(2.4, 0.56, 1.0), sofa))
	root.add_child(box(Vector3(-2.2, 0.75, 2.1), Vector3(2.4, 0.5, 0.3), sofa.lightened(0.05)))
	root.add_child(box(Vector3(-3.35, 0.45, 1.7), Vector3(0.25, 0.7, 1.0), sofa.darkened(0.1)))
	root.add_child(box(Vector3(-1.05, 0.45, 1.7), Vector3(0.25, 0.7, 1.0), sofa.darkened(0.1)))
	root.add_child(ring(0.012, 0.0, 1.5, Color(0.7, 0.35, 0.3), 40, Color(0.55, 0.25, 0.25)))                        # rug (centred, will be moved)
	root.get_child(root.get_child_count() - 1).translation = Vector3(0.2, 0, -0.3)
	root.add_child(box(Vector3(0.2, 0.2, -0.3), Vector3(1.1, 0.4, 0.7), Color(0.45, 0.3, 0.2)))                    # coffee table
	root.add_child(box(Vector3(3.2, 1.0, -0.5), Vector3(0.4, 2.0, 2.4), Color(0.4, 0.28, 0.2)))                    # bookshelf
	for i in range(14):
		root.add_child(box(Vector3(3.0, 0.2 + (i % 5) * 0.38, -1.5 + (i / 5) * 0.85), Vector3(0.12, 0.28, 0.5), Color.from_hsv(rng.randf(), 0.5, 0.85)))
	# floor lamp with a warm glow
	root.add_child(cone(Vector3(-3.4, 0.0, -2.4), 0.12, 1.5, Color(0.2, 0.2, 0.22), 6))
	root.add_child(cone(Vector3(-3.4, 1.35, -2.4), 0.33, 0.4, Color(1.0, 0.85, 0.5), 10))
	root.add_child(ring(0.014, 0.0, 1.3, Color(1.0, 0.85, 0.55, 1) * 0.55, 32, Color(0.6, 0.38, 0.24)))
	root.get_child(root.get_child_count() - 1).translation = Vector3(-3.4, 0, -2.4)
	# plant
	root.add_child(cone(Vector3(3.2, 0.0, 2.4), 0.2, 0.5, Color(0.6, 0.35, 0.25), 8))
	for i in range(5):
		root.add_child(cone(Vector3(3.2 + rng.randf_range(-0.15, 0.15), 0.4, 2.4 + rng.randf_range(-0.15, 0.15)), 0.12, rng.randf_range(0.7, 1.2), Color(0.25, 0.6, 0.3), 5, rng.randf_range(-0.5, 0.5)))
	return root

func env_desert_dusk() -> Spatial:
	var root = Spatial.new()
	root.add_child(sky([[0.0, Color(0.95, 0.55, 0.3)], [0.47, Color(1.0, 0.7, 0.35)], [0.53, Color(0.95, 0.45, 0.4)], [0.7, Color(0.45, 0.25, 0.5)], [1.0, Color(0.08, 0.08, 0.25)]]))
	root.add_child(stars(200, 0.4, 0.9, Color(1.0, 0.95, 0.9), 0.45))
	root.add_child(disc(Vector3(0.3, 0.06, -1.0), 30.0, Color(1.0, 0.85, 0.5), 360.0))
	var nz = OpenSimplexNoise.new()
	nz.seed = 21
	nz.octaves = 2
	nz.period = 55.0
	set_meta("noise", nz)
	root.add_child(terrain(220.0, 70, funcref(self, "_dune_h"), funcref(self, "_dune_c")))
	for i in range(9):
		var a = rng.randf() * TAU
		var d = rng.randf_range(30.0, 110.0)
		var s = rng.randf_range(2.0, 6.0)
		var x = cos(a) * d
		var z = sin(a) * d
		var y = _dune_h(x, z)
		root.add_child(cone(Vector3(x, y - 0.5, z), s * 0.9, s * 2.2, Color(0.55, 0.28, 0.2), 6))
		root.add_child(box(Vector3(x + s, y + s * 0.3, z), Vector3(s * 0.8, s * 0.9, s * 0.7), Color(0.5, 0.26, 0.19), a))
	return root

func _dune_h(x: float, z: float) -> float:
	var nz = get_meta("noise")
	var d = Vector2(x, z).length()
	var flat = smoothstep(3.0, 20.0, d)
	return (nz.get_noise_2d(x * 0.8, z * 1.3) * 6.0 + sin(x * 0.07 + nz.get_noise_2d(z, x) * 2.0) * 3.0) * flat

func _dune_c(x: float, z: float, h: float, slope: float) -> Color:
	var t = clamp(h / 8.0 + 0.5, 0.0, 1.0)
	var c = Color(0.78, 0.45, 0.28).linear_interpolate(Color(0.98, 0.72, 0.42), t)
	if slope > 0.25:
		c = c * 0.78
	return c
