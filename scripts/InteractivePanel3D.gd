extends StaticBody

const ScrollFixS = preload("res://scripts/ScrollFix.gd")
export(NodePath) var viewport_path
export(NodePath) var mesh_instance_path

var viewport = null
var mesh_instance = null
const MOVE_EPS2 = 4.0           # squared pixels: pointer moves smaller than 2 px are ignored
const WALK_EVERY_MS = 90
var _walk_ms = 0
var last_mouse_pos = Vector2.ZERO
var is_hovering = false
var last_dwell_key = ""
var last_clickable = null

# Visual dwell feedback on the hovered button
var dwell_visual_target = null
var dwell_visual_modulate = Color(1, 1, 1, 1)
var dwell_was_highlighted = false
var dwell_bar = null

func _ready():
	if viewport_path:
		viewport = get_node(viewport_path)
	if mesh_instance_path:
		mesh_instance = get_node(mesh_instance_path)

# size of the panel in metres: a flat QuadMesh knows it, a curved window mesh keeps it in meta
func _msize() -> Vector2:
	if mesh_instance.mesh is QuadMesh:
		return mesh_instance.mesh.size
	if mesh_instance.has_meta("panel_size"):
		return mesh_instance.get_meta("panel_size")
	return Vector2(1, 1)

func handle_gaze_input(collision_point: Vector3, click: bool) -> Vector2:
	if not viewport or not mesh_instance:
		last_dwell_key = ""
		last_clickable = null
		return Vector2.ZERO

	var local_point = mesh_instance.to_local(collision_point)

	var mesh_size = _msize()

	var x = (local_point.x / mesh_size.x) + 0.5
	var y = 0.5 - (local_point.y / mesh_size.y)

	var viewport_pos = Vector2(x * viewport.size.x, y * viewport.size.y)
	# A hand-held pointer trembles by a pixel or two: ignore that (no event, no redraw, no tree walk)
	if is_hovering and not click and viewport_pos.distance_squared_to(last_mouse_pos) < MOVE_EPS2:
		return last_mouse_pos
	_wake()
	if click:
		print("[DEBUG] InteractivePanel3D simulated click at: ", viewport_pos, " in viewport: ", viewport.name)

	var event_motion = InputEventMouseMotion.new()
	event_motion.position = viewport_pos
	event_motion.global_position = viewport_pos
	event_motion.speed = (viewport_pos - last_mouse_pos) * 60.0
	viewport.input(event_motion)

	if click:
		var event_press = InputEventMouseButton.new()
		event_press.position = viewport_pos
		event_press.global_position = viewport_pos
		event_press.button_index = BUTTON_LEFT
		event_press.pressed = true
		viewport.input(event_press)

		var event_release = InputEventMouseButton.new()
		event_release.position = viewport_pos
		event_release.global_position = viewport_pos
		event_release.button_index = BUTTON_LEFT
		event_release.pressed = false
		viewport.input(event_release)

	last_mouse_pos = viewport_pos
	is_hovering = true

	# Which button is under the pointer: a walk over the whole UI tree, so not every frame (only used for
	# gaze dwell and the diagnostics log). A click always refreshes it.
	var now = OS.get_ticks_msec()
	if click or now - _walk_ms >= WALK_EVERY_MS or last_clickable == null or not is_instance_valid(last_clickable):
		_walk_ms = now
		last_clickable = _find_hovered_button(viewport)
		if last_clickable == null:
			last_clickable = _find_clickable_at(viewport, viewport_pos)
		if last_clickable:
			last_dwell_key = str(last_clickable.get_path())
		else:
			last_dwell_key = ""

	return viewport_pos

# ---- press-and-hold (laser trigger): lets sliders and scroll bars be dragged instead of only jumping to the click point ----
var drag_active = false
var drag_ctrl = null

func _viewport_pos(collision_point: Vector3) -> Vector2:
	var local_point = mesh_instance.to_local(collision_point)
	var mesh_size = _msize()
	return Vector2((local_point.x / mesh_size.x + 0.5) * viewport.size.x, (0.5 - local_point.y / mesh_size.y) * viewport.size.y)

func _mouse_event(pos: Vector2, pressed, motion: bool = false):
	var ev = InputEventMouseMotion.new() if motion else InputEventMouseButton.new()
	ev.position = pos
	ev.global_position = pos
	if motion:
		ev.speed = (pos - last_mouse_pos) * 60.0
		ev.relative = pos - last_mouse_pos
		ev.button_mask = BUTTON_MASK_LEFT if pressed else 0
	else:
		ev.button_index = BUTTON_LEFT
		ev.pressed = pressed
		ev.button_mask = BUTTON_MASK_LEFT if pressed else 0
	viewport.input(ev)

func _range_at(node: Node, pos: Vector2):
	for i in range(node.get_child_count() - 1, -1, -1):
		var child = node.get_child(i)
		var deeper = _range_at(child, pos)
		if deeper:
			return deeper
		if child is Range and not (child is ProgressBar) and child is Control:
			if child.is_visible_in_tree() and child.mouse_filter != Control.MOUSE_FILTER_IGNORE and child.get_global_rect().has_point(pos):
				return child
	return null

# Called by the controller every frame instead of handle_gaze_input. Same behaviour as before, except that a trigger
# press on a slider/scroll bar is held until the trigger is released, and the slider follows the ray meanwhile.
func handle_gaze_input_hold(collision_point: Vector3, click: bool, held: bool) -> Vector2:
	if not viewport or not mesh_instance:
		return Vector2.ZERO
	var pos = _viewport_pos(collision_point)
	if drag_active:
		_wake()
		if held:
			_mouse_event(pos, true, true)
			last_mouse_pos = pos
			return pos
		_mouse_event(pos, false)
		drag_active = false
		drag_ctrl = null
		last_mouse_pos = pos
		return pos
	if click:
		var sl = _range_at(viewport, pos)
		if sl != null:
			_mouse_event(pos, false, true)
			_mouse_event(pos, true)
			drag_active = true
			drag_ctrl = sl
			last_mouse_pos = pos
			is_hovering = true
			return pos
	return handle_gaze_input(collision_point, click)

# tells the viewport governor this window was touched, so it redraws every frame for a moment
func _wake():
	if viewport and viewport.has_meta("vp_gov"):
		viewport.get_meta("vp_gov").wake_vp(viewport)

func end_drag():
	if drag_active and viewport:
		_mouse_event(last_mouse_pos, false)
	drag_active = false
	drag_ctrl = null

func get_dwell_target_key() -> String:
	return last_dwell_key

func get_dwell_clickable():
	return last_clickable

# Called every frame while dwelling: illuminate after highlight_time, charge until execute_time
func update_gaze_dwell(dwell_timer: float, highlight_time: float, execute_time: float):
	_wake()
	var btn = last_clickable
	if btn == null or not is_instance_valid(btn):
		clear_gaze_dwell_visual()
		return

	if dwell_timer < highlight_time:
		if dwell_was_highlighted:
			clear_gaze_dwell_visual()
		return

	if dwell_visual_target != btn:
		clear_gaze_dwell_visual()
		dwell_visual_target = btn
		dwell_visual_modulate = btn.modulate
		dwell_was_highlighted = true
		_attach_dwell_bar(btn)
		print("[GAZE] Highlight → ", btn.name, " (", last_dwell_key, ")")

	var span = max(0.001, execute_time - highlight_time)
	var t = clamp((dwell_timer - highlight_time) / span, 0.0, 1.0)
	var pulse = 1.0 + 0.12 * sin(OS.get_ticks_msec() * 0.012)
	# neutral brightening, never a colour tint (Stage YZ: the dock must not turn blue/cyan while it is pointed at)
	var lift = (1.05 + 0.2 * t) * pulse
	btn.modulate = Color(lift, lift, lift, 1.0)
	if dwell_bar and is_instance_valid(dwell_bar):
		dwell_bar.value = t * 100.0

func _attach_dwell_bar(btn: Control):
	_free_dwell_bar()
	dwell_bar = ProgressBar.new()
	dwell_bar.name = "GazeDwellBar"
	dwell_bar.min_value = 0
	dwell_bar.max_value = 100
	dwell_bar.value = 0
	dwell_bar.percent_visible = false
	dwell_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Bottom strip, drawn above icon children so large app art doesn't cover it
	dwell_bar.anchor_left = 0.0
	dwell_bar.anchor_right = 1.0
	dwell_bar.anchor_top = 1.0
	dwell_bar.anchor_bottom = 1.0
	dwell_bar.margin_left = 6
	dwell_bar.margin_right = -6
	dwell_bar.margin_top = -14
	dwell_bar.margin_bottom = -2
	dwell_bar.rect_min_size = Vector2(0, 12)

	var bg = StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.08, 0.1, 0.85)
	bg.corner_radius_top_left = 3
	bg.corner_radius_top_right = 3
	bg.corner_radius_bottom_right = 3
	bg.corner_radius_bottom_left = 3
	var fg = StyleBoxFlat.new()
	fg.bg_color = Color(0.25, 0.95, 0.5, 1.0)
	fg.corner_radius_top_left = 3
	fg.corner_radius_top_right = 3
	fg.corner_radius_bottom_right = 3
	fg.corner_radius_bottom_left = 3
	dwell_bar.add_stylebox_override("bg", bg)
	dwell_bar.add_stylebox_override("fg", fg)
	btn.add_child(dwell_bar)
	btn.move_child(dwell_bar, btn.get_child_count() - 1)

func _free_dwell_bar():
	if dwell_bar != null and is_instance_valid(dwell_bar):
		dwell_bar.queue_free()
	dwell_bar = null

func clear_gaze_dwell_visual():
	_free_dwell_bar()
	if dwell_visual_target != null and is_instance_valid(dwell_visual_target):
		dwell_visual_target.modulate = dwell_visual_modulate
	dwell_visual_target = null
	dwell_was_highlighted = false

func _find_hovered_button(node: Node) -> Control:
	for i in range(node.get_child_count() - 1, -1, -1):
		var child = node.get_child(i)
		var deeper = _find_hovered_button(child)
		if deeper:
			return deeper
		if child is BaseButton:
			var b = child
			if b.visible and not b.disabled and b.is_hovered():
				return b
	return null

func _find_clickable_at(node: Node, pos: Vector2) -> Control:
	return _find_clickable_deepest(node, pos)

func _find_clickable_deepest(node: Node, pos: Vector2) -> Control:
	for i in range(node.get_child_count() - 1, -1, -1):
		var child = node.get_child(i)
		var deeper = _find_clickable_deepest(child, pos)
		if deeper:
			return deeper
		if child is Control:
			var c = child
			if not c.is_visible_in_tree():
				continue
			if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
				continue
			if not _control_contains(c, pos):
				continue
			if _is_clickable(c):
				return c
	return null

func _control_contains(c: Control, pos: Vector2) -> bool:
	var r = c.get_global_rect()
	if r.has_point(pos):
		return true
	# Fallback: some nested layouts report stale global rects until drawn
	var tl = c.rect_global_position
	var sz = c.rect_size
	return Rect2(tl, sz).has_point(pos)

func _is_clickable(c: Control) -> bool:
	if c is BaseButton:
		return not c.disabled
	return false

func handle_gaze_exit():
	end_drag()
	clear_gaze_dwell_visual()
	if is_hovering and viewport:
		_wake()
		var event_motion = InputEventMouseMotion.new()
		event_motion.position = Vector2(-9999, -9999)
		viewport.input(event_motion)
		is_hovering = false
	last_dwell_key = ""
	last_clickable = null

# Smooth scrolling for the Go's touchpad: frac = how far to move, as a fraction of the visible height (+ = towards the end).
var _wheel_acc = 0.0

func handle_scroll_view(frac: float):
	if not viewport or frac == 0.0:
		return
	_wake()
	var sc = ScrollFixS.find_at(viewport, last_mouse_pos)
	if sc != null:
		ScrollFixS.scroll_by(sc, frac * ScrollFixS.view_height(sc))
		return
	# something that scrolls by itself (the Browser page): one wheel notch per slice of a page
	_wheel_acc += frac
	while abs(_wheel_acc) >= 0.12:
		var down = _wheel_acc > 0.0
		_wheel_acc -= 0.12 if down else -0.12
		var button = BUTTON_WHEEL_DOWN if down else BUTTON_WHEEL_UP
		for pr in [true, false]:
			var ev = InputEventMouseButton.new()
			ev.position = last_mouse_pos
			ev.global_position = last_mouse_pos
			ev.button_index = button
			ev.pressed = pr
			viewport.input(ev)

func handle_scroll(scroll_vector: Vector2):
	if not viewport:
		return

	if abs(scroll_vector.y) > 0.05:
		_wake()
		# scroll containers are moved by ScrollFix (always reaches the real end); anything else gets a wheel event
		var sc = ScrollFixS.find_at(viewport, last_mouse_pos)
		if sc != null:
			ScrollFixS.step(sc, -1 if scroll_vector.y > 0 else 1)
			return
		var button = BUTTON_WHEEL_UP if scroll_vector.y > 0 else BUTTON_WHEEL_DOWN

		var event_scroll = InputEventMouseButton.new()
		event_scroll.position = last_mouse_pos
		event_scroll.global_position = last_mouse_pos
		event_scroll.button_index = button
		event_scroll.pressed = true
		viewport.input(event_scroll)

		var event_release = InputEventMouseButton.new()
		event_release.position = last_mouse_pos
		event_release.global_position = last_mouse_pos
		event_release.button_index = button
		event_release.pressed = false
		viewport.input(event_release)
