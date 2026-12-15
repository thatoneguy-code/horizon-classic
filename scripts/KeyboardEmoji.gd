extends Reference

# Stage Z.4: the emoji page of the on-screen keyboard (Quest style: 11 x 4 grid, category tabs along the bottom, > and < to page).
# The pictures are Twemoji PNGs in res/emoji (a Godot label cannot draw colour emoji); res/emoji/emoji.json lists them.
# What gets typed is the real emoji character; the app's own labels may show it as a box, web pages and other apps show it.

const KeyIconS = preload("res://scripts/KeyIcon.gd")

const COLS = 11
const ROWS = 4
const CATS = ["smileys", "animals", "food", "travel", "sports", "objects", "symbols", "flags"]

var host = null
var root = null
var data = {}
var cat = 0
var pg = 0
var _tex = {}

func setup(h, r):
	host = h
	root = r
	# the list travels inside a script: a plain .json file did not reach the APK (the emoji page was empty on the Go)
	var p = JSON.parse(load("res://scripts/kbdata/emoji.gd").json())
	if p.error == OK:
		data = p.result

func _texture(code: String):
	if not _tex.has(code):
		var path = "res://res/emoji/" + code + ".png"
		_tex[code] = load(path) if ResourceLoader.exists(path) else null
	return _tex[code]

func build_page():
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	var items = data.get(CATS[cat], [])
	var per = COLS * ROWS
	var pages = int(max(1, ceil(float(items.size()) / per)))
	pg = int(clamp(pg, 0, pages - 1))
	var cw = 78.0
	var ch = 68.0
	for i in range(per):
		var idx = pg * per + i
		if idx >= items.size():
			break
		var b = _btn(Rect2(40 + (i % COLS) * (cw + 6), 26 + (i / COLS) * (ch + 8), cw, ch), Color(0.20, 0.29, 0.32, 0.96))
		var tr = TextureRect.new()
		tr.texture = _texture(str(items[idx][0]))
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.rect_position = Vector2(14, 8)
		tr.rect_size = Vector2(cw - 28, ch - 16)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tr)
		b.connect("pressed", host, "key_char", [str(items[idx][1])])
	# right column: backspace, enter, paging
	var rx = 40 + COLS * (cw + 6) + 6
	_icon_btn(Rect2(rx, 26, 96, ch), "back", Color(0.17, 0.26, 0.29, 0.96), "key_back")
	_icon_btn(Rect2(rx, 26 + ch + 8, 96, ch), "enter", Color(0.0, 0.40, 0.95, 1.0), "key_enter")
	if pg < pages - 1:
		_icon_btn(Rect2(rx, 26 + 2 * (ch + 8), 96, ch), "next", Color(0.17, 0.26, 0.29, 0.96), "_page", [1])
	if pg > 0:
		_icon_btn(Rect2(rx, 26 + 3 * (ch + 8), 96, ch), "prev", Color(0.17, 0.26, 0.29, 0.96), "_page", [-1])
	# bottom row
	var by = 26 + ROWS * (ch + 8) + 14
	var ab = _btn(Rect2(40, by, 96, ch), Color(0.17, 0.26, 0.29, 0.96))
	ab.text = "abc"
	ab.add_font_override("font", host.ui.font())
	ab.connect("pressed", host, "set_page", ["letters"])
	for i in range(CATS.size()):
		var on = i == cat
		var t = _btn(Rect2(150 + i * 96, by, 88, ch), Color(0.45, 0.52, 0.55, 0.98) if on else Color(0.17, 0.26, 0.29, 0.96))
		var tr = TextureRect.new()
		var first = data.get(CATS[i], [])
		tr.texture = _texture(str(first[0][0])) if first.size() > 0 else null
		tr.expand = true
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.rect_position = Vector2(26, 10)
		tr.rect_size = Vector2(36, ch - 20)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(tr)
		t.connect("pressed", self, "_cat", [i])
	_icon_btn(Rect2(rx, by, 96, ch), "hide", Color(0.17, 0.26, 0.29, 0.96), "key_hide")

func _page(d):
	pg += d
	build_page()

func _cat(i):
	cat = i
	pg = 0
	build_page()

func _btn(r: Rect2, c: Color) -> Button:
	var b = Button.new()
	b.rect_position = r.position
	b.rect_size = r.size
	b.focus_mode = Control.FOCUS_NONE
	host.ui._style(b, c)
	root.add_child(b)
	return b

func _icon_btn(r: Rect2, kind: String, c: Color, method: String, args: Array = []):
	var b = _btn(r, c)
	var ic = KeyIconS.new()
	ic.anchor_right = 1.0
	ic.anchor_bottom = 1.0
	ic.set_kind(kind)
	b.add_child(ic)
	if method.begins_with("_"):
		b.connect("pressed", self, method, args)
	else:
		b.connect("pressed", host, method)
