extends StaticBody

# A grab handle under a window (move) or at its corner (resize). Pointers call handle_gaze_input()
# on whatever they hit, exactly like the window panels, so this works with the laser and with gaze dwell.

var wm = null
var win_id = ""
var kind = "move"
var visual = null
var hovered = false
var corner = Vector2(1, 1)   # resize handles: which corner (x: -1 left / 1 right, y: -1 top / 1 bottom)

func handle_gaze_input(point: Vector3, click: bool):
	if not hovered:
		hovered = true
		_tint()
	if click and wm:
		wm.handle_clicked(win_id, kind, corner)
	return Vector2.ZERO

func handle_gaze_exit():
	hovered = false
	_tint()

func get_dwell_target_key() -> String:
	return "handle:" + win_id + ":" + kind

func _tint():
	if visual and is_instance_valid(visual) and visual.material_override:
		var active = wm != null and wm.grab != null and wm.grab["win"] == win_id and wm.grab["kind"] == kind
		if kind == "resize":
			# Quest style: the blue corner bracket is only there while the pointer is on that corner (or while resizing)
			var resizing = active and wm.grab.get("corner", Vector2.ZERO) == corner
			visual.visible = hovered or resizing
			# white while the pointer is just on the corner, blue only while it is really being resized (Quest)
			visual.material_override.albedo_color = Color(0.1, 0.42, 1.0, 1.0) if resizing else Color(1, 1, 1, 0.95)
			return
		# Stage YX.1: hovering the grab pill under the dock / a window must never turn it blue (the blue belongs to the
		# controller ray while it moves). Feedback is a plain brightness lift: soft white at rest, full white on hover.
		visual.material_override.albedo_color = Color(1, 1, 1, 1) if (hovered or active) else Color(1, 1, 1, 0.78)
