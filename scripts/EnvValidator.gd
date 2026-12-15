extends Reference

# Checks an environment file BEFORE it is installed or instanced. Nothing here instances the scene, so a script
# hidden inside a downloaded .scn never runs: the scene's node table is read instead.
# validate(path) -> {ok, errors[], warnings[], stats{}}

const MAX_FILE_MB = 160.0
const WARN_FILE_MB = 60.0
const MAX_NODES = 4000
const WARN_TRIS = 250000
const MAX_TRIS = 900000
const WARN_TEX_MB = 96.0
const MAX_EXTENT = 20000.0
# node types an environment may contain (3D visuals only)
const OK_TYPES = ["Spatial", "MeshInstance", "MultiMeshInstance", "Position3D", "Sprite3D", "ImmediateGeometry",
	"DirectionalLight", "OmniLight", "SpotLight", "Camera", "WorldEnvironment", "ReflectionProbe", "GIProbe", "BakedLightmap",
	"Skeleton", "StaticBody", "CollisionShape", "Particles", "CPUParticles", "AnimationPlayer", "Path", "PathFollow"]

static func validate(path: String) -> Dictionary:
	var out = {"ok": false, "errors": [], "warnings": [], "stats": {}}
	var f = File.new()
	if not f.file_exists(path):
		out["errors"].append("The file isn't there any more.")
		return out
	var ext = path.get_extension().to_lower()
	if not (ext in ["scn", "tscn", "res"]):
		out["errors"].append("." + ext + " can't be imported on the headset. Convert it to a packed .scn first (tools/convert_environment.gd).")
		return out
	f.open(path, File.READ)
	var bytes = f.get_len()
	f.close()
	var mb = bytes / 1048576.0
	out["stats"]["file_mb"] = mb
	if bytes < 64:
		out["errors"].append("The file is empty or truncated.")
		return out
	if mb > MAX_FILE_MB:
		out["errors"].append("%.0f MB is too big (limit %d MB)." % [mb, int(MAX_FILE_MB)])
		return out
	if mb > WARN_FILE_MB:
		out["warnings"].append("%.0f MB is large for the Oculus Go and may load slowly." % mb)
	var res = ResourceLoader.load(path) if ext != "scn" else _load_as_scn(path)
	if res == null or not (res is PackedScene):
		out["errors"].append("Not a Godot 3.2 scene (wrong Godot version, or corrupt). Re-export it with Godot 3.2.2.")
		return out
	var st = res.get_state()
	var n = st.get_node_count()
	out["stats"]["nodes"] = n
	if n > MAX_NODES:
		out["errors"].append("%d nodes is too many (limit %d)." % [n, MAX_NODES])
		return out
	var tris = 0
	var meshes = 0
	var seen = {}
	var tex_bytes = 0.0
	var scripted = 0
	var bad_types = {}
	var extent = 0.0
	var lights = 0
	for i in range(n):
		var t = st.get_node_type(i)
		if st.get_node_instance(i) != null:
			out["errors"].append("It contains a nested scene (" + str(st.get_node_name(i)) + "). Flatten it before importing.")
			return out
		if not (t in OK_TYPES):
			bad_types[t] = true
		if t in ["DirectionalLight", "OmniLight", "SpotLight"]:
			lights += 1
		for p in range(st.get_node_property_count(i)):
			var pn = st.get_node_property_name(i, p)
			var pv = st.get_node_property_value(i, p)
			if pn == "script" and pv != null:
				scripted += 1
			elif pn == "mesh" and pv is Mesh:
				meshes += 1
				var mid = pv.get_instance_id()
				if not seen.has(mid):
					seen[mid] = true
					var r = _mesh_stats(pv)
					tris += r[0]
					tex_bytes += r[1]
					extent = max(extent, r[2])
	if scripted > 0:
		out["errors"].append("%d node(s) have scripts attached. Environments can't contain code." % scripted)
	if not bad_types.empty():
		out["errors"].append("Unsupported node types: " + PoolStringArray(bad_types.keys()).join(", ") + ".")
	if meshes == 0:
		out["errors"].append("There is no 3D mesh in this scene, so there is nothing to show.")
	if tris > MAX_TRIS:
		out["errors"].append("%s triangles is too many (limit %s)." % [_k(tris), _k(MAX_TRIS)])
	elif tris > WARN_TRIS:
		out["warnings"].append("%s triangles is heavy for the Oculus Go (aim under %s)." % [_k(tris), _k(WARN_TRIS)])
	var tex_mb = tex_bytes / 1048576.0
	if tex_mb > WARN_TEX_MB:
		out["warnings"].append("About %d MB of textures in memory. The Go has 4 GB total, shared with apps." % int(tex_mb))
	if extent > MAX_EXTENT or is_nan(extent):
		out["errors"].append("The model is absurdly large or broken (size %.0f). Check its scale." % extent)
	if lights > 0:
		out["warnings"].append("%d light node(s) will be ignored (environments are drawn unlit)." % lights)
	var s2 = out["stats"]
	s2["tris"] = tris
	s2["meshes"] = meshes
	s2["tex_mb"] = tex_mb
	s2["extent"] = extent
	out["ok"] = out["errors"].empty()
	return out

# a .scn must be loaded by extension; copy to a temp name only if the loader refuses the original
static func _load_as_scn(path: String):
	return ResourceLoader.load(path)

# triangles, texture bytes (with mipmaps), biggest extent
static func _mesh_stats(m: Mesh) -> Array:
	var tris = 0
	var tex = 0.0
	var ext = 0.0
	var seen_tex = {}
	for s in range(m.get_surface_count()):
		var arr = m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0:
			tris += arr[Mesh.ARRAY_INDEX].size() / 3
		elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
			tris += arr[Mesh.ARRAY_VERTEX].size() / 3
		var mat = m.surface_get_material(s)
		if mat is SpatialMaterial:
			for tp in [mat.albedo_texture, mat.emission_texture, mat.normal_texture, mat.roughness_texture, mat.metallic_texture]:
				if tp != null and not seen_tex.has(tp.get_instance_id()):
					seen_tex[tp.get_instance_id()] = true
					tex += float(tp.get_width()) * float(tp.get_height()) * 4.0 * 1.34
	var bb = m.get_aabb()
	ext = max(bb.size.x, max(bb.size.y, bb.size.z))
	return [tris, tex, ext]

static func _k(n: int) -> String:
	var s = str(n)
	var o = ""
	var c = 0
	for i in range(s.length() - 1, -1, -1):
		o = s[i] + o
		c += 1
		if c % 3 == 0 and i > 0:
			o = "," + o
	return o

# one line for the UI
static func summary(r: Dictionary) -> String:
	var st = r.get("stats", {})
	if not st.has("tris"):
		return ""
	return "%s triangles, %d MB of textures, %.1f MB file" % [_k(int(st["tris"])), int(st.get("tex_mb", 0)), st.get("file_mb", 0)]
