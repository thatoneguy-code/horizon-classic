extends Spatial

# Events as its own application window (registered with the WindowManager as "events"). Same shape as the Store window: own viewport,
# own navigation. EventsData holds the events and the calendar-file parser, EventsUI draws the Quest v47 style pages.
# Meta's online events service is NOT available to an independent launcher; see EventsData for what is offered instead.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const OSK = preload("res://scripts/OnScreenKeyboard.gd")
const EmojiLabelS = preload("res://scripts/EmojiLabel.gd")
const DataS = preload("res://scripts/EventsData.gd")
const UiS = preload("res://scripts/EventsUI.gd")

const VW = 1440
const VH = 866
const REMIND_AHEAD = 600          # seconds before the start that a reminder is posted
const CHECK_EVERY = 30.0

var main = null
var vp = null
var ui = null
var panel_mesh = null
var body = null
var bg = null
var root_holder = null
var data = DataS.new()
var pages = UiS.new()
var page_id = "explore"
var col = null
var _root = null
var kb_overlay = null
var kb_title = null
var kb_text = null
var kb = null
var _kb_target = null
var _kb_method = ""
var _timer = null
var _http = null

func setup(m):
	main = m
	name = "EventsWindow"
	visible = false
	data.load_all()
	pages.attach(self, data)
	_build()
	_timer = Timer.new()
	_timer.wait_time = CHECK_EVERY
	_timer.connect("timeout", self, "_check_reminders")
	add_child(_timer)
	_timer.start()

func _build():
	vp = Viewport.new()
	vp.name = "EventsViewport"
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp)
	ui = Control.new()
	ui.anchor_right = 1.0
	ui.anchor_bottom = 1.0
	ui.theme = load("res://ui/ThemeOldUI.tres")
	vp.add_child(ui)
	bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bg)
	root_holder = Control.new()
	root_holder.name = "Pages"
	root_holder.anchor_right = 1.0
	root_holder.anchor_bottom = 1.0
	ui.add_child(root_holder)
	_build_keyboard()
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = Vector2(1.8, 1.0825)
	panel_mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	panel_mesh.material_override = mat
	panel_mesh.translation = Vector3(0, 1.55, -1)
	add_child(panel_mesh)
	body = StaticBody.new()
	body.name = "StaticBody"
	body.set_script(load("res://scripts/InteractivePanel3D.gd"))
	panel_mesh.add_child(body)
	body.viewport = vp
	body.mesh_instance = panel_mesh
	var cs = CollisionShape.new()
	cs.name = "CollisionShape"
	var bx = BoxShape.new()
	bx.extents = Vector3(0.9, 0.54125, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	apply_theme()

# ---------- pages ----------
func show_page(id: String):
	_drop_root()
	page_id = id
	pages.build(self, id)

func use_custom_root(root: Control, content_col: VBoxContainer):
	_drop_root()
	_root = root
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	root_holder.add_child(root)
	col = content_col

func _drop_root():
	if _root != null and is_instance_valid(_root):
		root_holder.remove_child(_root)
		_root.queue_free()
	_root = null

# ---------- text entry ----------
func _build_keyboard():
	kb_overlay = Panel.new()
	kb_overlay.anchor_right = 1.0
	kb_overlay.anchor_bottom = 1.0
	kb_overlay.visible = false
	ui.add_child(kb_overlay)
	kb_title = UIKit.label("", "f_small", OTheme.c("text_dim"))
	kb_title.rect_position = Vector2(40, 22)
	kb_title.rect_size = Vector2(VW - 80, 34)
	kb_overlay.add_child(kb_title)
	kb_text = UIKit.label("", "f_body", OTheme.c("text"))
	kb_text.rect_position = Vector2(40, 60)
	kb_text.rect_size = Vector2(VW - 80, 54)
	kb_text.clip_text = true
	kb_overlay.add_child(kb_text)
	kb = OSK.new()
	kb.symbols = true
	kb.rect_position = Vector2(40, 130)
	kb.build(VW - 80)
	kb.connect("text_changed", self, "_kb_changed")
	kb.connect("done", self, "_kb_done")
	kb_overlay.add_child(kb)

# asks for a line of text; target.method(text) is called when the person taps Done
func ask_text(title: String, current: String, target, method: String):
	_kb_target = target
	_kb_method = method
	kb_title.text = title
	kb.set_text(current)
	EmojiLabelS.set_text(kb_text, current, "|")
	kb_overlay.visible = true

func _kb_changed(t):
	EmojiLabelS.set_text(kb_text, str(t), "|")

func _kb_done():
	kb_overlay.visible = false
	if _kb_target != null and is_instance_valid(_kb_target):
		_kb_target.call(_kb_method, kb.text)

# ---------- calendar from a web address (https only, capped size) ----------
func fetch_ics(url: String, target, method: String):
	if not (url.begins_with("https://") or url.begins_with("http://192.168.") or url.begins_with("http://10.")):
		target.call(method, false, "Only https:// addresses (or your own network) can be used.")
		return
	if _http != null:
		return
	_http = HTTPRequest.new()
	_http.body_size_limit = DataS.MAX_ICS_BYTES
	_http.max_redirects = 5
	_http.connect("request_completed", self, "_http_done", [target, method])
	add_child(_http)
	if _http.request(url, ["User-Agent: OldUI-Go-Events"]) != OK:
		_http.queue_free()
		_http = null
		target.call(method, false, "Couldn't start the request.")

func _http_done(result, code, _headers, bytes, target, method):
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS:
		target.call(method, false, "Couldn't reach that address (error " + str(result) + ").")
	elif code != 200:
		target.call(method, false, "The server answered " + str(code) + ".")
	else:
		target.call(method, true, bytes.get_string_from_utf8())

# ---------- reminders (only while OldUI-Go is running) ----------
func _check_reminders():
	var at = DataS.now()
	var changed = false
	for e in data.events:
		if bool(e.get("notified", false)):
			continue
		if not (bool(e.get("remind", false)) or str(e.get("state", "")) == "going"):
			continue
		var s = int(e["start"])
		if at >= s - REMIND_AHEAD and at <= int(e.get("end", s + 3600)):
			e["notified"] = true
			changed = true
			if main and main.has_method("notify"):
				main.notify("event", "Event: " + str(e["title"]), DataS.until_text(e, at) + ". " + DataS.fmt_range(e), "tab:events")
	if changed:
		data.save_all()

# ---------- lifecycle (same calls the WindowManager makes on every app window) ----------
func open_window():
	visible = true
	pages.explore.new_visit()
	show_page(page_id if page_id != "form" else "explore")

func close_window():
	if main and main.windows:
		main.windows.chrome_close("events")

func on_hide():
	visible = false
	kb_overlay.visible = false

# X (close, not minimise): the next start is the Explore home again
func release():
	page_id = "explore"

func apply_theme():
	if bg == null:
		return
	var bsb = UIKit.flat(OTheme.c("bg"), 28)
	bsb.corner_radius_bottom_left = 0
	bsb.corner_radius_bottom_right = 0
	bg.add_stylebox_override("panel", bsb)
	var bc = OTheme.c("bg")
	kb_overlay.add_stylebox_override("panel", UIKit.flat(Color(bc.r, bc.g, bc.b, 1.0), 28))
	kb_text.add_color_override("font_color", OTheme.c("text"))
	kb_title.add_color_override("font_color", OTheme.c("text_dim"))
	if visible:
		show_page(page_id)

func on_theme_changed():
	apply_theme()
