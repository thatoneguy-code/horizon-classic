extends Node

# Hover animations of the dock's left side, the same in v47, v49 and v50:
#  - Wi-Fi / battery / clock: one soft pill (v49, v50) or a lighter block (v47) fades in behind all three
#  - Profile picture: a round highlight fades in and the picture grows a little
#  - Bell: a round highlight fades in (the bell does not move)
# Animations only touch the dock's own pieces; clicks and tooltips are unchanged.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")

const FADE = 0.14

var tw = null
var pill = null
var av_disc = null
var bell_disc = null
var bell_glyph = null
var _status = []
var _ringing = 0

func _ready():
	tw = Tween.new()
	add_child(tw)

func _hl() -> Color:
	return Color(1, 1, 1, 0.16) if OTheme.is_dark() else Color(0, 0, 0, 0.10)

func _disc(parent, radius: int) -> Panel:
	var p = Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.margin_left = -4
	p.margin_top = -4
	p.margin_right = 4
	p.margin_bottom = 4
	p.add_stylebox_override("panel", UIKit.pill_box(_hl(), radius))
	p.modulate = Color(1, 1, 1, 0)
	parent.add_child(p)
	parent.move_child(p, 0)
	return p

func _fade(node, to: float):
	if node == null or not is_instance_valid(node):
		return
	tw.remove(node, "modulate")
	tw.interpolate_property(node, "modulate:a", node.modulate.a, to, FADE, Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.start()

func wire(m, g):
	if g.empty():
		return
	# --- profile picture
	var av = g["av"]
	if av != null and av_disc == null:
		av_disc = _disc(av, 22)
		av.connect("mouse_entered", self, "_av_hover", [true])
		av.connect("mouse_exited", self, "_av_hover", [false])
	# --- bell: the glyph moves into its own child so it can swing
	var bell = g["bell"]
	if bell != null and bell_disc == null:
		bell.add_stylebox_override("hover", StyleBoxEmpty.new())
		bell.add_stylebox_override("pressed", StyleBoxEmpty.new())
		bell_disc = _disc(bell, 20)
		var tex = bell.icon
		bell.icon = null
		bell_glyph = TextureRect.new()
		bell_glyph.name = "BellGlyph"
		bell_glyph.texture = tex
		bell_glyph.expand = true
		bell_glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bell_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bell_glyph.anchor_right = 1.0
		bell_glyph.anchor_bottom = 1.0
		bell_glyph.margin_left = 3
		bell_glyph.margin_top = 3
		bell_glyph.margin_right = -3
		bell_glyph.margin_bottom = -3
		bell.add_child(bell_glyph)
		bell.connect("mouse_entered", self, "_bell_hover", [true])
		bell.connect("mouse_exited", self, "_bell_hover", [false])
	# --- status cluster
	var block = g["block"]
	if pill == null and block != null:
		pill = Panel.new()
		pill.name = "StatusPill"
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.modulate = Color(1, 1, 1, 0)
		block.add_child(pill)
		block.move_child(pill, 0)
		_status = [m.wifi_btn, m.battery_btn, m.time_btn]
		for b in _status:
			if b != null:
				b.connect("mouse_entered", self, "_status_hover", [true])
				b.connect("mouse_exited", self, "_status_hover", [false])
	restyle(m)

# called on every dock sync (the look changes with the UI style / theme)
func restyle(m):
	if pill != null and is_instance_valid(pill):
		if UIStyle.is_new_dock():
			var w = m.wifi_btn
			var t = m.time_btn
			var x0 = w.rect_position.x - 8.0
			var x1 = t.rect_position.x + t.rect_size.x + 8.0
			pill.rect_position = Vector2(x0, 10)
			pill.rect_size = Vector2(x1 - x0, 40)
			pill.add_stylebox_override("panel", UIKit.pill_box(_hl(), 20))
		else:
			pill.rect_position = Vector2(2, 2)
			pill.rect_size = Vector2(108, 66)
			pill.add_stylebox_override("panel", UIKit.pill_box(_hl(), 26))
	for b in _status:
		if b == null:
			continue
		# the single pill replaces the per-button highlight
		b.add_stylebox_override("hover", StyleBoxEmpty.new())
		b.add_stylebox_override("pressed", StyleBoxEmpty.new())
	for d in [av_disc, bell_disc]:
		if d != null and is_instance_valid(d):
			d.add_stylebox_override("panel", UIKit.pill_box(_hl(), 22))

func _status_hover(on: bool):
	_fade(pill, 1.0 if on else 0.0)

func _av_hover(on: bool):
	_fade(av_disc, 1.0 if on else 0.0)
	var av = av_disc.get_parent() if av_disc != null else null
	if av == null:
		return
	av.rect_pivot_offset = av.rect_size / 2.0
	tw.remove(av, "rect_scale")
	tw.interpolate_property(av, "rect_scale", av.rect_scale, Vector2(1.1, 1.1) if on else Vector2(1, 1), 0.16, Tween.TRANS_BACK if on else Tween.TRANS_QUAD, Tween.EASE_OUT)
	tw.start()

func _bell_hover(on: bool):
	# only the soft round highlight: the bell itself no longer swings (it did not in the real Meta OS)
	_fade(bell_disc, 1.0 if on else 0.0)
