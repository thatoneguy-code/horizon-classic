extends Reference
# Stage YZ.7: parts of a bundled environment that don't belong in it. Applied when the model is loaded (the scene files stay as converted).
# id -> node names (as listed by tools/env_nodes.gd). Names are matched exactly, anywhere in the model.
const REMOVE = {
	# space-station: the floating astronaut outside the window, and the lamp-with-an-arm that stood on the spawn point
	"space-station": ["FatSpaceLowpoly", "BAKE_0002_a002 2", "BAKE_0002_a002"],
}

# id -> pieces of a node name: every mesh whose name contains one of them is removed (the exporter numbers duplicates, "x 2", "x 3")
const REMOVE_SUB = {
	# cascadia: the flat foreground / fog / tram-line cards that sit hundreds of metres out (made to be blended by Meta's own renderer);
	# here they showed up as stray shapes around the room
	"cascadia": ["LtFg_01", "RtFg_01", "rtMid_01", "fog_a_01", "tram_rail", "tram_a_tunnel"],
}

static func apply(node, id: String) -> int:
	if OS.get_environment("OLDUI_NO_STRIP") != "":   # the variable is for A/B screenshots on the PC rig
		return 0
	var subs = []
	if REMOVE_SUB.has(id):
		subs = REMOVE_SUB[id].duplicate()
	if OS.get_environment("OLDUI_STRIP_SUB") != "":   # rig experiments: comma separated name pieces
		subs += Array(OS.get_environment("OLDUI_STRIP_SUB").split(","))
	var n = _strip_sub(node, subs) if subs.size() > 0 else 0
	if not REMOVE.has(id):
		return n
	for nm in REMOVE[id]:
		var hit = _find(node, nm)
		if hit != null:
			hit.get_parent().remove_child(hit)
			hit.queue_free()
			n += 1
	return n

static func _strip_sub(node, subs: Array) -> int:
	var hits = []
	var stack = [node]
	while stack.size() > 0:
		var x = stack.pop_back()
		for c in x.get_children():
			stack.append(c)
		if x is MeshInstance:
			for sb in subs:
				if str(sb) != "" and str(sb) in str(x.name):
					hits.append(x)
					break
	for h in hits:
		if h.get_parent() != null:
			h.get_parent().remove_child(h)
		h.queue_free()
	return hits.size()

static func _find(node, nm: String):
	for c in node.get_children():
		if str(c.name) == nm:
			return c
		var r = _find(c, nm)
		if r != null:
			return r
	return null

# debugging aid for the PC rig: every mesh whose world box comes within r metres of point p
static func near_report(node, p: Vector3, r: float) -> String:
	var out = ""
	var stack = [node]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance and n.mesh:
			var bb = n.global_transform.xform(n.mesh.get_aabb().position)
			var a = n.get_aabb()
			var wa = n.global_transform.xform(a.position)
			var wb = n.global_transform.xform(a.position + a.size)
			var box = AABB(wa, Vector3.ZERO).expand(wb)
			if box.grow(r).has_point(p):
				out += str(n.name) + " box=" + str(box.position.snapped(Vector3(0.01, 0.01, 0.01))) + "+" + str(box.size.snapped(Vector3(0.01, 0.01, 0.01))) + " vis=" + str(n.visible) + "\n"
		for c in n.get_children():
			stack.append(c)
	return out

# debugging aid for the PC rig: world box and material of every mesh whose name or material name contains `sub`
static func named_report(node, sub: String) -> String:
	var out = ""
	var stack = [node]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance and n.mesh:
			var m = n.mesh.surface_get_material(0)
			var mn = ""
			var info = ""
			if m is SpatialMaterial:
				mn = str(m.resource_name)
				info = "tex=" + (str(m.albedo_texture.get_size()) if m.albedo_texture else "NONE") + " transp=" + str(m.flags_transparent) + " cull=" + str(m.params_cull_mode) + " blend=" + str(m.params_blend_mode) + " scissor=" + str(m.params_use_alpha_scissor) + " unshaded=" + str(m.flags_unshaded) + " col=" + str(m.albedo_color)
			if sub in str(n.name) or sub in mn:
				var a = n.get_aabb()
				var wa = n.global_transform.xform(a.position)
				var wb = n.global_transform.xform(a.position + a.size)
				var box = AABB(wa, Vector3.ZERO).expand(wb)
				out += str(n.name).right(max(0, str(n.name).length() - 30)) + " vis=" + str(n.visible) + " box=" + str(box.position.snapped(Vector3(1, 1, 1))) + "+" + str(box.size.snapped(Vector3(1, 1, 1))) + " " + info + "\n"
		for c in n.get_children():
			stack.append(c)
	return out
