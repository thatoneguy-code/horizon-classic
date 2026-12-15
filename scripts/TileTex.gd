extends Reference
# Gradient tile textures re-masked to the chosen Corner roundness.
# The PNGs have a baked ~18px corner. We first fill the transparent corners
# by edge extension, then cut a new anti-aliased rounded rectangle.

const OTheme = preload("res://scripts/OTheme.gd")
const BASE_R = 18.0
const FILL = 22
var cache = {}

func radius_px() -> float:
	return BASE_R * OTheme.radius_mult()

func margin_px() -> int:
	return int(max(22.0, ceil(radius_px()) + 3.0))

func get_tex(path: String) -> Texture:
	var key = path + "@" + str(OTheme.radius_index())
	if cache.has(key):
		return cache[key]
	var base = load(path)
	if base == null:
		return null
	if abs(OTheme.radius_mult() - 1.0) < 0.01:
		cache[key] = base
		return base
	var img = base.get_data()
	if img == null:
		cache[key] = base
		return base
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w = img.get_width()
	var h = img.get_height()
	var r = radius_px()
	img.lock()
	_fill_corner(img, 0, 0, 1, 1, w, h)
	_fill_corner(img, w - 1, 0, -1, 1, w, h)
	_fill_corner(img, 0, h - 1, 1, -1, w, h)
	_fill_corner(img, w - 1, h - 1, -1, -1, w, h)
	var span = int(max(FILL, ceil(r) + 2))
	for y in range(h):
		for x in range(w):
			if x >= span and x < w - span and y >= span and y < h - span:
				continue
			var a = _coverage(x + 0.5, y + 0.5, w, h, r)
			var c = img.get_pixel(x, y)
			c.a = a
			img.set_pixel(x, y, c)
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	cache[key] = t
	return t

# Replace the transparent / semi-transparent baked corner pixels with the colour
# of the nearest solid pixel along the edge, so a smaller radius shows tile colour.
func _fill_corner(img: Image, cx: int, cy: int, sx: int, sy: int, w: int, h: int):
	for j in range(FILL):
		for i in range(FILL):
			var px = cx + sx * i
			var py = cy + sy * j
			if img.get_pixel(px, py).a >= 0.999:
				continue
			var qx = cx + sx * FILL
			var qy = cy + sy * FILL
			var c = img.get_pixel(qx, qy)
			c.a = 1.0
			img.set_pixel(px, py, c)

func _coverage(px: float, py: float, w: int, h: int, r: float) -> float:
	var cx = clamp(px, r, w - r)
	var cy = clamp(py, r, h - r)
	var d = Vector2(px - cx, py - cy).length()
	return clamp(r - d + 0.5, 0.0, 1.0)
