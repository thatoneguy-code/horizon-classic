extends Reference

# Horizon Classic: the Browser's "New Tab" page, laid out like Meta's: "Popular" (a row of site shortcuts) and "From the web"
# (cards). The shortcuts are plain coloured tiles with the site's initial, not the sites' logos. Every tile opens the site in the
# normal way (the same path as typing the address). Nothing is loaded from the internet to draw this page.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")

# name, address, initial, colour
const POPULAR = [
	["Google", "google.com", "G", Color(0.26, 0.52, 0.96)],
	["YouTube", "m.youtube.com", "Y", Color(0.86, 0.16, 0.16)],
	["Wikipedia", "wikipedia.org", "W", Color(0.45, 0.45, 0.5)],
	["DuckDuckGo", "duckduckgo.com", "D", Color(0.87, 0.35, 0.15)],
	["Reddit", "reddit.com", "R", Color(0.95, 0.4, 0.1)],
	["Twitch", "twitch.tv", "T", Color(0.57, 0.27, 0.95)],
	["Hacker News", "news.ycombinator.com", "H", Color(0.9, 0.45, 0.1)],
	["NPR", "text.npr.org", "N", Color(0.15, 0.4, 0.75)],
	["Weather", "weather.gov", "W", Color(0.15, 0.6, 0.8)],
	["Archive", "archive.org", "A", Color(0.3, 0.3, 0.38)],
]
# title, address, one line, big mark, two gradient colours
const CARDS = [
	["WebXR Samples", "immersive-web.github.io/webxr-samples", "Immersive web demos", "XR", Color(0.1, 0.12, 0.3), Color(0.5, 0.2, 0.7)],
	["A-Frame", "aframe.io", "VR scenes from HTML", "A", Color(0.7, 0.2, 0.3), Color(0.95, 0.6, 0.3)],
	["three.js examples", "threejs.org/examples", "3D in the browser", "3D", Color(0.1, 0.4, 0.45), Color(0.3, 0.75, 0.6)],
	["Internet Archive", "archive.org", "Books, music, movies", "IA", Color(0.2, 0.2, 0.28), Color(0.45, 0.5, 0.7)],
]

const TILE = 92
const CARD_W = 292
const CARD_H = 176

var root = null

func build(win, area: Rect2):
	root = Control.new()
	root.name = "HomePage"
	root.rect_position = area.position
	root.rect_size = area.size
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	win.ui.add_child(root)
	var x0 = 24
	root.add_child(_title("Popular", x0, 6))
	var n = POPULAR.size()
	var gap = (area.size.x - x0 * 2 - TILE * 0.0) / n
	for i in range(n):
		var p = POPULAR[i]
		var cx = x0 + gap * i
		root.add_child(_tile(win, p, Vector2(cx, 56), gap))
	root.add_child(_title("From the web", x0, 236))
	for i in range(CARDS.size()):
		root.add_child(_card(win, CARDS[i], Vector2(x0 + i * (CARD_W + 22), 290)))
	return root

func _title(text: String, x: float, y: float) -> Label:
	var l = UIKit.label(text, "f_title", OTheme.c("text"))
	l.rect_position = Vector2(x, y)
	l.rect_size = Vector2(600, 44)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _tile(win, p, pos: Vector2, w: float) -> Control:
	var b = Button.new()
	b.rect_position = pos
	b.rect_size = Vector2(w, 140)
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.hint_tooltip = str(p[1])
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.1) if OTheme.is_dark() else Color(0, 0, 0, 0.08), 18))
	b.add_stylebox_override("pressed", UIKit.flat(Color(1, 1, 1, 0.2) if OTheme.is_dark() else Color(0, 0, 0, 0.16), 18))
	var sq = Panel.new()
	sq.add_stylebox_override("panel", UIKit.flat(p[3], 22))
	sq.rect_size = Vector2(TILE, TILE)
	sq.rect_position = Vector2((w - TILE) / 2.0, 8)
	sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sq)
	var g = UIKit.label(str(p[2]), "f_title", Color(1, 1, 1, 0.95))
	g.rect_size = Vector2(TILE, TILE)
	g.align = Label.ALIGN_CENTER
	g.valign = Label.VALIGN_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sq.add_child(g)
	var nm = UIKit.label(str(p[0]), "f_small", OTheme.c("text_dim"))
	nm.clip_text = true
	nm.rect_position = Vector2(0, 108)
	nm.rect_size = Vector2(w, 26)
	nm.align = Label.ALIGN_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nm)
	b.connect("pressed", win, "navigate", [str(p[1])])
	return b

func _card(win, c, pos: Vector2) -> Control:
	var b = Button.new()
	b.rect_position = pos
	b.rect_size = Vector2(CARD_W, CARD_H + 74)
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.hint_tooltip = str(c[1])
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.07) if OTheme.is_dark() else Color(0, 0, 0, 0.06), 16))
	b.add_stylebox_override("pressed", UIKit.flat(Color(1, 1, 1, 0.14) if OTheme.is_dark() else Color(0, 0, 0, 0.12), 16))
	var gr = Gradient.new()
	gr.set_color(0, c[4])
	gr.set_color(1, c[5])
	var gt = GradientTexture.new()
	gt.gradient = gr
	gt.width = 128
	var art = TextureRect.new()
	art.texture = gt
	art.expand = true
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.rect_size = Vector2(CARD_W, CARD_H)
	art.material = UIKit.rounded_material(0.07)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	var mark = UIKit.label(str(c[3]), "f_title", Color(1, 1, 1, 0.9))
	mark.add_font_override("font", _big(54))
	mark.rect_size = Vector2(CARD_W, CARD_H)
	mark.align = Label.ALIGN_CENTER
	mark.valign = Label.VALIGN_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(mark)
	var t = UIKit.label(str(c[0]), "f_label", OTheme.c("text"))
	t.clip_text = true
	t.rect_position = Vector2(6, CARD_H + 8)
	t.rect_size = Vector2(CARD_W - 12, 30)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(t)
	var s = UIKit.label(str(c[2]), "f_small", OTheme.c("text_dim"))
	s.clip_text = true
	s.rect_position = Vector2(6, CARD_H + 40)
	s.rect_size = Vector2(CARD_W - 12, 28)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(s)
	b.connect("pressed", win, "navigate", [str(c[1])])
	return b

func _big(px: int):
	var f = UIKit.font("f_title").duplicate()
	f.size = px
	return f
