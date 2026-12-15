extends Reference

# v49 look of the dock (universal menu). It restyles the SAME nodes the v47 dock builds, so pins, recents, the clock, the
# Wi-Fi / battery buttons, the avatar and the bell keep working; nothing is duplicated. revert() puts every number back,
# so switching to v47 restores the original dock.
# v49 layout (from the reference screenshots): one flat dark bar: [avatar] [bell] [Wi-Fi] [battery] [clock]  [coloured app tiles]  [apps].

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

# v49 is SHARP: small corners everywhere. Stage Z: the same layout serves v50, with the v50 look (rounded bar ends,
# rounder tiles from ui/v50, teal-navy bar, divider kept, one hover pill around Wi-Fi + battery + clock).
const BAR_RADIUS = 10
const V50_BAR_RADIUS = 36
const TILE = 48
const V47_TILE = 64

static func tile_px() -> int:
	return TILE if UIStyle.is_new_dock() else V47_TILE

static func bar_style() -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	if UIStyle.is_v50():
		sb.bg_color = OTheme.c("dock_bar")
		sb.set_corner_radius_all(V50_BAR_RADIUS)
		sb.corner_detail = 12
		sb.border_color = Color(1, 1, 1, 0.04)
		sb.set_border_width_all(1)
		return sb
	sb.bg_color = UIStyle.BAR
	sb.set_corner_radius_all(BAR_RADIUS)
	sb.border_color = UIStyle.BAR_EDGE
	sb.set_border_width_all(1)
	return sb

# which image a built-in dock button uses in the current style
static func tile_path(id: String, v47_path: String) -> String:
	if UIStyle.is_new_dock():
		var p = UIStyle.dock_tile(id)
		if p != "":
			return p
	return v47_path

func _grab(d) -> Dictionary:
	var m = d.main
	var panel = m.get_node_or_null("DockViewport/Control/Panel")
	var hbox = m.get_node_or_null("DockViewport/Control/Panel/HBox")
	var block = m.get_node_or_null("DockViewport/Control/Panel/HBox/StatusBlock")
	var side = m.get_node_or_null("DockViewport/Control/Panel/HBox/SideCol")
	if panel == null or hbox == null or block == null or side == null:
		return {}
	return {"panel": panel, "hbox": hbox, "block": block, "side": side, "av": side.get_node_or_null("AvatarBtn"), "bell": side.get_node_or_null("BellBtn")}

func _rect(c) -> Array:
	return [c.rect_position, c.rect_size] if c != null else []

func _put(c, pos: Vector2, size: Vector2):
	if c == null:
		return
	c.rect_min_size = size
	c.rect_position = pos
	c.rect_size = size

func sync(d):
	if not d._dock_built:
		return
	var g = _grab(d)
	if g.empty():
		return
	if UIStyle.is_new_dock():
		_apply(d, g)
	elif d.has_meta("v49_on"):
		_revert(d, g)
	_hover_fx(d, g)
	_ampm(d)

func _apply(d, g):
	var m = d.main
	if not d.has_meta("v49_on"):
		d.set_meta("v49_on", true)
	g["panel"].margin_top = 8
	g["panel"].margin_bottom = -8
	g["panel"].add_stylebox_override("panel", bar_style())
	g["hbox"].margin_left = 12
	g["hbox"].margin_right = -12
	g["hbox"].margin_top = 6
	g["hbox"].margin_bottom = -6
	g["hbox"].add_constant_override("separation", 12)
	g["hbox"].move_child(g["side"], 0)
	g["block"].add_stylebox_override("panel", StyleBoxEmpty.new())
	g["block"].rect_min_size = Vector2(226, 60)
	g["side"].rect_min_size = Vector2(84, 60)
	_put(m.wifi_btn, Vector2(0, 15), Vector2(36, 30))
	_put(m.battery_btn, Vector2(40, 15), Vector2(78, 30))
	_put(m.time_btn, Vector2(122, 15), Vector2(98, 30))
	_put(g["av"], Vector2(0, 10), Vector2(40, 40))
	_put(g["bell"], Vector2(46, 14), Vector2(32, 32))
	for n in [m.profile.avatar_bg, m.profile.avatar_sil, m.profile.avatar_pic]:
		if n != null:
			n.rect_position = Vector2(3, 3)
			n.rect_size = Vector2(34, 34)
	if d.dock_divider:
		d.dock_divider.visible = UIStyle.is_v50() and d.dock_recents != null and d.dock_recents.get_child_count() > 0

# v50 shows the time without AM/PM ("1:23", S01)
func _ampm(d):
	if d.clock_ampm != null:
		d.clock_ampm.visible = not UIStyle.is_v50()

# hover animations of the dock's left side (all three styles): status pill, profile disc, ringing bell. DockHoverFx.gd
func _hover_fx(d, g):
	var fx = d.get("hover_fx")
	if fx == null:
		fx = load("res://scripts/DockHoverFx.gd").new()
		fx.name = "HoverFx"
		d.hover_fx = fx
		g["hbox"].add_child(fx)
	fx.wire(d.main, g)

func _revert(d, g):
	var m = d.main
	d.remove_meta("v49_on")
	g["panel"].margin_top = 0
	g["panel"].margin_bottom = 0
	g["hbox"].margin_left = 14
	g["hbox"].margin_right = -14
	g["hbox"].margin_top = 8
	g["hbox"].margin_bottom = -8
	g["hbox"].add_constant_override("separation", 14)
	g["hbox"].move_child(g["block"], 0)
	g["block"].rect_min_size = Vector2(112, 70)
	g["side"].rect_min_size = Vector2(40, 72)
	_put(m.time_btn, Vector2(4, 4), Vector2(104, 30))
	_put(m.battery_btn, Vector2(6, 36), Vector2(64, 30))
	_put(m.wifi_btn, Vector2(72, 36), Vector2(36, 30))
	_put(g["av"], Vector2(2, 0), Vector2(36, 36))
	_put(g["bell"], Vector2(4, 38), Vector2(32, 32))
	for n in [m.profile.avatar_bg, m.profile.avatar_sil, m.profile.avatar_pic]:
		if n != null:
			n.rect_position = Vector2(4, 4)
			n.rect_size = Vector2(28, 28)
	g["panel"].add_stylebox_override("panel", d._dock_bar_style())
	g["block"].add_stylebox_override("panel", StyleBoxEmpty.new())
	if d.dock_divider:
		d.dock_divider.visible = d.dock_recents != null and d.dock_recents.get_child_count() > 0
