extends Reference

# Horizon Classic: meshes for the 3D Go controller, built in code (Godot 3 has no torus or rounded box). The body is lofted from
# rounded cross-sections: wide at the touchpad end, narrowing to the grip, with soft ends, like the white Oculus Go remote.
# Light is baked into vertex colours so the shapes look solid with unshaded materials (no scene light needed on the Go).

const LEN = 0.118          # tip (laser origin, z = 0) to the strap end
const RINGS = 26
const SIDES = 22
const SQUARE = 3.2         # 2 = ellipse, higher = squarer cross-section
const SUN = Vector3(-0.35, 0.85, -0.4)

static func _ss(a: float, b: float, x: float) -> float:
	var t = clamp((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func width(t: float) -> float:
	return 0.041 - 0.014 * _ss(0.18, 1.0, t)

static func thick(t: float) -> float:
	return 0.020 + 0.007 * sin(PI * clamp(t * 1.05, 0.0, 1.0)) - 0.003 * _ss(0.7, 1.0, t)

static func center_y(t: float) -> float:
	return -0.010 * t * t

# how much the end caps close the section (1 = full size)
static func cap(t: float) -> float:
	var a = 0.11
	var b = 0.09
	if t < a:
		return max(0.12, sqrt(max(0.0, 1.0 - pow((a - t) / a, 2.0))))
	if t > 1.0 - b:
		return max(0.12, sqrt(max(0.0, 1.0 - pow((t - (1.0 - b)) / b, 2.0))))
	return 1.0

static func top_y(t: float) -> float:
	return center_y(t) + thick(t) * 0.5

static func _sp(c: float, e: float) -> float:
	return sign(c) * pow(abs(c), e)

static func body(col: Color) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sun = SUN.normalized()
	var rows = []
	for i in range(RINGS + 1):
		var t = float(i) / RINGS
		var k = cap(t)
		var hw = width(t) * 0.5 * k
		var hh = thick(t) * 0.5 * k
		var cy = center_y(t)
		var row = []
		for j in range(SIDES):
			var th = TAU * float(j) / SIDES
			var c = cos(th)
			var s = sin(th)
			var p = Vector3(hw * _sp(c, 2.0 / SQUARE), cy + hh * _sp(s, 2.0 / SQUARE), LEN * t)
			var n = Vector3(c / max(hw, 0.004), s / max(hh, 0.004), 0.0)
			var dz = 0.0
			if t < 0.11:
				dz = -(1.0 - k)
			elif t > 0.91:
				dz = (1.0 - k)
			n = (n.normalized() + Vector3(0, 0, dz * 1.4)).normalized()
			var sh = 0.58 + 0.42 * max(0.0, n.dot(sun))
			row.append([p, Color(col.r * sh, col.g * sh, col.b * sh, 1.0)])
		rows.append(row)
	for i in range(RINGS):
		for j in range(SIDES):
			var j2 = (j + 1) % SIDES
			var a = rows[i][j]
			var b = rows[i][j2]
			var c2 = rows[i + 1][j2]
			var d = rows[i + 1][j]
			for q in [a, b, c2, a, c2, d]:
				st.add_color(q[1])
				st.add_vertex(q[0])
	return st.commit()

# a flat ring (annulus) standing in the Y/Z plane or lying flat; used for the strap loop
static func torus(radius: float, tube: float, col: Color, major: int = 18, minor: int = 6) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sun = SUN.normalized()
	var g = []
	for i in range(major):
		var a = TAU * float(i) / major
		var row = []
		for j in range(minor):
			var b = TAU * float(j) / minor
			var ctr = Vector3(cos(a) * radius, sin(a) * radius, 0)
			var n = Vector3(cos(a) * cos(b), sin(a) * cos(b), sin(b))
			var sh = 0.6 + 0.4 * max(0.0, n.dot(sun))
			row.append([ctr + n * tube, Color(col.r * sh, col.g * sh, col.b * sh, 1.0)])
		g.append(row)
	for i in range(major):
		var i2 = (i + 1) % major
		for j in range(minor):
			var j2 = (j + 1) % minor
			for q in [g[i][j], g[i2][j], g[i2][j2], g[i][j], g[i2][j2], g[i][j2]]:
				st.add_color(q[1])
				st.add_vertex(q[0])
	return st.commit()
