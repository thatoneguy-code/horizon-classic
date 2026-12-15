extends Reference

# Stage Z.6: a small flight recorder for the on-screen keyboard, so lag on the headset can be measured instead of guessed.
# While the keyboard is open it notes every frame slower than SLOW_MS together with what the engine says it spent (script time,
# physics time, draw calls, which windows were redrawing) and how long each key press took inside the script. When the keyboard
# closes it writes /sdcard/OldUI-Go/keyboard-perf.txt (user://keyboard-perf.txt on a PC). Costs a few microseconds per frame.

const SLOW_MS = 45.0
const MAX_ROWS = 120

var rows = []
var frames = 0
var total_ms = 0.0
var worst_ms = 0.0
var keys = 0
var key_total_us = 0
var key_worst_us = 0
var key_worst_name = ""
var _t0 = 0
var _last_key = ""
var _last_key_ms = -1000

func begin():
	rows = []
	frames = 0
	total_ms = 0.0
	worst_ms = 0.0
	keys = 0
	key_total_us = 0
	key_worst_us = 0
	key_worst_name = ""
	_t0 = OS.get_ticks_msec()

func key_done(name: String, us: int):
	keys += 1
	key_total_us += us
	_last_key = name
	_last_key_ms = OS.get_ticks_msec()
	if us > key_worst_us:
		key_worst_us = us
		key_worst_name = name

func tick(delta: float, gov):
	var ms = delta * 1000.0
	frames += 1
	total_ms += ms
	worst_ms = max(worst_ms, ms)
	if ms < SLOW_MS or rows.size() >= MAX_ROWS:
		return
	var awake = []
	if gov != null:
		for id in gov.e:
			if gov.e[id]["mode"] == Viewport.UPDATE_ALWAYS:
				awake.append(id)
	var since_key = OS.get_ticks_msec() - _last_key_ms
	rows.append("t=%.1fs frame=%.0fms script=%.0fms physics=%.0fms drawcalls=%d verts=%d awake=[%s] key=%s(%dms ago)" % [
		(OS.get_ticks_msec() - _t0) / 1000.0, ms,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_VERTICES_IN_FRAME)),
		PoolStringArray(awake).join(","), _last_key if since_key < 1500 else "-", since_key if since_key < 1500 else 0])

func finish(host_name: String):
	if frames < 5:
		return
	var out = []
	out.append("Keyboard flight recorder (Horizon Classic %s)" % "Stage Z.6")
	out.append("typing into: %s; open for %.1f s; %d frames, average %.1f ms, slowest %.0f ms" % [host_name, (OS.get_ticks_msec() - _t0) / 1000.0, frames, total_ms / max(1, frames), worst_ms])
	out.append("key presses: %d, average %.2f ms, slowest %.2f ms (%s) inside the script" % [keys, key_total_us / 1000.0 / max(1, keys), key_worst_us / 1000.0, key_worst_name])
	out.append("frames slower than %.0f ms (script/physics are engine-measured; the rest of a slow frame is drawing/GPU/waiting):" % SLOW_MS)
	out += rows
	out.append("")
	var path = "/sdcard/OldUI-Go/keyboard-perf.txt" if OS.get_name() == "Android" else "user://keyboard-perf.txt"
	var f = File.new()
	if f.open(path, File.WRITE) == OK:
		for l in out:
			f.store_line(str(l))
		f.close()
