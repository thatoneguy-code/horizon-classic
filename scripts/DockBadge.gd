extends Reference

# The blue dot on the dock's notification bell (v47) when there are unread notifications.

const UIKit = preload("res://scripts/UIKit.gd")

var badge = null
var lab = null
var main = null

func attach(m):
	main = m
	if badge != null and is_instance_valid(badge):
		badge.queue_free()
		badge = null
	var btn = m.btn_bell if m.get("btn_bell") != null else m.btn_settings
	if btn == null or m.notifications == null:
		return
	badge = Panel.new()
	badge.name = "NotifBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.margin_left = -13
	badge.margin_right = -1
	badge.margin_top = 1
	badge.margin_bottom = 13
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.45, 0.98, 1)
	sb.set_corner_radius_all(6)
	badge.add_stylebox_override("panel", sb)
	lab = UIKit.label("", "f_small", Color(1, 1, 1, 1))
	lab.anchor_right = 1.0
	lab.anchor_bottom = 1.0
	lab.align = Label.ALIGN_CENTER
	lab.valign = Label.VALIGN_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(lab)
	btn.add_child(badge)
	if not m.notifications.is_connected("changed", self, "refresh"):
		m.notifications.connect("changed", self, "refresh")
	refresh()

func refresh():
	if badge == null or not is_instance_valid(badge) or main == null or main.notifications == null:
		return
	var n = main.notifications.unread()
	badge.visible = n > 0
	lab.text = ""
