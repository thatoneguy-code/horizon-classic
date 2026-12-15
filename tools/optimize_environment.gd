extends SceneTree

# Optimises an editor-imported .glb for the Oculus Go and writes ONE packed .scn:
#   * removes degenerate far-away triangles (some Meta exports park junk at +-100000 units)
#   * merges duplicate textures (the same image stored once per mesh -> stored once)
#   * shrinks textures to a maximum size (default 512)
#   * makes every material unshaded + double sided
# usage: godot --path <project> -s tools/optimize_environment.gd -- res://bubbles.glb bubbles [max_tex] [far_limit]
# output: user://environments/<id>.scn (copy to /sdcard/OldUI-Go/environments/ on the headset)

var _tex_cache = {}   # hash -> ImageTexture
var _mat_cache = {}   # texture id -> material
var _stats = {"meshes": 0, "tris_in": 0, "tris_out": 0, "tex_in": 0, "tex_out": 0, "verts_cut": 0}

func _init():
	var a = []
	var seen = false
	for x in OS.get_cmdline_args():
		if seen:
			a.append(str(x))
		elif str(x) == "--":
			seen = true
	if a.size() < 2:
		print("usage: -s tools/optimize_environment.gd -- <res://model.glb> <id> [max_tex=512] [far_limit=1000]")
		quit(1)
		return
	var max_tex = int(a[2]) if a.size() > 2 else 512
	var far = float(a[3]) if a.size() > 3 else 1000.0
	var res = load(a[0])
	if res == null or not (res is PackedScene):
		print("ERROR: can't load ", a[0], " (open the project in the editor once so it imports)")
		quit(2)
		return
	var root = res.instance()
	_walk(root, root, max_tex, far)
	var packed = PackedScene.new()
	packed.pack(root)
	var d = Directory.new()
	d.make_dir_recursive("user://environments")
	var out = "user://environments/" + a[1].get_file().get_basename() + ".scn"
	var err = ResourceSaver.save(out, packed, ResourceSaver.FLAG_BUNDLE_RESOURCES | ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		print("ERROR: save failed ", err)
		quit(3)
		return
	var f = File.new()
	f.open(out, File.READ)
	print("OK ", ProjectSettings.globalize_path(out), " ", stepify(f.get_len() / 1048576.0, 0.01), " MB")
	f.close()
	print("STATS ", _stats, " unique textures: ", _tex_cache.size())
	quit(0)

func _walk(n, root, max_tex, far):
	for c in n.get_children():
		_walk(c, root, max_tex, far)
	if n is MeshInstance and n.mesh:
		_fix_mesh(n, max_tex, far)

func _tex_for(t, max_tex):
	var img = t.get_data()
	if img == null:
		return null
	_stats["tex_in"] += 1
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var key = str(img.get_width()) + "x" + str(img.get_height()) + ":" + img.get_data().hex_encode().md5_text()
	if _tex_cache.has(key):
		return _tex_cache[key]
	var im2 = Image.new()
	im2.copy_from(img)
	var m = max(im2.get_width(), im2.get_height())
	if m > max_tex:
		var s = float(max_tex) / m
		im2.resize(int(max(4, round(im2.get_width() * s))), int(max(4, round(im2.get_height() * s))), Image.INTERPOLATE_CUBIC)
	var nt = ImageTexture.new()
	nt.create_from_image(im2, Texture.FLAG_MIPMAPS | Texture.FLAG_FILTER)
	_tex_cache[key] = nt
	_stats["tex_out"] += 1
	return nt

func _mat_for(old, max_tex):
	var tex = null
	if old is SpatialMaterial and old.albedo_texture:
		tex = _tex_for(old.albedo_texture, max_tex)
	var col = old.albedo_color if old is SpatialMaterial else Color(1, 1, 1)
	var tr = old is SpatialMaterial and old.flags_transparent
	var cut = old is SpatialMaterial and old.params_use_alpha_scissor
	var key = str(tex.get_instance_id() if tex else 0) + str(col) + str(tr) + str(cut)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.params_cull_mode = SpatialMaterial.CULL_DISABLED
	m.albedo_color = col
	if tex:
		m.albedo_texture = tex
	if tr:
		# the model said "see-through" (glTF BLEND or MASK): keep it, soft stays soft, cut-outs stay cut-outs
		m.flags_transparent = true
		m.params_use_alpha_scissor = cut
		if cut:
			m.params_alpha_scissor_threshold = old.params_alpha_scissor_threshold
	_mat_cache[key] = m
	return m

func _fix_mesh(mi, max_tex, far):
	var old = mi.mesh
	var nm = ArrayMesh.new()
	for s in range(old.get_surface_count()):
		var arr = old.surface_get_arrays(s)
		var P = arr[Mesh.ARRAY_VERTEX]
		var I = arr[Mesh.ARRAY_INDEX]
		var keep = {}
		var remap = {}
		var nv = PoolVector3Array()
		var uv = PoolVector2Array()
		var has_uv = arr[Mesh.ARRAY_TEX_UV] != null and arr[Mesh.ARRAY_TEX_UV].size() == P.size()
		var UV = arr[Mesh.ARRAY_TEX_UV]
		var ni = PoolIntArray()
		var tris = I.size() / 3 if I != null and I.size() > 0 else P.size() / 3
		_stats["tris_in"] += tris
		for t in range(tris):
			var ids = []
			for k in range(3):
				ids.append(I[t * 3 + k] if I != null and I.size() > 0 else t * 3 + k)
			var bad = false
			for id in ids:
				if P[id].length() > far:
					bad = true
			if bad:
				continue
			for id in ids:
				if not remap.has(id):
					remap[id] = nv.size()
					nv.append(P[id])
					if has_uv:
						uv.append(UV[id])
				ni.append(remap[id])
		_stats["verts_cut"] += P.size() - nv.size()
		_stats["tris_out"] += ni.size() / 3
		var na = []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = nv
		if has_uv:
			na[Mesh.ARRAY_TEX_UV] = uv
		na[Mesh.ARRAY_INDEX] = ni
		nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		var om = mi.get_surface_material(s)
		if om == null:
			om = old.surface_get_material(s)
		nm.surface_set_material(nm.get_surface_count() - 1, _mat_for(om, max_tex) if om else _mat_for(SpatialMaterial.new(), max_tex))
	mi.mesh = nm
	for s in range(nm.get_surface_count()):
		mi.set_surface_material(s, null)
	_stats["meshes"] += 1
