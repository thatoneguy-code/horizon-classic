extends Reference

# Small shared helpers for the OldUI-Go panels (all built in code).
# Colours go through OTheme so every page follows Light/Dark when it is rebuilt.
const OTheme = preload("res://scripts/OTheme.gd")

static func font(font_name: String):
	return load("res://ui/fonts/" + font_name + ".tres")

static func flat(color: Color, radius: int = 14) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = OTheme.remap(color)
	sb.set_corner_radius_all(int(round(radius * OTheme.radius_mult())))
	return sb

static func style_button(btn: Button, normal: Color, hover: Color, pressed: Color, radius: int = 14):
	btn.flat = false
	btn.add_stylebox_override("normal", flat(normal, radius))
	btn.add_stylebox_override("hover", flat(hover, radius))
	btn.add_stylebox_override("pressed", flat(pressed, radius))
	btn.add_stylebox_override("focus", StyleBoxEmpty.new())   # pointer UI never keeps focus (see FocusPolicy)
	btn.add_stylebox_override("disabled", flat(normal, radius))

static func icon(path: String, size: int, tint: bool = true) -> TextureRect:
	var t = TextureRect.new()
	if tint:
		t.modulate = OTheme.c("icon")
	t.texture = load(path)
	t.expand = true
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.rect_min_size = Vector2(size, size)
	t.rect_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func label(text: String, font_name: String, color: Color) -> Label:
	var l = Label.new()
	l.text = text
	l.add_font_override("font", font(font_name))
	l.add_color_override("font_color", OTheme.remap(color))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# Quest-style settings tile: glyph top-left, bold title and grey subtitle at the bottom
static func tile(icon_path: String, title: String, subtitle: String, min_h: int) -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(0, min_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = ""
	style_button(b, card(), card_hover(), card_pressed(), 18)
	var ic = icon(icon_path, 38)
	ic.rect_position = Vector2(24, 22)
	b.add_child(ic)
	var t = label(title, "f_name", Color(1, 1, 1, 1))
	t.anchor_left = 0.0
	t.anchor_right = 1.0
	t.anchor_top = 1.0
	t.anchor_bottom = 1.0
	t.margin_left = 22
	t.margin_right = -14
	t.margin_top = -78
	t.margin_bottom = -44
	t.clip_text = true
	b.add_child(t)
	var s = label(subtitle, "f_small", Color(0.72, 0.74, 0.78, 1))
	s.name = "Subtitle"
	s.anchor_left = 0.0
	s.anchor_right = 1.0
	s.anchor_top = 1.0
	s.anchor_bottom = 1.0
	s.margin_left = 22
	s.margin_right = -14
	s.margin_top = -42
	s.margin_bottom = -12
	s.clip_text = true
	b.add_child(s)
	return b

static func pill(icon_path: String, text: String) -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(0, 76)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = text
	b.icon = load(icon_path)
	b.align = Button.ALIGN_CENTER
	b.clip_text = true
	style_button(b, card(), card_hover(), card_pressed(), 14)
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, OTheme.c("text"))
	return b

# ---------------- Quest-style settings rows ----------------
static func card() -> Color:
	return OTheme.c("card")

static func card_hover() -> Color:
	return OTheme.c("card_hover")

static func card_pressed() -> Color:
	return OTheme.c("card_pressed")

static func blue() -> Color:
	return OTheme.c("accent")

static func section(text: String) -> Label:
	var l = label(text, "f_label", Color(0.72, 0.74, 0.78, 1))
	l.rect_min_size = Vector2(0, 44)
	l.valign = Label.VALIGN_BOTTOM
	return l

# A full-width card row. With a subtitle it is taller; right-hand widgets are added with
# add_value / add_chevron / add_switch.
static func row(title: String, subtitle: String = "", clickable: bool = true) -> Button:
	# v47 settings rows are plain text on the window (no card behind them); a clickable row lights up under the pointer
	var b = Button.new()
	b.text = ""
	b.rect_min_size = Vector2(0, 88 if subtitle != "" else 68)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not clickable
	var clear = StyleBoxEmpty.new()
	if clickable:
		style_button(b, Color(0, 0, 0, 0), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 14)
		b.add_stylebox_override("normal", clear)
	else:
		b.add_stylebox_override("normal", clear)
		b.add_stylebox_override("disabled", clear)
	var t = label(title, "f_body", Color(1, 1, 1, 1))
	t.name = "Title"
	t.anchor_right = 1.0
	t.margin_left = 18
	t.margin_right = -190
	t.clip_text = true
	if subtitle != "":
		t.margin_top = 12
		t.margin_bottom = 46
		t.anchor_bottom = 0.0
		t.rect_size.y = 34
		var s = label(subtitle, "f_small", Color(0.72, 0.74, 0.78, 1))
		s.name = "Subtitle"
		s.anchor_right = 1.0
		s.margin_left = 18
		s.margin_right = -190
		s.margin_top = 47
		s.margin_bottom = 78
		s.clip_text = true
		b.add_child(s)
	else:
		t.anchor_bottom = 1.0
		t.valign = Label.VALIGN_CENTER
	b.add_child(t)
	return b

static func add_value(b: Button, text: String) -> Label:
	var v = label(text, "f_small", Color(0.82, 0.84, 0.88, 1))
	v.name = "Value"
	v.anchor_left = 1.0
	v.anchor_right = 1.0
	v.anchor_bottom = 1.0
	v.margin_left = -420
	v.margin_right = -62
	v.align = Label.ALIGN_RIGHT
	v.valign = Label.VALIGN_CENTER
	v.clip_text = true
	b.add_child(v)
	return v

static func add_chevron(b: Button):
	var c = icon("res://ui/icons/icon_back.png", 28)
	c.flip_h = true
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.margin_left = -52
	c.margin_right = -24
	c.margin_top = -14
	c.margin_bottom = 14
	b.add_child(c)

static func add_check(b: Button):
	var c = icon("res://ui/icons/icon_check.png", 28)
	c.name = "Check"
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.margin_left = -56
	c.margin_right = -28
	c.margin_top = -14
	c.margin_bottom = 14
	b.add_child(c)

static func add_switch(b: Button, on: bool) -> Panel:
	var track = Panel.new()
	track.name = "Switch"
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.anchor_left = 1.0
	track.anchor_right = 1.0
	track.anchor_top = 0.5
	track.anchor_bottom = 0.5
	track.margin_left = -98
	track.margin_right = -26
	track.margin_top = -19
	track.margin_bottom = 19
	var knob = Panel.new()
	knob.name = "Knob"
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ks = StyleBoxFlat.new()
	ks.bg_color = Color(1, 1, 1, 1)
	ks.set_corner_radius_all(14)
	knob.add_stylebox_override("panel", ks)
	knob.rect_size = Vector2(28, 28)
	track.add_child(knob)
	b.add_child(track)
	set_switch(track, on)
	return track

static func set_switch(track: Panel, on: bool):
	track.add_stylebox_override("panel", pill_box(blue() if on else OTheme.c("switch_off"), 19))
	var knob = track.get_node("Knob")
	knob.rect_position = Vector2(39 if on else 5, 5)

# Dialogs (uninstall, controller pairing, ...)
static func dialog_style() -> StyleBoxFlat:
	var sb = flat(OTheme.c("dialog_bg"), 24)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	return sb

static func dialog_button(b: Button, primary: bool = false, danger: bool = false):
	b.rect_min_size.y = max(b.rect_min_size.y, 58)
	b.add_font_override("font", font("f_label"))
	if danger:
		style_button(b, Color(0.82, 0.2, 0.24, 1), Color(0.92, 0.3, 0.33, 1), Color(0.65, 0.14, 0.18, 1), 14)
	elif primary:
		style_button(b, blue(), OTheme.c("accent_hover"), Color(0.03, 0.25, 0.68, 1), 14)
	else:
		style_button(b, OTheme.c("dialog_btn"), OTheme.c("dialog_btn_hover"), OTheme.c("dialog_btn_pressed"), 14)
	var fc = Color(1, 1, 1, 1) if (primary or danger) else OTheme.c("text")
	for c in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(c, fc)

static func rounded_material(radius: float = 0.24) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = load("res://ui/shaders/rounded.shader")
	m.set_shader_param("radius", radius)
	return m

static func thin_slider(min_v: float, max_v: float, step_v: float, value: float) -> HSlider:
	var sl = HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = value
	var track = pill_box(Color(0.42, 0.42, 0.42, 1), 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill = pill_box(blue(), 3)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	sl.add_stylebox_override("slider", track)
	sl.add_stylebox_override("grabber_area", fill)
	sl.add_stylebox_override("grabber_area_highlight", fill)
	sl.add_icon_override("grabber", load("res://ui/icons/knob.png"))
	sl.add_icon_override("grabber_highlight", load("res://ui/icons/knob.png"))
	return sl

# ---------------- v47 building blocks ----------------
# a fully round end (search fields, toggles): not affected by the corner setting, the shape is the point
static func pill_box(color: Color, half_height: int) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(half_height)
	sb.anti_aliasing = true
	return sb

# a plain rectangle in a theme role with the v47 corner (radius in old units, mapped by the corner setting)
static func box(role: String, radius: int = 14) -> StyleBoxFlat:
	return flat(OTheme.c(role), radius)

# selected / hovered list entry styles used by side navigation lists (Store, Settings, Files)
static func nav_button(text: String, selected: bool, icon_path: String = "", height: int = 56) -> Button:
	var b = Button.new()
	b.text = text
	b.align = Button.ALIGN_LEFT
	b.clip_text = true
	b.rect_min_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if icon_path != "":
		b.icon = load(icon_path)
		b.expand_icon = false
	var pad = 20
	var clear = StyleBoxEmpty.new()
	clear.content_margin_left = pad
	var nr = 22 if OTheme.UIStyle.is_v50() else 8   # v50 side lists use pills (V09 12 s, V08 Store)
	var hov = flat(OTheme.c("overlay_hover"), nr)
	hov.content_margin_left = pad
	var sel = flat(blue(), nr)
	sel.content_margin_left = pad
	b.add_stylebox_override("normal", sel if selected else clear)
	b.add_stylebox_override("hover", sel if selected else hov)
	b.add_stylebox_override("pressed", sel)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, OTheme.c("text"))
	b.add_constant_override("hseparation", 18)
	b.add_font_override("font", font("f_small"))
	return b

# rounded search field like the v47 Store and Settings ("Search Settings"): magnifier + grey placeholder
static func search_field(placeholder: String, height: int = 52) -> Button:
	var b = Button.new()
	b.text = ""
	b.rect_min_size = Vector2(0, height)
	b.add_stylebox_override("normal", pill_box(OTheme.c("field"), int(height / 2)))
	b.add_stylebox_override("hover", pill_box(OTheme.c("card_hover"), int(height / 2)))
	b.add_stylebox_override("pressed", pill_box(OTheme.c("card_pressed"), int(height / 2)))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var ic = icon("res://ui/icons/icon_search.png", int(height * 0.5))
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = int(height * 0.4)
	ic.margin_right = ic.margin_left + int(height * 0.5)
	ic.margin_top = -int(height * 0.25)
	ic.margin_bottom = int(height * 0.25)
	b.add_child(ic)
	var l = label(placeholder, "f_small", OTheme.c("text_dim"))
	l.name = "Placeholder"
	l.anchor_right = 1.0
	l.anchor_bottom = 1.0
	l.margin_left = int(height * 1.15)
	l.margin_right = -int(height * 0.4)
	l.valign = Label.VALIGN_CENTER
	l.clip_text = true
	b.add_child(l)
	return b

# small grey rounded rectangle with text (Store price chips, "No Updates Available")
static func chip(text: String, font_name: String = "f_tiny", role: String = "field") -> Label:
	var l = label(text, font_name, OTheme.c("text"))
	l.align = Label.ALIGN_CENTER
	l.valign = Label.VALIGN_CENTER
	var sb = flat(OTheme.c(role), 12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	l.add_stylebox_override("normal", sb)
	return l

# thin light scroll bar like the v47 panels (no track, small rounded thumb)
static func style_scroll(sc: ScrollContainer):
	var vb = sc.get_v_scrollbar()
	if vb == null:
		return
	var thumb = pill_box(OTheme.c("scrollbar"), 3)
	thumb.content_margin_left = 3
	thumb.content_margin_right = 3
	var hl = pill_box(Color(1, 1, 1, 1), 3)
	hl.content_margin_left = 3
	hl.content_margin_right = 3
	var tr = StyleBoxEmpty.new()
	tr.content_margin_left = 3
	tr.content_margin_right = 3
	vb.add_stylebox_override("scroll", tr)
	vb.add_stylebox_override("grabber", thumb)
	vb.add_stylebox_override("grabber_highlight", hl)
	vb.add_stylebox_override("grabber_pressed", hl)
	vb.rect_min_size.x = 8
