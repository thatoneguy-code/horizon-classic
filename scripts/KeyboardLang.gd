extends Reference

# Stage Z.4: the language picker of the on-screen keyboard (3 columns like the Quest, a blue Done). Languages that need an input
# method and a CJK font (Korean, the two Japanese ones) are listed but greyed out until those exist.

const LayoutsS = preload("res://scripts/KeyboardLayouts.gd")

var host = null
var root = null

func setup(h, r):
	host = h
	root = r

func build_page():
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	# Quest order: columns run top to bottom
	var order = ["en", "it", "nl", "ko", "es", "fr", "tr", "ja_kana", "de", "pt", "ru", "ja_romaji"]
	var bw = 318.0
	var bh = 66.0
	for i in range(order.size()):
		var id = order[i]
		var col = i / 4
		var row = i % 4
		var on = id == host.layout
		var ok = LayoutsS.usable(id)
		var b = Button.new()
		b.rect_position = Vector2(46 + col * (bw + 12), 36 + row * (bh + 12))
		b.rect_size = Vector2(bw, bh)
		b.focus_mode = Control.FOCUS_NONE
		b.text = LayoutsS.name_of(id) + ("" if ok else "  (later)")
		b.align = Button.ALIGN_LEFT
		b.add_font_override("font", host.ui.font())
		var c = Color(0.55, 0.60, 0.63, 0.98) if on else Color(0.20, 0.29, 0.32, 0.96)
		b.add_color_override("font_color", Color(0.93, 0.96, 0.97, 1) if ok else Color(0.55, 0.62, 0.64, 1))
		b.add_color_override("font_color_hover", Color(1, 1, 1, 1))
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var s = StyleBoxFlat.new()
			s.bg_color = c if st != "pressed" else c.lightened(0.25)
			if st == "hover" and ok:
				s.bg_color = c.lightened(0.1)
			s.content_margin_left = 22
			s.set_corner_radius_all(14)
			b.add_stylebox_override(st, s)
		b.disabled = not ok
		root.add_child(b)
		if ok:
			b.connect("pressed", host, "set_layout", [id])
	var d = Button.new()
	d.rect_position = Vector2(46 + 2 * (bw + 12), 36 + 4 * (bh + 12) + 4)
	d.rect_size = Vector2(bw, bh)
	d.text = "Done"
	d.focus_mode = Control.FOCUS_NONE
	d.add_font_override("font", host.ui.font())
	for st in ["normal", "hover", "pressed", "focus"]:
		var s = StyleBoxFlat.new()
		s.bg_color = Color(0.0, 0.40, 0.95, 1) if st != "pressed" else Color(0.2, 0.55, 1, 1)
		s.set_corner_radius_all(14)
		d.add_stylebox_override(st, s)
	d.connect("pressed", host, "set_page", ["letters"])
	root.add_child(d)
