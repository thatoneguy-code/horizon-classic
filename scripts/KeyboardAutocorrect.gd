extends Reference

# Stage Z.4: Settings > System > Keyboard > Auto-Correction. When a word is finished (space, Enter, a full stop...) and it is not
# a known word, it is swapped for the most common known word that is one typing mistake away (a letter wrong, missing, extra or
# two swapped). Only words of 3 or more letters made of letters are touched, so addresses, names with digits, "@" handles and
# short words are left alone. Backspace straight after a correction puts back what was typed.
# Word lists: res/words_<language>.json (the 6500 to 7000 most common words, from the wordfreq data). English, Spanish, German,
# French, Italian, Portuguese, Dutch, Turkish and Russian. Nobody has tried the non-English lists on a Go yet.

const LANGS = ["en", "es", "de", "it", "fr", "pt", "nl", "tr", "ru"]
const TOP = 6000

var lang = ""
var _rank = {}        # word -> rank (lower = more common)
var _alphabet = []
var _del = {}         # "delete index": a word with one letter taken out (and the word itself) -> the known words that give it
var _pre = {}         # prefix (1 to 5 letters) -> the most common words that start with it
var _ready = false
var auto_pick = ""     # what Space would swap the word being typed for (set by suggest())
var _thread = null
var _owner = null     # the node that receives the call_deferred when the background load has finished

static func supports(id: String) -> bool:
	return id in LANGS

func set_lang(id: String):
	if id == lang:
		return
	lang = id
	_ready = false
	_rank = {}
	_del = {}
	_pre = {}
	_alphabet = []
	preload_lang()

func is_ready() -> bool:
	return _ready

# Stage Z.6: the word list is read and indexed on a background thread. Doing it on the first Space froze the keyboard for
# 86 ms on the PC rig (probably half a second on the Go). Until it is ready no correction / suggestion is made (never a wait).
func preload_lang():
	if _ready or _thread != null or not supports(lang):
		return
	_thread = Thread.new()
	_thread.start(self, "_build", [lang, load("res://scripts/kbdata/words_" + lang + ".gd")])

func _build(arg):
	var l = str(arg[0])
	var data = arg[1]
	var rank = {}
	var alpha = []
	if data != null:
		var p = JSON.parse(data.json())
		if p.error == OK and typeof(p.result) == TYPE_DICTIONARY:
			rank = p.result.get("r", {})
			var letters = str(p.result.get("a", ""))
			for i in range(letters.length()):
				alpha.append(letters.substr(i, 1))
	var dl = {}
	var pre = {}
	var by_rank = []
	for w in rank:
		if int(rank[w]) < TOP:
			by_rank.append([int(rank[w]), w])
	by_rank.sort_custom(self, "_cmp")
	for it in by_rank:
		var w = str(it[1])
		var n = w.length()
		if n < 2 or n > 15:
			continue
		_add(dl, w, w)
		for i in range(n):
			_add(dl, w.substr(0, i) + w.substr(i + 1), w)
		for k in range(1, min(5, n) + 1):
			var key = w.substr(0, k)
			if not pre.has(key):
				pre[key] = [w]
			elif pre[key].size() < 4:
				pre[key].append(w)
	call_deferred("_built", l, rank, alpha, dl, pre)

static func _add(d: Dictionary, key: String, w: String):
	if d.has(key):
		d[key].append(w)
	else:
		d[key] = [w]

func _built(l: String, rank, alpha, dl, pre):
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if l != lang:
		preload_lang()          # the language changed while this one was loading
		return
	_rank = rank
	_alphabet = alpha
	_del = dl
	_pre = pre
	_ready = true

const PLAIN = {"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ç": "c", "è": "e", "é": "e", "ê": "e", "ë": "e", "ì": "i", "í": "i", "î": "i", "ï": "i", "ñ": "n", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ù": "u", "ú": "u", "û": "u", "ü": "u", "ý": "y", "ÿ": "y", "ğ": "g", "ı": "i", "ş": "s"}

static func _strip(w: String) -> String:
	var o = ""
	for i in range(w.length()):
		var c = w.substr(i, 1)
		o += PLAIN.get(c, c)
	return o

static func _is_letter(c: String) -> bool:
	return c.to_lower() != c.to_upper()

static func _all_letters(w: String) -> bool:
	for i in range(w.length()):
		if not _is_letter(w.substr(i, 1)):
			return false
	return true

# one typing mistake apart: a letter wrong, missing, extra, or two neighbours swapped
static func _within1(a: String, b: String) -> bool:
	var la = a.length()
	var lb = b.length()
	if abs(la - lb) > 1:
		return false
	if la == lb:
		var bad = []
		for i in range(la):
			if a.substr(i, 1) != b.substr(i, 1):
				bad.append(i)
				if bad.size() > 2:
					return false
		if bad.size() <= 1:
			return true
		return bad[1] == bad[0] + 1 and a.substr(bad[0], 1) == b.substr(bad[1], 1) and a.substr(bad[1], 1) == b.substr(bad[0], 1)
	var s = a if la < lb else b       # shorter
	var l = b if la < lb else a       # longer
	for i in range(s.length()):
		if s.substr(i, 1) != l.substr(i, 1):
			return s.substr(i) == l.substr(i + 1)
	return true

# known words one typing mistake away from lw, best first
func _near(lw: String) -> Array:
	var seen = {}
	var scored = []
	var keys = [lw]
	for i in range(lw.length()):
		keys.append(lw.substr(0, i) + lw.substr(i + 1))
	for k in keys:
		if _del.has(k):
			for cand in _del[k]:
				if seen.has(cand) or cand == lw:
					continue
				seen[cand] = true
				if _within1(lw, cand):
					# typed without the accent ("cancion", "ete") and the word with the accent is known: that wins
					# a word with a letter missing is a likelier slip than one with an extra letter ("hel" is "help", not "he")
					var pen = 800 if cand.length() < lw.length() else 0
					scored.append([int(_rank[cand]) + pen - (100000 if _strip(cand) == lw else 0), cand])
	scored.sort_custom(self, "_cmp")
	var out = []
	for it in scored:
		out.append(it[1])
	return out

func _cmp(a, b) -> bool:
	return int(a[0]) < int(b[0])

func _case_like(word: String, best: String) -> String:
	if word == word.to_upper() and word.length() > 1:
		return best.to_upper()
	if word.substr(0, 1) == word.substr(0, 1).to_upper():
		return best.substr(0, 1).to_upper() + best.substr(1)
	return best

# returns the corrected word, or "" when it should stay as typed
func fix_word(word: String) -> String:
	if word.length() < 3 or word.length() > 14 or not supports(lang) or not _ready:
		return ""
	if lang == "tr" and word != word.to_lower():
		return ""         # Turkish capital I / dotted I would come out wrong
	var lw = word.to_lower()
	if not _all_letters(lw) or _rank.has(lw) or _rank.empty():
		return ""
	var near = _near(lw)
	if near.empty():
		return ""
	return _case_like(word, str(near[0]))

# Stage Z.6: what the suggestion bar offers for the word being typed: up to 2 words (the one Space would swap in first, then
# words that start with what is typed, then other near misses). Costs a handful of dictionary lookups, no scan of the list.
func suggest(word: String) -> Array:
	var out = []
	if word.length() < 1 or word.length() > 14 or not supports(lang) or not _ready:
		return out
	if lang == "tr" and word != word.to_lower():
		return out
	var lw = word.to_lower()
	if not _all_letters(lw):
		return out
	var fixed = fix_word(word)
	auto_pick = fixed
	if fixed != "":
		out.append(fixed)
	if lw.length() <= 5 and _pre.has(lw):
		for w in _pre[lw]:
			if w != lw and out.size() < 2 and not (_case_like(word, str(w)) in out):
				out.append(_case_like(word, str(w)))
	if out.size() < 2 and lw.length() >= 2:
		for w in _near(lw):
			var c = _case_like(word, str(w))
			if not (c in out) and out.size() < 2:
				out.append(c)
	return out

# the last word of a text and where it starts
static func last_word(t: String) -> Array:
	var i = t.length()
	while i > 0:
		var c = t.substr(i - 1, 1)
		if c == " " or c == "\n":
			break
		i -= 1
	return [t.substr(i), i]
