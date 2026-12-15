extends Reference

# Stage YX.2: the status card on a Store product page: what is happening to this app right now (downloading with a
# progress bar and speed, paused, failed with the reason, checking, installing, installed ...) and the buttons that
# belong to that state. refresh() updates the bar and the text in place so the page doesn't flicker while a file arrives.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const COLORS = {"ok": Color(0.35, 0.8, 0.45, 1), "warn": Color(1, 0.8, 0.4, 1), "bad": Color(0.9, 0.45, 0.45, 1)}

var act = null
var a = null
var _title = null
var _detail = null
var _fill = null
var _phase = ""

func _btn(text: String, method: String, args: Array, primary: bool = false) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.rect_min_size = Vector2(190, 50)
	b.add_font_override("font", UIKit.font("f_small"))
	if primary:
		UIKit.style_button(b, UIKit.blue(), OTheme.c("accent_hover"), Color(0.03, 0.25, 0.68, 1), 60)
	else:
		UIKit.style_button(b, OTheme.c("field"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 60)
	b.connect("pressed", act, method, args)
	return b

func phase_of(app) -> String:
	return str(act.view(app)[0])

func build(col: Control, app, actions):
	act = actions
	a = app
	var v = act.view(a)
	_phase = str(v[0])
	var lines = []
	for l in act.compat(a)["lines"]:
		if l[1] != "ok":
			lines.append(l)
	if _phase == "idle" or _phase == "installed":
		_notes(col, lines if _phase == "idle" else [])
		if _phase == "installed":
			_installed_card(col, v)
		return
	var card = PanelContainer.new()
	var sb = UIKit.flat(OTheme.c("card"), 20)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	card.add_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(card)
	var box = VBoxContainer.new()
	box.add_constant_override("separation", 10)
	card.add_child(box)
	_title = UIKit.label(str(v[1]), "f_name", OTheme.c("text"))
	_title.autowrap = true
	box.add_child(_title)
	if str(v[2]) != "" or _phase == "downloading":
		_detail = UIKit.label(str(v[2]), "f_tiny", OTheme.c("text_dim"))
		_detail.name = "Detail"
		_detail.autowrap = true
		box.add_child(_detail)
		act._status_row = _detail.get_parent()
	if float(v[3]) >= 0.0 or _phase == "downloading":
		var track = Panel.new()
		track.rect_min_size = Vector2(0, 14)
		track.add_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 0.14), 7))
		box.add_child(track)
		_fill = Panel.new()
		_fill.anchor_bottom = 1.0
		_fill.anchor_right = max(0.0, float(v[3]))
		_fill.add_stylebox_override("panel", UIKit.flat(UIKit.blue(), 7))
		track.add_child(_fill)
	if _phase == "ready" and act.confirm_armed():
		var warn = UIKit.label("Installing changes your headset. Tap Install again to confirm; Android will ask once more.", "f_tiny", COLORS["warn"])
		warn.autowrap = true
		box.add_child(warn)
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 12)
	box.add_child(row)
	var id = str(a["id"])
	match _phase:
		"downloading":
			if not act.dl.is_active() and act._bundle == null:
				pass
			row.add_child(_btn("Pause", "pause", []))
			row.add_child(_btn("Cancel", "cancel_download", []))
		"partial":
			row.add_child(_btn("Delete partial download", "cancel_download", []))
		"ready":
			row.add_child(_btn("Delete download", "delete_file", [id]))
		"failed":
			row.add_child(_btn("Start over", "start_over", [id]))
			if str(a.get("source_url", "")) != "":
				row.add_child(_btn("Developer's page", "open_source_page", [id]))
		"install_failed":
			if act._dl_code == "signature":
				row.add_child(_btn("Uninstall the installed copy", "uninstall_installed", []))
			# "Allow installing" buttons were removed from here: no in-headset route worked on the user's Go, so the Store shows the PC steps (UNKNOWN_HELP); the buttons stay on Settings > Developer
		"no_source":
			if str(a.get("source_url", "")) != "":
				row.add_child(_btn("Open the developer's page", "open_source_page", [id]))
	if row.get_child_count() == 0:
		box.remove_child(row)
		row.queue_free()
	_notes(col, lines if _phase in ["ready", "incompatible", "partial", "failed", "no_source"] else [])

func _installed_card(col: Control, v: Array):
	var row = HBoxContainer.new()
	row.add_constant_override("separation", 12)
	var l = UIKit.label(str(v[1]), "f_small", COLORS["ok"])
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_btn("Uninstall", "uninstall_app", [a]))
	col.add_child(row)

func _notes(col: Control, lines: Array):
	for l in lines:
		var nl = UIKit.label(str(l[0]), "f_tiny", COLORS.get(str(l[1]), OTheme.c("text_dim")))
		nl.autowrap = true
		col.add_child(nl)

# live update of the bar and text; returns false when the state changed so the page must be rebuilt
func refresh() -> bool:
	if a == null or act == null:
		return true
	var v = act.view(a)
	if str(v[0]) != _phase:
		return false
	if _title != null and is_instance_valid(_title):
		_title.text = str(v[1])
	if _detail != null and is_instance_valid(_detail):
		_detail.text = str(v[2])
	if _fill != null and is_instance_valid(_fill):
		_fill.anchor_right = max(0.0, float(v[3]))
		_fill.margin_right = 0
	return true
