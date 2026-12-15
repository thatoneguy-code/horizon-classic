extends Node
# Decides when each window's 2D viewport actually re-renders.
#
# A window is a 2D UI drawn into a texture that is shown on a 3D quad. Dragging, resizing, snapping
# and focusing a window only move the quad - the texture itself does not change. Redrawing every
# window's UI every frame was the biggest steady cost (it grows with every open window), so:
#   - a viewport that was just touched (pointer / click / scroll / window opened) renders every frame
#   - an idle visible viewport renders one frame every IDLE_PERIOD (keeps clocks, progress bars etc. fresh)
#   - a hidden viewport never renders
# The old texture stays on the quad between renders.

const ACTIVE_SECS = 0.8       # keep full rate this long after the last wake (covers short tweens)
const IDLE_PERIOD = 0.25      # one refresh frame this often while idle
const WAKE_META = "vp_gov"

var enabled = true
var idle_period = IDLE_PERIOD   # the keyboard slows this down while it is open
var max_active = 99.0           # the keyboard caps how long any window stays at full rate after a touch (a window that is only
                                # showing a few typed letters does not need 0.8 s of full-size redraws per key)
var e = {}                    # id -> {vp, node, awake, next, vis, mode}
var renders_once = 0          # statistics for the benchmark
var _t = 0.0

func register(id: String, vp, node) -> void:
	if vp == null or node == null or not is_instance_valid(vp):
		return
	if e.has(id) and e[id]["vp"] == vp:
		e[id]["node"] = node
		return
	var phase = float(e.size()) / 6.0 * IDLE_PERIOD     # spread the idle refreshes over different frames
	e[id] = {"vp": vp, "node": node, "awake": _t + ACTIVE_SECS, "next": _t + phase, "vis": false, "mode": -1}
	vp.set_meta(WAKE_META, self)

func wake_all(secs: float = ACTIVE_SECS) -> void:
	secs = min(secs, max_active)
	for id in e:
		e[id]["awake"] = max(e[id]["awake"], _t + secs)

func wake(id: String, secs: float = ACTIVE_SECS) -> void:
	secs = min(secs, max_active)
	if e.has(id):
		e[id]["awake"] = max(e[id]["awake"], _t + secs)

# draw this window ONE more time (a typed letter changed a label): one frame instead of a burst of full-rate frames
func render_once(vp) -> void:
	for id in e:
		if e[id]["vp"] == vp:
			if _t >= e[id]["awake"] and is_instance_valid(vp):
				e[id]["mode"] = -1
				vp.render_target_update_mode = Viewport.UPDATE_ONCE
				renders_once += 1
			return

func wake_vp(vp, secs: float = ACTIVE_SECS) -> void:
	secs = min(secs, max_active)
	for id in e:
		if e[id]["vp"] == vp:
			e[id]["awake"] = max(e[id]["awake"], _t + secs)
			return

func set_enabled(on: bool) -> void:
	enabled = on
	wake_all(1.0)

func is_active(id: String) -> bool:
	return e.has(id) and e[id]["mode"] == Viewport.UPDATE_ALWAYS

func _set_mode(r, m: int) -> void:
	r["mode"] = m
	if r["vp"].render_target_update_mode != m:      # compare the real value: other code may have changed it
		r["vp"].render_target_update_mode = m

func _process(delta):
	_t += delta
	for id in e:
		var r = e[id]
		var vp = r["vp"]
		if not is_instance_valid(vp) or not is_instance_valid(r["node"]):
			continue
		var shown = r["node"].is_visible_in_tree()
		if not shown:
			r["vis"] = false
			_set_mode(r, Viewport.UPDATE_DISABLED)
			continue
		if not r["vis"]:
			r["vis"] = true
			r["awake"] = _t + min(ACTIVE_SECS, max_active)     # first frames after appearing: render every frame
		if not enabled or _t < r["awake"]:
			_set_mode(r, Viewport.UPDATE_ALWAYS)
		elif _t >= r["next"]:
			r["next"] = _t + idle_period
			r["mode"] = -1
			vp.render_target_update_mode = Viewport.UPDATE_ONCE     # draws one frame, then stops by itself
			renders_once += 1
		elif vp.render_target_update_mode == Viewport.UPDATE_ALWAYS:
			_set_mode(r, Viewport.UPDATE_DISABLED)

func describe() -> Array:
	var out = []
	for id in e:
		var m = e[id]["mode"]
		out.append("%s: %s%s" % [id, ["off", "once", "visible", "always"][int(clamp(m, 0, 3))] if m >= 0 else "idle", "" if e[id]["vis"] else " (hidden)"])
	return out
