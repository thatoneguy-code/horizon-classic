extends Control
# Horizon OS 2.10 beta: small line glyphs drawn in code (search, list, X, sliders, check, chevrons, dots), so the Navigator
# needs no new picture files and stays sharp at any size.

var kind = "x"
var col = Color(1, 1, 1, 1)
var thick = 3.0

func setup(k: String, c: Color = Color(1, 1, 1, 1), t: float = 3.0, px: float = 40.0):
	kind = k
	col = c
	thick = t
	rect_min_size = Vector2(px, px)
	rect_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	update()

func _draw():
	var s = min(rect_size.x, rect_size.y)
	var o = (rect_size - Vector2(s, s)) * 0.5
	match kind:
		"x":
			draw_line(o + Vector2(s * 0.28, s * 0.28), o + Vector2(s * 0.72, s * 0.72), col, thick, true)
			draw_line(o + Vector2(s * 0.72, s * 0.28), o + Vector2(s * 0.28, s * 0.72), col, thick, true)
		"search":
			draw_arc(o + Vector2(s * 0.45, s * 0.45), s * 0.22, 0, TAU, 28, col, thick, true)
			draw_line(o + Vector2(s * 0.62, s * 0.62), o + Vector2(s * 0.76, s * 0.76), col, thick, true)
		"list":
			for i in range(3):
				var y = s * (0.34 + 0.16 * i)
				draw_line(o + Vector2(s * 0.28, y), o + Vector2(s * 0.72, y), col, thick, true)
		"sliders":
			for i in range(3):
				var y = s * (0.3 + 0.2 * i)
				var kx = s * [0.62, 0.38, 0.55][i]
				draw_line(o + Vector2(s * 0.22, y), o + Vector2(s * 0.78, y), col, thick * 0.8, true)
				draw_circle(o + Vector2(kx, y), s * 0.07, col)
		"check":
			draw_line(o + Vector2(s * 0.26, s * 0.52), o + Vector2(s * 0.43, s * 0.68), col, thick, true)
			draw_line(o + Vector2(s * 0.43, s * 0.68), o + Vector2(s * 0.74, s * 0.32), col, thick, true)
		"chev_up":
			draw_line(o + Vector2(s * 0.3, s * 0.6), o + Vector2(s * 0.5, s * 0.4), col, thick, true)
			draw_line(o + Vector2(s * 0.5, s * 0.4), o + Vector2(s * 0.7, s * 0.6), col, thick, true)
		"chev_down":
			draw_line(o + Vector2(s * 0.3, s * 0.4), o + Vector2(s * 0.5, s * 0.6), col, thick, true)
			draw_line(o + Vector2(s * 0.5, s * 0.6), o + Vector2(s * 0.7, s * 0.4), col, thick, true)
		"chev_right":
			draw_line(o + Vector2(s * 0.4, s * 0.3), o + Vector2(s * 0.6, s * 0.5), col, thick, true)
			draw_line(o + Vector2(s * 0.6, s * 0.5), o + Vector2(s * 0.4, s * 0.7), col, thick, true)
		"dots":
			for i in range(3):
				draw_circle(o + Vector2(s * 0.5, s * (0.3 + 0.2 * i)), s * 0.05, col)
		"dots_h":
			for i in range(3):
				draw_circle(o + Vector2(s * (0.3 + 0.2 * i), s * 0.5), s * 0.05, col)
		"mic":
			draw_rect(Rect2(o + Vector2(s * 0.42, s * 0.2), Vector2(s * 0.16, s * 0.34)), col, false, thick * 0.8, true)
			draw_arc(o + Vector2(s * 0.5, s * 0.5), s * 0.18, 0, PI, 16, col, thick * 0.8, true)
			draw_line(o + Vector2(s * 0.5, s * 0.68), o + Vector2(s * 0.5, s * 0.78), col, thick * 0.8, true)
		"pen":
			draw_line(o + Vector2(s * 0.3, s * 0.7), o + Vector2(s * 0.68, s * 0.32), col, thick * 1.6, true)
			draw_line(o + Vector2(s * 0.26, s * 0.74), o + Vector2(s * 0.34, s * 0.74), col, thick * 0.8, true)
		"grid":
			for ix in range(3):
				for iy in range(3):
					draw_rect(Rect2(o + Vector2(s * (0.26 + 0.18 * ix), s * (0.26 + 0.18 * iy)), Vector2(s * 0.12, s * 0.12)), col)

