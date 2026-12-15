extends Reference

# Stage Z.4: copy / paste strip along the top of the floating keyboard. The text boxes here have no cursor or selection, so
# Copy and Cut take the whole line, Paste adds the copied text at the end, and the small chips are the last few things
# copied (tap one to add it). The copies are kept inside this app (and also handed to Android's clipboard if it accepts them).

const MAX_KEEP = 4
const MAX_LEN = 600
const H = 62
const AutoS = preload("res://scripts/KeyboardAutocorrect.gd")
const HILITE = Color(0.05, 0.40, 0.62, 0.98)
const PLAINC = Color(0.17, 0.26, 0.29, 0.96)

var win = null
var strip = null
var history = []
var _chips = null
var _sugg = null          # Stage Z.6: the suggestion bar: shares the place of the copy chips while a word is being typed
var _sb = []
var _slots = []
var _shown = null
var _note = null          # a message in the place of the chips / suggestions (voice typing status)
var _note_t = 0.0

func setup(w, parent):
	win = w
	strip = Control.new()
	strip.rect_position = Vector2(30, 10)
	strip.rect_size = Vector2(w.VW - 60, H - 14)
	parent.add_child(strip)
	var x = 0.0
	for it in [["Copy", "copy", 110], ["Cut", "cut", 96], ["Paste", "paste_last", 116], ["Clear", "clear_all", 104]]:
		var b = _btn(str(it[0]), float(it[2]))
		b.rect_position = Vector2(x, 0)
		b.connect("pressed", self, str(it[1]))
		strip.add_child(b)
		x += float(it[2]) + 10.0
	_chips = Control.new()
	_chips.rect_position = Vector2(x + 14, 0)
	_chips.rect_size = Vector2(w.VW - 60 - x - 14, H - 14)
	strip.add_child(_chips)
	_sugg = Control.new()
	_sugg.rect_position = _chips.rect_position
	_sugg.rect_size = _chips.rect_size
	_sugg.visible = false
	strip.add_child(_sugg)
	var sw = (_chips.rect_size.x - 16.0) / 3.0
	for i in range(3):
		var sbtn = _btn("", sw)
		sbtn.rect_position = Vector2(i * (sw + 8.0), 0)
		sbtn.clip_text = true
		sbtn.connect("pressed", self, "_pick", [i])
		_sugg.add_child(sbtn)
		_sb.append(sbtn)
	_note = Label.new()
	_note.rect_position = _chips.rect_position
	_note.rect_size = _chips.rect_size
	_note.valign = Label.VALIGN_CENTER
	_note.clip_text = true
	_note.add_font_override("font", win.ui.small_font())
	_note.add_color_override("font_color", Color(0.80, 0.93, 0.96, 1))
	_note.visible = false
	strip.add_child(_note)
	_draw_chips()

func _btn(text: String, w: float) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.rect_size = Vector2(w, H - 14)
	b.add_font_override("font", win.ui.small_font())
	b.add_color_override("font_color", Color(0.9, 0.94, 0.95, 1))
	win.ui._style(b, Color(0.17, 0.26, 0.29, 0.96))
	return b

func _draw_chips():
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	var x = 0.0
	var avail = _chips.rect_size.x
	for i in range(history.size()):
		var t = str(history[i])
		var shown = t.replace("\n", " ")
		if shown.length() > 14:
			shown = shown.substr(0, 13) + "…"
		var w = min(190.0, 40.0 + shown.length() * 13.0)
		if x + w > avail:
			break
		var b = _btn(shown, w)
		b.rect_position = Vector2(x, 0)
		b.connect("pressed", self, "paste_text", [t])
		_chips.add_child(b)
		x += w + 8.0

func reset_bar():
	_shown = null
	refresh()

func remember(t: String):
	t = t.substr(0, MAX_LEN)
	if t.strip_edges() == "":
		return
	history.erase(t)
	history.push_front(t)
	while history.size() > MAX_KEEP:
		history.pop_back()
	OS.clipboard = t
	_draw_chips()

func copy():
	if win.target != null:
		remember(win._text())

func cut():
	if win.target != null and win._text() != "":
		remember(win._text())
		win.target.set_text("")
		win._after_edit()

func paste_last():
	if not history.empty():
		paste_text(str(history[0]))
	elif OS.clipboard != "":
		paste_text(OS.clipboard)

func paste_text(t: String):
	if win.target == null:
		return
	win.target.set_text(win._text() + t)
	win._after_edit()

func clear_all():
	if win.target != null:
		win.target.set_text("")
		win._after_edit()

# ---- Stage Z.6: suggestion bar ----
# While a word is being typed the chips make room for three slots: the word as typed, then up to two suggestions. When Space
# would swap the word, that suggestion is the blue one. Only labels change here (no key or chip is rebuilt per key press).
func refresh():
	if _note != null and _note.visible:
		return
	var word = ""
	if win.target != null and win.page == "letters" and not win.url_mode and AutoS.supports(win.layout):
		word = str(AutoS.last_word(win._text())[0])
	if word == _shown:
		return
	_shown = word
	var list = []
	if word != "":
		win.ac.set_lang(win.layout)
		list = win.ac.suggest(word)
	var on = word != "" and win.ac.is_ready()
	_sugg.visible = on
	_chips.visible = not on
	if not on:
		_slots = []
		return
	var auto = win.autocorrect and not list.empty() and list[0] == win.ac.auto_pick and win.ac.auto_pick != ""
	_slots = [word] + list
	for i in range(3):
		var b = _sb[i]
		b.visible = i < _slots.size()
		if i >= _slots.size():
			continue
		var t = str(_slots[i])
		if i == 0 and auto:
			t = "\"" + t + "\""
		b.text = t
		win.ui._style(b, HILITE if (auto and i == 1) else PLAINC)

# a suggestion was tapped: the typed word is replaced by it and a space follows; Backspace straight after puts the typed word back
func _pick(i: int):
	if win.target == null or i >= _slots.size():
		return
	var t = win._text()
	var lw = AutoS.last_word(t)
	var neu = t + " "
	if i > 0:
		neu = t.substr(0, int(lw[1])) + str(_slots[i]) + " "
	win.target.set_text(neu)
	win._after_edit()
	if i > 0:
		win._undo = {"typed": t, "after": neu}

# ---- a short message in the place of the chips (voice typing says what it is doing here) ----
func note(text: String, secs: float):
	if text == "":
		_note_t = 0.0
		_note.visible = false
		_shown = null
		refresh()
		return
	_note.text = text
	_note_t = secs
	_note.visible = true
	_chips.visible = false
	_sugg.visible = false

func tick(d: float):
	if _note_t > 0.0:
		_note_t -= d
		if _note_t <= 0.0:
			_note.visible = false
			_shown = null
			refresh()
