extends Reference
# Settings > Apps, laid out like the Quest's Privacy settings: left list Permissions / App Locks / Installed Apps.
#   permissions   Location, Microphone, Storage with "N of M apps allowed"  ->  perm_location / perm_microphone / perm_storage
#   applocks      "Select Apps to Lock": Select All, filter, one switch per app (the PIN lock from the "..." menu)
#   installed_apps  every app with a chevron  ->  appitem (details, lock, permissions, pin, uninstall for that app)

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Cats = preload("res://scripts/SettingsCats.gd")
const PermsD = preload("res://scripts/AppPermsData.gd")
const SysApps = preload("res://scripts/SystemApps.gd")
const PAGES = ["permissions", "perm_location", "perm_microphone", "perm_storage", "applocks", "installed_apps", "appitem", "appperms"]

var h = null
var item_pkg = ""
var item_name = ""
var lock_filter = 0       # 0 all, 1 locked, 2 not locked
var _msg = null

func has_page(id: String) -> bool:
	return id in PAGES

func page_title(id: String) -> String:
	if id == "appitem":
		return item_name
	if id == "appperms":
		return item_name + " permissions"
	return ""

func build(host, id: String):
	h = host
	if id == "permissions":
		_permissions()
	elif id.begins_with("perm_"):
		_group(id.substr(5).to_upper())
	elif id == "applocks":
		_locks()
	elif id == "installed_apps":
		_installed()
	elif id == "appperms":
		_app_perms()
	else:
		_item()

# every real app (not OldUI-Go's own windows, not launcher plumbing), user apps first
func _apps(include_system: bool = true) -> Array:
	var am = h.main.app_manager
	var out = []
	for a in am.apps_data:
		if a.get("own", false):
			continue
		var r = str(a.get("role", SysApps.ROLE_USER))
		if r == SysApps.ROLE_TOOL or (r == SysApps.ROLE_SYSTEM and not include_system):
			continue
		out.append(a)
	out.sort_custom(self, "_by_name")
	return out

func _by_name(a, b) -> bool:
	return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()

func _pkgs(list: Array) -> Array:
	var out = []
	for a in list:
		out.append(str(a.get("package", "")))
	return out

func _note_pc():
	if h.main.app_manager.perms.mock:
		h._note("PC preview: there is no Android here, so these permission states are stand-ins. On the headset they are read from Android.", Color(1, 0.75, 0.4, 1))

# ---------------- Permissions ----------------
func _permissions():
	var am = h.main.app_manager
	am.perms.refresh()
	var pk = _pkgs(_apps())
	h._note("See which apps ask for each permission and choose what they may use.")
	for g in PermsD.SHOWN:
		var r = UIKit.row(PermsD.NAMES[g], am.perms.summary(g, pk))
		UIKit.add_chevron(r)
		r.connect("pressed", h, "show_page", ["perm_" + g.to_lower()])
		h.col.add_child(r)
	_note_pc()

func _group(g: String):
	var am = h.main.app_manager
	am.perms.refresh()
	h._note(PermsD.WHAT.get(g, ""))
	var list = []
	for a in _apps():
		if am.perms.asked(str(a.get("package", "")), g):
			list.append(a)
	h.col.add_child(UIKit.section(am.perms.summary(g, _pkgs(list))))
	_msg = UIKit.label("", "f_small", Color(1, 0.7, 0.45, 1))
	_msg.autowrap = true
	h.col.add_child(_msg)
	if list.empty():
		h._note("No app on this headset asks for this permission.")
	for a in list:
		var pkg = str(a.get("package", ""))
		var r = _app_row(a, "", true)
		var sw = UIKit.add_switch(r, am.perms.allowed(pkg, g))
		r.connect("pressed", self, "_flip_perm", [pkg, g, sw])
		h.col.add_child(r)
	_note_pc()
	if am.app_plugin != null:
		h._note("If Android refuses a change here, open the app's Android App info screen from Installed Apps.")

func _flip_perm(pkg: String, g: String, sw: Panel):
	var am = h.main.app_manager
	var want = not am.perms.allowed(pkg, g)
	var r = am.perms.set_allowed(pkg, g, want)
	UIKit.set_switch(sw, am.perms.allowed(pkg, g))
	if is_instance_valid(_msg):
		_msg.text = "" if r == "ok" else PermsD.explain(r)

# ---------------- App Locks ----------------
func _locks():
	var am = h.main.app_manager
	var all = _apps()
	h.col.add_child(UIKit.section("Select Apps to Lock"))
	h._note("Locked apps ask for a 4-digit PIN when you open them from Horizon Classic (Library, dock or search). This doesn't stop another launcher or adb from starting them.")
	var every = true
	for a in all:
		if not am.locks.is_locked(str(a.get("package", ""))):
			every = false
	var sel = UIKit.row("Unlock All Apps" if (every and not all.empty()) else "Select All", "")
	sel.connect("pressed", self, "_select_all", [not every])
	h.col.add_child(sel)
	h.col.add_child(Cats.dropdown_row(h, "Show", "", ["All", "Locked", "Not locked"], lock_filter, self, "_pick_filter"))
	if am.locks.has_pin():
		var cp = UIKit.row("Change PIN", "")
		UIKit.add_chevron(cp)
		cp.connect("pressed", self, "_change_pin")
		h.col.add_child(cp)
	var shown = 0
	for a in all:
		var pkg = str(a.get("package", ""))
		var on = am.locks.is_locked(pkg)
		if (lock_filter == 1 and not on) or (lock_filter == 2 and on):
			continue
		var r = _app_row(a, "", true)
		UIKit.add_switch(r, on)
		r.connect("pressed", self, "_flip_lock", [str(a.get("name", pkg)), pkg])
		h.col.add_child(r)
		shown += 1
	if shown == 0:
		h._note("No apps to show.")

func _pick_filter(i):
	lock_filter = i
	h.show_page("applocks")

func _flip_lock(display_name: String, pkg: String):
	var m = h.main.app_manager.menu
	m.on_done = [self, "_refresh_locks"]
	m.on_lock(display_name, pkg)

func _refresh_locks():
	if h.page_id == "applocks":
		h.show_page("applocks")

func _select_all(lock_them: bool):
	var am = h.main.app_manager
	var pk = _pkgs(_apps())
	if lock_them:
		if am.locks.has_pin():
			am.locks.set_many(pk, true)
			_after_bulk()
		else:
			am.menu.ask_pin("Choose a PIN for locked apps", self, "_bulk_created", [pk], "create")
	else:
		am.menu.ask_pin("Unlock all apps", self, "_bulk_unlock", [pk])

func _bulk_created(ok, pk: Array):
	if ok:
		h.main.app_manager.locks.set_many(pk, true)
		_after_bulk()

func _bulk_unlock(ok, pk: Array):
	if ok:
		h.main.app_manager.locks.set_many(pk, false)
		_after_bulk()

func _after_bulk():
	var am = h.main.app_manager
	am._rebuild_ui()
	am.emit_signal("apps_changed")
	_refresh_locks()

func _change_pin():
	var am = h.main.app_manager
	am.menu.ask_pin("Enter your current PIN", self, "_pin_checked", [])

func _pin_checked(ok):
	if ok:
		h.main.app_manager.menu.ask_pin("Choose a new PIN", self, "_noop", [], "create")

func _noop(_ok):
	pass

# ---------------- Installed Apps ----------------
func _installed():
	var am = h.main.app_manager
	var list = _apps()
	h.col.add_child(UIKit.section("%d apps" % list.size()))
	if list.empty():
		h._note("No installed apps found.")
	for a in list:
		var r = _app_row(a, "", true)
		UIKit.add_chevron(r)
		r.connect("pressed", self, "open_item", [str(a.get("name", "")), str(a.get("package", ""))])
		h.col.add_child(r)

# Library "..." > Permissions: this app's permissions as a Settings page
func open_perms(host, display_name: String, pkg: String):
	h = host
	item_name = display_name
	item_pkg = pkg
	host.main.open_settings_page("appperms")

func _app_perms():
	var am = h.main.app_manager
	var pd = am.perms
	pd.refresh()
	var rec = am.find_app(item_pkg)
	if rec != null:
		h.col.add_child(_app_row(rec, item_pkg, false))
	_note_pc()
	var n = 0
	for g in PermsD.ORDER:
		if not pd.asked(item_pkg, g):
			continue
		n += 1
		var r = UIKit.row(PermsD.NAMES.get(g, g), "")
		var sw = UIKit.add_switch(r, pd.allowed(item_pkg, g))
		r.connect("pressed", self, "_flip_perm", [item_pkg, g, sw])
		h.col.add_child(r)
	if n == 0:
		h._note("This app doesn't ask for location, microphone, storage or any other permission that Android lets you turn off.")
	if am.app_plugin != null:
		var info = UIKit.row("Android App info", "Android's own settings screen for this app")
		info.connect("pressed", am.menu, "android_info", [item_name, item_pkg])
		h.col.add_child(info)

func open_item(display_name: String, pkg: String):
	item_name = display_name
	item_pkg = pkg
	h.show_page("appitem")

func _item():
	var am = h.main.app_manager
	var pkg = item_pkg
	var rec = am.find_app(pkg)
	if rec == null:
		h._note("This app is no longer installed.")
		return
	var role = str(rec.get("role", SysApps.ROLE_USER))
	h.col.add_child(_app_row(rec, pkg, false))
	var det = UIKit.row("See Details", "Version, size, dates and what Android knows about it")
	UIKit.add_chevron(det)
	det.connect("pressed", am.panels, "details", [item_name, pkg, rec])
	h.col.add_child(det)
	var lk = UIKit.row("Lock", "Ask for a PIN before opening")
	UIKit.add_switch(lk, am.locks.is_locked(pkg))
	lk.connect("pressed", self, "_flip_item_lock")
	h.col.add_child(lk)
	var pm = UIKit.row("Permissions", "Location, microphone, storage and more")
	UIKit.add_chevron(pm)
	pm.connect("pressed", am.panels, "permissions", [item_name, pkg])
	h.col.add_child(pm)
	var pinned = am.is_pinned(pkg)
	var pin = UIKit.row("Unpin from Dock" if pinned else "Pin to Dock", "")
	pin.connect("pressed", self, "_item_pin", [not pinned])
	h.col.add_child(pin)
	if am.app_plugin != null:
		var info = UIKit.row("Android App info", "Android's own settings screen for this app")
		info.connect("pressed", am.menu, "android_info", [item_name, pkg])
		h.col.add_child(info)
	if role == SysApps.ROLE_SYSTEM:
		var un = UIKit.row("Uninstall", "System apps can't be removed by an app. Android only allows it for apps you installed", false)
		h.col.add_child(un)
	else:
		var un2 = UIKit.row("Uninstall", "Tap twice to remove it from this headset")
		un2.connect("pressed", self, "_item_uninstall", [un2])
		h.col.add_child(un2)

func _flip_item_lock():
	var m = h.main.app_manager.menu
	m.on_done = [self, "_refresh_item"]
	m.on_lock(item_name, item_pkg)

func _refresh_item():
	if h.page_id == "appitem":
		h.show_page("appitem")

func _item_pin(make_pinned: bool):
	var am = h.main.app_manager
	if make_pinned and am.pinned_packages.size() >= am.MAX_PINS:
		am.panels.notice(item_name, "The dock holds 7 pinned apps. Unpin one first.")
		return
	am.emit_signal("pin_toggled", item_pkg, make_pinned)
	h.show_page("appitem")

var _arm_t = 0
func _item_uninstall(btn):
	if OS.get_ticks_msec() - _arm_t > 6000:
		_arm_t = OS.get_ticks_msec()
		var t = btn.get_node_or_null("Title")
		if t:
			t.text = "Tap again to uninstall"
		return
	_arm_t = 0
	h.main.app_manager.menu.uninstall_confirmed(item_name, item_pkg)

# icon + name row shared by every list. With a package it also shows the id underneath.
func _app_row(a, pkg_sub: String, clickable: bool) -> Button:
	var am = h.main.app_manager
	var r = UIKit.row(str(a.get("name", "?")), "" if pkg_sub == "" else pkg_sub, clickable)
	var t = r.get_node("Title")
	t.margin_left = 18 + 56
	var s = r.get_node_or_null("Subtitle")
	if s:
		s.margin_left = 18 + 56
	var tex = am._resolve_icon(str(a.get("icon", "")))
	if tex != null:
		var ic = TextureRect.new()
		ic.texture = tex
		ic.expand = true
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.material = UIKit.rounded_material(0.16)
		ic.anchor_top = 0.5
		ic.anchor_bottom = 0.5
		ic.margin_left = 14
		ic.margin_right = 62
		ic.margin_top = -24
		ic.margin_bottom = 24
		r.add_child(ic)
	else:
		var g = UIKit.label(str(a.get("name", "?")).substr(0, 1).to_upper(), "f_label", Color(1, 1, 1, 1))
		g.align = Label.ALIGN_CENTER
		g.valign = Label.VALIGN_CENTER
		g.anchor_top = 0.5
		g.anchor_bottom = 0.5
		g.margin_left = 14
		g.margin_right = 62
		g.margin_top = -24
		g.margin_bottom = 24
		g.add_stylebox_override("normal", UIKit.flat(Color(0.34, 0.4, 0.55, 1), 10))
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(g)
	return r
