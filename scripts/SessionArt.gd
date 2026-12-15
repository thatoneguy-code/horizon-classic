extends Reference

# Stage YZ.6b: pictures for the session menu card. The Go only gives an app a square icon (Meta's wide artwork comes from the store),
# so the card's backdrop is a soft blurred copy of the icon, and the icon itself sits on the right like the logo in Meta's card.

static func backdrop(tex) -> Texture:
	if tex == null:
		return null
	var img = tex.get_data()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(6, 6, Image.INTERPOLATE_BILINEAR)    # tiny, then stretched with filtering: a smooth blur
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	return t

# 1 x 64 strip, stretched over the card: clear at the top, dark at the bottom
static func ramp(top: float, bottom: float, from_at: float = 0.35) -> Texture:
	var img = Image.new()
	img.create(1, 64, false, Image.FORMAT_RGBA8)
	img.lock()
	for y in range(64):
		var k = clamp((float(y) / 63.0 - from_at) / (1.0 - from_at), 0.0, 1.0)
		img.set_pixel(0, y, Color(0, 0, 0, lerp(top, bottom, k * k * (3.0 - 2.0 * k))))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	return t
