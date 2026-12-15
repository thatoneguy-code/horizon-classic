extends Reference
# Horizon OS 2.10 beta: shared look of the Navigator pieces (dark glass cards, round buttons, text).

const GlyphS = preload("res://scripts/HzGlyph.gd")
const CARD = Color(0.115, 0.12, 0.135, 0.97)
const BAR = Color(0.07, 0.075, 0.09, 0.92)
const HOVER = Color(1, 1, 1, 0.16)
const PRESS = Color(1, 1, 1, 0.3)
const BLUE = Color(0.2, 0.45, 1.0, 1)

static func font(n: String):
	return load("res://ui/fonts/" + n + ".tres")

static func box(c: Color, r: int, border: float = 0.0, bc: Color = Color(1, 1, 1, 0.1)) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	if border > 0.0:
		s.set_border_width_all(int(border))
		s.border_color = bc
	return s

static func label(t: String, f: String = "f_body", c: Color = Color(1, 1, 1, 1), align: int = Label.ALIGN_LEFT) -> Label:
	var l = Label.new()
	l.text = t
	l.add_font_override("font", font(f))
	l.add_color_override("font_color", c)
	l.align = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# a flat round/rounded button with hover + press look; returns the Button (add children to it for the icon)
static func button(pos: Vector2, size: Vector2, r: int = -1, fill: Color = Color(0, 0, 0, 0)) -> Button:
	var b = Button.new()
	b.rect_position = pos
	b.rect_size = size
	b.focus_mode = Control.FOCUS_NONE
	var rr = int(min(size.x, size.y) * 0.5) if r < 0 else r
	b.add_stylebox_override("normal", box(fill, rr))
	b.add_stylebox_override("hover", box(HOVER if fill.a < 0.05 else fill.lightened(0.15), rr))
	b.add_stylebox_override("pressed", box(PRESS if fill.a < 0.05 else fill.lightened(0.3), rr))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("disabled", box(fill, rr))
	return b

static func glyph(parent: Control, kind: String, px: float, c: Color = Color(1, 1, 1, 1), t: float = 3.0, center: bool = true):
	var g = GlyphS.new()
	g.setup(kind, c, t, px)
	if center:
		g.rect_position = (parent.rect_size - Vector2(px, px)) * 0.5
	parent.add_child(g)
	return g

static func icon(parent: Control, path: String, px: float, tint: Color = Color(1, 1, 1, 1)):
	var t = TextureRect.new()
	t.texture = load(path)
	t.expand = true
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = tint
	t.rect_size = Vector2(px, px)
	t.rect_position = (parent.rect_size - Vector2(px, px)) * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

# round X button used by every card
static func close_button(pos: Vector2, d: float = 64.0) -> Button:
	var b = button(pos, Vector2(d, d), -1, Color(0.22, 0.23, 0.26, 0.95))
	glyph(b, "x", d * 0.6, Color(1, 1, 1, 1), 3.5)
	return b

static func panel(pos: Vector2, size: Vector2, r: int = 34, c: Color = CARD) -> Panel:
	var p = Panel.new()
	p.rect_position = pos
	p.rect_size = size
	p.add_stylebox_override("panel", box(c, r))
	return p

# a thick pill slider with a blue fill and an icon at the start; returns the HSlider
static func slider(pos: Vector2, size: Vector2, lo: float, hi: float, val: float) -> HSlider:
	var s = HSlider.new()
	s.rect_position = pos
	s.rect_size = size
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value = val
	s.focus_mode = Control.FOCUS_NONE
	var r = int(size.y * 0.5)
	var track = box(Color(0.22, 0.23, 0.26, 0.95), r)
	track.content_margin_top = size.y * 0.5
	track.content_margin_bottom = size.y * 0.5
	var fill = box(BLUE, r)
	fill.content_margin_top = size.y * 0.5
	fill.content_margin_bottom = size.y * 0.5
	s.add_stylebox_override("slider", track)
	s.add_stylebox_override("grabber_area", fill)
	s.add_stylebox_override("grabber_area_highlight", fill)
	var kd = int(size.y * 0.8)
	var im = Image.new()
	im.create(kd, kd, false, Image.FORMAT_RGBA8)
	im.lock()
	for yy in range(kd):
		for xx in range(kd):
			var dd = Vector2(xx + 0.5, yy + 0.5).distance_to(Vector2(kd * 0.5, kd * 0.5))
			im.set_pixel(xx, yy, Color(1, 1, 1, clamp(kd * 0.5 - dd, 0.0, 1.0)))
	im.unlock()
	var kt = ImageTexture.new()
	kt.create_from_image(im)
	for g in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_icon_override(g, kt)
	return s
