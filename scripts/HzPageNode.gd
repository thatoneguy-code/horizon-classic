extends Control
# Horizon OS 2.10 beta: sits in a page's viewport and hands every input event (mouse wheel = thumbstick / trackpad / Back-scroll)
# and every frame to the page object, which is a plain Reference and cannot receive them itself.

var target = null

func _ready():
	set_process(true)
	set_process_input(true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	anchor_bottom = 1.0

func _input(ev):
	if target != null and target.has_method("on_input"):
		target.on_input(ev)

func _process(d):
	if target != null and target.has_method("tick") and is_visible_in_tree():
		target.tick(d)
