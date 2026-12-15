extends Spatial

# Browser window (registered with the WindowManager as "browser"): tabs, address/search bar, back/forward/reload,
# bookmarks, history, a start page, a menu. Two modes:
#  * REAL BROWSER (Stage YZ.4, on by default, BrowserWeb.gd): Android's WebView draws every page (JavaScript, CSS, video,
#    WebGL where the Go's WebView has it) and the pictures are shown here. Needs the WebViewPlugin in the build.
#  * READER (fallback, BrowserEngine.gd): pages fetched over HTTP/HTTPS and shown as text, links and image links.
# "Open in headset browser" (menu) hands a page to the system browser.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const BE = preload("res://scripts/BrowserEngine.gd")
const BD = preload("res://scripts/BrowserData.gd")
const OSK = preload("res://scripts/OnScreenKeyboard.gd")
const EmojiLabelS = preload("res://scripts/EmojiLabel.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const WebMode = preload("res://scripts/BrowserWeb.gd")
const MenuS = preload("res://scripts/BrowserMenu.gd")
const TestsS = preload("res://scripts/BrowserTests.gd")
const HomeS = preload("res://scripts/BrowserHome.gd")

const VW = 1280
const VH = 800
const MAX_TABS = 4
const UA = "Mozilla/5.0 (Linux; Android 7.1.1; Oculus Go) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/80.0 Mobile Safari/537.36 OldUI-Go"

var main = null
var vp = null
var ui = null
var panel_mesh = null
var body = null
var data = BD.new()
var tabs = []        # [{url, title, bb, hist:[], hidx, pos}]
var cur = 0
var req = null
var loading = false
var load_url = ""

var bg = null
var home = null         # the "New Tab" page (BrowserHome.gd)
var tab_row = null
var btn_back = null
var btn_fwd = null
var url_btn = null
var star_btn = null
var content = null
var status = null
var side_btns = []
var toast_sb = null
var kb_overlay = null
var kb_text = null
var kb = null
var list_overlay = null
var list_body = null
var list_mode = "bookmarks"
var img_overlay = null
var img_rect = null
var img_info = null
var _kb_value = ""
var web = null          # optional real-page mode (Experimental Lab), see BrowserWeb.gd
var mode_btn = null
var ext_btn = null
var menu = null
var web_tests = null
var _kb_for_page = false
var _kb_kind = "text"
var _focus_value = ""
var _themed_btns = []

func setup(m):
	main = m
	name = "BrowserWindow"
	visible = false
	data.load_data()
	_build()
	if data.tabs.empty():
		_new_tab("")
	else:
		for u in data.tabs:
			if tabs.size() < MAX_TABS:
				_new_tab(u, false)
		cur = clamp(data.active, 0, tabs.size() - 1)
	_show_tab()

func _btn(text, x, y, w, h, method, args = []):
	var b = Button.new()
	b.text = text
	b.rect_position = Vector2(x, y)
	b.rect_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, method, args)
	ui.add_child(b)
	_themed_btns.append(b)
	return b

func _icon_btn(path, tip, x, y, method, args = []):
	var b = _btn("", x, y, 56, 56, method, args)
	b.icon = load(path)
	b.expand_icon = true
	b.hint_tooltip = tip
	b.set_meta("icon_btn", true)
	return b

func _build():
	vp = Viewport.new()
	vp.name = "BrowserViewport"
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
	tab_row = HBoxContainer.new()
	tab_row.rect_position = Vector2(16, 12)
	tab_row.rect_size = Vector2(VW - 32, 52)
	tab_row.add_constant_override("separation", 8)
	ui.add_child(tab_row)
	# v47 Browser: icon buttons (back, forward, reload, home), a round address field, bookmark icons on the right
	btn_back = _icon_btn("res://ui/v47/g_arrow_left.png", "Back", 16, 74, "go_back")
	btn_fwd = _icon_btn("res://ui/v47/g_arrow_right.png", "Forward", 80, 74, "go_forward")
	_icon_btn("res://ui/v47/g_reload.png", "Reload", 144, 74, "reload")
	_icon_btn("res://ui/v47/g_home.png", "Home", 208, 74, "go_home")
	url_btn = _btn("", 284, 74, 736, 56, "open_address")
	url_btn.align = Button.ALIGN_LEFT
	url_btn.clip_text = true
	url_btn.set_meta("pill", true)
	star_btn = _icon_btn("res://ui/v47/g_star.png", "Save bookmark", 1032, 74, "toggle_bookmark")
	_icon_btn("res://ui/v47/g_bookmark.png", "Bookmarks", 1092, 74, "show_list", ["bookmarks"])
	_icon_btn("res://ui/v47/g_recent.png", "History", 1148, 74, "show_list", ["history"])
	_icon_btn("res://ui/v47/g_more.png", "Menu", 1212, 74, "show_menu")
	var mag = TextureRect.new()
	mag.texture = load("res://ui/icons/icon_search.png")
	mag.expand = true
	mag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mag.rect_position = Vector2(20, 14)
	mag.rect_size = Vector2(28, 28)
	mag.modulate = Color(1, 1, 1, 0.7)
	mag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	url_btn.add_child(mag)
	content = RichTextLabel.new()
	content.rect_position = Vector2(16, 142)
	content.rect_size = Vector2(VW - 130, VH - 142 - 56)
	content.bbcode_enabled = true
	content.scroll_active = true
	content.selection_enabled = false
	_load_text_size()
	_apply_text_size()
	content.connect("meta_clicked", self, "_on_link")
	ui.add_child(content)
	home = HomeS.new().build(self, Rect2(Vector2(8, 138), Vector2(VW - 16, VH - 144)))
	side_btns.append(_btn("Up", VW - 104, 150, 88, 90, "_scroll", [-1]))
	side_btns.append(_btn("Down", VW - 104, 250, 88, 90, "_scroll", [1]))
	side_btns.append(_btn("Top", VW - 104, 350, 88, 70, "_scroll", [-99]))
	ext_btn = _btn("Browser", VW - 104, 430, 88, 90, "_right_menu")
	side_btns.append(ext_btn)
	size_btn = _btn("Text", VW - 104, 530, 88, 70, "cycle_text_size")
	side_btns.append(size_btn)
	size_btn.text = "Text " + TEXT_SIZES[text_idx][0]
	mode_btn = _btn("Reader", VW - 104, 610, 88, 70, "_toggle_web")
	mode_btn.visible = false
	side_btns.append(mode_btn)
	status = UIKit.label("", "f_small", OTheme.c("text_dim"))
	status.rect_position = Vector2(20, VH - 50)
	status.rect_size = Vector2(VW - 40, 40)
	status.clip_text = true
	ui.add_child(status)
	var toast = StyleBoxFlat.new()
	toast.bg_color = Color(0, 0, 0, 0.78)
	toast.content_margin_left = 14
	toast.content_margin_right = 14
	toast.content_margin_top = 6
	toast.content_margin_bottom = 6
	toast_sb = toast
	req = HTTPRequest.new()
	req.max_redirects = 8
	req.body_size_limit = 3000000
	req.connect("request_completed", self, "_on_loaded")
	add_child(req)
	_build_keyboard()
	_build_list()
	_build_image()
	web = WebMode.new()
	web.setup(self)
	menu = MenuS.new()
	menu.build(self, VW, VH)
	# 3D panel, same pattern as Gallery
	panel_mesh = MeshInstance.new()
	panel_mesh.name = "PanelMesh"
	var q = QuadMesh.new()
	q.size = Vector2(1.8, 1.125)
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
	bx.extents = Vector3(0.9, 0.5625, 0.01)
	cs.shape = bx
	cs.disabled = true
	body.add_child(cs)
	apply_theme()

const TEXT_SIZES = [["S", 20], ["M", 24], ["L", 30], ["XL", 36]]
var text_idx = 1
var size_btn = null

func _load_text_size():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		text_idx = int(clamp(int(cfg.get_value("browser", "text_size", 1)), 0, TEXT_SIZES.size() - 1))

func _apply_text_size():
	var f = load("res://ui/fonts/f_body.tres").duplicate()
	f.size = int(TEXT_SIZES[text_idx][1])
	content.add_font_override("normal_font", f)
	content.add_font_override("bold_font", f)

func cycle_text_size():
	if web != null and web.on:
		open_page_keyboard(_focus_value, "text")
		return
	text_idx = (text_idx + 1) % TEXT_SIZES.size()
	_apply_text_size()
	size_btn.text = "Text " + TEXT_SIZES[text_idx][0]
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("browser", "text_size", text_idx)
	cfg.save("user://settings.cfg")
	# re-flow the page with the new size
	content.bbcode_text = content.bbcode_text

func hide_window():
	if main and main.windows:
		main.windows.minimize("browser")

func _overlay(nm):
	var o = Panel.new()
	o.name = nm
	o.rect_position = Vector2.ZERO
	o.rect_size = Vector2(VW, VH)
	o.visible = false
	ui.add_child(o)
	return o

func _build_keyboard():
	kb_overlay = _overlay("KeyboardOverlay")
	kb_text = UIKit.label("", "f_body", OTheme.c("text"))
	kb_text.rect_position = Vector2(30, 20)
	kb_text.rect_size = Vector2(VW - 60, 70)
	kb_text.clip_text = true
	kb_overlay.add_child(kb_text)
	var hint = UIKit.label("Type a web address or search words, then tap Done", "f_small", OTheme.c("text_dim"))
	hint.rect_position = Vector2(30, 90)
	hint.rect_size = Vector2(VW - 60, 36)
	kb_overlay.add_child(hint)
	kb = OSK.new()
	kb.symbols = true
	kb.rect_position = Vector2(40, 150)
	kb.build(VW - 80)
	kb.connect("text_changed", self, "_kb_changed")
	kb.connect("done", self, "_kb_done")
	kb_overlay.add_child(kb)

func _build_list():
	list_overlay = _overlay("ListOverlay")
	var t = UIKit.label("", "f_title", OTheme.c("text"))
	t.name = "ListTitle"
	t.rect_position = Vector2(30, 16)
	t.rect_size = Vector2(500, 56)
	list_overlay.add_child(t)
	var b = Button.new()
	b.text = "Back"
	b.rect_position = Vector2(VW - 150, 16)
	b.rect_size = Vector2(120, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, "hide_list")
	list_overlay.add_child(b)
	_themed_btns.append(b)
	var c = Button.new()
	c.name = "ClearBtn"
	c.text = "Clear history"
	c.rect_position = Vector2(VW - 360, 16)
	c.rect_size = Vector2(200, 56)
	c.focus_mode = Control.FOCUS_NONE
	c.connect("pressed", self, "_clear_history")
	list_overlay.add_child(c)
	_themed_btns.append(c)
	var ab = Button.new()
	ab.name = "AddReadBtn"
	ab.text = "Add this page"
	ab.rect_position = Vector2(VW - 380, 16)
	ab.rect_size = Vector2(220, 56)
	ab.focus_mode = Control.FOCUS_NONE
	ab.visible = false
	ab.connect("pressed", self, "add_reading")
	list_overlay.add_child(ab)
	_themed_btns.append(ab)
	var sc = ScrollContainer.new()
	sc.rect_position = Vector2(30, 90)
	sc.rect_size = Vector2(VW - 60, VH - 110)
	sc.scroll_horizontal_enabled = false
	list_overlay.add_child(sc)
	list_body = VBoxContainer.new()
	list_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_body.rect_min_size = Vector2(VW - 90, 0)
	list_body.add_constant_override("separation", 8)
	sc.add_child(list_body)

func _build_image():
	img_overlay = _overlay("ImageOverlay")
	img_rect = TextureRect.new()
	img_rect.rect_position = Vector2(30, 90)
	img_rect.rect_size = Vector2(VW - 60, VH - 160)
	img_rect.expand = true
	img_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img_overlay.add_child(img_rect)
	img_info = UIKit.label("", "f_small", OTheme.c("text_dim"))
	img_info.rect_position = Vector2(30, VH - 60)
	img_info.rect_size = Vector2(VW - 60, 40)
	img_overlay.add_child(img_info)
	var b = Button.new()
	b.text = "Close picture"
	b.rect_position = Vector2(VW - 260, 16)
	b.rect_size = Vector2(230, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.connect("pressed", self, "_close_image")
	img_overlay.add_child(b)
	_themed_btns.append(b)

# ---------- tabs ----------
func _new_tab(url: String, go: bool = true):
	if tabs.size() >= MAX_TABS:
		_set_status("Up to " + str(MAX_TABS) + " tabs. Close one first.")
		return
	tabs.append({"url": url, "title": "New tab", "bb": "", "hist": [url] if url != "" else [], "hidx": 0 if url != "" else -1, "pos": 0.0})
	cur = tabs.size() - 1
	if go:
		_show_tab()
		if url != "" and not (web != null and web.on):      # the real browser loads the address when it makes the tab
			_load(url)
	else:
		tabs[cur]["bb"] = ""

func _tab_pressed(i):
	cur = i
	_show_tab()
	if tabs[i]["bb"] == "" and tabs[i]["url"] != "" and not (web != null and web.on):
		_load(tabs[i]["url"])

func _tab_close(i):
	if web != null:
		web.close_tab(i)
	if tabs.size() <= 1:
		tabs[0] = {"url": "", "title": "New tab", "bb": "", "hist": [], "hidx": -1, "pos": 0.0}
		cur = 0
		if web != null and web.on:
			web.bridge.load_url("about:blank")
	else:
		tabs.remove(i)
		cur = clamp(cur if cur < i else cur - 1, 0, tabs.size() - 1)
	_cancel_load()
	_show_tab()
	_save_tabs()

func add_tab():
	_new_tab("")

func _save_tabs():
	data.tabs = []
	for t in tabs:
		data.tabs.append(t["url"])
	data.active = cur
	data.save()

func _show_tab():
	for c in tab_row.get_children():
		tab_row.remove_child(c)
		c.queue_free()
	for i in range(tabs.size()):
		var hb = HBoxContainer.new()
		hb.add_constant_override("separation", 0)
		var b = Button.new()
		var t = str(tabs[i]["title"])
		b.text = t.substr(0, 16) + ("..." if t.length() > 16 else "")
		b.icon = load("res://ui/v47/g_globe.png")
		b.expand_icon = true
		b.align = Button.ALIGN_LEFT
		b.rect_min_size = Vector2(210, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.connect("pressed", self, "_tab_pressed", [i])
		_style(b, i == cur, true)
		hb.add_child(b)
		var x = Button.new()
		x.icon = load("res://ui/v47/g_x.png")
		x.expand_icon = true
		x.rect_min_size = Vector2(46, 52)
		x.focus_mode = Control.FOCUS_NONE
		x.connect("pressed", self, "_tab_close", [i])
		_style(x, i == cur, false)
		hb.add_child(x)
		tab_row.add_child(hb)
	if tabs.size() < MAX_TABS:
		var p = Button.new()
		p.icon = load("res://ui/v47/g_plus.png")
		p.expand_icon = true
		p.rect_min_size = Vector2(52, 52)
		p.focus_mode = Control.FOCUS_NONE
		p.hint_tooltip = "New tab"
		p.connect("pressed", self, "add_tab")
		_style(p, false, false)
		tab_row.add_child(p)
	var t = tabs[cur]
	url_btn.text = (t["url"] if t["url"] != "" else "Search or enter website")
	if t["bb"] == "" and t["url"] == "":
		_show_home()
	else:
		content.bbcode_text = t["bb"]
	btn_back.disabled = t["hidx"] <= 0
	btn_fwd.disabled = t["hidx"] < 0 or t["hidx"] >= t["hist"].size() - 1
	star_btn.modulate = Color(1, 0.8, 0.25, 1) if data.is_bookmarked(t["url"]) else Color(1, 1, 1, 0.85)
	if web != null:
		web.ensure_tab(cur)
		web._apply_mode()
	_sync_home()

# the New Tab page shows while the tab has no address and no page; then nothing else of the page area is shown
func is_home_tab() -> bool:
	return tabs.size() > 0 and str(tabs[cur]["url"]) == "" and str(tabs[cur]["bb"]) == ""

func _sync_home():
	if home == null:
		return
	var h = is_home_tab()
	home.visible = h
	if h:
		content.visible = false
		for b in side_btns:
			b.visible = false
		if web != null and web.rect != null:
			web.rect.visible = false

func refresh_tab_row():
	_show_tab()

func _toggle_web():
	if web != null:
		web.toggle_reader()

# Meta-style tab chips: the open tab is a lighter rounded chip, the others sit flat on the bar
func _style(b, on, left = true):
	var base = OTheme.c("card") if on else Color(0, 0, 0, 0)
	var hov = OTheme.c("card_hover")
	var sbn = UIKit.flat(base, 26)
	sbn.content_margin_left = 16
	var sbh = UIKit.flat(hov, 26)
	sbh.content_margin_left = 16
	var sbp = UIKit.flat(OTheme.c("overlay_pressed"), 26)
	sbp.content_margin_left = 16
	b.add_stylebox_override("normal", sbn)
	b.add_stylebox_override("hover", sbh)
	b.add_stylebox_override("pressed", sbp)
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var fc = OTheme.c("text")
	for cn in ["font_color", "font_color_hover", "font_color_pressed"]:
		b.add_color_override(cn, fc)

func _show_home():
	var s = "[b]Horizon Classic Browser[/b]\n\nType a web address or search words in the bar above (tap it, then use the keyboard).\n\n[b]Bookmarks[/b]\n"
	for b in data.bookmarks:
		s += "\n  [url=" + b["url"] + "][color=#6ab0ff]" + BE.esc(b["title"]) + "[/color][/url]"
	if web != null and web.on:
		s += "\n\n[i]Real browser: JavaScript, video and modern pages run through Android's WebView. Tap the ... button for the menu (desktop site, text size, tests).[/i]"
	else:
		s += "\n\n[i]This is the reader: it shows page text, links and picture links only. It cannot run JavaScript or play video. " + (web.why_not if web != null and web.why_not != "" else "Turn on the real browser in Settings > Experimental Lab.") + "[/i]"
	content.bbcode_text = s
	tabs[cur]["title"] = "New tab"
	_set_status("")

# ---------- loading ----------
func navigate(input: String, push: bool = true):
	var url = BE.normalize(input)
	if url == "":
		return
	_load(url, push)

func _load(url: String, push: bool = true):
	_cancel_load()
	var t = tabs[cur]
	if web != null and web.enter():
		# real page mode: the WebView does the loading and keeps its own back/forward history
		t["url"] = url
		url_btn.text = "  " + url
		_set_status("Loading " + url + " ...")
		web.load_url(url)
		return
	if push:
		if t["hidx"] >= 0:
			t["hist"].resize(t["hidx"] + 1)
		t["hist"].append(url)
		t["hidx"] = t["hist"].size() - 1
	t["url"] = url
	loading = true
	load_url = url
	_set_status("Loading " + url + " ...")
	url_btn.text = "  " + url
	var headers = ["User-Agent: " + UA, "Accept: text/html,application/xhtml+xml,text/plain,image/*;q=0.8,*/*;q=0.5", "Accept-Language: en"]
	var err = req.request(url, headers)
	if err != OK:
		loading = false
		_show_error("Couldn't start the request (error " + str(err) + ")")

func _cancel_load():
	if loading:
		req.cancel_request()
	loading = false

func go_back():
	if web != null and web.on:
		web.go_back()
		return
	var t = tabs[cur]
	if t["hidx"] > 0:
		t["hidx"] -= 1
		_load(t["hist"][t["hidx"]], false)

func go_forward():
	if web != null and web.on:
		web.go_forward()
		return
	var t = tabs[cur]
	if t["hidx"] < t["hist"].size() - 1:
		t["hidx"] += 1
		_load(t["hist"][t["hidx"]], false)

func reload():
	if web != null and web.on:
		web.reload()
		return
	if tabs[cur]["url"] != "":
		_load(tabs[cur]["url"], false)

func go_home():
	_cancel_load()
	if web != null and web.on:
		web.load_url("about:blank")
	var t = tabs[cur]
	t["url"] = ""
	t["bb"] = ""
	_show_tab()
	_save_tabs()

func _on_link(meta):
	var m = str(meta)
	if m.begins_with("img:"):
		_open_image(m.substr(4))
	else:
		navigate(m)

func _on_loaded(result, code, headers, bodyb):
	loading = false
	var t = tabs[cur]
	if result != HTTPRequest.RESULT_SUCCESS:
		var why = {HTTPRequest.RESULT_CANT_RESOLVE: "Can't find that address (no internet or a wrong name).", HTTPRequest.RESULT_CANT_CONNECT: "Can't connect to the site.", HTTPRequest.RESULT_SSL_HANDSHAKE_ERROR: "Secure connection failed (the certificate wasn't trusted).", HTTPRequest.RESULT_CONNECTION_ERROR: "The connection dropped.", HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: "That page is too big for the Go (over 3 MB).", HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: "Too many redirects.", HTTPRequest.RESULT_NO_RESPONSE: "The site didn't answer."}
		_show_error(why.get(result, "Request failed (code " + str(result) + ")."))
		return
	var ctype = ""
	for h in headers:
		if str(h).to_lower().begins_with("content-type:"):
			ctype = str(h).substr(13).strip_edges().to_lower()
	if code >= 400:
		_show_error("The site answered with error " + str(code) + ".")
		return
	if ctype.begins_with("image/"):
		t["title"] = t["url"].get_file()
		t["bb"] = "[b]" + BE.esc(t["title"]) + "[/b]\n\n[url=img:" + t["url"] + "][color=#6ab0ff]Show this picture[/color][/url]"
		_finish(t)
		_show_image_bytes(bodyb, ctype)
		return
	if ctype != "" and not (ctype.begins_with("text/") or ctype.find("html") >= 0 or ctype.find("xml") >= 0 or ctype.find("json") >= 0):
		t["title"] = t["url"].get_file()
		t["bb"] = "[b]" + BE.esc(t["title"]) + "[/b]\n\nThis kind of file (" + BE.esc(ctype) + ", " + str(bodyb.size() / 1024) + " KB) can't be shown here. Downloads aren't built yet. Use the Browser button to open it in the headset browser."
		_finish(t)
		return
	var html = bodyb.get_string_from_utf8()
	var p = BE.parse(html, t["url"]) if ctype.find("html") >= 0 or html.find("<") >= 0 else {"title": t["url"].get_file(), "bbcode": BE.esc(html), "links": 0, "images": []}
	var bb = "[b]" + BE.esc(p["title"]) + "[/b]\n\n" if p["title"] != "" else ""
	bb += p["bbcode"]
	if p["images"].size() > 0:
		bb += "\n\n[b]Pictures on this page[/b]"
		var n = 0
		for u in p["images"]:
			n += 1
			if n > 8:
				break
			bb += "  [url=img:" + u + "][color=#6ab0ff][" + str(n) + "][/color][/url]"
	if p["bbcode"].strip_edges() == "":
		bb += "\n\n[i]Nothing readable here. This page probably needs JavaScript. Try the Browser button on the right.[/i]"
	t["title"] = p["title"] if p["title"] != "" else t["url"]
	t["bb"] = bb
	_finish(t)
	_set_status(str(p["links"]) + " links. Reader view: text and links only.")

func _finish(t):
	content.bbcode_text = t["bb"]
	content.scroll_to_line(0)
	data.add_history(t["title"], t["url"])
	_save_tabs()
	_show_tab()

func _show_error(msg: String):
	var t = tabs[cur]
	t["title"] = "Can't open page"
	t["bb"] = "[b]Can't open this page[/b]\n\n" + BE.esc(msg) + "\n\n" + BE.esc(t["url"]) + "\n\nTap Reload to try again."
	content.bbcode_text = t["bb"]
	_set_status(msg)
	_show_tab()

# Reader mode: a permanent line at the bottom.  Real browser: only a short message ("toast") over the page, hidden when empty.
func _set_status(s):
	if status:
		status.text = s
		if web != null and web.on:
			status.visible = str(s) != ""
			status.add_stylebox_override("normal", toast_sb)
		else:
			status.visible = true
			status.add_stylebox_override("normal", StyleBoxEmpty.new())

func _scroll(dir):
	if web != null and web.on:
		web.scroll_page(dir)
		return
	var sb = content.get_v_scroll()
	if dir == -99:
		sb.value = 0
	else:
		sb.value = clamp(sb.value + dir * (content.rect_size.y * 0.8), 0, sb.max_value)

# ---------- address bar ----------
func open_address():
	_kb_for_page = false
	_kb_value = tabs[cur]["url"]
	kb.set_text(_kb_value)
	kb_overlay.visible = true

func _kb_changed(t):
	_kb_value = t
	EmojiLabelS.set_text(kb_text, t, "|")
	if _kb_for_page and web != null and web.on:
		web.bridge.set_field_text(t)          # live: the page's field follows the keyboard

func _kb_done():
	kb_overlay.visible = false
	if _kb_for_page:
		_kb_for_page = false
		if web != null and web.on and not (_kb_kind in ["textarea", "editable"]):
			web.bridge.press_enter()          # a search box or form: submit it
		return
	navigate(_kb_value)

# ---------- bookmarks / history ----------
func toggle_bookmark():
	var t = tabs[cur]
	if t["url"] == "":
		_set_status("Open a page first, then save it.")
		return
	var on = data.toggle_bookmark(t["title"], t["url"])
	_set_status("Bookmark saved" if on else "Bookmark removed")
	_show_tab()

func show_list(mode):
	list_mode = mode
	list_overlay.get_node("ListTitle").text = {"bookmarks": "Bookmarks", "history": "History", "reading": "Reading list"}.get(mode, "History")
	list_overlay.get_node("ClearBtn").visible = (mode == "history")
	list_overlay.get_node("AddReadBtn").visible = (mode == "reading")
	_fill_list()
	list_overlay.visible = true

func _fill_list():
	for c in list_body.get_children():
		list_body.remove_child(c)
		c.queue_free()
	var items = data.bookmarks if list_mode == "bookmarks" else (data.reading if list_mode == "reading" else data.history)
	if items.empty():
		var l = UIKit.label("Nothing here yet." if list_mode != "reading" else "Nothing saved yet. Open a page, then tap \"Add this page\".", "f_body", OTheme.c("text_dim"))
		list_body.add_child(l)
	for i in range(items.size()):
		var hb = HBoxContainer.new()
		hb.add_constant_override("separation", 8)
		var b = Button.new()
		b.text = " " + (("•  " if not bool(items[i].get("read", false)) else "✓  ") if list_mode == "reading" else "") + str(items[i]["title"]).substr(0, 60) + "   " + str(items[i]["url"]).substr(0, 70)
		b.align = Button.ALIGN_LEFT
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.rect_min_size = Vector2(0, 64)
		b.focus_mode = Control.FOCUS_NONE
		b.connect("pressed", self, "_open_item", [items[i]["url"]])
		_style(b, false)
		hb.add_child(b)
		if list_mode == "reading":
			var rd = Button.new()
			rd.text = "Mark unread" if bool(items[i].get("read", false)) else "Mark read"
			rd.rect_min_size = Vector2(170, 64)
			rd.focus_mode = Control.FOCUS_NONE
			rd.connect("pressed", self, "_toggle_read", [i])
			_style(rd, false)
			hb.add_child(rd)
		var r = Button.new()
		r.text = "Remove"
		r.rect_min_size = Vector2(130, 64)
		r.focus_mode = Control.FOCUS_NONE
		r.connect("pressed", self, "_remove_item", [i])
		_style(r, false)
		hb.add_child(r)
		list_body.add_child(hb)

func _open_item(url):
	hide_list()
	navigate(url)

func add_reading():
	var t = tabs[cur]
	if t["url"] == "":
		_set_status("Open a page first, then add it.")
		return
	var added = data.add_reading(t["title"], t["url"])
	_set_status("Added to your reading list" if added else "Already in your reading list")
	if list_overlay.visible and list_mode == "reading":
		_fill_list()

func _toggle_read(i):
	data.toggle_read(i)
	_fill_list()

func _remove_item(i):
	if list_mode == "bookmarks":
		data.bookmarks.remove(i)
	elif list_mode == "reading":
		data.reading.remove(i)
	else:
		data.history.remove(i)
	data.save()
	_fill_list()
	_show_tab()

func _clear_history():
	data.clear_history()
	_fill_list()

func hide_list():
	list_overlay.visible = false

# ---------- pictures ----------
func _open_image(url):
	_set_status("Loading picture ...")
	var r = HTTPRequest.new()
	r.body_size_limit = 6000000
	add_child(r)
	r.connect("request_completed", self, "_on_image", [r, url])
	r.request(url, ["User-Agent: " + UA])

func _on_image(result, code, headers, bodyb, r, url):
	r.queue_free()
	var ctype = ""
	for h in headers:
		if str(h).to_lower().begins_with("content-type:"):
			ctype = str(h).substr(13).strip_edges().to_lower()
	if result != HTTPRequest.RESULT_SUCCESS or code >= 400:
		_set_status("Couldn't load the picture.")
		return
	_show_image_bytes(bodyb, ctype)

func _show_image_bytes(b, ctype):
	var img = Image.new()
	var err = ERR_FILE_UNRECOGNIZED
	if ctype.find("png") >= 0:
		err = img.load_png_from_buffer(b)
	elif ctype.find("jpeg") >= 0 or ctype.find("jpg") >= 0:
		err = img.load_jpg_from_buffer(b)
	elif ctype.find("webp") >= 0:
		err = img.load_webp_from_buffer(b)
	elif ctype.find("bmp") >= 0:
		err = img.load_bmp_from_buffer(b)
	if err != OK:
		_set_status("This picture type can't be shown (" + ctype + ").")
		return
	var w = img.get_width()
	var h = img.get_height()
	if max(w, h) > 2048:
		var s = 2048.0 / max(w, h)
		img.resize(int(w * s), int(h * s), Image.INTERPOLATE_BILINEAR)
	var tex = ImageTexture.new()
	tex.create_from_image(img, Texture.FLAG_FILTER)
	img_rect.texture = tex
	img_info.text = str(w) + " x " + str(h) + "   " + str(b.size() / 1024) + " KB"
	img_overlay.visible = true
	_set_status("")

func _close_image():
	img_overlay.visible = false
	img_rect.texture = null

func _right_menu():
	if web != null and web.on:
		show_menu()
	else:
		open_external()

func show_menu():
	menu.show()

func start_tests():
	if web == null or not web.on:
		_set_status("The test suite needs the real browser.")
		return
	if web_tests == null:
		web_tests = TestsS.new()
	if web_tests.start(self):
		web.tests = web_tests

func save_test_report():
	if web_tests != null:
		web_tests.request_report()
	else:
		_set_status("Run the browser tests first (menu > Run browser tests).")

# the page put a text field in focus: open the keyboard with what is in it
func open_page_keyboard(value: String, kind: String):
	_kb_for_page = true
	_kb_kind = kind
	_focus_value = value
	_kb_value = value
	kb.set_text(value)
	EmojiLabelS.set_text(kb_text, value, "|")
	kb_overlay.visible = true

# a pop-up or target=_blank link made a tab inside the plugin: give it a tab in the strip
func adopt_plugin_tab(id: int):
	if id < 0 or tabs.size() >= MAX_TABS:
		return
	for t in tabs:
		if int(t.get("wid", -1)) == id:
			return
	tabs.append({"url": "", "title": "New tab", "bb": "", "hist": [], "hidx": -1, "pos": 0.0, "wid": id})
	cur = tabs.size() - 1
	if web != null:
		web.active_wid = id
	_show_tab()

# the page closed its own window (window.close())
func drop_plugin_tab(id: int):
	for i in range(tabs.size()):
		if int(tabs[i].get("wid", -1)) == id:
			if tabs.size() <= 1:
				return
			tabs.remove(i)
			cur = clamp(cur if cur < i else cur - 1, 0, tabs.size() - 1)
			if web != null:
				web.active_wid = -1
			_show_tab()
			return

func open_external():
	var u = tabs[cur]["url"]
	main.open_browser(u if u != "" else "https://duckduckgo.com")

# ---------- window ----------
func open_window():
	visible = true
	if web != null:
		web.reopened()
		web.pause(false)
		if Experimental.is_on("webview"):
			web.enter()
		set_process(web.on)
		web._apply_mode()
	# a tab restored from the last session has an address but no page yet: load it
	if not tabs.empty() and cur < tabs.size() and not loading:
		var t = tabs[cur]
		if str(t["bb"]) == "" and str(t["url"]) != "":
			_load(str(t["url"]), false)

func close_window():
	if main and main.windows and main.windows.open.get("launcher", false) == false and main.windows.open_count() <= 1:
		main._on_Tab_pressed("apps")
	elif main and main.windows:
		main.windows.close_window("browser")
	elif main:
		main._on_Tab_pressed("apps")

func on_hide():
	_cancel_load()
	visible = false
	if web_tests != null:
		web_tests.stop()
		web_tests = null
		if web != null:
			web.tests = null
	if web != null:
		web.leave()
	set_process(false)

# minimised: the pages stay as they are but stop running timers and drawing
func on_minimize():
	visible = false
	if web != null:
		web.pause(true)

func on_restore():
	visible = true
	if web != null:
		web.pause(false)

func _process(delta):
	if web != null and web.on and is_visible_in_tree():
		web.tick(delta)

func apply_theme():
	if bg == null:
		return
	var bsb = UIKit.flat(OTheme.c("bg"), 28)
	bsb.corner_radius_bottom_left = 0
	bsb.corner_radius_bottom_right = 0
	bg.add_stylebox_override("panel", bsb)
	for o in [kb_overlay, list_overlay, img_overlay, menu.overlay if menu != null else null]:
		if o == null:
			continue
		var bc = OTheme.c("bg")
		o.add_stylebox_override("panel", UIKit.flat(Color(bc.r, bc.g, bc.b, 1.0), 28))
	status.add_color_override("font_color", OTheme.c("text_dim"))
	content.add_color_override("default_color", OTheme.c("text"))
	for b in _themed_btns:
		if is_instance_valid(b):
			if b.has_meta("icon_btn"):
				UIKit.style_button(b, Color(0, 0, 0, 0), OTheme.c("overlay_hover"), OTheme.c("overlay_pressed"), 90)
			elif b.has_meta("pill"):
				for k in ["normal", "hover", "pressed", "disabled"]:
					var pb = UIKit.pill_box(OTheme.c("field") if k != "hover" else OTheme.c("card_hover"), 28)
					pb.content_margin_left = 60
					b.add_stylebox_override(k, pb)
				b.add_stylebox_override("focus", StyleBoxEmpty.new())
			else:
				UIKit.style_button(b, UIKit.card(), UIKit.card_hover(), UIKit.card_pressed(), 14)
			b.add_color_override("font_color", OTheme.c("text"))
			b.add_color_override("font_color_hover", OTheme.c("text"))
			b.add_color_override("font_color_pressed", OTheme.c("text"))
			b.add_color_override("font_color_disabled", OTheme.c("text_dim"))
	if tabs.size() > 0:
		_show_tab()

func on_theme_changed():
	apply_theme()
