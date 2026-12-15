extends Reference
# The "..." menu on every Library app (v47 order): See Details, Lock, Permissions, Uninstall, Pin to Dock.
# Entries that can't apply (system apps can't be uninstalled; OldUI-Go's own apps have no Android permissions)
# are left out or greyed instead of pretending.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const SysApps = preload("res://scripts/SystemApps.gd")
const PadS = preload("res://scripts/AppLockPad.gd")

var am = null
var _unin_pkg = ""
var _unin_t = 0
var on_done = null     # [object, method] called after a lock/unlock from Settings has finished

func _init(app_manager):
	am = app_manager

func close_menu():
	var host = am.get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("AppMenuOverlay")
	if old:
		host.remove_child(old)
		old.queue_free()

func _outside(ev):
	if ev is InputEventMouseButton and ev.pressed:
		close_menu()

func _item(text: String, enabled: bool = true) -> Button:
	var b = Button.new()
	b.text = text
	b.align = Button.ALIGN_LEFT
	b.rect_min_size = Vector2(0, 58)
	b.disabled = not enabled
	b.add_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_stylebox_override("disabled", StyleBoxEmpty.new())
	var hv = StyleBoxFlat.new()
	hv.bg_color = OTheme.c("overlay_hover")
	hv.set_corner_radius_all(OTheme.rad(12))
	hv.content_margin_left = 18
	b.add_stylebox_override("hover", hv)
	var pr = StyleBoxFlat.new()
	pr.bg_color = OTheme.c("overlay_pressed")
	pr.set_corner_radius_all(OTheme.rad(12))
	pr.content_margin_left = 18
	b.add_stylebox_override("pressed", pr)
	var tc = OTheme.c("text")
	b.add_color_override("font_color_disabled", Color(tc.r, tc.g, tc.b, 0.38))
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, tc)
	return b

func show_menu(display_name: String, pkg: String, rect: Rect2):
	close_menu()
	on_done = null
	var host = am.get_parent()
	if host == null:
		return
	var overlay = Control.new()
	overlay.name = "AppMenuOverlay"
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.connect("gui_input", self, "_outside")
	var menu = Panel.new()
	menu.name = "AppMenu"
	var st = StyleBoxFlat.new()
	st.bg_color = OTheme.c("dialog_bg")
	st.set_corner_radius_all(OTheme.rad(18))
	st.set_border_width_all(1)
	st.border_color = OTheme.c("dialog_border")
	st.shadow_color = Color(0, 0, 0, 0.5)
	st.shadow_size = 16
	menu.add_stylebox_override("panel", st)
	var vb = VBoxContainer.new()
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.margin_left = 10
	vb.margin_right = -10
	vb.margin_top = 10
	vb.margin_bottom = -10
	vb.add_constant_override("separation", 4)
	menu.add_child(vb)
	var title = Label.new()
	title.text = display_name
	title.clip_text = true
	title.rect_min_size = Vector2(0, 44)
	title.valign = Label.VALIGN_CENTER
	title.add_font_override("font", load("res://ui/fonts/f_small.tres"))
	title.add_color_override("font_color", OTheme.c("text_dim"))
	vb.add_child(title)
	var own = pkg.begins_with("oldui:")
	var rec = am.find_app(pkg)
	var role = str(rec.get("role", SysApps.ROLE_USER)) if rec != null else SysApps.ROLE_USER
	var n = 0
	var d = _item("See Details")
	d.connect("pressed", self, "on_details", [display_name, pkg])
	vb.add_child(d)
	n += 1
	if not own:
		var lk = _item("Remove Lock" if am.locks.is_locked(pkg) else "Lock")
		lk.connect("pressed", self, "on_lock", [display_name, pkg])
		vb.add_child(lk)
		var pm = _item("Permissions")
		pm.connect("pressed", self, "on_permissions", [display_name, pkg])
		vb.add_child(pm)
		n += 2
		if role == SysApps.ROLE_SYSTEM:
			vb.add_child(_item("Uninstall (system app)", false))
		else:
			var un = _item("Uninstall")
			un.connect("pressed", self, "on_uninstall", [display_name, pkg, un])
			vb.add_child(un)
		n += 1
	var pinned = am.is_pinned(pkg)
	var full = (not pinned) and am.pinned_packages.size() >= am.MAX_PINS
	var pin_text = "Unpin from Dock" if pinned else ("Dock is full (5) - unpin an app first" if full else "Pin to Dock")
	var pin_btn = _item(pin_text, pinned or not full)
	pin_btn.connect("pressed", self, "on_pin", [pkg, not pinned])
	vb.add_child(pin_btn)
	n += 1
	var menu_w = 400
	var menu_h = 20 + 44 + n * 62 + 4
	menu.rect_size = Vector2(menu_w, menu_h)
	var origin = host.get_global_rect().position
	var pos = rect.position - origin
	var x = pos.x + rect.size.x - menu_w
	var y = pos.y + rect.size.y + 6
	x = clamp(x, 10, max(10, host.rect_size.x - menu_w - 10))
	if y + menu_h > host.rect_size.y - 10:
		y = pos.y - menu_h - 6
	y = clamp(y, 10, max(10, host.rect_size.y - menu_h - 10))
	menu.rect_position = Vector2(x, y)
	overlay.add_child(menu)
	host.add_child(overlay)

# ---- entries ----
func on_details(display_name: String, pkg: String):
	close_menu()
	# OldUI-Go's own apps have no Store page: they keep the small details card
	if pkg.begins_with("oldui:"):
		am.panels.details(display_name, pkg, am.find_app(pkg))
		return
	am.emit_signal("store_details_requested", pkg, display_name)

func on_permissions(display_name: String, pkg: String):
	close_menu()
	am.emit_signal("app_permissions_requested", pkg, display_name)

func on_pin(pkg: String, make_pinned: bool):
	close_menu()
	am.emit_signal("pin_toggled", pkg, make_pinned)

func android_info(display_name: String, pkg: String):
	if am.app_plugin == null:
		am.panels.notice(display_name, "Package: " + pkg + "\n\nAndroid's App info screen only opens on the headset.")
		return
	var r = str(am.app_plugin.launchAppInfo(pkg))
	if r != "ok":
		am.panels.notice(display_name, "Couldn't open App info (" + r + ").")

# ---- Lock ----
func on_lock(display_name: String, pkg: String):
	close_menu()
	if am.locks.is_locked(pkg):
		ask_pin("Remove the lock from " + display_name, self, "_unlock_ok", [pkg])
		return
	if am.locks.has_pin():
		_do_lock(pkg, true)
		return
	ask_pin("Choose a PIN for locked apps", self, "_pin_created", [pkg], "create")

func _pin_created(ok, pkg: String):
	if ok:
		_do_lock(pkg, true)

func _unlock_ok(ok, pkg: String):
	if ok:
		_do_lock(pkg, false)

func _do_lock(pkg: String, on: bool):
	am.locks.set_locked(pkg, on)
	am._rebuild_ui()
	am.emit_signal("apps_changed")
	_finished()

func _finished():
	if on_done != null and is_instance_valid(on_done[0]):
		var cb = on_done
		on_done = null
		cb[0].call(cb[1])

# keypad over the Library window; calls target.method(ok, args...) when it finishes
func ask_pin(heading: String, target: Object, method: String, args: Array, mode: String = "check"):
	var host = am.get_parent()
	if host == null:
		return
	var old = host.get_node_or_null("AppLockPad")
	if old:
		host.remove_child(old)
		old.queue_free()
	var pad = Control.new()
	pad.set_script(PadS)
	host.add_child(pad)
	pad.setup(am.locks, mode, heading)
	pad.connect("finished", target, method, args)

# called by the launch path: true = go ahead, false = a PIN prompt was opened (it launches after the right PIN)
func allow_launch(display_name: String, pkg: String) -> bool:
	if pkg.begins_with("oldui:") or not am.locks.is_locked(pkg):
		return true
	am.emit_signal("library_wanted")
	ask_pin(display_name + " is locked", self, "_launch_after_pin", [display_name, pkg])
	return false

func _launch_after_pin(ok, display_name: String, pkg: String):
	if ok:
		am._launch_unlocked(display_name, pkg)

# ---- Uninstall: first tap arms, second tap (within 6 s) uninstalls ----
func on_uninstall(display_name: String, pkg: String, btn):
	if _unin_pkg != pkg or OS.get_ticks_msec() - _unin_t > 6000:
		_unin_pkg = pkg
		_unin_t = OS.get_ticks_msec()
		if btn and is_instance_valid(btn):
			btn.text = "Tap again to uninstall"
		return
	_unin_pkg = ""
	close_menu()
	uninstall_confirmed(display_name, pkg)

# the confirmation tap has happened: ask for the PIN first when the app is locked
func uninstall_confirmed(display_name: String, pkg: String):
	if am.locks.is_locked(pkg):
		ask_pin(display_name + " is locked", self, "_uninstall_after_pin", [display_name, pkg])
		return
	_uninstall_now(display_name, pkg)

func _uninstall_after_pin(ok, display_name: String, pkg: String):
	if ok:
		_uninstall_now(display_name, pkg)

func _uninstall_now(display_name: String, pkg: String):
	var plugin = am.app_plugin
	if plugin == null:
		am.panels.notice(display_name, "Uninstalling only works on the headset.")
		return
	var r = str(plugin.uninstallApp(pkg))
	if r == "ok":
		if am.locks.is_locked(pkg):
			am.locks.set_locked(pkg, false)
		am.refresh_app_list()
		am.panels.notice(display_name, "Uninstalled.")
		return
	if r == "self" or r == "protected":
		am.panels.notice(display_name, "This app can't be removed from here.")
		return
	# the silent route needs the local adbd; fall back to Android's own confirmation dialog
	var r2 = str(plugin.uninstallViaSystem(pkg))
	if r2 == "ok":
		am.panels.notice(display_name, "Android is asking you to confirm. Come back to the Library and it refreshes when you return.")
	else:
		am.panels.notice(display_name, "Couldn't uninstall (" + r + ", then " + r2 + ").")
