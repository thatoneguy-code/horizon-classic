extends Node

# One notification centre for OldUI-Go itself (downloads, installs, storage warnings, errors, environment problems,
# system notices, updates). It does NOT show phone or Meta notifications - those need Meta's online services.
# Anything can post with main.notify(kind, title, body, action). action = "page:<settings page>" | "tab:<tab>" | "".

signal changed

const PATH = "user://notifications.json"
const MAX = 60
const KINDS = {"system": "System", "storage": "Storage", "error": "Error", "env": "Environment",
	"update": "Update", "download": "Download", "install": "Install", "event": "Events"}

var main = null
var muted = []            # kinds the user switched off (settings.cfg notify/muted); errors can't be muted
var items = []
var _next = 1
# Do Not Disturb (Stage Z.4): while it is on (by hand, or inside the daily hours) new notices are still kept in the list,
# but they are filed as read, so the dock bell shows no count. Errors are kept unread, as muted kinds can't hide them either.
var dnd = false
var dnd_sched = false
var dnd_from = 22        # hour of day, 0-23
var dnd_to = 7
var popups = true         # Stage Z.6: a small banner (NotifToast.gd) for each new notice, unless Do Not Disturb is on

func setup(m):
	main = m
	name = "Notifications"
	_load()
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		muted = Array(cfg.get_value("notify", "muted", []))
		dnd = bool(cfg.get_value("notify", "dnd", false))
		dnd_sched = bool(cfg.get_value("notify", "dnd_sched", false))
		dnd_from = int(cfg.get_value("notify", "dnd_from", 22))
		dnd_to = int(cfg.get_value("notify", "dnd_to", 7))
		popups = bool(cfg.get_value("notify", "popups", true))

func is_muted(kind: String) -> bool:
	return kind != "error" and kind in muted

func set_muted(kind: String, on: bool):
	if kind == "error":
		return
	if on and not (kind in muted):
		muted.append(kind)
	elif not on:
		muted.erase(kind)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("notify", "muted", muted)
	cfg.save("user://settings.cfg")

func set_popups(on: bool):
	popups = on
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("notify", "popups", on)
	cfg.save("user://settings.cfg")

func dnd_active() -> bool:
	return dnd or (dnd_sched and in_hours(int(OS.get_datetime()["hour"])))

func in_hours(h: int) -> bool:
	if dnd_from == dnd_to:
		return false
	if dnd_from < dnd_to:
		return h >= dnd_from and h < dnd_to
	return h >= dnd_from or h < dnd_to      # overnight, e.g. 22 to 7

func set_dnd(on: bool):
	dnd = on
	_save_dnd()

func set_dnd_sched(on: bool):
	dnd_sched = on
	_save_dnd()

func set_dnd_hours(from_h: int, to_h: int):
	dnd_from = posmod(from_h, 24)
	dnd_to = posmod(to_h, 24)
	_save_dnd()

func _save_dnd():
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("notify", "dnd", dnd)
	cfg.set_value("notify", "dnd_sched", dnd_sched)
	cfg.set_value("notify", "dnd_from", dnd_from)
	cfg.set_value("notify", "dnd_to", dnd_to)
	cfg.save("user://settings.cfg")
	emit_signal("changed")

func age_short(t: int) -> String:
	var d = OS.get_unix_time() - t
	if d < 60:
		return "now"
	if d < 3600:
		return str(d / 60) + "m"
	if d < 86400:
		return str(d / 3600) + "h"
	return str(d / 86400) + "d"

func post(kind: String, title: String, body: String = "", action: String = "") -> int:
	if is_muted(kind):
		return -1
	# the same unread message within a minute is not repeated
	var now = OS.get_unix_time()
	for it in items:
		if not it["read"] and it["title"] == title and it["body"] == body and now - it["t"] < 60:
			return it["id"]
	var it2 = {"id": _next, "t": now, "kind": kind, "title": title, "body": body, "action": action, "read": dnd_active() and kind != "error"}
	_next += 1
	items.push_front(it2)
	while items.size() > MAX:
		items.pop_back()
	_save()
	emit_signal("changed")
	if main and main.pointer_hub:
		main.pointer_hub.log_event("NOTE", "%s: %s" % [kind, title])
	if popups and not it2["read"] and main != null and main.get("notif_toast") != null:
		main.notif_toast.show_note(it2)
	return it2["id"]

func unread() -> int:
	var n = 0
	for it in items:
		if not it["read"]:
			n += 1
	return n

func mark_read(id: int):
	for it in items:
		if it["id"] == id:
			it["read"] = true
	_save()
	emit_signal("changed")

func mark_all_read():
	for it in items:
		it["read"] = true
	_save()
	emit_signal("changed")

func clear(id: int):
	for i in range(items.size()):
		if items[i]["id"] == id:
			items.remove(i)
			break
	_save()
	emit_signal("changed")

func clear_read():
	var keep = []
	for it in items:
		if not it["read"]:
			keep.append(it)
	items = keep
	_save()
	emit_signal("changed")

func clear_all():
	items.clear()
	_save()
	emit_signal("changed")

# opens the page / tab a notification points at
func open_action(it: Dictionary):
	mark_read(it["id"])
	var a = str(it["action"])
	if main == null or a == "":
		return
	main.close_notifications()
	if a.begins_with("page:"):
		main.open_settings_page(a.substr(5))
	elif a.begins_with("tab:"):
		main._on_Tab_pressed(a.substr(4))

func age_text(t: int) -> String:
	var d = OS.get_unix_time() - t
	if d < 60:
		return "just now"
	if d < 3600:
		return str(d / 60) + " min ago"
	if d < 86400:
		return str(d / 3600) + " h ago"
	return str(d / 86400) + " d ago"

func _save():
	var f = File.new()
	if f.open(PATH, File.WRITE) == OK:
		f.store_string(to_json({"next": _next, "items": items}))
		f.close()

func _load():
	var f = File.new()
	if not f.file_exists(PATH) or f.open(PATH, File.READ) != OK:
		return
	var r = parse_json(f.get_as_text())
	f.close()
	if typeof(r) != TYPE_DICTIONARY:
		return
	_next = int(r.get("next", 1))
	items = []
	for it in r.get("items", []):
		if typeof(it) == TYPE_DICTIONARY and it.has("id") and it.has("title"):
			items.append({"id": int(it["id"]), "t": int(it.get("t", 0)), "kind": str(it.get("kind", "system")),
				"title": str(it["title"]), "body": str(it.get("body", "")), "action": str(it.get("action", "")), "read": bool(it.get("read", false))})
