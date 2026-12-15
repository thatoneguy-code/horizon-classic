extends RayCast

const DEFAULT_RETICLE_DISTANCE = 1.5
const RETICLE_SURFACE_OFFSET = 0.02
const RETICLE_REFERENCE_DISTANCE = 1.5
const RETICLE_BASE_SCALE = 0.55

# Gaze click without joystick:
#  - 1s on same button → illuminate + progress bar
#  - 3s more (4s total) → execute click
#  - look away → cancel highlight + timer
const DWELL_HIGHLIGHT_TIME = 1.0
const DWELL_EXECUTE_TIME = 4.0
const DWELL_COOLDOWN = 0.8

var last_collider = null
var is_clicked = false
var show_gaze_cursor = true

var last_trackpad_y = 0.0
var trackpad_touched = false

signal gaze_dwell_started
signal gaze_dwell_progress(rate)
signal gaze_dwell_completed(collider, collision_point)
signal gaze_dwell_cancelled

var dwell_collider = null
var dwell_collision_point = Vector3.ZERO
var dwell_timer = 0.0
var dwell_active = false
var dwell_enabled = true
var dwell_key = ""
var dwell_cooldown_left = 0.0
var dwell_highlighted = false

onready var reticle = get_node_or_null("../Reticle")

func _ready():
	enabled = true
	cast_to = Vector3(0, 0, -10)

	var config = ConfigFile.new()
	var err = config.load("user://settings.cfg")
	if err == OK:
		show_gaze_cursor = config.get_value("system", "show_gaze_cursor", true)

func _physics_process(delta):
	if dwell_cooldown_left > 0.0:
		dwell_cooldown_left = max(0.0, dwell_cooldown_left - delta)

	var controller = get_node_or_null("../../ARVRController")
	var controller_active = false
	var arvr_interface = ARVRServer.get_primary_interface()
	if controller and arvr_interface and arvr_interface.is_initialized():
		controller_active = controller.get_is_active() or controller.get("debug_force_active")

	var main_launcher = get_node_or_null("../../..")
	var is_mouse_joystick = false
	if OS.get_name() != "Android" and main_launcher and main_launcher.get("debug_mouse_as_joystick"):
		is_mouse_joystick = true

	if controller_active or is_mouse_joystick:
		if reticle:
			reticle.visible = false
		if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
			_hub_exit(last_collider)
			last_collider.handle_gaze_exit()
		last_collider = null
		reset_dwell()
		return

	if reticle:
		reticle.visible = show_gaze_cursor

	if is_colliding():
		var collider = get_collider()
		var collision_point = get_collision_point()
		var camera = get_parent()

		if reticle:
			var normal = get_collision_normal()
			var to_collision = collision_point - camera.global_transform.origin
			if normal.dot(to_collision) > 0:
				normal = -normal
			reticle.transform.origin = to_local(collision_point + normal * RETICLE_SURFACE_OFFSET)
			var distance_to_camera = reticle.global_transform.origin.distance_to(camera.global_transform.origin)
			var uniform_scale = RETICLE_BASE_SCALE * distance_to_camera / RETICLE_REFERENCE_DISTANCE
			reticle.scale = Vector3(uniform_scale, uniform_scale, uniform_scale)

		if collider and collider.has_method("handle_gaze_input"):
			collider.handle_gaze_input(collision_point, is_clicked)
			_hub_hit(collider, collision_point, is_clicked)
			last_collider = collider

			var target_key = _resolve_dwell_key(collider)
			var can_dwell = dwell_enabled and target_key != "" and dwell_cooldown_left <= 0.0

			if can_dwell:
				if collider == dwell_collider and target_key == dwell_key:
					dwell_timer += delta
					dwell_collision_point = collision_point
					var rate = dwell_timer / DWELL_EXECUTE_TIME
					emit_signal("gaze_dwell_progress", rate)

					if collider.has_method("update_gaze_dwell"):
						collider.update_gaze_dwell(dwell_timer, DWELL_HIGHLIGHT_TIME, DWELL_EXECUTE_TIME)

					if dwell_timer >= DWELL_HIGHLIGHT_TIME and not dwell_highlighted:
						dwell_highlighted = true
						print("[GAZE] 1s highlight on ", target_key)

					if dwell_timer >= DWELL_EXECUTE_TIME and not dwell_active:
						dwell_active = true
						print("[GAZE] 4s execute → click (", target_key, ")")
						emit_signal("gaze_dwell_completed", collider, collision_point)
						if collider.has_method("clear_gaze_dwell_visual"):
							collider.clear_gaze_dwell_visual()
						collider.handle_gaze_input(collision_point, true)
						_hub_hit(collider, collision_point, true)
						dwell_cooldown_left = DWELL_COOLDOWN
						reset_dwell(false)
				else:
					if dwell_collider != null:
						if dwell_collider.has_method("clear_gaze_dwell_visual"):
							dwell_collider.clear_gaze_dwell_visual()
						emit_signal("gaze_dwell_cancelled")
					dwell_collider = collider
					dwell_key = target_key
					dwell_collision_point = collision_point
					dwell_timer = 0.0
					dwell_active = false
					dwell_highlighted = false
					emit_signal("gaze_dwell_started")
					print("[GAZE] Dwell aim → ", target_key)
			else:
				if dwell_collider != null:
					reset_dwell()

			# Headset trackpad scroll
			var current_trackpad_y = Input.get_joy_axis(0, 1)
			if abs(current_trackpad_y) > 0.01:
				if not trackpad_touched:
					trackpad_touched = true
					last_trackpad_y = current_trackpad_y
				else:
					var delta_y = current_trackpad_y - last_trackpad_y
					if abs(delta_y) > 0.04:
						if collider.has_method("handle_scroll"):
							collider.handle_scroll(Vector2(0, -delta_y * 8.0))
						last_trackpad_y = current_trackpad_y
			else:
				trackpad_touched = false
		else:
			if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
				_hub_exit(last_collider)
				last_collider.handle_gaze_exit()
			last_collider = null
			reset_dwell()
	else:
		if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
			_hub_exit(last_collider)
			last_collider.handle_gaze_exit()
		last_collider = null
		reset_dwell()

		if reticle:
			reticle.transform.origin = Vector3(0, 0, -DEFAULT_RETICLE_DISTANCE)
			var distance_to_camera = reticle.transform.origin.length()
			var uniform_scale = RETICLE_BASE_SCALE * distance_to_camera / RETICLE_REFERENCE_DISTANCE
			reticle.scale = Vector3(uniform_scale, uniform_scale, uniform_scale)

	is_clicked = false

func _resolve_dwell_key(collider) -> String:
	if collider.has_method("get_dwell_target_key"):
		return collider.get_dwell_target_key()
	return "area:%d" % collider.get_instance_id()

func reset_dwell(emit_cancel = true):
	if dwell_collider != null and is_instance_valid(dwell_collider):
		if dwell_collider.has_method("clear_gaze_dwell_visual"):
			dwell_collider.clear_gaze_dwell_visual()
		if emit_cancel:
			emit_signal("gaze_dwell_cancelled")
	dwell_collider = null
	dwell_collision_point = Vector3.ZERO
	dwell_timer = 0.0
	dwell_active = false
	dwell_highlighted = false
	dwell_key = ""

func set_dwell_enabled(enabled: bool):
	dwell_enabled = enabled
	if not enabled:
		reset_dwell()

func trigger_click():
	is_clicked = true


# ---- PointerHub reporting (observation only; does not change behaviour) ----
func _hub():
	var ml = get_node_or_null("../../..")
	if ml:
		return ml.get("pointer_hub")
	return null

func _hub_hit(collider, point, clicked):
	var hb = _hub()
	if hb:
		hb.report_hit("gaze", collider, point, clicked)

func _hub_exit(collider):
	var hb = _hub()
	if hb:
		hb.report_exit("gaze", collider)
