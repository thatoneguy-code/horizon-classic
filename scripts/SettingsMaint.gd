extends Reference

# Settings pages for OldUI-Go's own upkeep: Notifications, Recovery and Diagnostics, Workspaces.
# "h" is the SettingsPages node (h.col holds the rows, h.main is the launcher).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const OnScreenKeyboardS = preload("res://scripts/OnScreenKeyboard.gd")

const PAGES = ["notifications", "recovery", "workspaces"]
const ICON = {"ok": "OK", "warn": "Check", "fail": "Problem", "info": "Info"}

var _hm = null
var _last_built = ""
var _confirm = ""        # which risky action is waiting for a second tap
var _confirm_t = 0
var _perf_labels = []
var _timer = null

func has_page(id: String) -> bool:
	return id in PAGES

func build(h, id: String):
	_hm = h.main
	if id != _last_built:
		_confirm = ""
	_last_built = id
	call("page_" + id, h)

func _sub(row: Button, text: String):
	var s = row.get_node_or_null("Subtitle")
	if s:
		s.text = text

# a row that needs a second tap within 6 seconds before it does something that can't be undone
func _risky(h, id: String, title: String, sub: String, target: String) -> Button:
	var armed = (_confirm == id and OS.get_ticks_msec() - _confirm_t < 6000)
	var r = UIKit.row("Tap again to confirm: " + title if armed else title, sub)
	r.connect("pressed", self, "_risky_pressed", [h, id, target])
	return r

func _risky_pressed(h, id: String, target: String):
	if _confirm == id and OS.get_ticks_msec() - _confirm_t < 6000:
		_confirm = ""
		call(target, h)
	else:
		_confirm = id
		_confirm_t = OS.get_ticks_msec()
		h.show_page(h.page_id)

# ---------------- Notifications ----------------
# v47-style notification window: see NotifPage.gd for the layout
const NotifPageS = preload("res://scripts/NotifPage.gd")
var _np = NotifPageS.new()

# Settings > Notifications is the switches page (NotifSettings.gd); the list of notices is the bell's own panel
func page_notifications(h):
	load("res://scripts/NotifSettings.gd").build(h)

# the list of notices (bell) and the switches page share these handlers: redraw whichever one is on screen
func _redraw(h):
	h.show_page("notiflist" if h.main.current_tab == "notifs" else "notifications")

func _note_toggle(h, what: String):
	if what == "settings":
		h.main.close_notifications()
		h.main.open_settings_page("notifications")
		return
	_np.filter_open = not _np.filter_open
	_redraw(h)

func _note_filter(h, f: String):
	_np.filter = f
	_np.filter_open = false
	_redraw(h)

func _note_menu(h, id: int):
	_np.open_menu = -1 if _np.open_menu == id else id
	_redraw(h)

func _note_mute(h, kind: String, sw):
	var on = not (sw.has_meta("on") and bool(sw.get_meta("on")))
	sw.set_meta("on", on)
	UIKit.set_switch(sw, on)
	h.main.notifications.set_muted(kind, not on)

func _note_clear_all(h):
	h.main.notifications.clear_all()
	_redraw(h)

# what: open | read | clear | tap (a tap on the card = open if it points somewhere, else mark read)
func _note_do(h, id: int, what: String):
	var n = h.main.notifications
	for it in n.items:
		if it["id"] != id:
			continue
		if what == "tap":
			what = "open" if it["action"] != "" else "read"
		_np.open_menu = -1
		if what == "open":
			n.open_action(it)
			return
		if what == "read":
			n.mark_read(id)
		else:
			n.clear(id)
		_redraw(h)
		return

func _note_mark_or_clear(h):
	var n = h.main.notifications
	if n.unread() > 0:
		n.mark_all_read()
	else:
		n.clear_all()
	_redraw(h)

func _note_clear_read(h):
	h.main.notifications.clear_read()
	_redraw(h)

# ---------------- Recovery and diagnostics ----------------
func page_recovery(h):
	var rec = h.main.recovery
	var safe = rec.safe_mode()
	h.col.add_child(UIKit.section("Recovery"))
	h.col.add_child(h.SYS.switch_row(h, "Safe mode", "Starts with saved window positions, transitions and 3D environments off. Use it if Horizon Classic misbehaves", safe, self, "_set_safe"))
	var rs = UIKit.row("Restart Horizon Classic", "Reloads the launcher without reinstalling")
	rs.connect("pressed", self, "_do_restart", [h])
	h.col.add_child(rs)
	h.col.add_child(UIKit.section("Reset"))
	h.col.add_child(_risky(h, "r_win", "Reset window positions", "Puts the launcher, dock, Files and Camera back where they started", "_do_reset_windows"))
	h.col.add_child(_risky(h, "r_exp", "Reset experimental settings", "Every switch in Experimental goes back to its default", "_do_reset_exp"))
	h.col.add_child(_risky(h, "r_ui", "Reset interface", "Window positions, interface size, menu distance and saved workspaces", "_do_reset_ui"))
	h.col.add_child(_risky(h, "r_all", "Reset everything", "All Horizon Classic settings, then restart. Your apps and files are not touched", "_do_reset_all"))
	h.col.add_child(UIKit.section("Backup"))
	var bk = UIKit.row("Back up settings", "Saves Horizon Classic's settings to " + rec.backup_dir())
	bk.connect("pressed", self, "_do_backup", [h])
	h.col.add_child(bk)
	var rt = UIKit.row("Restore settings", "Brings back the last backup" if rec.has_backup() else "No backup found yet", rec.has_backup())
	if rec.has_backup():
		rt.connect("pressed", self, "_do_restore", [h])
	h.col.add_child(rt)
	h.col.add_child(UIKit.section("Diagnostics"))
	var lp = UIKit.row("Diagnostic log", h.main.pointer_hub.log_path() if h.main.pointer_hub else "", false)
	h.col.add_child(lp)
	var it = UIKit.row("Input diagnostics", "Debug overlay and the Input Test page")
	it.connect("pressed", h, "show_page", ["inputtest"])
	h.col.add_child(it)
	h.col.add_child(UIKit.section("Performance monitor (live)"))
	_perf_labels = []
	for l in rec.perf_lines():
		var r = UIKit.row(l[0], "", false)
		var v = UIKit.add_value(r, l[1])
		v.margin_left = -300
		_perf_labels.append(v)
		h.col.add_child(r)
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.connect("timeout", self, "_perf_tick", [rec])
	h.col.add_child(_timer)
	_timer.start()
	_smooth_section(h)
	h.col.add_child(UIKit.section("Storage monitor"))
	var st = h.get_storage()
	if st:
		h.col.add_child(UIKit.row(h._gb(st["free"]) + " free of " + h._gb(st["total"]), "Shared storage", false))
	else:
		h.col.add_child(UIKit.row("Not available", "Storage size can't be read here (PC preview)", false))
	h.col.add_child(UIKit.section("Environment loading"))
	var ll = h.main.envm.last_load if h.main.envm else {}
	if ll.empty():
		h.col.add_child(UIKit.row("Nothing loaded yet this session", "", false))
	else:
		h.col.add_child(UIKit.row(h.main.envm.display_name(ll["style"]), ("Loaded in %d ms" % ll["ms"]) if ll["ok"] else ("Failed: " + str(ll["error"])), false))
	h.col.add_child(UIKit.section("Compatibility checker"))
	var cc = UIKit.row("Run compatibility check", "Checks what this headset and install can really do")
	cc.connect("pressed", self, "_do_compat", [h])
	h.col.add_child(cc)
	for c in rec.compat:
		var r2 = UIKit.row(c[0], c[2], false)
		UIKit.add_value(r2, ICON.get(c[1], "Info"))
		h.col.add_child(r2)

func _smooth_section(h):
	var pr = h.main.perf_rec
	h.col.add_child(UIKit.section("Smoothness test"))
	h._note("Runs about a minute of scripted actions (idle, 3 windows, layouts, settings pages, every built-in environment), records every frame, and saves a report you can read here or at " + pr.report_path() + ". Don't touch anything while it runs; it puts everything back afterwards.")
	if pr.running:
		var st = UIKit.row("Running: " + pr.status, "Tap to cancel")
		st.connect("pressed", self, "_smooth_cancel", [h])
		h.col.add_child(st)
	else:
		var go = UIKit.row("Run smoothness test", "About one minute" + (". Last result below." if not pr.results.empty() else ""))
		go.connect("pressed", self, "_smooth_run", [h])
		h.col.add_child(go)
	for l in pr.summary_lines():
		h.col.add_child(UIKit.row(l[0], l[1], false))

func _smooth_run(h):
	var pr = h.main.perf_rec
	pr.run()
	h.show_page("recovery")
	pr.connect("finished", self, "_smooth_done", [h], CONNECT_ONESHOT)

func _smooth_cancel(h):
	h.main.perf_rec.cancel()

func _smooth_done(h):
	if is_instance_valid(h) and h.page_id == "recovery":
		h.show_page("recovery")

func _perf_tick(rec):
	var lines = rec.perf_lines()
	for i in range(min(lines.size(), _perf_labels.size())):
		if is_instance_valid(_perf_labels[i]):
			_perf_labels[i].text = lines[i][1]

func _set_safe(on):
	if _host_main():
		_host_main().recovery.set_safe_mode(bool(on))

func _host_main():
	return _hm

func _do_restart(h):
	h.main.recovery.restart()

func _do_reset_windows(h):
	h.main.windows.set_layout("free")
	h.main.windows.reset_all()
	h.main.notify("system", "Window positions reset", "", "")
	h.show_page("recovery")

func _do_reset_exp(h):
	h.main.recovery.reset_experimental()
	h.main.notify("system", "Experimental settings reset", "", "")
	h.show_page("recovery")

func _do_reset_ui(h):
	h.main.recovery.reset_interface()
	h.main.notify("system", "Interface reset", "", "")
	h.show_page("recovery")

func _do_reset_all(h):
	h.main.recovery.reset_everything()
	h.main.recovery.restart()

func _do_backup(h):
	var r = h.main.recovery.backup()
	if r[0] > 0:
		h.main.notify("system", "Settings backed up", "%d files saved to %s" % [r[0], r[1]], "page:recovery")
	else:
		h.main.notify("error", "Backup failed", "Couldn't write to " + str(r[1]) + ". Allow storage for Horizon Classic and try again.", "page:recovery")
	h.show_page("recovery")

func _do_restore(h):
	var n = h.main.recovery.restore()
	h.main.notify("system", "Settings restored" if n > 0 else "Nothing restored", "%d files brought back. Restart Horizon Classic to use them." % n, "page:recovery")
	h.show_page("recovery")

func _do_compat(h):
	h.main.recovery.run_compat()
	h.show_page("recovery")

# ---------------- Workspaces ----------------
var _rename_from = ""

func page_workspaces(h):
	var ws = h.main.workspaces
	h.col.add_child(UIKit.section("Built-in"))
	for i in range(ws.BUILTIN.size()):
		var b = ws.BUILTIN[i]
		var r = UIKit.row(b[0] + " workspace", b[1])
		UIKit.add_value(r, "Load")
		r.connect("pressed", self, "_ws_builtin", [h, i])
		h.col.add_child(r)
	h.col.add_child(UIKit.section("Yours"))
	var save = UIKit.row("Save current windows as a workspace", "Remembers which windows are open, where they are and how big")
	save.connect("pressed", self, "_ws_save", [h])
	h.col.add_child(save)
	var names = ws.names()
	if names.size() == 0:
		h.col.add_child(UIKit.row("No saved workspaces yet", "", false))
	for n in names:
		var r2 = UIKit.row(n, "Tap to load")
		UIKit.add_value(r2, "Load")
		r2.connect("pressed", self, "_ws_load", [h, n])
		h.col.add_child(r2)
		var rn = UIKit.row("Rename " + n, "")
		rn.connect("pressed", self, "_ws_rename_open", [h, n])
		h.col.add_child(rn)
		h.col.add_child(_ws_delete_row(h, n))

func _ws_delete_row(h, n: String) -> Button:
	var armed = (_confirm == "del_" + n and OS.get_ticks_msec() - _confirm_t < 6000)
	var r = UIKit.row("Tap again to delete " + n if armed else "Delete " + n, "")
	r.connect("pressed", self, "_ws_delete", [h, n])
	return r

func _ws_builtin(h, i: int):
	h.main.workspaces.load_builtin(i)
	h.main.notify("system", "Workspace loaded", h.main.workspaces.BUILTIN[i][0], "")

func _ws_load(h, n: String):
	if h.main.workspaces.load_saved(n):
		h.main.notify("system", "Workspace loaded", n, "")

func _ws_save(h):
	var n = 1
	while h.main.workspaces.exists("Workspace " + str(n)):
		n += 1
	h.main.workspaces.save_current("Workspace " + str(n))
	h.show_page("workspaces")

func _ws_delete(h, n: String):
	if _confirm == "del_" + n and OS.get_ticks_msec() - _confirm_t < 6000:
		h.main.workspaces.delete(n)
		_confirm = ""
	else:
		_confirm = "del_" + n
		_confirm_t = OS.get_ticks_msec()
	h.show_page("workspaces")

func _ws_rename_open(h, n: String):
	_rename_from = n
	var old = h.get_node_or_null("RenameBox")
	if old:
		h.remove_child(old)
		old.queue_free()
	var box = Panel.new()
	box.name = "RenameBox"
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(22)
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	box.add_stylebox_override("panel", st)
	var w = min(h.rect_size.x - 60, 940)
	var hh = 80 + 5 * 66 + 4 * 6 + 36
	box.rect_size = Vector2(w, hh)
	box.rect_position = Vector2((h.rect_size.x - w) * 0.5, max(10, h.rect_size.y - hh - 10))
	var field = Label.new()
	field.text = n
	field.rect_position = Vector2(30, 16)
	field.rect_size = Vector2(w - 60, 48)
	field.valign = Label.VALIGN_CENTER
	field.add_font_override("font", load("res://ui/fonts/f_body.tres"))
	field.add_color_override("font_color", OTheme.c("text"))
	box.add_child(field)
	var kb = OnScreenKeyboardS.new()
	kb.rect_position = Vector2(20, 76)
	kb.build(w - 40)
	kb.text = n
	kb.connect("text_changed", self, "_ws_name_typed", [field])
	kb.connect("done", self, "_ws_rename_done", [h, field])
	box.add_child(kb)
	h.add_child(box)

func _ws_name_typed(t: String, field: Label):
	field.text = t

func _ws_rename_done(h, field: Label):
	var ok = h.main.workspaces.rename(_rename_from, field.text)
	var box = h.get_node_or_null("RenameBox")
	if box:
		h.remove_child(box)
		box.queue_free()
	if not ok and field.text != _rename_from:
		h.main.notify("error", "Couldn't rename workspace", "The name is empty or already used.", "page:workspaces")
	h.show_page("workspaces")
