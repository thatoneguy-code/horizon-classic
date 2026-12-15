extends Reference
# Controller ray look, copied from the Quest v47-v50 recording (Stage YZ item 1, reworked in Stage YX.1):
#  - the ray is WHITE and the small white dot sits on whatever it points at while the controller is held still;
#  - while the controller is moving the ray turns BLUE and the dot is hidden;
#  - when the movement stops the ray goes back to white and the dot returns - and it turns blue AGAIN every time the
#    controller moves again, however slowly.
# (Observed in 48 frames of the reference video; the exact timings below are measured guesses, not Meta's numbers.)
#
# YX.1 fix. The first version measured speed from one physics tick to the next and needed 14 deg/s to switch to
# blue. Real aiming (small corrections, a slow drift) is often below that, and a per-tick sample is also noisy when
# physics and render ticks do not line up, so a second movement often never crossed the threshold and the ray stayed
# white. Now the speed is the angle travelled over a short sliding window of REAL time, the thresholds are lower, and
# there is a minimum angle (jitter dead-zone) so hand tremor on a "still" controller does not flicker the colour.

const MOVE_ON = 3.0     # degrees per second (over the window) that count as "moving"
const MOVE_OFF = 1.2    # below this the controller counts as still again
const SETTLE = 0.15     # seconds below MOVE_OFF before the ray turns white again
const WINDOW = 0.10     # seconds of history the speed is measured over
const FADE_IN = 16.0    # blue fade speed (per second)
const FADE_OUT = 9.0    # white fade speed
const WHITE = Color(0.97, 0.97, 0.97, 0.92)
const BLUE = Color(0.1, 0.42, 1.0, 0.95)

var t = 0.0             # 0 = still (white ray, dot shown), 1 = moving (blue ray, dot hidden)
var moving = false
var speed = 0.0         # last measured speed in deg/s (for tests)
var _hist = []          # [time_s, direction] pairs, newest last
var _clock = 0.0
var _still_for = 0.0
var _mat = null
var _dot_mat = null
var debug_log = false

func attach(laser, reticle):
	_mat = SpatialMaterial.new()
	_mat.flags_unshaded = true
	_mat.flags_transparent = true
	_mat.render_priority = 1
	_mat.albedo_color = WHITE
	laser.material_override = _mat
	laser.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF
	_dot_mat = SpatialMaterial.new()
	_dot_mat.flags_unshaded = true
	_dot_mat.flags_transparent = true
	_dot_mat.flags_no_depth_test = true
	_dot_mat.render_priority = 2
	_dot_mat.albedo_color = Color(1, 1, 1, 0.95)
	reticle.material_override = _dot_mat
	reticle.cast_shadow = MeshInstance.SHADOW_CASTING_SETTING_OFF

# fwd: the ray direction (world space, unit length). Returns true while the dot may be drawn.
func update(delta: float, fwd: Vector3) -> bool:
	if delta <= 0.0:
		return t < 0.98
	_clock += delta
	_hist.append([_clock, fwd])
	while _hist.size() > 2 and _clock - _hist[1][0] >= WINDOW:
		_hist.pop_front()                # keep exactly one sample at or before the window start
	var old = _hist[0]
	var span = _clock - old[0]
	if span > 0.0001 and _hist.size() > 1:
		var d = clamp(old[1].dot(fwd), -1.0, 1.0)
		speed = rad2deg(acos(d)) / max(span, 0.03)
	else:
		speed = 0.0
	var was = moving
	if speed > MOVE_ON:
		moving = true
		_still_for = 0.0
	elif speed < MOVE_OFF:
		_still_for += delta
		if _still_for >= SETTLE:
			moving = false
	else:
		_still_for = 0.0 if moving else _still_for     # in between: keep whatever state we had
	if debug_log and was != moving:
		print("[PTR] %s speed=%.2f deg/s" % ["MOVING (blue)" if moving else "STILL (white)", speed])
	t = move_toward(t, 1.0 if moving else 0.0, delta * (FADE_IN if moving else FADE_OUT))
	if _mat != null:
		_mat.albedo_color = WHITE.linear_interpolate(BLUE, t)
	if _dot_mat != null:
		_dot_mat.albedo_color = Color(1, 1, 1, 0.95 * (1.0 - t))
	return t < 0.98

func reset():
	moving = false
	t = 0.0
	speed = 0.0
	_still_for = 0.0
	_hist = []
