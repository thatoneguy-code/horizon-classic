extends Control

# Stage Z.4: small line icons for the on-screen keyboard keys, drawn with code so they do not depend on any font having the
# symbol: backspace, enter arrow, shift (outline or filled), globe, gear, hide-keyboard, smiley, microphone.

var kind = ""
var color = Color(0.92, 0.95, 0.96, 1)
var filled = false

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_kind(k: String, c: Color = Color(0.92, 0.95, 0.96, 1), f: bool = false):
	kind = k
	color = c
	filled = f
	update()

func _draw():
	var s = min(rect_size.x, rect_size.y) * 0.34
	var c = rect_size * 0.5
	var w = max(2.0, s * 0.13)
	match kind:
		"enter":
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), color, w, true)
			draw_line(c + Vector2(s * 0.2, -s * 0.75), c + Vector2(s, 0), color, w, true)
			draw_line(c + Vector2(s * 0.2, s * 0.75), c + Vector2(s, 0), color, w, true)
		"back":
			var pts = PoolVector2Array([c + Vector2(-s * 1.05, 0), c + Vector2(-s * 0.4, -s * 0.8), c + Vector2(s * 1.05, -s * 0.8), c + Vector2(s * 1.05, s * 0.8), c + Vector2(-s * 0.4, s * 0.8), c + Vector2(-s * 1.05, 0)])
			draw_polyline(pts, color, w, true)
			draw_line(c + Vector2(-s * 0.1, -s * 0.38), c + Vector2(s * 0.62, s * 0.38), color, w, true)
			draw_line(c + Vector2(-s * 0.1, s * 0.38), c + Vector2(s * 0.62, -s * 0.38), color, w, true)
		"shift":
			var p = PoolVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.95, s * 0.1), c + Vector2(s * 0.42, s * 0.1), c + Vector2(s * 0.42, s * 0.9), c + Vector2(-s * 0.42, s * 0.9), c + Vector2(-s * 0.42, s * 0.1), c + Vector2(-s * 0.95, s * 0.1)])
			if filled:
				draw_colored_polygon(p, color)
			else:
				p.append(p[0])
				draw_polyline(p, color, w, true)
		"globe":
			draw_arc(c, s, 0, TAU, 40, color, w, true)
			draw_line(c + Vector2(-s, 0), c + Vector2(s, 0), color, w * 0.8, true)
			draw_arc(c, s, 0, TAU, 4, color, 0.1)
			var e = PoolVector2Array()
			for i in range(0, 25):
				var a = TAU * i / 24.0
				e.append(c + Vector2(cos(a) * s * 0.45, sin(a) * s))
			draw_polyline(e, color, w * 0.8, true)
		"gear":
			draw_arc(c, s * 0.55, 0, TAU, 28, color, w, true)
			for i in range(8):
				var a = TAU * i / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.78, c + Vector2(cos(a), sin(a)) * s * 1.05, color, w * 1.7, true)
			draw_arc(c, s * 0.8, 0, TAU, 32, color, w * 0.8, true)
		"hide":
			draw_rect(Rect2(c + Vector2(-s * 1.15, -s * 0.8), Vector2(s * 2.3, s * 1.2)), color, false, w)
			for i in range(5):
				draw_circle(c + Vector2(-s * 0.8 + i * s * 0.4, -s * 0.5), w * 0.5, color)
			draw_line(c + Vector2(-s * 0.35, s * 0.72), c + Vector2(0, s * 1.0), color, w, true)
			draw_line(c + Vector2(s * 0.35, s * 0.72), c + Vector2(0, s * 1.0), color, w, true)
		"smile":
			draw_arc(c, s, 0, TAU, 36, color, w, true)
			draw_circle(c + Vector2(-s * 0.36, -s * 0.25), w * 0.75, color)
			draw_circle(c + Vector2(s * 0.36, -s * 0.25), w * 0.75, color)
			draw_arc(c + Vector2(0, s * 0.05), s * 0.55, 0.25, PI - 0.25, 16, color, w, true)
		"next":
			draw_line(c + Vector2(-s * 0.35, -s * 0.7), c + Vector2(s * 0.35, 0), color, w, true)
			draw_line(c + Vector2(-s * 0.35, s * 0.7), c + Vector2(s * 0.35, 0), color, w, true)
		"prev":
			draw_line(c + Vector2(s * 0.35, -s * 0.7), c + Vector2(-s * 0.35, 0), color, w, true)
			draw_line(c + Vector2(s * 0.35, s * 0.7), c + Vector2(-s * 0.35, 0), color, w, true)
		"mic":
			var r = s * 0.38
			var top = c + Vector2(0, -s * 0.62)
			var bot = c + Vector2(0, s * 0.12)
			if filled:
				draw_circle(top, r, color)
				draw_circle(bot, r, color)
				draw_rect(Rect2(top.x - r, top.y, r * 2, bot.y - top.y), color)
			else:
				draw_arc(top, r, PI, TAU, 14, color, w, true)
				draw_arc(bot, r, 0, PI, 14, color, w, true)
				draw_line(top + Vector2(-r, 0), bot + Vector2(-r, 0), color, w, true)
				draw_line(top + Vector2(r, 0), bot + Vector2(r, 0), color, w, true)
			draw_arc(c + Vector2(0, -s * 0.05), s * 0.78, 0.15, PI - 0.15, 20, color, w, true)
			draw_line(c + Vector2(0, s * 0.73), c + Vector2(0, s * 1.0), color, w, true)
			draw_line(c + Vector2(-s * 0.35, s * 1.0), c + Vector2(s * 0.35, s * 1.0), color, w, true)
