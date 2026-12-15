extends Reference

# Events: the pages that change things: add an event, choose the app that opens when it starts, import a calendar (.ics file or web address).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const DataS = preload("res://scripts/EventsData.gd")
const SysApps = preload("res://scripts/SystemApps.gd")
const LENGTHS = [30, 60, 90, 120, 180, 240, 480]

var ui = null
var win = null
var data = null
var draft = {}
var _msg = ""

func attach(u, w, d):
	ui = u
	win = w
	data = d

func start_new():
	var t = DataS.local_dt(DataS.now() + 3600)
	draft = {"title": "", "desc": "", "loc": "", "y": int(t["year"]), "mo": int(t["month"]), "d": int(t["day"]), "h": int(t["hour"]), "mi": 0, "len": 60, "package": "", "app": ""}
	_msg = ""

func build(id: String):
	match id:
		"picker":
			_picker()
		"import":
			_import()
		_:
			_form()

# ---------------- add an event ----------------
func _form():
	var col = ui.frame("New event", "form", "list")
	if draft.empty():
		start_new()
	if _msg != "":
		col.add_child(ui.card_text(_msg, "f_small", Color(1, 0.8, 0.4, 1), true))
	col.add_child(_text_row("Title", str(draft["title"]), "Tap to type a title", "_set_title", "Event title"))
	col.add_child(_stepper("Year", str(draft["y"]), "y", 2026, 2100))
	col.add_child(_stepper("Month", DataS.MONTHS[int(draft["mo"]) - 1], "mo", 1, 12))
	col.add_child(_stepper("Day", str(draft["d"]), "d", 1, _dim()))
	col.add_child(_stepper("Hour", "%d %s" % [(int(draft["h"]) + 11) % 12 + 1, "AM" if int(draft["h"]) < 12 else "PM"], "h", 0, 23))
	col.add_child(_stepper("Minute", "%02d" % int(draft["mi"]), "mi", 0, 55, 5))
	col.add_child(_length_row())
	col.add_child(_text_row("Where (optional)", str(draft["loc"]), "Tap to type", "_set_loc", "Where is it?"))
	col.add_child(_text_row("Details (optional)", str(draft["desc"]), "Tap to type", "_set_desc", "Details"))
	var ar = UIKit.row("App to open", str(draft["app"]) if str(draft["package"]) != "" else "None. Tap to choose an installed app")
	UIKit.add_chevron(ar)
	ar.connect("pressed", win, "show_page", ["picker"])
	col.add_child(ar)
	var r = HBoxContainer.new()
	r.add_constant_override("separation", 12)
	col.add_child(r)
	r.add_child(ui.button("Save event", self, "_save", [], true))
	r.add_child(ui.button("Cancel", win, "show_page", ["list"]))

func _dim() -> int:
	var m = int(draft["mo"])
	var y = int(draft["y"])
	if m == 2:
		return 29 if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 28
	return 30 if m in [4, 6, 9, 11] else 31

func _text_row(label: String, value: String, empty: String, method: String, prompt: String) -> Button:
	var r = UIKit.row(label, value if value != "" else empty)
	UIKit.add_chevron(r)
	r.connect("pressed", win, "ask_text", [prompt, value, self, method])
	return r

func _stepper(label: String, value: String, key: String, lo: int, hi: int, step: int = 1) -> Control:
	var h = HBoxContainer.new()
	h.add_constant_override("separation", 12)
	var l = UIKit.label(label, "f_small", OTheme.c("text"))
	l.rect_min_size = Vector2(200, 52)
	l.valign = Label.VALIGN_CENTER
	h.add_child(l)
	h.add_child(_sbtn("−", key, -step, lo, hi))
	var v = UIKit.label(value, "f_small", OTheme.c("text"))
	v.rect_min_size = Vector2(150, 52)
	v.align = Label.ALIGN_CENTER
	v.valign = Label.VALIGN_CENTER
	h.add_child(v)
	h.add_child(_sbtn("+", key, step, lo, hi))
	return h

func _sbtn(text: String, key: String, delta: int, lo: int, hi: int) -> Button:
	var b = ui.button(text, self, "_step", [key, delta, lo, hi])
	b.rect_min_size = Vector2(70, 52)
	b.add_font_override("font", UIKit.font("f_name"))
	return b

func _step(key: String, delta: int, lo: int, hi: int):
	var v = int(draft[key]) + delta
	if v > hi:
		v = lo
		if key == "mo":
			draft["y"] = int(draft["y"]) + 1       # December + 1 is January of the next year
	elif v < lo:
		v = hi
		if key == "mo" and int(draft["y"]) > 2026:
			draft["y"] = int(draft["y"]) - 1
	draft[key] = v
	draft["d"] = int(min(int(draft["d"]), _dim()))
	win.show_page("form")

func _length_row() -> Control:
	var h = HBoxContainer.new()
	h.add_constant_override("separation", 12)
	var l = UIKit.label("Length", "f_small", OTheme.c("text"))
	l.rect_min_size = Vector2(200, 52)
	l.valign = Label.VALIGN_CENTER
	h.add_child(l)
	var m = int(draft["len"])
	h.add_child(ui.button("%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m, self, "_next_len", []))
	return h

func _next_len():
	var i = LENGTHS.find(int(draft["len"]))
	draft["len"] = LENGTHS[(i + 1) % LENGTHS.size()]
	win.show_page("form")

func _set_title(t: String):
	draft["title"] = t.strip_edges().left(80)
	win.show_page("form")

func _set_loc(t: String):
	draft["loc"] = t.strip_edges().left(120)
	win.show_page("form")

func _set_desc(t: String):
	draft["desc"] = t.strip_edges().left(600)
	win.show_page("form")

func _save():
	if str(draft["title"]) == "":
		_msg = "Give the event a title first."
		win.show_page("form")
		return
	var s = DataS.from_local(int(draft["y"]), int(draft["mo"]), int(draft["d"]), int(draft["h"]), int(draft["mi"]))
	var e = {"id": data.new_id(), "title": draft["title"], "desc": draft["desc"], "loc": draft["loc"], "url": "", "start": s, "end": s + int(draft["len"]) * 60,
		"app": draft["app"], "package": draft["package"], "state": "going", "source": "local", "notified": false, "remind": true}
	if not data.add(e):
		_msg = data.last_error
		win.show_page("form")
		return
	ui.notice = "Event added. You're marked Going and will get a reminder."
	ui.tab = "upcoming"
	draft = {}
	win.show_page("list")

# ---------------- app picker ----------------
func _picker():
	var col = ui.frame("Choose an app", "form", "form")
	col.add_child(ui.card_text("This app is opened when you tap Join now on the event. Only apps installed on this headset are listed.", "f_tiny", OTheme.c("text_dim"), true))
	var none = UIKit.row("No app", "Just a reminder")
	none.connect("pressed", self, "_pick_app", ["", ""])
	col.add_child(none)
	var am = win.main.app_manager if win.main != null else null
	var n = 0
	if am != null:
		for a in am.apps_data:
			var pk = str(a.get("package", ""))
			var role = SysApps.role_of(a)
			if pk == "" or pk.begins_with("oldui:") or role == SysApps.ROLE_SYSTEM or role == SysApps.ROLE_TOOL:
				continue
			var r = UIKit.row(str(a.get("name", pk)), pk)
			r.connect("pressed", self, "_pick_app", [str(a.get("name", pk)), pk])
			col.add_child(r)
			n += 1
	if n == 0:
		col.add_child(ui.card_text("No installed apps were found (this list fills in on the headset).", "f_small", OTheme.c("text_dim"), true))

func _pick_app(name: String, pk: String):
	draft["app"] = name
	draft["package"] = pk
	win.show_page("form")

# ---------------- import ----------------
func _import():
	var col = ui.frame("Import a calendar", "import", "list")
	if _msg != "":
		col.add_child(ui.card_text(_msg, "f_small", OTheme.c("text"), true))
	col.add_child(ui.card_text("Calendar files (.ics) from Google Calendar, Outlook, a game's event page and similar work. Put the file in /sdcard/OldUI-Go/events or Download on this headset, or paste its web address.", "f_tiny", OTheme.c("text_dim"), true))
	var files = DataS.find_ics()
	col.add_child(UIKit.section("Calendar files on this headset"))
	if files.empty():
		col.add_child(ui.card_text("No .ics files found in: " + PoolStringArray(DataS.ics_dirs()).join(", "), "f_small", OTheme.c("text_dim"), true))
	for p in files:
		var r = UIKit.row(p.get_file(), p.get_base_dir())
		UIKit.add_chevron(r)
		r.connect("pressed", self, "_import_file", [p])
		col.add_child(r)
	col.add_child(UIKit.section("From the web"))
	var wr = UIKit.row("Import from a web address", "https:// link to a .ics calendar")
	UIKit.add_chevron(wr)
	wr.connect("pressed", win, "ask_text", ["Address of the .ics file", "https://", self, "_import_url"])
	col.add_child(wr)

func _import_file(path: String):
	var f = File.new()
	if f.open(path, File.READ) != OK:
		_msg = "Couldn't read " + path.get_file() + ". Allow storage access (Settings > Storage) and try again."
	elif f.get_len() > DataS.MAX_ICS_BYTES:
		f.close()
		_msg = path.get_file() + " is bigger than 1 MB, which is too large for a calendar. Nothing was imported."
	else:
		var txt = f.get_as_text()
		f.close()
		_finish(txt)
	win.show_page("import")

func _import_url(url: String):
	_msg = "Downloading the calendar..."
	win.fetch_ics(url.strip_edges(), self, "_url_done")
	win.show_page("import")

func _url_done(ok: bool, text: String):
	if ok:
		_finish(text)
	else:
		_msg = text
	win.show_page("import")

func _finish(txt: String):
	var res = data.parse_ics(txt)
	if str(res["error"]) != "":
		_msg = str(res["error"])
		return
	var r = data.merge(res["events"])
	_msg = "Imported %d event%s." % [r[0], "" if r[0] == 1 else "s"]
	if r[1] > 0:
		_msg += " %d already in your list were skipped." % r[1]
	if int(res["skipped"]) > 0:
		_msg += " %d couldn't be read (no title or date)." % int(res["skipped"])
	if r[0] == 0 and r[1] == 0 and int(res["skipped"]) == 0:
		_msg = "That calendar has no events in it."
