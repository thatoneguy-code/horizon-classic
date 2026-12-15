extends Spatial

# Stage Z.4: THE on-screen keyboard (Quest v50 look). One floating window under the window you are typing in, tilted back and
# gently curved, with a white move pill under it (the WindowManager gives every registered window that pill). It is not one of
# the three app windows. Every place that used to show its own keyboard now shows an OnScreenKeyboard.gd, which is only a
# stand-in: when it becomes visible it calls attach() here, and this window types into it (text_changed / done signals).

const UIKitS = preload("res://scripts/UIKit.gd")
const UiS = preload("res://scripts/KeyboardUI.gd")
const EmojiS = preload("res://scripts/KeyboardEmoji.gd")
const LangS = preload("res://scripts/KeyboardLang.gd")
const PrefsS = preload("res://scripts/KeyboardPrefs.gd")
const AutoS = preload("res://scripts/KeyboardAutocorrect.gd")
const CurveS = preload("res://scripts/WindowCurve.gd")
const LayoutsS = preload("res://scripts/KeyboardLayouts.gd")
const ClipS = preload("res://scripts/KeyboardClip.gd")
const VoiceS = preload("res://scripts/KeyboardVoice.gd")
const PerfS = preload("res://scripts/KeyboardPerf.gd")

const VW = 1100
const VH = 482
const QUAD = Vector2(1.1, 0.482)
const TILT = -0.5            # radians: the top leans away from you
const DIST = 0.9
const CURVE_R = 1.7
const ENDERS = [" ", ".", ",", "!", "?", ";", ":"]

var main = null
var vp = null
var holder = null
var panel_mesh = null
var body = null
var ui = UiS.new()
var emoji = EmojiS.new()
var lang = LangS.new()
var ac = AutoS.new()
var clip = ClipS.new()
var perf = PerfS.new()
var voice = VoiceS.new()
var layout = "en"
var page = "letters"
var shift = 0
var url_mode = false
var autocorrect = true
var target = null
var _undo = null
var _shift_ms = 0

func setup(m):
	main = m
	name = "KeyboardWindow"
	vp = Viewport.new()
	vp.name = "KeyboardViewport"
	vp.size = Vector2(VW, VH)
	vp.hdr = false
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	add_child(vp)
	var bg = Panel.new()
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.18, 0.20, 0.98)
	sb.set_corner_radius_all(34)
	bg.add_stylebox_override("panel", sb)
	vp.add_child(bg)
	holder = Control.new()
	holder.anchor_right = 1.0
	holder.anchor_bottom = 1.0
	holder.margin_top = ClipS.H     # the copy / paste strip sits above the keys
	vp.add_child(holder)
	voice.setup(self)
	clip.setup(self, vp)
	ui.setup(self, holder)
	emoji.setup(self, holder)
	lang.setup(self, holder)
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = QUAD
	panel_mesh.mesh = q
	var mat = SpatialMaterial.new()
	mat.flags_transparent = true
	mat.flags_unshaded = true
	mat.albedo_texture = vp.get_texture()
	panel_mesh.material_override = mat
	panel_mesh.transform = Transform(Basis(Vector3.RIGHT, TILT), Vector3(0, 0.75, -DIST))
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
	bx.extents = Vector3(QUAD.x * 0.5, QUAD.y * 0.5, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	CurveS.apply_r(panel_mesh, QUAD, CURVE_R)
	panel_mesh.visible = false
	# a few seconds after start (not while everything is still loading): read the word list on a thread and make the fonts
	# draw every key letter once, so the first Space / Shift / emoji page do not stall
	var t = Timer.new()
	t.wait_time = 8.0
	t.one_shot = true
	add_child(t)
	t.connect("timeout", self, "_prewarm")
	t.start()

func _prewarm():
	var l = PrefsS.layout()
	if LayoutsS.usable(l):
		ac.set_lang(l)
	ui.prewarm()

# the WindowManager takes over the move pill and the placing (called by MainLauncher once the windows exist)
func register():
	if main.windows != null:
		main.windows.register("keyboard", panel_mesh, QUAD, false, "Keyboard")

func is_open() -> bool:
	return target != null

# ---- who is typing ----
func attach(t):
	if t == target:
		return
	target = t
	url_mode = bool(t.symbols)
	layout = PrefsS.layout()
	if not LayoutsS.usable(layout):
		layout = "en"
	autocorrect = PrefsS.autocorrect()
	ac.set_lang(layout)         # starts the background load of the word list when it is not loaded yet
	_undo = null
	shift = 0
	page = "letters"
	_auto_shift()
	_show(true)
	_draw_page()
	clip.reset_bar()
	perf.begin()

func detach(t):
	if t != target:
		return
	_close_perf()
	target = null
	_show(false)

func _close_perf():
	if voice.listening:
		voice.stop()
	perf.finish(str(target.get_parent().name) if target != null and is_instance_valid(target) and target.get_parent() != null else "?")

func _show(on: bool):
	panel_mesh.visible = on
	# the ViewportGovernor (registered by the WindowManager) now decides when this viewport renders; it used to be redrawn
	# every frame while open, which is the biggest cost a window can have on the Go
	vp.render_target_update_mode = Viewport.UPDATE_ONCE if on else Viewport.UPDATE_DISABLED
	# while typing nothing else changes: the other windows refresh only once a second instead of four times a second
	if main.windows != null and main.windows.gov != null:
		main.windows.gov.idle_period = 1.0 if on else 0.25
		main.windows.gov.max_active = 0.3 if on else 99.0
	_wake()
	main._set_panel_collision_enabled(panel_mesh, on)
	var wm = main.windows
	if wm != null and wm.wins.has("keyboard"):
		if on:
			_place()
		else:
			wm.wins["keyboard"]["moved"] = false
		wm._apply("keyboard")

# under the window being typed in, facing you
func _place():
	var wm = main.windows
	var w = wm.wins["keyboard"]
	var host_id = wm.focus_id if wm.focus_id != "" else "launcher"
	if wm.wins.has(host_id):
		w["yaw"] = float(wm.wins[host_id]["yaw"])
	w["dist"] = DIST
	w["size"] = 1.0
	w["y"] = wm.bottom() - 0.30 - QUAD.y * 0.5 * cos(TILT)
	w["moved"] = false

func _process(_d):
	if target == null:
		return
	perf.tick(_d, main.windows.gov if main.windows != null else null)
	clip.tick(_d)
	if voice.is_active():
		voice.update(_d)
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		_close_perf()
		target = null
		_show(false)
		return
	# the window the typing field lives in was minimised or closed: the keyboard goes with it
	var vpn = target.get_viewport()
	var hostn = vpn.get_parent() if vpn != null else null
	if hostn != null and hostn is Spatial and not hostn.is_visible_in_tree():
		_close_perf()
		target = null
		_show(false)

# ---- pages ----
func _draw_page():
	clip.reset_bar()
	match page:
		"emoji":
			emoji.build_page()
		"lang":
			lang.build_page()
		_:
			ui.build_page(page)

func set_page(p: String):
	page = p
	_draw_page()

func set_layout(id: String):
	layout = id
	ac.set_lang(id)
	voice.on_layout_changed()
	PrefsS.set_layout(id)
	page = "letters"
	_draw_page()

# a key press never rebuilds the keys: only the capital letters / shift arrow are relabelled (a rebuild is ~40 buttons and was
# the lag on the headset). The panel is also woken so the viewport governor draws the new letters.
func _case_changed():
	if page == "letters":
		ui.refresh_case()
	clip.refresh()
	_wake()

# the window the text goes into must draw the new letters now (it is otherwise redrawn only a few times a second while typing)
func _wake_host():
	if target != null and is_instance_valid(target) and main != null and main.windows != null and main.windows.gov != null:
		main.windows.gov.render_once(target.get_viewport())      # Z.7: one redraw of the window being typed into, not 0.35 s of them

func _wake():
	if main != null and main.windows != null and main.windows.gov != null:
		main.windows.gov.wake("keyboard", 0.3)

# ---- keys ----
func _text() -> String:
	return str(target.text) if target != null else ""

func key_char(ch: String):
	var u = OS.get_ticks_usec()
	_key_char(ch)
	perf.key_done("char", OS.get_ticks_usec() - u)
	_wake_host()

func _key_char(ch: String):
	if target == null:
		return
	var t = _text()
	if shift > 0 and ch.length() == 1:
		ch = ch.to_upper()
	if autocorrect and ch in ENDERS and not url_mode and AutoS.supports(layout):
		t = _correct(t, ch)
	else:
		_undo = null
		t += ch
	target.set_text(t)
	if shift == 1 and page == "letters":
		shift = 0
	_auto_shift()
	_case_changed()

# fix the finished word, then add the ender; remembers what was typed so Backspace can undo it
func _correct(t: String, ender: String) -> String:
	var lw = AutoS.last_word(t)
	ac.set_lang(layout)
	var fixed = ac.fix_word(str(lw[0])) if str(lw[0]) != "" else ""
	if fixed != "":
		var before = t + ender
		_undo = {"typed": before, "after": t.substr(0, int(lw[1])) + fixed + ender}
		return str(_undo["after"])
	_undo = null
	return t + ender

func key_back():
	var u = OS.get_ticks_usec()
	_key_back()
	perf.key_done("back", OS.get_ticks_usec() - u)
	_wake_host()

func _key_back():
	if target == null:
		return
	var t = _text()
	if _undo != null and t == str(_undo["after"]):
		target.set_text(str(_undo["typed"]))
		_undo = null
		clip.refresh()
		return
	_undo = null
	if t.length() > 0:
		target.set_text(t.substr(0, t.length() - 1))
	_auto_shift()
	_case_changed()      # Stage Z.6: was _draw_page(), which rebuilt every key on each Backspace

func key_enter():
	if target == null:
		return
	if autocorrect and not url_mode and AutoS.supports(layout):
		var t = _text()
		var lw = AutoS.last_word(t)
		ac.set_lang(layout)
		var fixed = ac.fix_word(str(lw[0])) if str(lw[0]) != "" else ""
		if fixed != "":
			target.set_text(t.substr(0, int(lw[1])) + fixed)
	target._done()

func key_shift():
	var now = OS.get_ticks_msec()
	if shift == 0:
		shift = 1
	elif shift == 1 and now - _shift_ms < 500:
		shift = 2
	else:
		shift = 0
	_shift_ms = now
	_case_changed()

# after Copy / Cut / Paste changed the text: same bookkeeping as after a typed key
func _after_edit():
	_undo = null
	shift = 0
	_auto_shift()
	_case_changed()

func key_mic():
	voice.tap()

# a finished phrase from voice typing: added after what is there, with a capital at the start of a sentence
func voice_text(t: String):
	if target == null or t == "":
		return
	var cur = _text()
	if cur != "" and not cur.ends_with(" "):
		cur += " "
	if cur == "" or cur.ends_with(". ") or cur.ends_with("! ") or cur.ends_with("? "):
		t = t.substr(0, 1).to_upper() + t.substr(1)
	target.set_text(cur + t)
	_after_edit()
	_wake_host()

func key_hide():
	if target != null:
		target._done()

func key_gear():
	main.open_settings_page("keyboard")

# a capital after the start of the text and after ". " / "! " / "? " (not for web addresses)
func _auto_shift():
	if shift != 0 or url_mode or not autocorrect or not AutoS.supports(layout):
		return
	var t = _text()
	if t == "" or t.ends_with(". ") or t.ends_with("! ") or t.ends_with("? "):
		shift = 1
