extends Reference

# Stage Z.4: draws the letters and symbols pages of the on-screen keyboard (Quest v50 look: dark teal panel, grey keys with a tiny
# hint in the corner, a blue Enter). `host` is KeyboardWindow.gd: it owns the state and gets every key press.

const KeyIconS = preload("res://scripts/KeyIcon.gd")
const LayoutsS = preload("res://scripts/KeyboardLayouts.gd")

const W = 1008.0          # width the keys may use
const X0 = 46.0
const Y0 = 30.0
const KH = 76.0
const GAP = 8.0

var host = null
var root = null
var _font = null
var _small_font = null
var _hint_font = null
var _styles = {}          # one set of button styles per colour, shared by every key (was 5 new styles per key per redraw)
var _letter_btns = []     # [button, lower case letter] so Shift only changes the labels (the keys are not rebuilt)
var _shift_icons = []
var _mic_btn = null
var _mic_icon = null

func setup(h, r):
	host = h
	root = r
	_font = load("res://ui/fonts/f_body.tres").duplicate()
	_font.size = 30
	_hint_font = load("res://ui/fonts/f_body.tres").duplicate()
	_hint_font.size = 17
	_small_font = load("res://ui/fonts/f_body.tres").duplicate()
	_small_font.size = 28

# every glyph the keys can show is rasterised once now (the first Shift / symbols page stalled on the Go while it did)
func prewarm():
	var all = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
	for s in [LayoutsS.SYMBOLS1, LayoutsS.SYMBOLS2]:
		for r in s:
			all += str(r)
	for f in [_font, _small_font, _hint_font]:
		if f != null:
			f.get_string_size(all)

func font():
	return _font

func small_font():
	return _small_font

func clear():
	_letter_btns = []
	_shift_icons = []
	_mic_btn = null
	_mic_icon = null
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

func build_page(page: String):
	clear()
	var rows = LayoutsS.rows_of(host.layout)
	var up = false          # keys are built in lower case; refresh_case() puts capitals on the labels
	var spec = []     # one array per row of [kind, label, hint, units, payload]
	var url = host.url_mode
	if page == "letters":
		spec.append(_letters(rows[0], LayoutsS.HINT0, up) + [["back", "", "", 1.3, ""]])
		spec.append([["gap", "", "", 0.5, ""]] + _letters(rows[1], LayoutsS.HINT1, up) + [["enter", "", "", 1.6, ""]])
		spec.append([["shift", "", "", 1.3, ""]] + _letters(rows[2], LayoutsS.HINT2, up) + [_ch(",", "!", false), _ch(".", "?", false), ["shift", "", "", 1.3, ""]])
		spec.append(_bottom(false, url))
	else:
		var s = LayoutsS.SYMBOLS1 if page == "sym1" else LayoutsS.SYMBOLS2
		spec.append(_plain(s[0]) + [["back", "", "", 1.3, ""]])
		spec.append([["gap", "", "", 0.5, ""]] + _plain(s[1]) + [["enter", "", "", 1.6, ""]])
		var acc = LayoutsS.ACCENTS.get(host.layout, "") if page == "sym2" else ""
		var third = _plain(acc.substr(0, 10) if acc != "" else s[2])
		spec.append([["page", "~[<" if page == "sym1" else "123", "", 1.0, "sym2" if page == "sym1" else "sym1"]] + third)
		spec.append(_bottom(true, url))
	_place(spec)
	refresh_case()

# the mic key goes red while the keyboard is listening
func set_mic(on: bool):
	if _mic_btn == null:
		return
	_style(_mic_btn, Color(0.80, 0.16, 0.16, 1.0) if on else Color(0.17, 0.26, 0.29, 0.96))
	_mic_icon.set_kind("mic", Color(1, 1, 1, 1) if on else Color(0.92, 0.95, 0.96, 1), on)

# Shift / auto capital: only the key labels and the shift arrow change, nothing is rebuilt
func refresh_case():
	var up = host.shift > 0
	for lb in _letter_btns:
		var t = str(lb[1]).to_upper() if up else str(lb[1])
		if lb[0].text != t:
			lb[0].text = t
	for ic in _shift_icons:
		if ic.filled != up:
			ic.set_kind("shift", Color(0.92, 0.95, 0.96, 1), up)

func _letters(chars: String, hints: String, up: bool) -> Array:
	var out = []
	for i in range(chars.length()):
		var ch = chars.substr(i, 1)
		out.append(_ch(ch.to_upper() if up else ch, hints.substr(i, 1) if i < hints.length() else "", true))
	return out

func _plain(chars: String) -> Array:
	var out = []
	for i in range(chars.length()):
		out.append(_ch(chars.substr(i, 1), "", false))
	return out

func _ch(ch: String, hint: String, letter: bool) -> Array:
	return ["char", ch, hint, 1.0, ch, letter]

func _bottom(sym: bool, url: bool) -> Array:
	var r = []
	r.append(["page", "abc" if sym else "!123", "", 1.4, "letters" if sym else "sym1"])
	if sym:
		r.append(_ch("_", "", false))
	elif url:
		r.append(["char", ".com", "", 1.6, ".com"])
		r.append(["mic", "", "", 1.0, ""])      # Stage Z.7: the mic lives next to .com in the address bar
	else:
		r.append(["emoji", "", "", 1.0, ""])
		r.append(["mic", "", "", 1.0, ""])
	r.append(["space", "", "", -1.0, " "])
	if sym:
		r.append(_ch(",", "", false))
		r.append(_ch(".", "", false))
	else:
		r.append(["globe", "", "", 1.0, ""])
		r.append(["gear", "", "", 1.0, ""])
	r.append(["hide", "", "", 1.0, ""])
	return r

func _place(spec: Array):
	var maxu = 0.0
	var maxn = 0
	for row in spec:
		var u = 0.0
		var n = 0
		for k in row:
			if k[3] > 0.0:
				u += k[3]
			n += 1
		maxu = max(maxu, u)
		maxn = max(maxn, n)
	var unit = min(88.0, (W - GAP * (maxn - 1)) / maxu)
	for ri in range(spec.size()):
		var row = spec[ri]
		var fixed = 0.0
		for k in row:
			if k[3] > 0.0:
				fixed += k[3] * unit
		var x = X0
		# stagger like the Quest: the whole row sits a little further right going down
		x += ri * 10.0
		var flex = W - fixed - GAP * (row.size() - 1)
		var y = Y0 + ri * (KH + 10.0) + ri * 0.0
		for k in row:
			var w = k[3] * unit if k[3] > 0.0 else flex
			if k[0] != "gap":
				_make(k, Rect2(x, y, w, KH))
			x += w + GAP

func _make(k, r: Rect2):
	var b = Button.new()
	b.rect_position = r.position
	b.rect_size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.flat = false
	var base = Color(0.20, 0.29, 0.32, 0.96)
	if k[0] in ["back", "shift", "page", "globe", "gear", "hide", "emoji", "mic"]:
		base = Color(0.17, 0.26, 0.29, 0.96)
	if k[0] == "enter":
		base = Color(0.0, 0.40, 0.95, 1.0)
	_style(b, base)
	b.add_font_override("font", _font)
	b.add_color_override("font_color", Color(0.9, 0.94, 0.95, 1))
	b.add_color_override("font_color_hover", Color(1, 1, 1, 1))
	b.add_color_override("font_color_pressed", Color(1, 1, 1, 1))
	root.add_child(b)
	match k[0]:
		"char":
			b.text = k[1]
			if k.size() > 5 and k[5]:
				_letter_btns.append([b, k[1]])
			b.connect("pressed", host, "key_char", [k[4]])
			if k[2] != "":
				var l = Label.new()
				l.text = k[2]
				l.add_font_override("font", _hint_font)
				l.add_color_override("font_color", Color(0.62, 0.72, 0.75, 0.9))
				l.rect_position = Vector2(r.size.x - 24.0, 3)
				l.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(l)
		"space":
			b.connect("pressed", host, "key_char", [" "])
		"page":
			b.text = k[1]
			b.connect("pressed", host, "set_page", [k[4]])
		"back":
			_icon(b, "back")
			b.connect("pressed", host, "key_back")
		"enter":
			_icon(b, "enter", Color(1, 1, 1, 1))
			b.connect("pressed", host, "key_enter")
		"shift":
			_shift_icons.append(_icon(b, "shift", Color(0.92, 0.95, 0.96, 1), host.shift > 0))
			b.connect("pressed", host, "key_shift")
		"emoji":
			_icon(b, "smile")
			b.connect("pressed", host, "set_page", ["emoji"])
		"mic":
			_mic_btn = b
			_mic_icon = _icon(b, "mic")
			b.connect("pressed", host, "key_mic")
			set_mic(host.voice.listening)
		"globe":
			_icon(b, "globe")
			b.connect("pressed", host, "set_page", ["lang"])
		"gear":
			_icon(b, "gear")
			b.connect("pressed", host, "key_gear")
		"hide":
			_icon(b, "hide")
			b.connect("pressed", host, "key_hide")

func _icon(b, kind: String, col = Color(0.92, 0.95, 0.96, 1), filled = false):
	var ic = KeyIconS.new()
	ic.anchor_right = 1.0
	ic.anchor_bottom = 1.0
	ic.set_kind(kind, col, filled)
	b.add_child(ic)
	return ic

func _style(b, c: Color):
	var key = c.to_html()
	if not _styles.has(key):
		var set = {}
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var s = StyleBoxFlat.new()
			s.bg_color = c
			if st == "hover":
				s.bg_color = c.lightened(0.10)
			elif st == "pressed":
				s.bg_color = c.lightened(0.28)
			s.set_corner_radius_all(14)
			set[st] = s
		_styles[key] = set
	var shared = _styles[key]
	for st in shared:
		b.add_stylebox_override(st, shared[st])
