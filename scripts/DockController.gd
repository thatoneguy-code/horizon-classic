extends Reference

# Dock: tiles, status block, pinned/recent apps, clock, sizing, pin persistence.
# Moved out of MainLauncher.gd unchanged in behaviour; "main" is the MainLauncher node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")
const V49S = preload("res://scripts/DockV49.gd")
const DOCK_TILE = 64
const DOCK_H = 92
const RecentLabelS = preload("res://scripts/DockRecentLabel.gd")
const ProfilePinS = preload("res://scripts/DockProfilePin.gd")
const TooltipS = preload("res://scripts/DockTooltip.gd")
const SysIcon = preload("res://scripts/SysIcon.gd")
var recent_label = null
var tooltip = null
var hover_fx = null   # v50 name label over the hovered dock button
var _recent_hover_n = 0
const PINS_FILE = "user://dock.cfg"

var main = null
var dock_pins = null
var dock_recents = null
var clock_main = null
var clock_ampm = null
var dock_divider = null
var dock_dots = {}
var _dock_built = false
var v49 = V49S.new()

func tile_px() -> int:
	return V49S.tile_px()

func setup(main_node):
	main = main_node

func _dock_tile_style(path: String, tint: Color = Color(1, 1, 1, 1)) -> StyleBoxTexture:
	var sb = StyleBoxTexture.new()
	sb.texture = load(path)
	sb.modulate_color = tint
	sb.margin_left = 0
	sb.margin_right = 0
	sb.margin_top = 0
	sb.margin_bottom = 0
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb

func _style_dock_tile(btn, path: String):
	if btn == null:
		return
	btn.text = ""
	btn.flat = false
	btn.align = Button.ALIGN_CENTER
	btn.rect_min_size = Vector2(tile_px(), tile_px())
	btn.modulate = Color(1, 1, 1, 1)
	btn.add_stylebox_override("normal", _dock_tile_style(path, Color(1, 1, 1, 1)))
	btn.add_stylebox_override("hover", _dock_tile_style(path, Color(1.12, 1.12, 1.12, 1)))
	btn.add_stylebox_override("pressed", _dock_tile_style(path, Color(0.8, 0.8, 0.8, 1)))
	btn.add_stylebox_override("focus", StyleBoxEmpty.new())

func _place(btn, pos: Vector2, size: Vector2):
	if btn == null:
		return
	btn.rect_min_size = size
	btn.rect_position = pos
	btn.rect_size = size

func _style_flat_status(btn, icon_only: bool):
	btn.modulate = OTheme.c("dock_icon")
	btn.flat = true
	btn.clip_text = true
	btn.align = Button.ALIGN_LEFT if not icon_only else Button.ALIGN_CENTER
	btn.add_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.12) if OTheme.is_dark() else Color(0, 0, 0, 0.1), 10))
	btn.add_stylebox_override("pressed", UIKit.flat(Color(1, 1, 1, 0.2) if OTheme.is_dark() else Color(0, 0, 0, 0.18), 10))
	if icon_only:
		var clear = Color(0, 0, 0, 0)
		for c in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
			btn.add_color_override(c, clear)
	else:
		for c in ["font_color", "font_color_hover", "font_color_pressed"]:
			btn.add_color_override(c, OTheme.c("dock_text"))

# the battery button keeps its number visible (the other status buttons are icon only: their text is made see-through)
func _battery_text_visible(btn):
	if btn == null:
		return
	btn.clip_text = false
	btn.align = Button.ALIGN_LEFT
	for c in ["font_color", "font_color_hover", "font_color_pressed", "font_color_disabled"]:
		btn.add_color_override(c, OTheme.c("dock_text"))

func _new_tile(node_name: String, icon_path: String, method: String, args: Array):
	var b = Button.new()
	b.name = node_name
	b.text = ""
	b.icon = load(icon_path)
	b.rect_min_size = Vector2(tile_px(), tile_px())
	b.connect("pressed", main, method, args)
	return b

func _build_dock_structure():
	# Quest v47 universal menu: [status block: clock, battery, Wi-Fi] [avatar over bell] [Store Files Camera Browser]
	# | [Settings, your pinned and recent apps] [all apps]. Small light bar under the window that is open.
	var hbox = main.get_node_or_null("DockViewport/Control/Panel/HBox")
	if hbox == null:
		return
	hbox.add_constant_override("separation", 14)
	hbox.margin_left = 14
	hbox.margin_right = -14
	hbox.margin_top = 8
	hbox.margin_bottom = -8
	var status = hbox.get_node_or_null("Status")
	var tabs = hbox.get_node_or_null("Tabs")
	# --- status block: grey rounded box, clock on top, battery and Wi-Fi below
	var block = Panel.new()
	block.name = "StatusBlock"
	block.rect_min_size = Vector2(112, 70)
	block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	block.mouse_filter = Control.MOUSE_FILTER_PASS
	for bt in [main.time_btn, main.battery_btn, main.wifi_btn, main.vol_btn]:
		if bt and bt.get_parent():
			bt.get_parent().remove_child(bt)
			block.add_child(bt)
	hbox.add_child(block)
	hbox.move_child(block, 0)
	if status:
		hbox.remove_child(status)
		status.queue_free()
	var f_reg = load("res://ui/fonts/f_dock_reg.tres")
	if main.time_btn:
		main.time_btn.icon = null
		main.time_btn.text = ""
		_style_flat_status(main.time_btn, true)
		_place(main.time_btn, Vector2(4, 4), Vector2(104, 30))
		var row = HBoxContainer.new()
		row.add_constant_override("separation", 3)
		row.rect_position = Vector2(10, 0)
		row.rect_size = Vector2(92, 30)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clock_main = UIKit.label("", "f_time", OTheme.c("dock_text"))
		clock_main.valign = Label.VALIGN_CENTER
		clock_ampm = UIKit.label("", "f_ampm", OTheme.c("dock_text_dim"))
		clock_ampm.valign = Label.VALIGN_CENTER
		clock_ampm.size_flags_vertical = Control.SIZE_FILL
		row.add_child(clock_main)
		row.add_child(clock_ampm)
		main.time_btn.add_child(row)
	if main.battery_btn:
		main.battery_btn.add_font_override("font", f_reg)
		_style_flat_status(main.battery_btn, true)
		_battery_text_visible(main.battery_btn)
		_place(main.battery_btn, Vector2(6, 36), Vector2(64, 30))
	if main.wifi_btn:
		_style_flat_status(main.wifi_btn, true)
		_place(main.wifi_btn, Vector2(72, 36), Vector2(36, 30))
	if main.vol_btn:
		# v47 shows only battery and Wi-Fi here; volume lives in Quick Settings (the button keeps working there)
		main.vol_btn.visible = false
	# --- avatar (opens the Profile page) over the notification bell
	var side = Control.new()
	side.name = "SideCol"
	side.rect_min_size = Vector2(40, 72)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var av = Button.new()
	av.name = "AvatarBtn"
	av.flat = true
	av.add_stylebox_override("normal", StyleBoxEmpty.new())
	av.add_stylebox_override("focus", StyleBoxEmpty.new())
	av.add_stylebox_override("hover", UIKit.pill_box(Color(1, 1, 1, 0.16), 18))
	av.add_stylebox_override("pressed", UIKit.pill_box(Color(1, 1, 1, 0.26), 18))
	main.profile.avatar_bg = Panel.new()
	main.profile.avatar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.profile.avatar_bg.rect_position = Vector2(4, 4)
	main.profile.avatar_bg.rect_size = Vector2(28, 28)
	av.add_child(main.profile.avatar_bg)
	main.profile.avatar_sil = UIKit.icon("res://ui/icons/avatar_sil.png", 28, false)
	main.profile.avatar_sil.rect_position = Vector2(4, 4)
	av.add_child(main.profile.avatar_sil)
	main.profile.avatar_pic = UIKit.icon("res://ui/icons/avatar_sil.png", 28, false)
	main.profile.avatar_pic.rect_position = Vector2(4, 4)
	main.profile.avatar_pic.material = UIKit.rounded_material(0.5)
	main.profile.avatar_pic.visible = false
	av.add_child(main.profile.avatar_pic)
	av.hint_tooltip = "Profile"
	# the avatar opens your Profile page; Quick Settings is behind the clock, Wi-Fi and battery buttons
	av.connect("pressed", main, "open_settings_page", ["profileview"])
	side.add_child(av)
	_place(av, Vector2(2, 0), Vector2(36, 36))
	var bell = Button.new()
	bell.name = "BellBtn"
	bell.flat = true
	bell.icon = load("res://ui/v47/g_bell.png")
	bell.expand_icon = true
	bell.add_stylebox_override("normal", StyleBoxEmpty.new())
	bell.add_stylebox_override("focus", StyleBoxEmpty.new())
	bell.add_stylebox_override("hover", UIKit.pill_box(Color(1, 1, 1, 0.16), 18))
	bell.add_stylebox_override("pressed", UIKit.pill_box(Color(1, 1, 1, 0.26), 18))
	bell.connect("pressed", main, "toggle_notifications")
	side.add_child(bell)
	_place(bell, Vector2(4, 38), Vector2(32, 32))
	main.btn_bell = bell
	hbox.add_child(side)
	hbox.move_child(side, 1)
	main.profile.refresh_avatar()
	# --- the coloured v47 buttons: Store, Files, Camera (Gallery), Browser
	var main_group = HBoxContainer.new()
	main_group.name = "MainGroup"
	main_group.add_constant_override("separation", 12)
	main_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.btn_store = _new_tile("BtnStore", "res://ui/v47/g_bag.png", "_on_Tab_pressed", ["store"])
	main.btn_gallery = _new_tile("BtnGallery", "res://ui/icons/icon_gallery.png", "_on_Tab_pressed", ["gallery"])
	main.btn_browser = _new_tile("BtnBrowser", "res://ui/icons/icon_browser.png", "_on_Tab_pressed", ["browser"])
	# Stage YX: this group holds the pinned apps (max 5). Built-in buttons are re-ordered / removed by _rebuild_pins.
	for bt in [main.btn_store, main.btn_file_explorer, main.btn_gallery, main.btn_browser, main.btn_settings]:
		if bt:
			if bt.get_parent():
				bt.get_parent().remove_child(bt)
			main_group.add_child(bt)
	dock_pins = main_group
	hbox.add_child(main_group)
	hbox.move_child(main_group, 2)
	# --- divider, then recent apps (not pinned)
	dock_divider = ColorRect.new()
	dock_divider.color = OTheme.c("dock_divider")
	dock_divider.rect_min_size = Vector2(2, 44)
	dock_divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(dock_divider)
	hbox.move_child(dock_divider, 3)
	var app_group = HBoxContainer.new()
	app_group.name = "AppGroup"
	app_group.add_constant_override("separation", 12)
	app_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock_recents = app_group
	hbox.add_child(app_group)
	hbox.move_child(app_group, 4)
	if main.btn_apps:
		if main.btn_apps.get_parent():
			main.btn_apps.get_parent().remove_child(main.btn_apps)
		main.btn_apps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(main.btn_apps)
		hbox.move_child(main.btn_apps, 5)
	if tabs:
		hbox.remove_child(tabs)
		tabs.queue_free()
	var spacer = hbox.get_node_or_null("Spacer")
	if spacer:
		spacer.visible = false
	# --- the small light bar under the button of the window that is open
	var pairs = [["apps", main.btn_apps], ["store", main.btn_store], ["files", main.btn_file_explorer], ["gallery", main.btn_gallery], ["browser", main.btn_browser], ["settings", main.btn_settings]]
	for pair in pairs:
		var btn = pair[1]
		if btn == null:
			continue
		var dot = Panel.new()
		dot.add_stylebox_override("panel", UIKit.pill_box(OTheme.c("pill"), 2))
		dot.anchor_left = 0.5
		dot.anchor_right = 0.5
		dot.anchor_top = 1.0
		dot.anchor_bottom = 1.0
		dot.margin_left = -11
		dot.margin_right = 11
		dot.margin_top = 5
		dot.margin_bottom = 9
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		btn.add_child(dot)
		dock_dots[pair[0]] = dot
	if main.get("dock_badge") != null:
		main.dock_badge.attach(main)

func _dock_bar_style() -> StyleBoxFlat:
	if UIStyle.is_new_dock():
		return V49S.bar_style()
	var bar = StyleBoxFlat.new()
	bar.bg_color = OTheme.c("dock_bar")
	bar.set_corner_radius_all(OTheme.rad(26))
	return bar

func _style_dock():
	var dock_ctrl_panel = main.get_node_or_null("DockViewport/Control/Panel")
	if dock_ctrl_panel == null:
		return
	dock_ctrl_panel.add_stylebox_override("panel", _dock_bar_style())
	if not _dock_built:
		_dock_built = true
		_build_dock_structure()
	var block = main.get_node_or_null("DockViewport/Control/Panel/HBox/StatusBlock")
	if block:
		block.add_stylebox_override("panel", StyleBoxEmpty.new())   # no resting box: it only lights up when hovered (DockHoverFx)
	_style_dock_tile(main.btn_apps, _tp("apps"))
	_style_dock_tile(main.btn_store, _tp("store"))
	_style_dock_tile(main.btn_file_explorer, _tp("files"))
	_style_dock_tile(main.btn_settings, _tp("settings"))
	_style_dock_tile(main.btn_gallery, _tp("camera"))
	_style_dock_tile(main.btn_browser, _tp("browser"))
	for bt in [main.btn_apps, main.btn_store, main.btn_file_explorer, main.btn_settings, main.btn_gallery, main.btn_browser]:
		if bt:
			bt.icon = null
			bt.rect_min_size = Vector2(tile_px(), tile_px())
			bt.rect_size = Vector2(tile_px(), tile_px())
	v49.sync(self)

# the image of a built-in dock button in the current UI style (id: apps store files settings camera browser)
func _tp(id: String) -> String:
	return V49S.tile_path(id, "res://ui/v47/dock_" + id + ".png")

func _style_dock_tiles_again():
	_style_dock_tile(main.btn_apps, _tp("apps"))
	_style_dock_tile(main.btn_store, _tp("store"))
	_style_dock_tile(main.btn_file_explorer, _tp("files"))
	_style_dock_tile(main.btn_settings, _tp("settings"))
	_style_dock_tile(main.btn_gallery, _tp("camera"))
	_style_dock_tile(main.btn_browser, _tp("browser"))
	for bt in [main.btn_apps, main.btn_store, main.btn_file_explorer, main.btn_settings, main.btn_gallery, main.btn_browser]:
		if bt:
			bt.icon = null

func _set_dock_active(tab_name: String):
	var store_page = (tab_name == "store")
	var on = {"apps": tab_name == "apps", "store": store_page, "files": tab_name == "files", "gallery": tab_name == "gallery",
		"browser": tab_name == "browser", "settings": (tab_name in ["settings", "settings_launcher"]) or (tab_name == "settings_page")}
	if Experimental.is_on("keep_windows") and main.get("windows") != null and main.windows != null:
		refresh_dashes()
	else:
		for k in dock_dots.keys():
			dock_dots[k].visible = bool(on.get(k, false))
	for k in dock_dots.keys():
		if bool(on.get(k, false)) and k != "apps":
			note_open(str(k))

# Stage Z.7: the small dash under a dock icon means "this app is still open" (shown, or minimised and waiting). There is no
# tab above the dock any more; X closes the app for real and the dash goes away.
func _launcher_section() -> String:
	var pg = str(main.get("_launcher_page"))
	return "settings" if pg in ["settings", "settings_page", "settings_launcher"] else ("quick" if pg == "quick" else "apps")

func _win_alive(id: String) -> int:
	# 0 = closed, 1 = minimised / waiting, 2 = open on screen
	var wm = main.windows
	if wm.open.get(id, false):
		return 2
	if wm.minimized.get(id, false):
		return 1
	return 0

func _dash_state(key: String) -> int:
	match key:
		"apps":
			return _win_alive("launcher") if _launcher_section() == "apps" else 0
		"settings":
			return _win_alive("launcher") if _launcher_section() == "settings" else 0
		"launcher":
			return _win_alive("launcher")
	return _win_alive(key) if key in ["store", "files", "gallery", "browser", "events"] else 0

func _style_dash(d: Control, st: int):
	d.visible = st > 0
	d.modulate = Color(1, 1, 1, 1.0 if st == 2 else 0.6)

func refresh_dashes():
	if main.get("windows") == null or main.windows == null:
		return
	for k in dock_dots.keys():
		_style_dash(dock_dots[k], _dash_state(k))
	for grp in [dock_pins, dock_recents]:
		if grp == null or not is_instance_valid(grp):
			continue
		for c in grp.get_children():
			var d = c.get_node_or_null("WinDash")
			if d != null:
				_style_dash(d, _dash_state(str(c.get_meta("pkg")).substr(6)))

func _add_win_dash(b: Button):
	var dot = Panel.new()
	dot.name = "WinDash"
	dot.add_stylebox_override("panel", UIKit.pill_box(OTheme.c("pill"), 2))
	dot.anchor_left = 0.5
	dot.anchor_right = 0.5
	dot.anchor_top = 1.0
	dot.anchor_bottom = 1.0
	dot.margin_left = -11
	dot.margin_right = 11
	dot.margin_top = 5
	dot.margin_bottom = 9
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.visible = false
	b.add_child(dot)

const BUILTIN_IDS = ["store", "files", "gallery", "browser", "events", "settings"]
const BUILTIN_ICON = {"store": "res://ui/v47/dock_store.png", "files": "res://ui/v47/dock_files.png", "gallery": "res://ui/v47/dock_camera.png",
	"browser": "res://ui/v47/dock_browser.png", "settings": "res://ui/v47/dock_settings.png", "events": "res://ui/v47/dock_explore.png"}
const MAX_RECENTS = 3
var _last_noted = ""

func _builtin_btn(id: String):
	match id:
		"store":
			return main.btn_store
		"files":
			return main.btn_file_explorer
		"gallery":
			return main.btn_gallery
		"browser":
			return main.btn_browser
		"settings":
			return main.btn_settings
	return null

func _clear_group(grp):
	for c in grp.get_children():
		grp.remove_child(c)
		if c.has_meta("gen"):
			c.queue_free()

# Stage YX: the main dock shows ONLY what is pinned (max 5, any app including system apps); everything else you
# opened lately goes after the divider as "recent apps". Unpinning a built-in button removes it from the dock.
func _rebuild_pins():
	if dock_pins == null or not is_instance_valid(dock_pins) or dock_recents == null:
		return
	_clear_group(dock_pins)
	_clear_group(dock_recents)
	var shown = 0
	for pkg in main.pinned_packages:
		if shown >= main.app_manager.MAX_PINS:
			break
		var id = pkg.substr(6) if pkg.begins_with("oldui:") else ""
		var bt = _builtin_btn(id) if id in BUILTIN_IDS else null
		if bt != null:
			dock_pins.add_child(bt)
			shown += 1
			continue
		var a = main.app_manager.find_app(pkg)
		if a != null:
			dock_pins.add_child(_make_pin(a))
			shown += 1
	var rc = 0
	for a in (main.app_manager.get_recent_apps(12) if main.show_dock_recents else []):
		if str(a.get("package", "")) in main.pinned_packages:
			continue
		if str(a.get("package", "")) == "oldui:launcher":
			continue
		var rb = _make_pin(a)
		rb.connect("mouse_entered", self, "_recent_hover", [true])
		rb.connect("mouse_exited", self, "_recent_hover", [false])
		dock_recents.add_child(rb)
		rc += 1
		if rc >= MAX_RECENTS:
			break
	if dock_divider:
		dock_divider.visible = rc > 0   # the line that marks where the Recent apps start (v47, v49 and v50)
		dock_divider.rect_min_size = Vector2(2, int(tile_px() * 0.8))
	_recent_hover_n = 0
	if recent_label:
		recent_label.hide()
	call_deferred("_resize_dock")
	call_deferred("_v50_tooltips")
	_wire_dragout()
	if Experimental.is_on("keep_windows"):
		call_deferred("refresh_dashes")

# Stage Z.1: icons that live in a window can be held and pulled out (DockDragOut.gd)
func _wire_dragout():
	if main != null and main.get("windows") != null and main.windows.dragout != null:
		main.windows.dragout.wire(self)

# Stage Z: v50 shows the hovered button's name above the dock instead of the v47 "Recent apps" label
func _v50_tooltips():
	if not UIStyle.is_v50():
		if tooltip != null:
			tooltip.hide()
		return
	if tooltip == null:
		tooltip = TooltipS.new()
		tooltip.build(self)
	tooltip.wire(_debug_buttons())

# "Recent apps" label above the recents section while the pointer is on one of its icons
func _recent_hover(on: bool):
	if UIStyle.is_v50():
		if recent_label != null:
			recent_label.hide()
		return
	if recent_label == null:
		if not on or main.dock_panel == null:
			return
		recent_label = RecentLabelS.new()
		recent_label.build(self)
	_recent_hover_n = max(0, _recent_hover_n + (1 if on else -1))
	if _recent_hover_n > 0 and dock_recents != null and dock_recents.get_child_count() > 0:
		var r = dock_recents.get_global_rect()
		var vpw = main.get_node("DockViewport").size.x
		recent_label.show_at(r.position.x + r.size.x * 0.5, vpw)
	else:
		recent_label.hide()

# Settings > Apps > "Clear recent apps": forgets what was opened lately (the dock section, and the Library's Recent order)
func clear_recents():
	main.app_manager.clear_recents()
	_last_noted = ""
	_rebuild_pins()

# a built-in part of the launcher was opened: remember it so it shows under "recent apps" when it is not pinned
func note_open(id: String):
	if not (id in BUILTIN_IDS) or id == _last_noted or main.app_manager == null:
		return
	_last_noted = id
	main.app_manager.last_launched["oldui:" + id] = OS.get_unix_time()
	main.app_manager._save_last_launched()
	if not ("oldui:" + id) in main.pinned_packages:
		_rebuild_pins()

func _make_pin(a) -> Button:
	var app_name = str(a.get("name", ""))
	var pkg = str(a.get("package", ""))
	var b = Button.new()
	b.text = ""
	b.rect_min_size = Vector2(tile_px(), tile_px())
	b.hint_tooltip = app_name
	b.set_meta("gen", true)
	b.set_meta("pkg", pkg)
	if pkg == "oldui:profile":
		ProfilePinS.fill(b, main, tile_px())
		b.connect("pressed", self, "_on_pin_pressed", [app_name, pkg])
		return b
	var tex = main.app_manager._resolve_icon(str(a.get("icon", "")))
	if pkg.begins_with("oldui:") and BUILTIN_ICON.has(pkg.substr(6)):
		tex = load(V49S.tile_path(pkg.substr(6) if pkg.substr(6) != "gallery" else "camera", BUILTIN_ICON[pkg.substr(6)]))
	var comp = pkg.begins_with("oldui:") and SysIcon.is_composite(pkg.substr(6))     # Diagnostics, Recovery: gradient + glyph
	if tex != null or comp:
		b.add_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_stylebox_override("focus", StyleBoxEmpty.new())
		b.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.18) if OTheme.is_dark() else Color(0, 0, 0, 0.12), 14))
		b.add_stylebox_override("pressed", UIKit.flat(Color(1, 1, 1, 0.3) if OTheme.is_dark() else Color(0, 0, 0, 0.2), 14))
		var tr = null
		if comp:
			tr = SysIcon.build(pkg.substr(6))
		else:
			tr = TextureRect.new()
			tr.texture = tex
			tr.expand = true
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.material = UIKit.rounded_material(0.16)
		tr.anchor_right = 1.0
		tr.anchor_bottom = 1.0
		tr.margin_left = 1
		tr.margin_top = 1
		tr.margin_right = -1
		tr.margin_bottom = -1
		b.add_child(tr)
	else:
		var idx = main.app_manager._tile_index(app_name)
		b.add_stylebox_override("normal", main.app_manager._tile_style(idx, Color(0.92, 0.92, 0.92, 1)))
		b.add_stylebox_override("hover", main.app_manager._tile_style(idx, Color(1, 1, 1, 1)))
		b.add_stylebox_override("pressed", main.app_manager._tile_style(idx, Color(0.75, 0.75, 0.75, 1)))
		b.add_stylebox_override("focus", StyleBoxEmpty.new())
		var glyph = UIKit.label(app_name.substr(0, 1).to_upper(), "f_name", Color(1, 1, 1, 1))
		glyph.align = Label.ALIGN_CENTER
		glyph.valign = Label.VALIGN_CENTER
		glyph.anchor_right = 1.0
		glyph.anchor_bottom = 1.0
		b.add_child(glyph)
	if main.running.is_running(pkg):
		# Meta shows a small bar under an app that is open; tapping it opens the Resume / Quit card instead of starting it again
		var bar = Panel.new()
		var bw = tile_px() * 0.34
		bar.rect_size = Vector2(bw, 4)
		bar.rect_position = Vector2((tile_px() - bw) / 2.0, tile_px() + 5)   # in the dock's bottom margin, under the icon (not on it)
		bar.add_stylebox_override("panel", UIKit.flat(Color(1, 1, 1, 0.95) if OTheme.is_dark() else Color(0.12, 0.12, 0.14, 0.9), 2))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_meta("running_bar", true)
		b.add_child(bar)
	if pkg.begins_with("oldui:"):
		_add_win_dash(b)
	b.connect("pressed", self, "_on_pin_pressed", [app_name, pkg])
	return b

func _on_pin_pressed(app_name: String, pkg: String):
	if main.running.is_running(pkg):
		main.open_session_card(pkg, "dock", false)
		return
	main.app_manager._on_app_pressed(app_name, pkg)

func _load_pins():
	main.pinned_packages.clear()
	var cfg = ConfigFile.new()
	var fresh = true
	if cfg.load(PINS_FILE) == OK:
		main.show_dock_recents = bool(cfg.get_value("dock", "show_recents", true))
		main.sounds_enabled = bool(cfg.get_value("dock", "sounds", true))
		main.sound_volume = int(cfg.get_value("dock", "main.sound_volume", 60))
		# layout 2 = pins hold built-in apps too (Stage YX). Older files only held extra apps next to a fixed set.
		if int(cfg.get_value("dock", "layout", 1)) >= 2:
			fresh = false
			var v = cfg.get_value("dock", "pinned", [])
			if v is Array:
				for pkg in v:
					if typeof(pkg) == TYPE_STRING and not pkg in main.pinned_packages and main.pinned_packages.size() < main.app_manager.MAX_PINS:
						main.pinned_packages.append(pkg)
	if fresh:
		for id in BUILTIN_IDS:
			main.pinned_packages.append("oldui:" + id)
		_save_pins()
	else:
		# Horizon Classic: Events gets its own dock icon, added once for docks saved by an earlier build (unpin any time).
		# The Profile dock icon of Stage Z.e was taken out again: it is removed once from docks that have it (the profile
		# picture button at the left end of the dock stays).
		var changed = false
		if "oldui:profile" in main.pinned_packages and not bool(cfg.get_value("dock", "profile_pin_removed", false)):
			main.pinned_packages.erase("oldui:profile")
			changed = true
		for pair in [["events_pin", "oldui:events"]]:
			if bool(cfg.get_value("dock", pair[0], false)) or pair[1] in main.pinned_packages:
				continue
			if main.pinned_packages.size() < main.app_manager.MAX_PINS:
				var at = main.pinned_packages.find("oldui:settings")
				if at >= 0:
					main.pinned_packages.insert(at, pair[1])
				else:
					main.pinned_packages.append(pair[1])
			changed = true
		if changed:
			_save_pins()

func _save_pins():
	var cfg = ConfigFile.new()
	cfg.set_value("dock", "pinned", main.pinned_packages)
	cfg.set_value("dock", "layout", 2)
	cfg.set_value("dock", "events_pin", true)
	cfg.set_value("dock", "profile_pin_removed", true)
	cfg.set_value("dock", "show_recents", main.show_dock_recents)
	cfg.set_value("dock", "sounds", main.sounds_enabled)
	cfg.set_value("dock", "main.sound_volume", main.sound_volume)
	cfg.save(PINS_FILE)

func _on_pin_toggled(pkg: String, make_pinned: bool):
	if make_pinned:
		if not pkg in main.pinned_packages and main.pinned_packages.size() < main.app_manager.MAX_PINS:
			main.pinned_packages.append(pkg)
	else:
		main.pinned_packages.erase(pkg)
	_save_pins()
	_rebuild_pins()
	main._play_exclusive("confirm")

func _update_dock_clock(t):
	if clock_main == null:
		return
	var h = int(t["hour"])
	var txt = ""
	var ap = ""
	var secs = Experimental.is_on("clock_seconds")
	if Experimental.is_on("clock24"):
		txt = "%02d:%02d" % [h, int(t["minute"])]
	else:
		ap = "AM" if h < 12 else "PM"
		var h12 = h % 12
		if h12 == 0:
			h12 = 12
		txt = "%d:%02d" % [h12, int(t["minute"])]
	if secs:
		txt += ":%02d" % int(t["second"])
	if Experimental.is_on("clock_date"):
		var d = OS.get_date()
		ap = (ap + "  " if ap != "" else "") + ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][int(d["weekday"]) % 7] + " " + str(int(d["day"]))
	if clock_main.text != txt:
		clock_main.text = txt
	if clock_ampm.text != ap:
		clock_ampm.text = ap

func _resize_dock():
	var hbox = main.get_node_or_null("DockViewport/Control/Panel/HBox")
	var vp = main.get_node_or_null("DockViewport")
	if hbox == null or vp == null or main.dock_panel == null:
		return
	var w = int(clamp(int(hbox.get_combined_minimum_size().x) + 32, 330, 1500))
	if int(vp.size.x) == w and int(vp.size.y) == DOCK_H:
		return
	vp.size = Vector2(w, DOCK_H)
	if main.dock_panel.mesh:
		main.dock_panel.mesh.size = Vector2(w / 800.0, DOCK_H / 800.0)
	var cs = main.dock_panel.get_node_or_null("StaticBody/CollisionShape")
	if cs and cs.shape:
		cs.shape.extents = Vector3(w / 1600.0, DOCK_H / 1600.0, 0.01)

func set_show_recents(on: bool):
	main.show_dock_recents = on
	_save_pins()
	_rebuild_pins()


# ---- Light/Dark: restyle what was built once ----
func apply_theme():
	var panel = main.get_node_or_null("DockViewport/Control/Panel")
	if panel == null or not _dock_built:
		return
	panel.add_stylebox_override("panel", _dock_bar_style())
	var block = main.get_node_or_null("DockViewport/Control/Panel/HBox/StatusBlock")
	if block:
		block.add_stylebox_override("panel", StyleBoxEmpty.new())
	for bt in [main.time_btn, main.battery_btn, main.wifi_btn]:
		if bt:
			_style_flat_status(bt, true)
	_battery_text_visible(main.battery_btn)
	if clock_main:
		clock_main.add_color_override("font_color", OTheme.c("dock_text"))
	if clock_ampm:
		clock_ampm.add_color_override("font_color", OTheme.c("dock_text_dim"))
	if dock_divider:
		dock_divider.color = OTheme.c("dock_divider")
	for k in dock_dots.keys():
		dock_dots[k].add_stylebox_override("panel", UIKit.pill_box(OTheme.c("pill"), 2))
	_style_dock_tiles_again()
	v49.sync(self)
	_rebuild_pins()
	v49.sync(self)
	call_deferred("_resize_dock")

# test hook: what the dock shows right now
func _debug_state() -> Dictionary:
	var rec = []
	for c in dock_recents.get_children():
		rec.append(c.hint_tooltip)
	return {"pinned": main.pinned_packages.duplicate(), "recents": rec, "divider": dock_divider.visible if dock_divider else null}

# test hook: every dock Button and what its hover/pressed/normal state draws. "theme" = no override, Godot's default look
func _debug_style_audit() -> Array:
	var out = []
	var root = main.get_node_or_null("DockViewport")
	if root == null:
		return out
	var todo = [root]
	while not todo.empty():
		var n = todo.pop_back()
		for c in n.get_children():
			todo.append(c)
		if n is BaseButton:
			var row = str(n.name) + ":"
			for st in ["normal", "hover", "pressed", "focus"]:
				if not n.has_stylebox_override(st):
					row += " " + st + "=theme"
					continue
				var sb = n.get_stylebox(st)
				if sb is StyleBoxFlat:
					row += " %s=flat(%.2f,%.2f,%.2f,%.2f)" % [st, sb.bg_color.r, sb.bg_color.g, sb.bg_color.b, sb.bg_color.a]
				elif sb is StyleBoxTexture:
					row += " %s=tex(x%.2f)" % [st, sb.modulate_color.r]
				else:
					row += " " + st + "=empty"
			row += " mod=(%.2f,%.2f,%.2f)" % [n.modulate.r, n.modulate.g, n.modulate.b]
			out.append(row)
	return out

# test hooks: the visible, enabled dock buttons in a stable order (so a test can hover each one by index)
func _debug_buttons() -> Array:
	var out = []
	var root = main.get_node_or_null("DockViewport")
	if root == null:
		return out
	var todo = [root]
	while not todo.empty():
		var n = todo.pop_back()
		var kids = n.get_children()
		kids.invert()
		for c in kids:
			todo.append(c)
		if n is BaseButton and n.is_visible_in_tree() and n.rect_size.x > 2:
			out.append(n)
	return out

func _debug_button(i: int):
	var b = _debug_buttons()
	return b[i] if i >= 0 and i < b.size() else null

func _debug_button_names() -> Array:
	var out = []
	for b in _debug_buttons():
		out.append(str(b.name))
	return out
