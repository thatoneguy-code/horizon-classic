extends Reference
# tests only: a mouse-wheel-down event at a viewport position (what a trackpad swipe becomes in InteractivePanel3D)
static func wheel(pos: Vector2):
	var e = InputEventMouseButton.new()
	e.position = pos
	e.global_position = pos
	e.button_index = BUTTON_WHEEL_DOWN
	e.pressed = true
	return e
