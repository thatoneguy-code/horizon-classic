extends Reference

# Events pages in the Quest v47 look (dark left list with the blue selected bar, a card grid in the middle). The pages that edit things (add an event, pick an app,
# import a calendar) are in EventsForm.gd.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const DataS = preload("res://scripts/EventsData.gd")
const FormS = preload("res://scripts/EventsForm.gd")
const Bundled = preload("res://scripts/StoreBundled.gd")
const ExploreS = preload("res://scripts/ExploreUI.gd")

const LEFT_W = 288
const PAD = 30
const TABS = [["upcoming", "Upcoming"], ["going", "Going"], ["interested", "Interested"], ["past", "Past"]]
const EMPTY = {"upcoming": "No upcoming events.", "going": "You haven't marked any event as Going.", "interested": "You haven't marked any event as Interested.", "past": "No past events."}
const GREEN = Color(0.35, 0.8, 0.45, 1)

var win = null
var data = null
var form = FormS.new()
var explore = ExploreS.new()
var tab = "upcoming"
var detail_id = ""
var notice = ""

func attach(w, d):
	win = w
	data = d
	form.attach(self, w, d)
	explore.attach(w, d, self)

func build(w, id: String):
	win = w
	if explore.is_page(id):
		explore.build(id)
		return
	match id:
		"detail":
			_detail()
		"about":
			_about()
		"form", "picker", "import":
			form.build(id)
		_:
			_list()

# ---------------- frame ----------------
func frame(title: String, selected: String, back_to: String = "") -> VBoxContainer:
	var root = Control.new()
	root.name = "EventsRoot"
	var left = Panel.new()
	left.anchor_bottom = 1.0
	left.margin_right = LEFT_W
	var lsb = StyleBoxFlat.new()
	lsb.bg_color = OTheme.c("pane")
	lsb.corner_radius_top_left = OTheme.rad(26)
	left.add_stylebox_override("panel", lsb)
	root.add_child(left)
	var t = UIKit.label("Events", "f_title", OTheme.c("text"))
	t.rect_position = Vector2(32, 30)
	t.rect_size = Vector2(LEFT_W - 40, 44)
	left.add_child(t)
	var box = VBoxContainer.new()
	box.anchor_right = 1.0
	box.margin_left = 16
	box.margin_right = -16
	box.margin_top = 94
	box.add_constant_override("separation", 2)
	left.add_child(box)
	for tb in TABS:
		var b = UIKit.nav_button(tb[1], selected == tb[0], "", 46)
		b.connect("pressed", self, "_pick_tab", [tb[0]])
		box.add_child(b)
	var foot = VBoxContainer.new()
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.anchor_right = 1.0
	foot.margin_left = 16
	foot.margin_right = -16
	foot.margin_top = -256
	foot.margin_bottom = -18
	foot.alignment = BoxContainer.ALIGN_END
	foot.add_constant_override("separation", 2)
	left.add_child(foot)
	for it in [["Add an event", "form"], ["Import a calendar", "import"], ["About Events", "about"], ["Back to Explore", "explore"]]:
		var nb = UIKit.nav_button(it[0], selected == it[1], "", 46)
		nb.connect("pressed", self, "_go", [it[1]])
		foot.add_child(nb)
	var centre = Control.new()
	centre.anchor_right = 1.0
	centre.anchor_bottom = 1.0
	centre.margin_left = LEFT_W
	root.add_child(centre)
	var top = UIKit.label(title, "f_head", OTheme.c("text"))
	top.rect_position = Vector2(PAD + (54 if back_to != "" else 0), 24)
	top.rect_size = Vector2(700, 46)
	centre.add_child(top)
	if back_to != "":
		var bk = Button.new()
		bk.icon = load("res://ui/v47/g_arrow_left.png")
		bk.expand_icon = true
		bk.rect_position = Vector2(PAD - 6, 24)
		bk.rect_size = Vector2(44, 44)
		bk.add_stylebox_override("normal", StyleBoxEmpty.new())
		bk.add_stylebox_override("focus", StyleBoxEmpty.new())
		bk.add_stylebox_override("hover", UIKit.pill_box(OTheme.c("overlay_hover"), 22))
		bk.add_stylebox_override("pressed", UIKit.pill_box(OTheme.c("overlay_pressed"), 22))
		bk.connect("pressed", self, "_go", [back_to])
		centre.add_child(bk)
	var sc = ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.margin_left = PAD
	sc.margin_right = -16
	sc.margin_top = 90
	sc.margin_bottom = -8
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	centre.add_child(sc)
	var col = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_constant_override("separation", 12)
	sc.add_child(col)
	win.use_custom_root(root, col)
	return col

func _pick_tab(t: String):
	tab = t
	notice = ""
	win.show_page("list")

func _go(page: String):
	if page == "form":
		form.start_new()
	win.show_page(page)

# ---------------- list ----------------
func card_text(txt: String, size_name: String, color: Color, wrap: bool = false) -> Label:
	var l = UIKit.label(txt, size_name, color)
	l.autowrap = wrap
	return l

func _list():
	var at = DataS.now()
	var col = frame(str(TABS[_tab_index()][1]), tab, "explore")
	if notice != "":
		var n = card_text(notice, "f_small", GREEN, true)
		col.add_child(n)
	if data.last_error != "":
		col.add_child(card_text(data.last_error, "f_small", Color(0.9, 0.45, 0.45, 1), true))
	var shown = data.list(tab, at)
	if data.events.empty() and tab == "upcoming":
		_service_card(col)
	if shown.empty():
		if not (data.events.empty() and tab == "upcoming"):
			col.add_child(card_text(str(EMPTY[tab]), "f_small", OTheme.c("text_dim"), true))
		return
	var g = GridContainer.new()
	g.columns = 3
	g.add_constant_override("hseparation", 22)
	g.add_constant_override("vseparation", 22)
	col.add_child(g)
	for e in shown:
		g.add_child(_card(e, at))

func _tab_index() -> int:
	for i in range(TABS.size()):
		if TABS[i][0] == tab:
			return i
	return 0

# said once, plainly, while there is nothing else to show
func _service_card(col: VBoxContainer):
	var p = PanelContainer.new()
	var sb = UIKit.flat(OTheme.c("card"), 20)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	p.add_stylebox_override("panel", sb)
	col.add_child(p)
	var v = VBoxContainer.new()
	v.add_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UIKit.label("Meta's event listings aren't available here", "f_name", OTheme.c("text")))
	v.add_child(card_text("On a Quest the Events app shows events that developers publish through Meta's servers. Horizon Classic can't read those, and it won't invent any. What works here: add your own events, import a calendar file (.ics), mark events Going or Interested, get a reminder, and open an installed app when an event starts.", "f_tiny", OTheme.c("text_dim"), true))
	var r = HBoxContainer.new()
	r.add_constant_override("separation", 12)
	v.add_child(r)
	for it in [["Add an event", "form"], ["Import a calendar", "import"]]:
		r.add_child(button(it[0], self, "_go", [it[1]], it[0] == "Add an event"))

func button(text: String, target, method: String, args: Array, primary: bool = false) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.rect_min_size = Vector2(210, 52)
	b.add_font_override("font", UIKit.font("f_small"))
	if primary:
		UIKit.style_button(b, UIKit.blue(), OTheme.c("accent_hover"), Color(0.03, 0.25, 0.68, 1), 60)
	else:
		UIKit.style_button(b, OTheme.c("field"), OTheme.c("card_hover"), OTheme.c("card_pressed"), 60)
	b.connect("pressed", target, method, args)
	return b

func _card(e, at: int) -> Button:
	var b = Button.new()
	b.rect_min_size = Vector2(340, 214)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in ["normal", "focus"]:
		b.add_stylebox_override(k, StyleBoxEmpty.new())
	b.add_stylebox_override("hover", UIKit.flat(OTheme.c("overlay_hover"), 14))
	b.add_stylebox_override("pressed", UIKit.flat(OTheme.c("overlay_pressed"), 14))
	var art = Panel.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.rect_position = Vector2(0, 0)
	art.rect_size = Vector2(340, 112)
	art.add_stylebox_override("panel", UIKit.flat(Color.from_hsv(float(str(e["title"]).hash() % 360) / 360.0, 0.4, 0.5 if OTheme.is_dark() else 0.8), 14))
	b.add_child(art)
	var d = DataS.local_dt(int(e["start"]))
	var m = UIKit.label(DataS.MONTHS[int(d["month"]) - 1].to_upper(), "f_label", Color(1, 1, 1, 0.85))
	m.rect_position = Vector2(14, 10)
	m.rect_size = Vector2(80, 28)
	art.add_child(m)
	var dd = UIKit.label(str(int(d["day"])), "f_letter", Color(1, 1, 1, 0.95))
	dd.rect_position = Vector2(14, 34)
	dd.rect_size = Vector2(120, 70)
	art.add_child(dd)
	var st = DataS.status_of(e, at)
	var chip_text = DataS.until_text(e, at)
	var t = UIKit.label(str(e["title"]), "f_small", OTheme.c("text"))
	t.rect_position = Vector2(2, 118)
	t.rect_size = Vector2(336, 30)
	t.clip_text = true
	b.add_child(t)
	var s1 = UIKit.label(DataS.fmt_date(int(e["start"])) + ("  ·  All day" if bool(e.get("allday", false)) else "  ·  " + DataS.fmt_time(int(e["start"]))), "f_tiny", OTheme.c("text_dim"))
	s1.rect_position = Vector2(2, 148)
	s1.rect_size = Vector2(336, 26)
	s1.clip_text = true
	b.add_child(s1)
	var state = str(e.get("state", ""))
	var s2 = UIKit.label(chip_text + ("  ·  " + state.capitalize() if state != "" else ""), "f_tiny", GREEN if st == "live" else OTheme.c("text_dim"))
	s2.rect_position = Vector2(2, 174)
	s2.rect_size = Vector2(336, 26)
	s2.clip_text = true
	b.add_child(s2)
	b.connect("pressed", self, "_open", [str(e["id"])])
	return b

func _open(id: String):
	detail_id = id
	win.show_page("detail")

# ---------------- detail ----------------
func _detail():
	var e = data.find(detail_id)
	if e == null:
		win.show_page("list")
		return
	var at = DataS.now()
	var col = frame(str(e["title"]), tab, "list")
	var st = DataS.status_of(e, at)
	col.add_child(card_text(DataS.fmt_range(e), "f_name", OTheme.c("text"), true))
	col.add_child(card_text(DataS.until_text(e, at), "f_small", GREEN if st == "live" else OTheme.c("text_dim")))
	if str(e.get("loc", "")) != "":
		col.add_child(card_text("Where: " + str(e["loc"]), "f_small", OTheme.c("text"), true))
	if str(e.get("desc", "")) != "":
		col.add_child(card_text(str(e["desc"]), "f_small", OTheme.c("text"), true))
	var pk = str(e.get("package", ""))
	var installed = pk != "" and main_has(pk)
	if pk != "":
		col.add_child(card_text(("Opens " + str(e.get("app", pk)) + " (installed)") if installed else (str(e.get("app", pk)) + " is not installed on this headset"), "f_small", GREEN if installed else Color(1, 0.8, 0.4, 1), true))
	var r = HBoxContainer.new()
	r.add_constant_override("separation", 12)
	col.add_child(r)
	if installed and st != "past":
		r.add_child(button("Join now" if st == "live" else "Open the app", self, "_join", [pk], true))
	var state = str(e.get("state", ""))
	r.add_child(button("Interested  ✓" if state == "interested" else "Interested", self, "_state", ["interested"], state == "interested"))
	r.add_child(button("Going  ✓" if state == "going" else "Going", self, "_state", ["going"], state == "going"))
	var r2 = HBoxContainer.new()
	r2.add_constant_override("separation", 12)
	col.add_child(r2)
	r2.add_child(button("Reminder on  ✓" if bool(e.get("remind", false)) else "Remind me", self, "_remind", []))
	if str(e.get("url", "")) != "":
		r2.add_child(button("Open the link", self, "_open_url", [str(e["url"])]))
	r2.add_child(button("Delete", self, "_delete", []))
	col.add_child(card_text("Reminders appear in Notifications while Horizon Classic is running. " + ("Added by you." if str(e.get("source", "")) == "local" else "Imported from a calendar file."), "f_tiny", OTheme.c("text_dim"), true))

func main_has(pkg: String) -> bool:
	var m = win.main
	return m != null and m.app_manager != null and m.app_manager.installed_by_package(pkg) != null

func _join(pkg: String):
	if not Bundled.launch(win.main, pkg):
		notice = "Opening apps only works on the headset."
		win.show_page("detail")

func _state(s: String):
	data.set_state(detail_id, s)
	win.show_page("detail")

func _remind():
	var e = data.find(detail_id)
	if e != null:
		e["remind"] = not bool(e.get("remind", false))
		e["notified"] = false
		data.save_all()
	win.show_page("detail")

func _open_url(u: String):
	if win.main != null and win.main.browser_instance != null and u.begins_with("http"):
		win.main._on_Tab_pressed("browser")
		win.main.browser_instance.navigate(u)

func _delete():
	data.remove(detail_id)
	notice = "Event deleted."
	win.show_page("list")

# ---------------- about ----------------
func _about():
	var col = frame("About Events", "about")
	for t in ["On the Quest, Events lists live and upcoming events that developers publish through Meta, with friends' Interested counts and deep links into the app. Those come from Meta's servers and are tied to a Meta account. Horizon Classic isn't connected to them, so it shows none of them and doesn't pretend to.",
		"What this app does: keeps events you add or import (a calendar .ics file from /sdcard/OldUI-Go/events, Download, or a web address), shows them as Upcoming, Going, Interested and Past, reminds you in Notifications while Horizon Classic is running, and starts the app you chose when the event begins.",
		"Everything is stored on this headset only (user://events.json). Times are shown in the headset's time zone. Calendar events without a time zone are read as this headset's time."]:
		col.add_child(card_text(t, "f_small", OTheme.c("text"), true))
