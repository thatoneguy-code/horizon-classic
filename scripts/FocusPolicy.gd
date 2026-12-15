extends Node

# The shared fix for the "highlight that never goes away" bug (present since v0.1).
# Cause: a clicked Button takes keyboard focus, and the theme draws focus in the hover colour, so after you
# point away the row still looks hovered. Pointer UI (laser / gaze) never needs keyboard focus, so EVERY button
# and slider that appears anywhere in the tree - now or later - is set to FOCUS_NONE here, in one place.
# A node can opt out with set_meta("keep_focus", true).

var fixed = 0

func setup(main):
	name = "FocusPolicy"
	var tree = main.get_tree()
	if not tree.is_connected("node_added", self, "_on_added"):
		tree.connect("node_added", self, "_on_added")
	_sweep(tree.root)

func _sweep(n: Node):
	_on_added(n)
	for c in n.get_children():
		_sweep(c)

func _on_added(n: Node):
	if (n is BaseButton or n is Slider) and not n.has_meta("keep_focus"):
		if n.focus_mode != Control.FOCUS_NONE:
			n.focus_mode = Control.FOCUS_NONE
			fixed += 1
