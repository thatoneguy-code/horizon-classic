extends Reference
# Gently curved window panels (classic Quest look): the edges lean towards the viewer.
# One horizontal cylinder: z(x) = R - sqrt(R^2 - x^2). Vertex x is linear in u, so the pointer mapping in
# InteractivePanel3D (x / width) stays exact on the curved surface; collision uses the same mesh.

const SEGS = 20
const RADII = [0.0, 4.0, 2.5]            # Off, Subtle (default), Medium - metres at 100 % size
const NAMES = ["Off", "Subtle", "Medium"]

static func radius(level: int) -> float:
	return RADII[int(clamp(level, 0, RADII.size() - 1))]

# Stage YX.1: the bend depends on the window's size. Small windows are flat, big ones wrap around you.
# s = the window's world size factor (ui scale * window size; 1.0 = the default window).
const FLAT_BELOW = 0.75     # at or under this size a window is completely flat
const FULL_FROM = 1.0       # from this size up (the default window) the window has the full bend of the chosen level

static func ramp(s: float) -> float:
	var t = clamp((s - FLAT_BELOW) / (FULL_FROM - FLAT_BELOW), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# Radius to build the mesh with, in the window's own (scaled) units. The node is scaled uniformly by s, so the radius in
# the room is R_world = r_local * s / ... : a bend of world radius R / ramp(s) means r_local = R / (ramp(s) * s).
# Returns 0 for "build it flat".
static func local_radius(level: int, s: float) -> float:
	var r_world = radius(level)
	var f = ramp(s)
	if r_world <= 0.0 or f < 0.02:
		return 0.0
	return r_world / (f * max(s, 0.1))

static func sag(x: float, r: float) -> float:
	if r <= 0.0:
		return 0.0
	var a = min(abs(x), r * 0.95)
	return r - sqrt(r * r - a * a)

static func make_mesh(size: Vector2, r: float) -> ArrayMesh:
	var verts = PoolVector3Array()
	var norms = PoolVector3Array()
	var uvs = PoolVector2Array()
	var idx = PoolIntArray()
	for i in range(SEGS + 1):
		var u = float(i) / SEGS
		var x = (u - 0.5) * size.x
		var z = sag(x, r)
		var n = Vector3(-x / max(r, 0.001), 0.0, 1.0).normalized() if r > 0.0 else Vector3(0, 0, 1)
		verts.push_back(Vector3(x, -size.y * 0.5, z))
		verts.push_back(Vector3(x, size.y * 0.5, z))
		norms.push_back(n)
		norms.push_back(n)
		uvs.push_back(Vector2(u, 1.0))
		uvs.push_back(Vector2(u, 0.0))
	for i in range(SEGS):
		var a = i * 2
		# a=bottom-left, a+1=top-left, a+2=bottom-right, a+3=top-right; Godot's front faces are clockwise seen from +Z
		idx.append_array(PoolIntArray([a, a + 3, a + 2, a, a + 1, a + 3]))
	var arr = []
	arr.resize(ArrayMesh.ARRAY_MAX)
	arr[ArrayMesh.ARRAY_VERTEX] = verts
	arr[ArrayMesh.ARRAY_NORMAL] = norms
	arr[ArrayMesh.ARRAY_TEX_UV] = uvs
	arr[ArrayMesh.ARRAY_INDEX] = idx
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# Gives a panel (MeshInstance with StaticBody/CollisionShape below it) the curve for `level`; flat again at level 0.
# Keeps the material and the node, so nothing that holds on to the panel notices.
static func apply(mi: MeshInstance, size: Vector2, level: int):
	apply_r(mi, size, radius(level))

# same, with the exact local radius (0 = flat)
static func apply_r(mi: MeshInstance, size: Vector2, r: float):
	if mi == null:
		return
	mi.set_meta("panel_size", size)
	mi.set_meta("curve_r", r)
	var mat = mi.get_surface_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
	if r > 0.0:
		mi.mesh = make_mesh(size, r)
	else:
		var q = QuadMesh.new()
		q.size = size
		mi.mesh = q
	if mat != null and mi.material_override == null:
		mi.set_surface_material(0, mat)
	var cs = mi.get_node_or_null("StaticBody/CollisionShape")
	if cs == null:
		return
	if r > 0.0:
		var sh = ConcavePolygonShape.new()
		sh.set_faces(mi.mesh.get_faces())
		cs.shape = sh
	else:
		var bx = BoxShape.new()
		bx.extents = Vector3(size.x * 0.5, size.y * 0.5, 0.01)
		cs.shape = bx
