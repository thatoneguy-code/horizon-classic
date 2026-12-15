extends Reference
# The panels the "..." menu opens inside the Library window: See Details, Permissions and plain notices.
# Each is a dimmed overlay with a centred card; tapping outside or "Close" dismisses it.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const PermsD = preload("res://scripts/AppPermsData.gd")

var am = null          # the AppManager node
var _perm_rows = {}
var _perm_note = null

func _init(app_manager):
	am = app_manager

func close(name: String):
	var host = am.get_parent()
	var old = host.get_node_or_null(name) if host else null
	if old:
		host.remove_child(old)
		old.queue_free()

# overlay + card; returns [overlay, card]
func modal(name: String, w: int, h: int) -> Array:
	var host = am.get_parent()
	close(name)
	var ov = Control.new()
	ov.name = name
	ov.anchor_right = 1.0
	ov.anchor_bottom = 1.0
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.connect("gui_input", self, "_outside", [name])
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dim)
	var card = Panel.new()
	card.name = "Card"
	card.add_stylebox_override("panel", UIKit.dialog_style())
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.margin_left = -w / 2
	card.margin_right = w / 2
	card.margin_top = -h / 2
	card.margin_bottom = h / 2
	ov.add_child(card)
	host.add_child(ov)
	return [ov, card]

func _outside(ev, name: String):
	if ev is InputEventMouseButton and ev.pressed:
		close(name)

func _title(card: Control, text: String, sub: String):
	var t = UIKit.label(text, "f_name", OTheme.c("text"))
	t.rect_position = Vector2(28, 22)
	t.rect_size = Vector2(card.margin_right - card.margin_left - 56, 46)
	t.clip_text = true
	card.add_child(t)
	if sub != "":
		var s = UIKit.label(sub, "f_small", OTheme.c("text_dim"))
		s.rect_position = Vector2(28, 66)
		s.rect_size = Vector2(card.margin_right - card.margin_left - 56, 30)
		s.clip_text = true
		card.add_child(s)

func _button(card: Control, text: String, x: int, w: int, primary: bool, target: Object, method: String, args: Array = []) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.margin_top = -86
	b.margin_bottom = -22
	b.margin_left = x
	b.margin_right = x + w
	UIKit.dialog_button(b, primary)
	b.rect_min_size = Vector2(0, 0)
	b.connect("pressed", target, method, args)
	card.add_child(b)
	return b

# ---- plain notice ----
func notice(title: String, text: String):
	var m = modal("AppNoticeOverlay", 760, 360)
	var card = m[1]
	_title(card, title, "")
	var body = UIKit.label(text, "f_body", OTheme.c("text"))
	body.autowrap = true
	body.rect_position = Vector2(28, 80)
	body.rect_size = Vector2(704, 190)
	card.add_child(body)
	_button(card, "OK", 540, 192, true, self, "close", ["AppNoticeOverlay"])

# ---- See Details ----
func details(display_name: String, pkg: String, rec):
	var d = _facts(pkg, rec)
	var rows = d["rows"]
	var h = 150 + rows.size() * 50 + 110
	var m = modal("AppDetailsOverlay", 820, h)
	var card = m[1]
	_title(card, display_name, "Details")
	var y = 108
	for r in rows:
		var k = UIKit.label(str(r[0]), "f_small", OTheme.c("text_dim"))
		k.rect_position = Vector2(28, y)
		k.rect_size = Vector2(250, 40)
		card.add_child(k)
		var v = UIKit.label(str(r[1]), "f_small", OTheme.c("text"))
		v.rect_position = Vector2(290, y)
		v.rect_size = Vector2(500, 40)
		v.clip_text = true
		card.add_child(v)
		y += 50
	if d["android"]:
		_button(card, "Android App info", 28, 300, false, am.menu, "android_info", [display_name, pkg])
	_button(card, "Close", 592, 200, true, self, "close", ["AppDetailsOverlay"])

func _date(ms) -> String:
	var t = OS.get_datetime_from_unix_time(int(float(ms) / 1000.0))
	return "%04d-%02d-%02d" % [t.year, t.month, t.day]

func _size_text(b) -> String:
	var n = float(b)
	if n >= 1048576.0:
		return "%.1f MB" % (n / 1048576.0)
	return "%d KB" % int(n / 1024.0)

# [rows, android?]. Everything comes from PackageManager on the headset; on the PC only what the Library already knows.
func _facts(pkg: String, rec) -> Dictionary:
	var rows = []
	var own = pkg.begins_with("oldui:")
	var role = str(rec.get("role", "user")) if rec != null else "user"
	var kind = {"user": "App", "vr": "VR app", "game": "Game", "system": "System app", "tool": "Launcher"}.get(role, "App")
	if own:
		rows.append(["Type", "Horizon Classic system application"])
		rows.append(["Where", str(rec.get("why", "")).replace("Horizon Classic application (", "").replace(")", "")])
	else:
		rows.append(["Package", pkg])
		var info = {}
		if am.app_plugin != null:
			var r = JSON.parse(str(am.app_plugin.getAppDetailsJson(pkg)))
			if r.error == OK and typeof(r.result) == TYPE_DICTIONARY and r.result.get("ok", false):
				info = r.result
		if info.empty():
			rows.append(["Type", kind])
			rows.append(["Version", str(rec.get("version", "unknown")) if rec != null and str(rec.get("version", "")) != "" else "unknown"])
			rows.append(["More", "Installed-app details are only available on the headset"])
		else:
			rows.append(["Type", kind + ("  (updated system app)" if info.get("updated_system", false) else "")])
			rows.append(["Version", str(info.get("version", "")) + "  (" + str(int(info.get("version_code", 0))) + ")"])
			rows.append(["Installed", _date(info.get("first_install", 0))])
			rows.append(["Last updated", _date(info.get("last_update", 0))])
			rows.append(["App size", _size_text(info.get("apk_bytes", 0))])
			rows.append(["Built for Android", "API " + str(int(info.get("target_sdk", 0))) + "  (needs API " + str(int(info.get("min_sdk", 0))) + "+)"])
			var inst = str(info.get("installer", ""))
			rows.append(["Installed by", inst if inst != "" else "sideloaded / system"])
			rows.append(["Enabled", "Yes" if info.get("enabled", true) else "No"])
		rows.append(["Locked", "Yes - asks for a PIN" if am.locks.is_locked(pkg) else "No"])
	rows.append(["Pinned to dock", "Yes" if am.is_pinned(pkg) else "No"])
	return {"rows": rows, "android": (not own) and am.app_plugin != null}

# ---- Permissions ----
func permissions(display_name: String, pkg: String):
	var pd = am.perms
	pd.refresh()
	var groups = []
	for g in PermsD.ORDER:
		if pd.asked(pkg, g):
			groups.append(g)
	var shown = max(1, groups.size())
	var h = 200 + min(shown, 6) * 76 + 70
	var m = modal("AppPermsOverlay", 820, h)
	var card = m[1]
	_title(card, display_name, "Permissions")
	_perm_rows.clear()
	var sc = ScrollContainer.new()
	sc.rect_position = Vector2(20, 104)
	sc.rect_size = Vector2(780, min(shown, 6) * 76)
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	card.add_child(sc)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.rect_min_size = Vector2(760, 0)
	sc.add_child(col)
	if groups.empty():
		col.add_child(UIKit.row("Nothing to change", "This app doesn't ask for location, microphone, storage or any other permission that Android lets you turn off", false))
	for g in groups:
		var r = UIKit.row(PermsD.NAMES.get(g, g), "", true)
		var sw = UIKit.add_switch(r, pd.allowed(pkg, g))
		r.connect("pressed", self, "_toggle_perm", [display_name, pkg, g, sw])
		col.add_child(r)
	_perm_note = UIKit.label("", "f_small", Color(1, 0.7, 0.45, 1))
	_perm_note.autowrap = true
	_perm_note.rect_position = Vector2(28, h - 188 + 0)
	_perm_note.rect_size = Vector2(764, 0)
	_perm_note.anchor_top = 1.0
	_perm_note.anchor_bottom = 1.0
	_perm_note.margin_top = -168
	_perm_note.margin_bottom = -92
	_perm_note.margin_left = 28
	_perm_note.margin_right = 792
	card.add_child(_perm_note)
	if am.app_plugin != null:
		_button(card, "Android App info", 28, 300, false, am.menu, "android_info", [display_name, pkg])
	_button(card, "Close", 592, 200, true, self, "close", ["AppPermsOverlay"])

func _toggle_perm(display_name: String, pkg: String, group: String, sw: Panel):
	var want = not am.perms.allowed(pkg, group)
	var r = am.perms.set_allowed(pkg, group, want)
	var now = am.perms.allowed(pkg, group)
	if is_instance_valid(sw):
		UIKit.set_switch(sw, now)
	if is_instance_valid(_perm_note):
		_perm_note.text = "" if r == "ok" else PermsD.explain(r)
	am.perms_changed()
