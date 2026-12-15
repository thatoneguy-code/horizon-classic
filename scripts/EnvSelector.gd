extends Reference

# Environment selector (Settings > Personalization): every environment in the collection gets a card,
# whether or not its file is installed. Installed cards switch the 3D background; the others open a
# details panel that says exactly what is missing. Nothing here fakes or bundles an environment.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Packs = preload("res://scripts/EnvPacks.gd")
const CARD_H = 228
var _pending = []     # [holder, id] waiting for their thumbnail
var _fill_token = 0

func build(h):
	var main = h.main
	var envm = main.envm
	envm.scan()   # always look again: files may have been copied (or storage access granted) since startup
	var n_inst = envm.installed_count()
	if h.status_msg != "":
		h._note(h.status_msg, Color(1, 0.8, 0.4, 1))
	# v50 headset screenshot: the environments as a 3-column grid first, everything else below it
	# Stage YZ.6b: only the Meta environments that ship with OldUI-Go. No custom, imported or plain 2D backgrounds.
	_grid(h, envm.builtin_ids())
	_selected_note(h)
	h.col.add_child(UIKit.section("Options"))
	var sm = UIKit.row("Environment on startup", "Favorites are the starred ones. Tap to change")
	UIKit.add_value(sm, Packs.STARTUP_NAMES[Packs.startup_mode()])
	sm.connect("pressed", self, "_on_startup", [h])
	h.col.add_child(sm)
	_look(h)
	_access_note(h)
	_diag_row(h)
	_fill_thumbs(h)

# says so right on the page when the headset's storage can't be read (the usual reason environment cards look empty)
func _access_note(h):
	var envm = h.main.envm
	if not envm.storage_readable():
		var r = UIKit.row("Horizon Classic can't read the headset's storage", "Tap to allow it, then your environments show up here", true)
		UIKit.add_value(r, "Allow")
		r.connect("pressed", self, "_on_allow", [h])
		h.col.add_child(r)
	elif envm.installed_count() + envm.custom.size() == 0:
		var r2 = UIKit.row("No environment files found", "Tap for a file-by-file report of where it looked", true)
		UIKit.add_chevron(r2)
		r2.connect("pressed", h, "show_page", ["envdiag"])
		h.col.add_child(r2)

func _on_allow(h):
	h.main.envm.request_storage(true)
	h.main.envm.poll_after_permission()
	h.status_msg = "Permission requested. Accept the prompt and the cards will appear."
	h.show_page("virtual_env")

func _diag_row(h):
	h.col.add_child(UIKit.section("Environment diagnostics"))
	var r = UIKit.row("Environment diagnostics", "Folders searched, files found, thumbnails, load test", true)
	UIKit.add_chevron(r)
	r.connect("pressed", h, "show_page", ["envdiag"])
	h.col.add_child(r)

# brightness and motion for the 3D environment that is showing
func _look(h):
	var envm = h.main.envm
	h.col.add_child(h.SYS.slider_row(h, "Environment brightness", "Dims or brightens the 3D environment (not the windows)", 30, 120, 5, envm.brightness * 100.0, envm, "_bright_pct"))
	h.col.add_child(h.SYS.switch_row(h, "Floating motion", "Bubbles and other floating things drift gently. Off saves a little power", envm.motion, envm, "set_motion"))

# one line about the environment that is on right now
func _selected_note(h):
	var main = h.main
	var id = main.envm.id_from_style(main.current_background)
	var e = main.envm.entry(id) if id != "" else null
	if e != null and e.has("desc"):
		h._note(e["name"] + ": " + e["desc"] + "  (" + _commas(e["tris"]) + " triangles, " + ("%.1f" % e["mb"]) + " MB)")

func _grid(h, ids: Array):
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_constant_override("hseparation", 22)
	grid.add_constant_override("vseparation", 20)
	h.col.add_child(grid)
	# installed first, then the rest, each in catalog order
	var order = []
	for id in ids:
		if h.main.envm.is_installed(id):
			order.append(id)
	for id in ids:
		if not h.main.envm.is_installed(id):
			order.append(id)
	for id in order:
		var c = card(h, id)
		if c == null:
			c = _plain_card(h, id)   # a card that failed to build must never take the whole row down
		grid.add_child(c)

func _plain_card(h, id: String) -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(0, CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = id.replace("-", " ").capitalize() + ("\nInstalled" if h.main.envm.is_installed(id) else "\nNot installed")
	b.connect("pressed", self, "_on_card", [h, id])
	return b

func _color_for(id: String) -> Color:
	var hsh = id.hash()
	var hue = float(hsh % 360) / 360.0
	var sat = 0.38 if OTheme.is_dark() else 0.3
	var val = 0.42 if OTheme.is_dark() else 0.78
	return Color.from_hsv(hue, sat, val)

# v50 Virtual Environment card: wide picture, name and source under it, "Active" on the picture of the one in use,
# "Apply" on the picture under the pointer
func card(h, id: String) -> Button:
	var main = h.main
	var envm = main.envm
	var e = envm.entry(id)
	var name_text = e["name"] if e != null else id.replace("-", " ").capitalize()
	var installed = envm.is_installed(id)
	var style = envm.style_for(id)
	var selected = (main.current_background == style)
	var b = Button.new()
	b.rect_min_size = Vector2(0, CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = ""
	b.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_stylebox_override(k, StyleBoxEmpty.new())
	var holder = Panel.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.rect_clip_content = true
	holder.anchor_right = 1.0
	holder.margin_bottom = CARD_H - 70
	holder.add_stylebox_override("panel", UIKit.flat(_color_for(id), 14))
	b.add_child(holder)
	var words = name_text.split(" ")
	var ini = ""
	for w in words:
		if w != "" and ini.length() < 2:
			ini += w.substr(0, 1).to_upper()
	var l = UIKit.label(ini, "f_title", Color(1, 1, 1, 0.9))
	l.anchor_right = 1.0
	l.anchor_bottom = 1.0
	l.align = Label.ALIGN_CENTER
	l.valign = Label.VALIGN_CENTER
	holder.add_child(l)
	_pending.append([holder, id])
	var badge_text = "Active" if selected else ("Apply" if installed else "Get")
	var badge = UIKit.chip(("✓ " if selected else "") + badge_text, "f_small", "card")
	badge.name = "Badge"
	badge.add_stylebox_override("normal", UIKit.pill_box(Color(0, 0, 0, 0.55), 20))
	badge.anchor_left = 0.5
	badge.anchor_right = 0.5
	badge.anchor_top = 0.0
	badge.margin_left = -70
	badge.margin_right = 70
	badge.margin_top = (CARD_H - 70) / 2 - 20
	badge.margin_bottom = (CARD_H - 70) / 2 + 20
	badge.visible = selected
	b.add_child(badge)
	if not selected:
		b.connect("mouse_entered", badge, "set_visible", [true])
		b.connect("mouse_exited", badge, "set_visible", [false])
	if installed:
		var star = Button.new()
		star.text = "*" if Packs.is_favorite(id) else "+"
		star.focus_mode = Control.FOCUS_NONE
		star.hint_tooltip = "Favorite"
		star.anchor_left = 1.0
		star.anchor_right = 1.0
		star.margin_left = -52
		star.margin_right = -10
		star.margin_top = 10
		star.margin_bottom = 52
		UIKit.style_button(star, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.9), 70)
		star.add_color_override("font_color", Color(1, 0.85, 0.3, 1) if Packs.is_favorite(id) else Color(1, 1, 1, 0.9))
		star.connect("pressed", self, "_on_star", [h, id])
		b.add_child(star)
	var nm = UIKit.label(name_text, "f_label", OTheme.c("text"))
	nm.anchor_right = 1.0
	nm.anchor_top = 1.0
	nm.anchor_bottom = 1.0
	nm.margin_top = -64
	nm.margin_bottom = -36
	nm.clip_text = true
	b.add_child(nm)
	var sub = ("Horizon Classic" if id == "bubbles" else "Meta Quest") if (e != null and envm.builtin_ids().has(id)) else ("Your environment" if installed else "Not installed")
	var st = UIKit.label(sub, "f_tiny", OTheme.c("text_dim"))
	st.anchor_right = 1.0
	st.anchor_top = 1.0
	st.anchor_bottom = 1.0
	st.margin_top = -34
	st.margin_bottom = -10
	st.clip_text = true
	b.add_child(st)
	if not installed:
		for ch in [holder, nm]:
			ch.modulate = Color(1, 1, 1, 0.55)
	b.connect("pressed", self, "_on_card", [h, id])
	return b

# decodes the pending thumbnails, one per frame (cheap ones from cache are not counted)
func _fill_thumbs(h):
	_fill_token += 1
	var tok = _fill_token
	var list = _pending
	_pending = []
	for it in list:
		if tok != _fill_token or not is_instance_valid(it[0]):
			return
		var tex = h.main.envm.thumb_for(it[1])
		if tex != null:
			var holder = it[0]
			for c in holder.get_children():
				c.queue_free()
			var t = TextureRect.new()
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.expand = true
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			t.anchor_right = 1.0
			t.anchor_bottom = 1.0
			t.texture = tex
			t.material = UIKit.rounded_material(0.1)
			holder.add_child(t)
		yield(h.main.get_tree(), "idle_frame")

func _on_startup(h):
	Packs.next_startup_mode()
	h.show_page("virtual_env")

func _on_star(h, id: String):
	Packs.toggle_favorite(id)
	h.show_page("virtual_env")

func _on_card(h, id: String):
	var main = h.main
	if main.envm.is_installed(id):
		h.status_msg = "Loading " + main.envm.display_name(main.envm.style_for(id)) + "..."
		h.show_page("virtual_env")
		yield(main.get_tree(), "idle_frame")
		yield(main.get_tree(), "idle_frame")
		main.set_background_style(main.envm.style_for(id))
		# the model streams in over several frames; wait for it so a failure is reported (max ~20 s)
		var guard = 0
		while main.envm.loading and guard < 1200:
			yield(main.get_tree(), "idle_frame")
			guard += 1
		if main.current_background != main.envm.style_for(id):
			h.status_msg = "Couldn't load that environment: " + main.envm.last_error
			main.play_sfx("error")
		else:
			h.status_msg = main.envm.last_warning
		h.show_page("virtual_env")
	else:
		details(h, id)

func details(h, id: String):
	var host = h.get_parent()
	if host == null:
		return
	close_details(host)
	var main = h.main
	var e = main.envm.entry(id)
	var overlay = Control.new()
	overlay.name = "EnvDetails"
	overlay.anchor_right = 1.0
	overlay.anchor_bottom = 1.0
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	var dlg = Panel.new()
	dlg.add_stylebox_override("panel", UIKit.dialog_style())
	dlg.anchor_left = 0.5
	dlg.anchor_right = 0.5
	dlg.anchor_top = 0.5
	dlg.anchor_bottom = 0.5
	dlg.margin_left = -380
	dlg.margin_right = 380
	dlg.margin_top = -250
	dlg.margin_bottom = 250
	var title = UIKit.label(e["name"] if e != null else id, "f_name", Color(1, 1, 1, 1))
	title.anchor_right = 1.0
	title.margin_left = 36
	title.margin_right = -36
	title.margin_top = 26
	title.margin_bottom = 80
	title.clip_text = true
	dlg.add_child(title)
	var lines = ["Not installed"]
	if e != null:
		if e["note"] != "":
			lines.append(e["note"])
		lines.append("Original model: %s triangles, %.1f MB" % [_commas(e["tris"]), e["mb"]])
	var info = UIKit.label(PoolStringArray(lines).join("\n"), "f_small", Color(0.78, 0.8, 0.85, 1))
	info.anchor_right = 1.0
	info.margin_left = 36
	info.margin_right = -36
	info.margin_top = 90
	info.margin_bottom = 190
	info.clip_text = true
	dlg.add_child(info)
	var hint = UIKit.label(main.envm.install_hint(id), "f_small", Color(0.72, 0.74, 0.78, 1))
	hint.autowrap = true
	hint.anchor_right = 1.0
	hint.margin_left = 36
	hint.margin_right = -36
	hint.margin_top = 196
	hint.margin_bottom = 376
	dlg.add_child(hint)
	var close = Button.new()
	close.text = "Close"
	close.anchor_left = 0.5
	close.anchor_right = 0.5
	close.anchor_top = 1.0
	close.anchor_bottom = 1.0
	close.margin_left = -140
	close.margin_right = 140
	close.margin_top = -92
	close.margin_bottom = -28
	UIKit.dialog_button(close, false)
	close.connect("pressed", self, "_on_close", [host])
	dlg.add_child(close)
	overlay.add_child(dlg)
	host.add_child(overlay)
	main.play_sfx("open")

func _on_close(host):
	close_details(host)

func close_details(host):
	var old = host.get_node_or_null("EnvDetails")
	if old:
		host.remove_child(old)
		old.queue_free()

func _commas(n: int) -> String:
	var s = str(n)
	var out = ""
	var c = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return out
