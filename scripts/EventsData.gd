extends Reference

# Stage YX.2: what the Events app knows. Meta's own events service (the listing of developer events, friends' "interested" counts, deep links) needs Meta's servers and an
# account, and it is not something an independent launcher can read, so this file never pretends to have it. Events here are ones the person adds, or that come from
# a calendar file (.ics) they import. Everything is stored on this headset in user://events.json. Times are stored in UTC and shown in the headset's own time zone.

const FILE = "user://events.json"
const MAX_EVENTS = 300
const MAX_ICS_BYTES = 1048576
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

var events = []
var loaded = false
var last_error = ""

func load_all():
	events = []
	loaded = true
	var f = File.new()
	if not f.file_exists(FILE):
		return
	if f.open(FILE, File.READ) != OK:
		last_error = "Couldn't read the saved events."
		return
	var r = JSON.parse(f.get_as_text())
	f.close()
	if r.error != OK or typeof(r.result) != TYPE_DICTIONARY:
		last_error = "The saved events file was damaged, so it was left alone and the list starts empty."
		return
	for e in r.result.get("events", []):
		if typeof(e) == TYPE_DICTIONARY and e.has("id") and e.has("title") and e.has("start"):
			events.append(e)

func save_all() -> bool:
	var f = File.new()
	if f.open(FILE + ".tmp", File.WRITE) != OK:
		last_error = "Couldn't save the events."
		return false
	f.store_string(JSON.print({"events": events}))
	f.close()
	var d = Directory.new()
	if d.file_exists(FILE):
		d.remove(FILE)
	d.rename(FILE + ".tmp", FILE)
	return true

func find(id: String):
	for e in events:
		if str(e["id"]) == id:
			return e
	return null

func new_id() -> String:
	return str(OS.get_unix_time()) + "-" + str(randi() % 100000)

func add(e: Dictionary) -> bool:
	if events.size() >= MAX_EVENTS:
		last_error = "That's the most events the list holds (" + str(MAX_EVENTS) + "). Delete some first."
		return false
	events.append(e)
	return save_all()

func remove(id: String):
	for i in range(events.size()):
		if str(events[i]["id"]) == id:
			events.remove(i)
			break
	save_all()

func set_state(id: String, state: String):
	var e = find(id)
	if e != null:
		e["state"] = state if str(e.get("state", "")) != state else ""
		save_all()

# ---------- time ----------
static func bias_sec() -> int:
	return int(OS.get_time_zone_info().get("bias", 0)) * 60

static func now() -> int:
	return int(OS.get_unix_time())

static func local_dt(utc: int) -> Dictionary:
	return OS.get_datetime_from_unix_time(utc + bias_sec())

static func from_local(y: int, mo: int, d: int, h: int, mi: int) -> int:
	return int(OS.get_unix_time_from_datetime({"year": y, "month": mo, "day": d, "hour": h, "minute": mi, "second": 0})) - bias_sec()

static func fmt_time(utc: int) -> String:
	var t = local_dt(utc)
	var h = int(t["hour"])
	return "%d:%02d %s" % [(h + 11) % 12 + 1, int(t["minute"]), "AM" if h < 12 else "PM"]

static func fmt_date(utc: int) -> String:
	var t = local_dt(utc)
	return "%s, %s %d" % [DAYS[int(t["weekday"])], MONTHS[int(t["month"]) - 1], int(t["day"])]

static func fmt_range(e) -> String:
	var s = int(e["start"])
	var en = int(e.get("end", 0))
	if bool(e.get("allday", false)):
		return fmt_date(s) + ", all day"
	var out = fmt_date(s) + " at " + fmt_time(s)
	if en > s:
		var a = local_dt(s)
		var b = local_dt(en)
		if a["day"] == b["day"] and a["month"] == b["month"]:
			out += " to " + fmt_time(en)
		else:
			out += " to " + fmt_date(en) + " " + fmt_time(en)
	return out

static func status_of(e, at: int) -> String:
	var s = int(e["start"])
	var en = int(e.get("end", 0))
	if en <= s:
		en = s + 3600
	if at < s:
		return "upcoming"
	if at <= en:
		return "live"
	return "past"

static func until_text(e, at: int) -> String:
	var st = status_of(e, at)
	if st == "live":
		return "Happening now"
	if st == "past":
		return "Ended"
	var m = int(ceil((int(e["start"]) - at) / 60.0))
	if m < 60:
		return "Starts in " + str(m) + " min"
	if m < 2880:
		return "Starts in " + str(int(ceil(m / 60.0))) + " h"
	return "In " + str(int(m / 1440)) + " days"

func list(tab: String, at: int) -> Array:
	var out = []
	for e in events:
		var st = status_of(e, at)
		var s = str(e.get("state", ""))
		var ok = false
		match tab:
			"upcoming":
				ok = st != "past"
			"going":
				ok = s == "going" and st != "past"
			"interested":
				ok = s == "interested" and st != "past"
			"past":
				ok = st == "past"
		if ok:
			out.append(e)
	out.sort_custom(self, "_by_start_desc" if tab == "past" else "_by_start")
	return out

func _by_start(a, b) -> bool:
	return int(a["start"]) < int(b["start"])

func _by_start_desc(a, b) -> bool:
	return int(a["start"]) > int(b["start"])

# ---------- calendar files (.ics) ----------
static func ics_dirs() -> Array:
	return ["/sdcard/OldUI-Go/events", "/sdcard/Download", "user://events"] if OS.get_name() == "Android" else ["user://events"]

static func find_ics() -> Array:
	var out = []
	for dpath in ics_dirs():
		var d = Directory.new()
		if d.open(dpath) != OK:
			continue
		d.list_dir_begin(true, true)
		var n = d.get_next()
		while n != "":
			if not d.current_is_dir() and n.to_lower().ends_with(".ics"):
				out.append(dpath + "/" + n)
			n = d.get_next()
		d.list_dir_end()
	out.sort()
	return out

# parses VEVENTs: SUMMARY, DTSTART, DTEND, DESCRIPTION, LOCATION, URL. Returns {events:[...], skipped:int, error:""}
func parse_ics(text: String) -> Dictionary:
	var res = {"events": [], "skipped": 0, "error": ""}
	text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\n ", "").replace("\n\t", "")
	if text.find("BEGIN:VCALENDAR") < 0:
		res["error"] = "This doesn't look like a calendar (.ics) file."
		return res
	var cur = null
	for line in text.split("\n"):
		var l = line.strip_edges(false, true)
		if l == "BEGIN:VEVENT":
			cur = {}
		elif l == "END:VEVENT":
			if cur != null:
				var e = _from_vevent(cur)
				if e.empty():
					res["skipped"] += 1
				else:
					res["events"].append(e)
			cur = null
		elif cur != null and l.find(":") > 0:
			var colon = l.find(":")
			var key = l.substr(0, colon).split(";")[0].to_upper()
			cur[key] = l.substr(colon + 1)
	return res

func _from_vevent(v: Dictionary) -> Dictionary:
	var s = _ics_time(str(v.get("DTSTART", "")))
	if s <= 0 or str(v.get("SUMMARY", "")).strip_edges() == "":
		return {}
	var en = _ics_time(str(v.get("DTEND", "")))
	var allday = str(v.get("DTSTART", "")).strip_edges().length() == 8
	if allday:
		en = s + 86400
	return {"allday": allday, "id": new_id(), "title": _unesc(str(v["SUMMARY"])).left(80), "desc": _unesc(str(v.get("DESCRIPTION", ""))).left(600),
		"loc": _unesc(str(v.get("LOCATION", ""))).left(120), "url": str(v.get("URL", "")).left(300), "start": s, "end": en if en > s else s + 3600,
		"app": "", "package": "", "state": "", "source": "ics", "notified": false}

static func _unesc(t: String) -> String:
	return t.replace("\\n", "\n").replace("\\N", "\n").replace("\\,", ",").replace("\\;", ";").replace("\\\\", "\\")

# 20261231T190000Z (UTC), 20261231T190000 (this headset's time), 20261231 (all day, this headset's time)
static func _ics_time(t: String) -> int:
	t = t.strip_edges()
	var z = t.ends_with("Z")
	t = t.replace("Z", "")
	if t.length() < 8 or not t.substr(0, 8).is_valid_integer():
		return 0
	var y = int(t.substr(0, 4))
	var mo = int(t.substr(4, 2))
	var d = int(t.substr(6, 2))
	var hh = 0
	var mi = 0
	if t.length() >= 15 and t.substr(8, 1) == "T":
		hh = int(t.substr(9, 2))
		mi = int(t.substr(11, 2))
	if y < 1970 or mo < 1 or mo > 12 or d < 1 or d > 31:
		return 0
	var u = int(OS.get_unix_time_from_datetime({"year": y, "month": mo, "day": d, "hour": hh, "minute": mi, "second": 0}))
	return u if z else u - bias_sec()

# add parsed events that are not already in the list (same title and start). Returns [added, duplicates]
func merge(parsed: Array) -> Array:
	var added = 0
	var dup = 0
	for e in parsed:
		var same = false
		for o in events:
			if str(o["title"]) == str(e["title"]) and int(o["start"]) == int(e["start"]):
				same = true
				break
		if same:
			dup += 1
		elif events.size() < MAX_EVENTS:
			events.append(e)
			added += 1
	save_all()
	return [added, dup]
