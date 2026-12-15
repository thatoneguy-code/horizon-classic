extends Area

signal gaze_hovered(is_hovering)
signal gaze_clicked

var is_hovering = false

func handle_gaze_input(collision_point: Vector3, click: bool) -> Vector2:
	if not is_hovering:
		is_hovering = true
		emit_signal("gaze_hovered", true)
		
	if click:
		emit_signal("gaze_clicked")
		
	return Vector2.ZERO

func handle_gaze_exit():
	if is_hovering:
		is_hovering = false
		emit_signal("gaze_hovered", false)
