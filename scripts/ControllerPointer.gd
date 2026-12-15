extends ARVRController

const RETICLE_SURFACE_OFFSET = 0.02
const RETICLE_REFERENCE_DISTANCE = 1.5
const RETICLE_BASE_SCALE = 1.125

# Anchor under the HMD (right / down / forward). Never use API position on device.
const VIRTUAL_POINTER_OFFSET = Vector3(0.2, -0.22, -0.35)

onready var raycast = $RayCast
onready var laser_beam = $LaserBeam
onready var reticle = $Reticle
onready var camera = get_node_or_null("../ARVRCamera")
onready var virtual_pointer = get_node_or_null("../ARVRCamera/VirtualPointer")

var last_collider = null
var was_button_pressed = false
var debug_force_active = false
var debug_click_triggered = false
var android_virtual_rig = false
var _debug_log_timer = 0.0

const PointerLookS = preload("res://scripts/PointerLook.gd")
const HandS = preload("res://scripts/ControllerHand.gd")
const ModelS = preload("res://scripts/ControllerModel.gd")
var model = null
var hand_info = {"hand": "right", "source": "not checked yet", "known": false}
var hand_pref = "auto"       # "auto", "left" or "right" (Settings > Hands and Controllers)
var show_model = true
var hand = "right"           # what is in use now
var _hand_t = 0.0
var look = PointerLookS.new()
var last_trackpad_y = 0.0
var trackpad_touched = false
const SCROLL_GAIN = 0.75   # pages per full unit of touchpad travel
const FLING_MIN = 0.35     # touchpad units per second: slower than this does not glide
var fling_v = 0.0
var fling_active = false
const TouchS = preload("res://scripts/TouchScroll.gd")
const WindowPushS = preload("res://scripts/WindowPush.gd")
const ExpS = preload("res://scripts/Experimental.gd")
var touch = TouchS.new()
var push = WindowPushS.new()     # touchpad push / pull of a held window bar (WindowPush.gd)
var fling_target = null

# the anchor sits on the side of the hand the controller is set up for
func _offset() -> Vector3:
	return Vector3(-VIRTUAL_POINTER_OFFSET.x if hand == "left" else VIRTUAL_POINTER_OFFSET.x, VIRTUAL_POINTER_OFFSET.y, VIRTUAL_POINTER_OFFSET.z)

func _load_hand_prefs():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		hand_pref = str(cfg.get_value("controller", "hand", "auto"))
		show_model = bool(cfg.get_value("controller", "show_model", true))

# called by Settings after a change
func apply_prefs():
	_load_hand_prefs()
	_refresh_hand()
	if model != null:
		model.visible = show_model and get_is_active()

# Horizon Classic: the hand must not flip by itself. On the Go the controller id is swapped while the remote is inactive (see
# _physics_process), so a guess made from the id jumped the anchor from one side to the other. A guess that is not backed by the
# tracker is ignored once a hand is set, and a change has to be seen three checks in a row.
var _hand_set = false
var _hand_votes = 0

func _refresh_hand():
	var det = HandS.detect(self)
	hand_info = det
	var want = HandS.resolve(hand_pref, det)
	if hand_pref == "auto" and _hand_set and not bool(det.get("known", false)):
		want = hand
	if want != hand and _hand_set and hand_pref == "auto":
		_hand_votes += 1
		if _hand_votes < 3:
			want = hand
	if want == hand:
		_hand_votes = 0
	hand = want
	_hand_set = true
	if model != null:
		model.set_hand(hand)
	if virtual_pointer != null and is_instance_valid(virtual_pointer) and not android_virtual_rig:
		virtual_pointer.transform.origin = _offset()

func hand_text() -> String:
	var t = "Left" if hand == "left" else "Right"
	if hand_pref == "auto":
		return t + " hand (" + str(hand_info.get("source", "")) + ")"
	return t + " hand (chosen in Settings; the headset says: " + str(hand_info.get("hand", "?")) + ", " + str(hand_info.get("source", "")) + ")"

func _build_model():
	if model != null:
		return
	model = ModelS.new()
	var par = _pointer_spatial()
	par.add_child(model)
	model.visible = false

# rig only: puts the model in front of the camera for a screenshot
func debug_show_model(dist: float = 0.45, yaw: float = 0.3, pitch: float = -0.4):
	if model == null:
		return
	if model.get_parent() != null:
		model.get_parent().remove_child(model)
	get_tree().root.add_child(model)
	model.visible = true
	model.global_transform = Transform(Basis(Vector3(0, 1, 0), yaw) * Basis(Vector3(1, 0, 0), pitch), Vector3(0.0, 1.45, -dist))
	model.update_state(Vector2(0.3, -0.2), false, false)

func trigger_click():
	debug_click_triggered = true

func _pointer_spatial():
	if android_virtual_rig and virtual_pointer and is_instance_valid(virtual_pointer):
		return virtual_pointer
	return self

func _ensure_virtual_pointer():
	if virtual_pointer and is_instance_valid(virtual_pointer):
		return
	if not camera:
		return
	virtual_pointer = camera.get_node_or_null("VirtualPointer")
	if virtual_pointer:
		return
	virtual_pointer = Spatial.new()
	virtual_pointer.name = "VirtualPointer"
	virtual_pointer.transform.origin = _offset()
	camera.add_child(virtual_pointer)
	print("[CTRL] Created VirtualPointer anchor under ARVRCamera")

func _setup_android_virtual_rig():
	# Detach laser/ray from ARVRController so OVR pose updates cannot drag them to the floor.
	# VirtualPointer stays under the camera (fixed local offset) and only receives API rotation.
	if OS.get_name() != "Android":
		return
	_ensure_virtual_pointer()
	if not virtual_pointer:
		print("[CTRL] ERROR: VirtualPointer missing; laser will follow broken API pose")
		return
	if raycast.get_parent() != virtual_pointer:
		remove_child(raycast)
		virtual_pointer.add_child(raycast)
		raycast.transform = Transform()
	if laser_beam.get_parent() != virtual_pointer:
		remove_child(laser_beam)
		virtual_pointer.add_child(laser_beam)
	if reticle.get_parent() != virtual_pointer:
		remove_child(reticle)
		virtual_pointer.add_child(reticle)
	android_virtual_rig = true
	print("[CTRL] Android virtual rig active (origin=camera anchor, rotation=API)")

# Horizon Classic: the anchor is held by the BODY, not the head. Only the head's turning (yaw) is followed, and only once you have
# turned more than ~25 degrees (a slow catch-up), so looking up, down or around a little does not drag the remote around.
const BODY_DEADZONE = 0.45
var _body_yaw = 0.0
var _body_init = false

func _update_body_yaw(delta: float):
	var cb = camera.global_transform.basis
	var f = -cb.z
	var yaw = atan2(-f.x, -f.z)
	if not _body_init:
		_body_yaw = yaw
		_body_init = true
		return
	var d = wrapf(yaw - _body_yaw, -PI, PI)
	if abs(d) > BODY_DEADZONE:
		_body_yaw += (d - sign(d) * BODY_DEADZONE) * min(1.0, delta * 4.0)
		_body_yaw = wrapf(_body_yaw, -PI, PI)

# Arm model: the remote is held on a short arm that pivots at the body, so pointing left, right, up or down also moves the
# remote itself that way (like a real arm), instead of the remote only turning on the spot. At rest (pointing straight along
# the body's heading) the swing is zero, so the resting place of the remote does not change.
const ARM_LEN = 0.30
static func arm_swing(basis: Basis, body: Basis) -> Vector3:
	var reach = Vector3(0, 0, -ARM_LEN)
	return basis.xform(reach) - body.xform(reach)

func _update_android_virtual_pose():
	if not android_virtual_rig or not virtual_pointer or not camera:
		return
	_update_body_yaw(get_physics_process_delta_time())
	# Position: head position + a fixed spot on the body's side (yaw only). Rotation: real 3DOF controller basis.
	var o = _offset()
	var yb = Basis(Vector3(0, 1, 0), _body_yaw)
	var basis = global_transform.basis
	var origin = camera.global_transform.origin + yb.xform(o) + arm_swing(basis, yb)
	virtual_pointer.global_transform = Transform(basis, origin)
	raycast.force_raycast_update()

func _ready():
	# Controller ID 1 is standard for Oculus Go
	controller_id = 1
	laser_beam.visible = false
	reticle.visible = false
	raycast.enabled = true
	raycast.cast_to = Vector3(0, 0, -10)
	_load_hand_prefs()
	_setup_android_virtual_rig()
	_build_model()
	_refresh_hand()
	
	# Quest-style ray: white laser + white dot at rest, blue laser and no dot while the controller moves (PointerLook.gd)
	look.attach(laser_beam, reticle)
	look.debug_log = false     # prints "[PTR] MOVING/STILL" on every state change (cheap; shows up in logcat for diagnosing on the Go)
	reticle.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF

func _input(event):
	# If on PC (not Android), allow toggling controller debug mode with key 'C'
	if OS.get_name() != "Android":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.scancode == KEY_C:
				debug_force_active = not debug_force_active
				print("[DEBUG] Controller force active state: ", debug_force_active)

func _physics_process(delta):
	if fling_active:
		if trackpad_touched or fling_target == null or not is_instance_valid(fling_target) or abs(fling_v) < FLING_MIN * 0.5:
			fling_active = false
			fling_v = 0.0
		else:
			fling_target.handle_scroll_view(fling_v * delta * SCROLL_GAIN)
			fling_v *= pow(0.03, delta)
	var main_launcher = get_node_or_null("../..")
	var is_mouse_joystick = false
	if OS.get_name() != "Android" and main_launcher and main_launcher.get("debug_mouse_as_joystick"):
		is_mouse_joystick = true

	var active = get_is_active() or debug_force_active or is_mouse_joystick
	if not active:
		# Auto-detect active controller ID (1 or 2) for Oculus Go
		if OS.get_name() == "Android" and not debug_force_active:
			var other_id = 2 if controller_id == 1 else 1
			controller_id = other_id
			active = get_is_active()
			
	_hand_t += delta
	if _hand_t >= 1.0:
		_hand_t = 0.0
		var before = hand
		_refresh_hand()
		if before != hand:
			print("[CTRL] hand changed: ", hand, " via ", hand_info.get("source", ""))
	if model != null:
		model.visible = show_model and active
	if not active:
		laser_beam.visible = false
		reticle.visible = false
		look.reset()
		if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
			_hub_exit(last_collider)
			last_collider.handle_gaze_exit()
		last_collider = null
		return

	var pointer = _pointer_spatial()
	
	# Android: drive virtual rig (camera position + API rotation). Never move laser with API origin.
	if android_virtual_rig:
		_update_android_virtual_pose()
		_debug_log_timer += delta
		if _debug_log_timer >= 2.0:
			_debug_log_timer = 0.0
			print("[CTRL] cam_y=", camera.global_transform.origin.y,
				" api_y=", global_transform.origin.y,
				" virt_y=", pointer.global_transform.origin.y)
	
	# On PC in debug mode, simulate controller position relative to camera
	if (debug_force_active or is_mouse_joystick) and OS.get_name() != "Android":
		var active_camera = camera
		if main_launcher and not main_launcher.get("is_vr_active"):
			active_camera = get_node_or_null("../FallbackCamera")
			
		if active_camera:
			# Place controller slightly to the right and down relative to the camera
			global_transform.origin = active_camera.global_transform.origin + active_camera.global_transform.basis.x * 0.2 + active_camera.global_transform.basis.y * -0.3
			
			# Aim at gaze collision point if any
			var camera_raycast = active_camera.get_node_or_null("RayCast")
			if camera_raycast and camera_raycast.is_colliding():
				var target_point = camera_raycast.get_collision_point()
				look_at(target_point, Vector3.UP)
			else:
				# Just point forward aligned with camera rotation
				global_transform.basis = active_camera.global_transform.basis
			
			# Force update of the raycast since we manually updated the transform this frame
			raycast.force_raycast_update()

	# Controller is active
	laser_beam.visible = true
	var dot_ok = look.update(delta, -pointer.global_transform.basis.z.normalized())
	reticle.visible = dot_ok
	
	# Detect clicks from:
	# - button 15 (Quest index trigger)
	# - button 7 (Go index trigger)
	# - button 1 (Quest touchpad click; on the Go this is the Back button, which the hub takes out of the click set)
	# - button 3 (Go touchpad click)
	# - standard joypad buttons (device 0) as fallback
	var is_clicked = false
	var trigger_pressed = (
		_click_btn(15) or 
		_click_btn(7) or 
		_click_btn(1) or 
		_click_btn(3) or 
		Input.is_joy_button_pressed(0, 7) or 
		Input.is_joy_button_pressed(0, 3)
	)
	if debug_force_active or is_mouse_joystick:
		trigger_pressed = trigger_pressed or Input.is_mouse_button_pressed(BUTTON_LEFT) or Input.is_action_pressed("ui_click_alternativo") or debug_click_triggered
		
	if trigger_pressed and not was_button_pressed:
		is_clicked = true
	was_button_pressed = trigger_pressed
	if model != null and model.visible:
		var tp = null
		var ax = get_joystick_axis(0)
		var ay = get_joystick_axis(1)
		if abs(ax) > 0.01 or abs(ay) > 0.01:
			tp = Vector2(ax, ay)
		model.update_state(tp, _click_btn(7) or _click_btn(15) or debug_click_triggered, _click_btn(3) or _click_btn(1))
	
	# Clear programmatic trigger click
	debug_click_triggered = false
	
	# While a window's bar is held, the touchpad pushes / pulls the window (bigger / smaller / locked to the dock) and the
	# page under the pointer must not scroll.
	var wm = main_launcher.get("windows") if main_launcher != null else null
	var pushing = wm != null and wm.grab != null and wm.grab["kind"] == "move"
	if pushing:
		var py = get_joystick_axis(1)
		if abs(py) <= 0.01:
			py = Input.get_joy_axis(0, 1)
		push.feed(wm, py, OS.get_ticks_msec(), ExpS.is_on("reverse_push"))
		trackpad_touched = false
		fling_active = false
		fling_v = 0.0
	else:
		push.reset()
	if raycast.is_colliding():
		var collider = raycast.get_collider()
		var collision_point = raycast.get_collision_point()
		var local_point = pointer.to_local(collision_point)
		
		# Position reticle at collision point, offset toward the controller along the laser beam
		# so the circle stays centered on the ray regardless of camera angle
		var to_controller = pointer.global_transform.origin - collision_point
		var offset_dir = to_controller.normalized() if to_controller.length() > 0.001 else pointer.global_transform.basis.z.normalized()
		reticle.transform.origin = pointer.to_local(collision_point + offset_dir * RETICLE_SURFACE_OFFSET)
		if camera and reticle:
			var distance_to_camera = reticle.global_transform.origin.distance_to(camera.global_transform.origin)
			var uniform_scale = RETICLE_BASE_SCALE * distance_to_camera / RETICLE_REFERENCE_DISTANCE
			reticle.scale = Vector3(uniform_scale, uniform_scale, uniform_scale)

		# Scale laser beam cylinder along local Y axis (forward direction)
		var distance = local_point.length()
		laser_beam.scale.y = distance
		laser_beam.transform.origin = Vector3(0, 0, -distance / 2.0)
		
		if collider and collider.has_method("handle_gaze_input"):
			if last_collider != collider and last_collider and is_instance_valid(last_collider) and last_collider.has_method("end_drag"):
				last_collider.end_drag()
			if collider.has_method("handle_gaze_input_hold"):
				collider.handle_gaze_input_hold(collision_point, is_clicked, trigger_pressed)
			else:
				collider.handle_gaze_input(collision_point, is_clicked)
			_hub_hit(collider, collision_point, is_clicked)
			last_collider = collider
			
			# Handle trackpad scrolling (swiping): the page follows the finger (a full pad swipe is about one and a half
			# pages). The glide after you lift is decided by TouchScroll.gd (only a clean, still-moving swipe glides).
			var current_trackpad_y = get_joystick_axis(1)
			if abs(current_trackpad_y) <= 0.01:
				current_trackpad_y = Input.get_joy_axis(0, 1)
			var now_ms = OS.get_ticks_msec()
			if pushing:
				pass
			elif abs(current_trackpad_y) > 0.01:
				if not trackpad_touched:
					trackpad_touched = true
					touch.start(current_trackpad_y, now_ms)
					fling_v = 0.0
					fling_active = false
				else:
					var delta_y = touch.move(current_trackpad_y, now_ms)
					if abs(delta_y) > 0.004:
						if collider.has_method("handle_scroll_view"):
							collider.handle_scroll_view(delta_y * SCROLL_GAIN)
						elif collider.has_method("handle_scroll"):
							collider.handle_scroll(Vector2(0, -delta_y * 8.0))
				fling_target = collider
			else:
				if trackpad_touched:
					fling_v = touch.release(now_ms)
					if abs(fling_v) > 0.0 and fling_target != null:
						fling_active = true
				trackpad_touched = false
		else:
			if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
				_hub_exit(last_collider)
				last_collider.handle_gaze_exit()
			last_collider = null
	else:
		# Reset laser beam to default length when not pointing at panels
		var default_dist = 10.0
		laser_beam.scale.y = default_dist
		laser_beam.transform.origin = Vector3(0, 0, -default_dist / 2.0)
		reticle.transform.origin = Vector3(0, 0, -default_dist)
		if camera and reticle:
			var distance_to_camera = reticle.global_transform.origin.distance_to(camera.global_transform.origin)
			var uniform_scale = RETICLE_BASE_SCALE * distance_to_camera / RETICLE_REFERENCE_DISTANCE
			reticle.scale = Vector3(uniform_scale, uniform_scale, uniform_scale)
		
		if last_collider and is_instance_valid(last_collider) and last_collider.has_method("handle_gaze_exit"):
			_hub_exit(last_collider)
			last_collider.handle_gaze_exit()
		last_collider = null


# ---- PointerHub reporting (observation only; does not change behaviour) ----
func _hub():
	var ml = get_node_or_null("../..")
	if ml:
		return ml.get("pointer_hub")
	return null

func _hub_hit(collider, point, clicked):
	var hb = _hub()
	if hb:
		hb.report_hit("controller", collider, point, clicked)

func _hub_exit(collider):
	var hb = _hub()
	if hb:
		hb.report_exit("controller", collider)

# a controller button counts as a click unless the PointerHub says it is the Back button (button 1 by default)
var _hub = null
func _click_btn(i: int) -> bool:
	if not is_button_pressed(i):
		return false
	if _hub == null or not is_instance_valid(_hub):
		var ml = get_node_or_null("../..")
		_hub = ml.get("pointer_hub") if ml != null else null
	return _hub == null or _hub.click_button(i)
