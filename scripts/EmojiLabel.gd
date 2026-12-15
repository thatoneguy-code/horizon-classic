extends Reference

# Stage Z.7: a Godot label cannot draw colour emoji, so an emoji typed into a search field showed as nothing. set_text() puts the
# text in the label with blank space where each emoji is, and lays the keyboard's own Twemoji picture (res/emoji) on that space.
# For single-line, left-aligned fields (search boxes, address bar). Plain text is set exactly as before.

const DIR = "res://res/emoji/"

static func _is_emoji(c: int) -> bool:
	return (c >= 0x1F300 and c <= 0x1FAFF) or (c >= 0x2600 and c <= 0x27BF) or (c >= 0x2300 and c <= 0x23FF) or (c >= 0x2B00 and c <= 0x2BFF) \
		or c == 0xA9 or c == 0xAE or c == 0x203C or c == 0x2049 or c == 0x2122 or c == 0x2139 or (c >= 0x2190 and c <= 0x21FF) \
		or c == 0x24C2 or (c >= 0x25AA and c <= 0x25FE) or c == 0x3030 or c == 0x303D or c == 0x3297 or c == 0x3299 or (c >= 0x1F000 and c <= 0x1F2FF)

static func _hex(c: int) -> String:
	return "%x" % c

# the picture for a run of code points, "" when the keyboard has none
static func _file(cps: Array) -> String:
	var keep = []
	for c in cps:
		if int(c) != 0xFE0F:
			keep.append(_hex(int(c)))
	var path = DIR + PoolStringArray(keep).join("-") + ".png"
	if ResourceLoader.exists(path):
		return path
	if keep.size() > 1:
		var one = DIR + str(keep[0]) + ".png"
		if ResourceLoader.exists(one):
			return one
	return ""

# splits text into [plain string] or [code points of one emoji] pieces
static func split(t: String) -> Array:
	var out = []
	var plain = ""
	var i = 0
	var n = t.length()
	while i < n:
		var c = t.ord_at(i)
		if _is_emoji(c):
			var cps = [c]
			i += 1
			if c >= 0x1F1E6 and c <= 0x1F1FF and i < n:
				var c2 = t.ord_at(i)
				if c2 >= 0x1F1E6 and c2 <= 0x1F1FF:
					cps.append(c2)
					i += 1
			while i < n:
				var d = t.ord_at(i)
				if d == 0xFE0F or (d >= 0x1F3FB and d <= 0x1F3FF) or d == 0x20E3:
					cps.append(d)
					i += 1
				elif d == 0x200D and i + 1 < n and _is_emoji(t.ord_at(i + 1)):
					cps.append(d)
					cps.append(t.ord_at(i + 1))
					i += 2
				else:
					break
			if _file(cps) == "":
				for k in cps:
					plain += char(int(k))
			else:
				if plain != "":
					out.append(plain)
					plain = ""
				out.append(cps)
		else:
			plain += char(c)
			i += 1
	if plain != "":
		out.append(plain)
	return out

# label.text = t, with the emoji drawn as pictures
static func set_text(label: Label, t: String, suffix: String = ""):
	for c in label.get_children():
		if c.name.begins_with("Emo_"):
			label.remove_child(c)
			c.queue_free()
	var parts = split(t)
	var has = false
	for p in parts:
		if typeof(p) == TYPE_ARRAY:
			has = true
			break
	if not has:
		label.text = t + suffix
		return
	var font = label.get_font("font")
	var h = font.get_height()
	var sp = max(1.0, font.get_string_size(" ").x)
	var slots = int(ceil(h * 1.15 / sp))
	var blank = ""
	for i in range(slots):
		blank += " "
	var shown = ""
	var k = 0
	for p in parts:
		if typeof(p) == TYPE_ARRAY:
			var x = font.get_string_size(shown).x
			var tr = TextureRect.new()
			tr.name = "Emo_" + str(k)
			tr.texture = load(_file(p))
			tr.expand = true
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.rect_size = Vector2(h, h)
			var top = (label.rect_size.y - h) * 0.5 if label.valign == Label.VALIGN_CENTER else 0.0
			tr.rect_position = Vector2(x + sp * 0.1, top)
			label.add_child(tr)
			shown += blank
			k += 1
		else:
			shown += str(p)
	label.text = shown + suffix

# a short message with emoji in it (Nothing matches '😀'): the label is sized to its text so it can sit centred anywhere. Call it
# AFTER the label is in the tree, so it measures the font it will really use.
static func message(label: Label, t: String):
	var has = false
	for p in split(t):
		if typeof(p) == TYPE_ARRAY:
			has = true
			break
	if not has:
		label.text = t
		return
	label.align = Label.ALIGN_LEFT
	set_text(label, t)
	var font = label.get_font("font")
	label.rect_min_size = Vector2(font.get_string_size(label.text).x + 12, font.get_height() + 10)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
