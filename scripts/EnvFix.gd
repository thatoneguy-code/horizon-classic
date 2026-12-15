extends Reference

# Load-time repairs for 3D environments. They run on the loaded copy in memory, never on the file, so they also
# fix a copy somebody put on /sdcard.  Found on Desert Trance (see OLDUI-GO-v0.10-stageX-NOTES.md):
#  1. The headset camera draws nothing farther than 100 m. Desert Trance's sky dome, its balloons and its moon sit
#     900 to 1000 m away and some of its cliff cards 100 to 170 m away, so on the headset they were cut off and the
#     sky was just the black clear colour (with cliff edges appearing and disappearing as the head turned).
#     far_fit() moves such objects closer along the same line of sight and shrinks them by the same factor, so they
#     look exactly the same from the viewer's spot (the Go only tracks rotation, so there is no parallax to give it away).
#  2. The cliff cards and balloons use pictures with see-through parts, but the converted materials ignored
#     transparency, so the see-through parts were drawn as solid black shapes. alpha_jobs()/fix_alpha() switch
#     transparency on where the picture really has it.
# Environments that already fit (Bubbles) are left completely alone.

const EYE = Vector3(0, 1.5, 0)
const CAMERA_FAR = 100.0          # the headset camera far plane
const CHECK_AT = 90.0             # only look closely at meshes that might reach this far
const WORLD_MAX = 88.0            # nearer scenery is never pushed farther out than this
const SKY_MAX = 97.0              # the sky (everything beyond SKY_FROM) fits inside this
const SKY_FROM = 500.0

# {"scaled": n, "sky": n, "max_before": m} ; node transforms are changed in place
static func far_fit(root: Spatial, eye: Vector3 = EYE, radial: bool = false) -> Dictionary:
	var stats = {"scaled": 0, "sky": 0, "max_before": 0.0, "radial": 0}
	var found = []
	_find_far(root, Transform.IDENTITY, found, eye)
	if found.empty():
		return stats
	var sky_far = 0.0
	for f in found:
		stats["max_before"] = max(stats["max_before"], f["dmax"])
		if f["dmin"] >= SKY_FROM:
			sky_far = max(sky_far, f["dmax"])
	for f in found:
		var s = 1.0
		if f["dmin"] >= SKY_FROM:
			f["sky"] = true
			s = SKY_MAX / sky_far        # one common factor: the sky keeps its inside order
			stats["sky"] += 1
			f["node"].set_meta("far_fit", true)
		else:
			var dm = max(f["dmin"], 1.0)
			var g = dm if dm <= 60.0 else 60.0 + (WORLD_MAX - 60.0) * (1.0 - exp(-(dm - 60.0) / 200.0))
			s = min(g / dm, WORLD_MAX / f["dmax"])
		if s >= 0.999:
			continue
		var mi = f["node"]
		var acc = f["acc"]
		# A big mesh that starts near and runs far (a whole terrain, a long ground plane) cannot be shrunk as one
		# piece: its far end would need a factor that drags its near end into the room (Quest Dome's mountains ended
		# up 1.6 m from the viewer, drawn through the floor as black blobs). Such a mesh is instead squeezed point by
		# point along each line of sight: nothing within 60 m moves, farther points are compressed smoothly.
		if radial and not f.has("sky") and f["dmin"] * s < 0.5 * min(f["dmin"], 60.0):
			_radial_fit(mi, acc, f["dmax"], eye)
			stats["radial"] += 1
			print("[FARFIT] radial %s dmin=%.1f dmax=%.1f" % [mi.name, f["dmin"], f["dmax"]])
			continue
		print("[FARFIT] %s dmin=%.1f dmax=%.1f s=%.4f near_after=%.1f" % [mi.name, f["dmin"], f["dmax"], s, f["dmin"] * s])
		var about = Transform(Basis(), eye) * Transform(Basis().scaled(Vector3(s, s, s)), Vector3.ZERO) * Transform(Basis(), -eye)
		var parent_acc = acc * mi.transform.affine_inverse()
		mi.transform = parent_acc.affine_inverse() * about * acc
		stats["scaled"] += 1
	return stats

# squeezes one mesh along the lines of sight from the eye: d <= 60 stays, farther points go to 60..WORLD_MAX on a log curve
static func _radial_fit(mi, acc: Transform, dmax: float, eye: Vector3):
	var old = mi.mesh
	var inv = acc.affine_inverse()
	var a = 60.0
	var denom = log(1.0 + (dmax - 60.0) / a)
	var nm = ArrayMesh.new()
	for s in range(old.get_surface_count()):
		var arr = old.surface_get_arrays(s)
		var P = arr[Mesh.ARRAY_VERTEX]
		var out = PoolVector3Array()
		out.resize(P.size())
		for i in range(P.size()):
			var w = acc.xform(P[i])
			var v = w - eye
			var d = v.length()
			if d > 60.0:
				var g = 60.0 + (WORLD_MAX - 60.0) * log(1.0 + (d - 60.0) / a) / denom
				out[i] = inv.xform(eye + v * (g / d))
			else:
				out[i] = P[i]
		arr[Mesh.ARRAY_VERTEX] = out
		nm.add_surface_from_arrays(old.surface_get_primitive_type(s), arr)
		nm.surface_set_material(nm.get_surface_count() - 1, old.surface_get_material(s))
	mi.mesh = nm

static func _find_far(n, parent_acc: Transform, out: Array, eye: Vector3):
	var acc = parent_acc
	if n is Spatial:
		acc = parent_acc * n.transform
	if n is MeshInstance and n.mesh:
		var bb = n.mesh.get_aabb()
		var reach = 0.0
		for i in range(8):
			var corner = bb.position + Vector3(bb.size.x * (i & 1), bb.size.y * ((i >> 1) & 1), bb.size.z * ((i >> 2) & 1))
			reach = max(reach, acc.xform(corner).distance_to(eye))
		if reach > CHECK_AT:
			var dmin = 1e12
			var dmax = 0.0
			for s in range(n.mesh.get_surface_count()):
				var arr = n.mesh.surface_get_arrays(s)
				if arr.size() == 0 or arr[0] == null:
					continue
				for v in arr[0]:
					var d = acc.xform(v).distance_to(eye)
					dmin = min(dmin, d)
					dmax = max(dmax, d)
			if dmax > CAMERA_FAR - 5.0:
				out.append({"node": n, "acc": acc, "dmin": dmin, "dmax": dmax})
	for c in n.get_children():
		_find_far(c, acc, out, eye)

# ---- see-through pictures ----------------------------------------------------------------------------------
# [mesh instance, surface] for every surface whose material uses a picture. Run fix_alpha on them a few at a time.
static func alpha_jobs(root: Node) -> Array:
	var out = []
	_collect(root, out)
	return out

static func _collect(n, out: Array):
	if n is MeshInstance and n.mesh:
		for i in range(n.mesh.get_surface_count()):
			var m = n.get_surface_material(i)
			if m == null:
				m = n.mesh.surface_get_material(i)
			if m is SpatialMaterial and m.albedo_texture != null and not m.flags_transparent:
				out.append([n, i])
	for c in n.get_children():
		_collect(c, out)

# cache: {texture instance id: alpha kind}; returns true when this surface was switched to transparency.
# "sky" decides blending (soft, for far things) vs cut-out (hard edge, keeps depth writing, for scenery)
static func fix_alpha(job: Array, cache: Dictionary, sky: bool) -> bool:
	var mi = job[0]
	var m = mi.get_surface_material(job[1])
	if not (m is SpatialMaterial) or m.albedo_texture == null:
		return false
	var tex = m.albedo_texture
	var key = tex.get_instance_id()
	var kind = 0
	if cache.has(key):
		kind = cache[key]
	else:
		var img = tex.get_data()
		if img != null and not img.is_compressed() and img.get_width() * img.get_height() <= 1024 * 1024:
			kind = img.detect_alpha()      # 0 none, 1 on/off, 2 soft
		cache[key] = kind
	if kind == 0:
		return false
	m.flags_transparent = true
	if sky:
		m.params_use_alpha_scissor = false
		# YZ.7: far blended pictures (aurora, fog, clouds) always draw BEFORE the launcher windows. Godot sorts blended meshes by the depth
		# of their box centre, and a dome's centre is level with the viewer, so looking a little up put the aurora in front of the windows
		# and made them look see-through.
		m.render_priority = -100
	else:
		m.params_use_alpha_scissor = true
		m.params_alpha_scissor_threshold = 0.5
	return true

# true when this mesh was pushed into the far band by far_fit (so it should blend rather than cut out)
static func is_far(mi: Spatial) -> bool:
	return mi.has_meta("far_fit") and bool(mi.get_meta("far_fit"))
