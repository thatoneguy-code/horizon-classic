extends Reference

# v49 App Library, on top of the v47 AppManager (same app list, sorting, filters, search, menus, locks and pins).
# What v49 changes: the header reads "App Library", the shortcut row is gone, tiles are shorter with a glyph for the
# built-in apps, the grid ends with a "Get More Apps" tile (opens the Store) and a "Back to Top" button appears once scrolled.
# "am" is the AppManager node.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

const TILE_RATIO = 0.40
const V47_RATIO = 0.56

static func ratio() -> float:
	if UIStyle.is_v50():
		return 0.53
	return TILE_RATIO if UIStyle.is_v49() else V47_RATIO

# header title, shortcut row and the Back-to-Top button follow the style
func restyle_header(am):
	if am.view_bar == null:
		return
	var v49 = UIStyle.is_v49()
	var title = am.view_bar.get_node_or_null("TitleLabel")
	if title:
		title.text = "App Library" if v49 else "Apps"
	var q = am.get_node_or_null("QuickRow")
	if q:
		q.visible = UIStyle.gen() == 47
	_ensure_top_button(am)
	_update_top(am)

func _top_btn(am):
	var host = am.get_parent()
	return host.get_node_or_null("LibBackToTop") if host else null

func _ensure_top_button(am):
	var host = am.get_parent()
	if host == null or _top_btn(am) != null or am.app_scroll == null:
		return
	var b = Button.new()
	b.name = "LibBackToTop"
	b.text = "Back to Top"
	b.focus_mode = Control.FOCUS_NONE
	b.add_stylebox_override("normal", UIKit.flat(Color(0.2, 0.2, 0.21, 0.97), 26))
	b.add_stylebox_override("hover", UIKit.flat(Color(0.3, 0.3, 0.32, 0.98), 26))
	b.add_stylebox_override("pressed", UIKit.flat(Color(0.38, 0.38, 0.4, 1), 26))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_font_override("font", load("res://ui/fonts/f_label.tres"))
	b.rect_size = Vector2(230, 52)
	b.visible = false
	b.connect("pressed", self, "_to_top", [am])
	host.add_child(b)
	var vs = am.app_scroll.get_v_scrollbar()
	if vs:
		vs.connect("value_changed", self, "_scrolled", [am])
	am.connect("visibility_changed", self, "_update_top", [am])

func _to_top(am):
	am.app_scroll.scroll_vertical = 0

func _scrolled(_v, am):
	_update_top(am)

# shown only in v49, with the Library on screen and scrolled down; sits at the bottom centre of the Library
func _update_top(am):
	if am == null or not is_instance_valid(am):
		return
	var b = _top_btn(am)
	if b == null:
		return
	b.visible = UIStyle.is_v49() and am.visible and am.app_scroll.scroll_vertical > 260
	b.rect_position = am.rect_position + Vector2((am.rect_size.x - 230) * 0.5, am.rect_size.y - 76)

# built-in apps get a glyph instead of the first letter; user apps keep their own artwork
func decorate_tile(am, btn, package_name: String, icon_size: int):
	if not UIStyle.is_v49() or not package_name.begins_with("oldui:"):
		return
	var g = str(UIStyle.GLYPH.get(package_name.substr(6), ""))
	if g == "":
		return
	for c in btn.get_children():
		if c is Label and c.text.length() == 1:
			c.queue_free()
	var ic = UIKit.icon(g, icon_size)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = 22
	ic.margin_right = 22 + icon_size
	ic.margin_top = -icon_size / 2
	ic.margin_bottom = icon_size / 2
	btn.add_child(ic)

# last grid item: opens the Store (real action, only when the full list is showing)
func add_more_tile(am):
	if not UIStyle.is_v49() or am.search_text != "" or am.filter_mode == 4:
		return
	if am.app_container == null or am.app_container.get_class() != "GridContainer":
		return
	var b = Button.new()
	b.name = "GetMoreApps"
	b.text = ""
	b.rect_min_size = Vector2(am.icon_cell_size.x, int(am.icon_cell_size.x * TILE_RATIO))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = 0
	b.add_stylebox_override("normal", UIKit.flat(Color(0.215, 0.22, 0.23, 1), 18))
	b.add_stylebox_override("hover", UIKit.flat(Color(0.3, 0.31, 0.32, 1), 18))
	b.add_stylebox_override("pressed", UIKit.flat(Color(0.4, 0.41, 0.43, 1), 18))
	b.add_stylebox_override("focus", StyleBoxEmpty.new())
	var ic = UIKit.icon("res://ui/v47/g_bag.png", 30)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.margin_left = 22
	ic.margin_right = 52
	ic.margin_top = -15
	ic.margin_bottom = 15
	b.add_child(ic)
	var l = UIKit.label("Get More Apps", "f_label", OTheme.c("text"))
	l.anchor_right = 1.0
	l.anchor_bottom = 1.0
	l.margin_left = 66
	l.valign = Label.VALIGN_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	var ch = UIKit.icon("res://ui/v47/g_chevron_right.png", 22)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.anchor_left = 1.0
	ch.anchor_right = 1.0
	ch.anchor_top = 0.5
	ch.anchor_bottom = 0.5
	ch.margin_left = -44
	ch.margin_right = -22
	ch.margin_top = -11
	ch.margin_bottom = 11
	b.add_child(ch)
	b.connect("pressed", am, "emit_signal", ["open_own_requested", "store"])
	am.app_container.add_child(b)
