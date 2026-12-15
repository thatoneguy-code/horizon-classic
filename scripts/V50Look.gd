extends Reference

# Stage Z: shared v50 pieces. Colours sampled from the user's Quest 1 v50 screenshots (approximate).
# Window body: a dark navy -> teal gradient (≈#242c43 at the left to ≈#1a2e37 at the right, S01 / S02),
# rounded top corners (the window bar is glued under the body, as in v47).

const OTheme = preload("res://scripts/OTheme.gd")
const CACHE = {}
const LEFT = Color(0.135, 0.165, 0.245, 0.99)
const RIGHT = Color(0.095, 0.18, 0.21, 0.99)

static func _grad_tex(radius: int, round_bottom: bool) -> ImageTexture:
	var key = "g%d%s" % [radius, "b" if round_bottom else ""]
	if CACHE.has(key):
		return CACHE[key]
	var n = 128
	var img = Image.new()
	img.create(n, n, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(n):
		for x in range(n):
			var t = clamp((float(x) * 0.8 + float(n - y) * 0.2) / float(n), 0.0, 1.0)
			var col = LEFT.linear_interpolate(RIGHT, t)
			var a = 1.0
			var cy = -1
			if y < radius:
				cy = radius
			elif round_bottom and y >= n - radius:
				cy = n - radius - 1
			if cy >= 0:
				var cx = -1
				if x < radius:
					cx = radius
				elif x >= n - radius:
					cx = n - radius - 1
				if cx >= 0:
					var d = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(cx + 0.5, cy + 0.5))
					a = clamp(radius - d + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	CACHE[key] = tex
	return tex

# window body (no rounding at the bottom: the window bar continues it)
static func window_style(radius: int = 26, round_bottom: bool = false) -> StyleBoxTexture:
	var sb = StyleBoxTexture.new()
	sb.texture = _grad_tex(radius, round_bottom)
	for side in ["left", "right", "top", "bottom"]:
		sb.set("margin_" + side, radius + 2)
		sb.set("content_margin_" + side, 0)
	return sb

# rounded card used by v50 lists, tiles and popups
static func card(col: Color, radius: int = 16) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	return sb
