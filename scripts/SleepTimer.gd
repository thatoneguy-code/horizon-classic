extends Node

# Stage Z.4: sleep timer. Quick Settings > moon-and-clock button: tap to cycle Off / 15 / 30 / 60 / 90 minutes.
# When the time is up Horizon Classic fades to black over 20 seconds (a black sheet in front of your eyes) and stays black until
# you press the trigger or touchpad. WHAT IT CANNOT DO: it cannot switch the headset off or stop another app, and it only runs
# while Horizon Classic is the app in front (Android pauses it behind other apps). If the time runs out while another app was
# in front, you get a notice instead of a sudden black screen.

const STEPS = [0, 15, 30, 60, 90]
const FADE_S = 20.0
const WARN_S = 60

var main = null
var end_at = 0          # unix time, 0 = off
var minutes = 0
var sheet = null
var fade = -1.0         # -1 not fading, 0..1 progress, stays 1 while black
var _warned = false
var _last = 0
var _acc = 0.0

func setup(m):
	main = m
	name = "SleepTimer"
	_last = OS.get_unix_time()

func active() -> bool:
	return end_at > 0

func remaining() -> int:
	return int(max(0, end_at - OS.get_unix_time())) if end_at > 0 else 0

func cycle():
	var i = STEPS.find(minutes)
	start(STEPS[(i + 1) % STEPS.size()])

func start(mins: int):
	minutes = mins
	_warned = false
	_wake()
	if mins <= 0:
		end_at = 0
		return
	end_at = OS.get_unix_time() + mins * 60

func label() -> String:
	if end_at <= 0:
		return "Sleep timer: off"
	var r = remaining()
	return "Sleep timer: %d min left" % int(ceil(float(r) / 60.0)) if r > 0 else "Sleep timer: time's up"

func _process(delta):
	var now = OS.get_unix_time()
	var gap = now - _last
	_last = now
	if fade >= 0.0:
		fade = min(1.0, fade + delta / FADE_S)
		_set_alpha(fade)
		if main.pointer_hub != null and main.pointer_hub.trigger_down() and fade > 0.15:
			_wake()
			main.notify("system", "Sleep timer ended", "Welcome back.", "")
		return
	if end_at <= 0:
		return
	var r = end_at - now
	if gap > 5 and r <= 0:
		# Android had us paused (another app in front) and the time ran out meanwhile: no sudden black screen
		end_at = 0
		main.notify("system", "Sleep timer ran out", "It ended while another app was open. It can't close other apps or turn the headset off.", "")
		return
	if r <= WARN_S and not _warned and r > 0:
		_warned = true
		main.notify("system", "Sleep timer", "The screen fades to black in about a minute. Press the trigger to cancel.", "")
	if r <= 0:
		end_at = 0
		_begin_fade()

func _begin_fade():
	if sheet == null:
		sheet = MeshInstance.new()
		var q = QuadMesh.new()
		q.size = Vector2(6, 6)
		sheet.mesh = q
		var mat = SpatialMaterial.new()
		mat.flags_unshaded = true
		mat.flags_transparent = true
		mat.flags_no_depth_test = true
		mat.render_priority = 120
		mat.albedo_color = Color(0, 0, 0, 0)
		sheet.material_override = mat
		sheet.translation = Vector3(0, 0, -0.35)
		main.camera.add_child(sheet)
	sheet.visible = true
	fade = 0.0
	_set_alpha(0.0)

func _set_alpha(a: float):
	if sheet != null:
		sheet.material_override.albedo_color = Color(0, 0, 0, a)

func _wake():
	fade = -1.0
	if sheet != null:
		sheet.visible = false
