extends Reference

# Horizon Classic: reads a touchpad swipe and decides what the page should do when the finger lifts.
#
# The old glide took its speed from a running average, so the last, tiny "roll back" a finger makes as it leaves the pad
# (and any single odd reading) could turn into a glide the other way: the page jumped back up as you reached the bottom.
# Here the glide is only started when the finger was really moving, in one direction, right up to the moment it lifted,
# and the very last reading before the lift is never trusted.
#
# Numbers are touchpad units (the pad is -1..1) and seconds. The file also keeps a short trace that is written when the finger
# lifts, so a real headset shows exactly what the pad reported (trackpad-diag.txt).

const WINDOW_MS = 140       # only the last bit of the swipe decides the glide
const STALE_MS = 90         # the finger must have been moving this recently when it lifted
const MIN_FLING = 0.6       # slower than this (units per second) does not glide
const MAX_FLING = 6.0
const MAX_TRACE = 40
const LOG_USER = "user://trackpad-diag.txt"
const LOG_SD = "/sdcard/OldUI-Go/trackpad-diag.txt"
const MAX_LOG = 80
# A finger cannot teleport. If the pad reports a new position far from the last one, or after a pause, the finger was
# lifted and put down somewhere else (the Go does not always report the lift): that is a NEW touch, not a swipe of
# that many pads in the other direction (which threw the page to the top).
const JUMP = 0.30           # one reading moving this far (pad units) is a new touch
const GAP_MS = 120          # after a pause this long ...
const GAP_JUMP = 0.10       # ... a move this far is also a new touch

var touching = false
var last_y = 0.0
var samples = []     # [ms, y]
var trace = []       # text lines for the diagnostics

func start(y: float, t: int):
	touching = true
	last_y = y
	samples = [[t, y]]
	trace = ["%d start y=%.3f" % [t, y]]

# a new reading while the finger is down; returns how far it moved since the last one
func move(y: float, t: int) -> float:
	var d = y - last_y
	var gap = t - (int(samples[samples.size() - 1][0]) if samples.size() > 0 else t)
	if abs(d) > JUMP or (gap > GAP_MS and abs(d) > GAP_JUMP):
		trace.append("%d JUMP y=%.3f d=%.3f gap=%d ms -> new touch, no scroll" % [t, y, d, gap])
		_write_trace(true)
		start(y, t)
		return 0.0
	last_y = y
	samples.append([t, y])
	_prune(t)
	if trace.size() < MAX_TRACE:
		trace.append("%d y=%.3f d=%.3f" % [t, y, d])
	return d

func _prune(t: int):
	while samples.size() > 2 and t - int(samples[0][0]) > WINDOW_MS * 2:
		samples.remove(0)

# the finger left the pad. Returns the glide speed (units per second, + towards the end), or 0.0 for no glide.
func release(t: int) -> float:
	touching = false
	var v = _fling(t)
	trace.append("%d lift fling=%.3f" % [t, v])
	_write_trace()
	return v

func _fling(t: int) -> float:
	var n = samples.size()
	if n < 3:
		return 0.0
	# never trust the last reading: it is the one the finger distorts as it lifts
	var use = samples.slice(0, n - 2)
	var end_t = int(use[use.size() - 1][0])
	if t - end_t > STALE_MS + 40:
		return 0.0
	var from = 0
	for i in range(use.size()):
		if end_t - int(use[i][0]) <= WINDOW_MS:
			from = i
			break
	if use.size() - from < 2:
		return 0.0
	var dt = float(end_t - int(use[from][0])) / 1000.0
	if dt < 0.03:
		return 0.0
	var v = (float(use[use.size() - 1][1]) - float(use[from][1])) / dt
	if abs(v) < MIN_FLING:
		return 0.0
	# every step in the window must agree with the glide direction (a wobble means the finger was not swiping)
	var against = 0
	for i in range(from + 1, use.size()):
		var step = float(use[i][1]) - float(use[i - 1][1])
		if step * v < -0.004:
			against += 1
	if against > 0:
		return 0.0
	return clamp(v, -MAX_FLING, MAX_FLING)

func _write_trace(force: bool = false):
	if trace.size() < 4 and not force:
		return
	var path = LOG_SD if OS.get_name() == "Android" else LOG_USER
	var f = File.new()
	var lines = []
	if f.file_exists(path) and f.open(path, File.READ) == OK:
		lines = f.get_as_text().split("\n", false)
		f.close()
	lines.append("--- swipe")
	for l in trace:
		lines.append(l)
	while lines.size() > MAX_LOG:
		lines.remove(0)
	if f.open(path, File.WRITE) == OK:
		f.store_string(PoolStringArray(lines).join("\n") + "\n")
		f.close()
