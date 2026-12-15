extends Reference

# Stage Z.4: the letter layouts of the on-screen keyboard. Each layout: name, three rows of letters, and the extra accented
# letters that live on the second symbols page (no long-press on a Go pointer: a click is press + release in one go).
# ok = false: shown in the language list but greyed out (needs an input method and a font that are not in the app yet).

const LIST = [
	["en", "English", true], ["es", "Español", true], ["de", "Deutsch", true],
	["it", "Italiano", true], ["fr", "Français", true], ["pt", "Português", true],
	["nl", "Nederlands", true], ["tr", "Türkçe", true], ["ru", "Русский", true],
	["ko", "Korean", false], ["ja_kana", "Japanese kana", false], ["ja_romaji", "Japanese romaji", false],
]

const ROWS = {
	"en": ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
	"es": ["qwertyuiop", "asdfghjklñ", "zxcvbnm"],
	"de": ["qwertzuiopü", "asdfghjklöä", "yxcvbnm"],
	"it": ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
	"fr": ["azertyuiop", "qsdfghjklm", "wxcvbn"],
	"pt": ["qwertyuiop", "asdfghjklç", "zxcvbnm"],
	"nl": ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
	"tr": ["qwertyuıopğü", "asdfghjklşi", "zxcvbnmöç"],
	"ru": ["йцукенгшщзхъ", "фывапролджэ", "ячсмитьбю"],
}

const ACCENTS = {
	"en": "",
	"es": "áéíóúü¿¡",
	"de": "ß",
	"it": "àèéìòù",
	"fr": "éèêàùçôîâëï",
	"pt": "áâãàéêíóôõú",
	"nl": "ëïéó",
	"tr": "âîû",
	"ru": "ё",
}

# the small grey hint on a key (the number or symbol you get on the symbols page), like the Quest
const HINT0 = "1234567890"
const HINT1 = "@#$&*()'\""
const HINT2 = "%-+=/;:"

const SYMBOLS1 = ["1234567890", "@#$&*()'\"", "%-+=/;:!?\\"]
const SYMBOLS2 = ["~`|{}[]<>^", "€£¥•©®™°§¶", "_—–…«»“”‘’"]

static func rows_of(id: String) -> Array:
	return ROWS[id] if ROWS.has(id) else ROWS["en"]

static func usable(id: String) -> bool:
	for l in LIST:
		if l[0] == id:
			return l[2]
	return false

static func name_of(id: String) -> String:
	for l in LIST:
		if l[0] == id:
			return l[1]
	return id
