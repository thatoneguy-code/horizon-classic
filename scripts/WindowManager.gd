extends Node

# Window manager for the 3D panels (launcher window, dock, Files, Gallery...).
# Each window lives on a sphere around the user: yaw (turn), y (height), dist (distance) + a size factor.
# Grab bar under a window  -> press and HOLD the trigger to drag it, release to drop.
#                              A quick tap instead picks it up (carry mode); the next press drops it.
# Corner handle            -> same, for resizing.
# A grab always ends (second press, Menu, tab change, hidden, 6 s timeout - see PointerHub capture).
# Up to three app windows (launcher, Files, Gallery) can be open together; layouts + snapping live here too.

const HandleBodyS = preload("res://scripts/HandleBody.gd")
const ChromeS = preload("res://scripts/WindowChrome.gd")
const TrayS = preload("res://scripts/WindowTray.gd")
const GovS = preload("res://scripts/ViewportGovernor.gd")
const Exp = preload("res://scripts/Experimental.gd")
const CurveS = preload("res://scripts/WindowCurve.gd")
const SlotsS = preload("res://scripts/WindowSlots.gd")
const CornerS = preload("res://scripts/WindowCorners.gd")
const DockedS = preload("res://scripts/WindowDocked.gd")
const PushS = preload("res://scripts/WindowPush.gd")
const ReplaceS = preload("res://scripts/WindowReplace.gd")
const DragOutS = preload("res://scripts/DockDragOut.gd")
const CFG = "user://windows.cfg"
const SIZE_MIN = 0.55
const SIZE_MAX = 1.5      # Quest 1 video: windows stop growing at about 2.2x the dock width (estimate); was 2.0
const DIST_MIN = 0.6
const DIST_MAX = 2.0

var main = null
var wins = {}            # id -> window record (Dictionary)
var distance_scale = 1.0
var curve_level = 1          # 0 off, 1 subtle, 2 medium (settings.cfg ui/curve)
var grab = null          # {"win": id, "kind": "move"|"resize", "hold": bool, ...} while something is being carried
var _sync_t = 0.0
var gov = GovS.new()
var minimized = {}       # id -> true while a window is minimised (hidden, state kept)
var min_order = []
var tray = null

const APP_WINS = ["launcher", "files", "gallery", "browser", "store", "events"]   # the windows that count towards the limit of three
# Stage YX.2: standalone apps that follow one simple pattern (own viewport, open_window / on_hide, panel_mesh, vp). The
# value is the MainLauncher variable that holds the instance.
const EXTRA_WINS = {"store": "store_instance", "events": "events_instance"}
const HOLD_DROP = 0.35        # trigger held longer than this = a drag, releasing drops it
const LAYOUT_DIST = 1.4
const LAYOUT_GAP = 0.06       # radians between side by side windows
const SNAP_YAW = 0.07
const SNAP_Y = 0.06
const WIN_BOTTOM = 1.1887     # world height of the bottom edge of every app window (above the shared bar and pill)
# Stage YX.2: vertical adjustment. ONE shared offset (metres) moves the bottom line of the whole row of windows, so the
# Left / Middle / Right slots, the three-window layouts, snapping and resizing all keep working exactly as before, just
# higher or lower. The real Quest's behaviour here is not verified: this is an adjustable setting, not a recreation.
const LIFT_MIN = -0.10        # lower than the default would start to meet the dock when it appears
const LIFT_MAX = 0.60
const LIFT_STEP = 0.05
const LIFT_SNAP = 0.03        # dragging within this of the default snaps back to it (when Snap is on)
const LIFT_DEAD = 0.04        # a sideways drag must move this much up or down before the height starts to follow
const SNAP_SLOTS = [-0.62, 0.0, 0.62]
const FOCUS_LIFT = 0.03       # focused window floats slightly closer
var open = {"launcher": true, "files": false, "gallery": false, "browser": false, "store": false, "events": false}
var _was_open = {"launcher": true, "files": false, "gallery": false, "browser": false, "store": false, "events": false}
var focus_id = "launcher"
var lift = 0.0               # see LIFT_MIN; loaded from settings.cfg [ui] window_lift
var layout = "free"
var _free_pose = {}

func setup(m):
	main = m
	name = "WindowManager"
	add_to_group("themed")
	gov.name = "ViewportGovernor"
	add_child(gov)
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		distance_scale = clamp(float(cfg.get_value("ui", "distance", 1.0)), 0.7, 1.5)
		curve_level = int(clamp(int(cfg.get_value("ui", "curve", 1)), 0, 2))
		lift = clamp(stepify(float(cfg.get_value("ui", "window_lift", 0.0)), 0.005), LIFT_MIN, LIFT_MAX)
	dragout = DragOutS.new()
	add_child(dragout)
	dragout.setup(self)

# Stage Z.1: a window that is made bigger also moves further back (like the Quest v50): the distance from you grows with its size
const DEPTH_GAIN = 1.15      # 1.0 would keep the angular width of a window exactly as at normal size; a bit more makes big windows a little smaller to the eye
func eff_dist(w) -> float:
	return float(w["dist"]) * (1.0 + DEPTH_GAIN * max(0.0, float(w["size"]) - 1.0))

# world height of the bottom edge shared by every app window (the default line plus the person's adjustment)
func bottom() -> float:
	return WIN_BOTTOM + lift

# move the whole row of windows up or down. save: write to settings.cfg. Returns the value actually used.
func set_lift(v: float, save: bool = true) -> float:
	lift = clamp(stepify(v, 0.005), LIFT_MIN, LIFT_MAX)
	for id in APP_WINS:
		if wins.has(id) and wins[id].get("slot", -1) >= 0:
			wins[id]["y"] = SlotsS.centre_y(self, id)
			_apply(id)
	if save:
		var cfg = ConfigFile.new()
		cfg.load("user://settings.cfg")
		cfg.set_value("ui", "window_lift", lift)
		cfg.save("user://settings.cfg")
	return lift

func nudge_lift(steps: int) -> float:
	return set_lift(lift + steps * LIFT_STEP)

# node: the Spatial that holds the panel (a MeshInstance with the panel quad). quad: its QuadMesh size.
func register(id: String, node: Spatial, quad: Vector2, resizable: bool = true, title: String = "", bar_top: bool = false):
	if node == null:
		return
	var t = node.transform
	var tilt = t.basis.orthonormalized()
	var d = Vector2(t.origin.x, t.origin.z).length()
	# the panel's own yaw is 0 (scene panels face +Z towards the user)
	var has_chrome = id in APP_WINS
	var rec = {
		"node": node, "quad": quad, "resizable": resizable, "title": title if title != "" else id,
		"tilt": tilt, "def_y": t.origin.y, "def_dist": d, "def_yaw": 0.0,
		"yaw": 0.0, "y": t.origin.y, "dist": d, "size": 1.0, "anim": 1.0,
		"move_h": null, "size_h": null, "corners": [], "slot": 1 if id == "launcher" else -1, "moved": false,
		# the move pill is ALWAYS under the window (under the shared window bar when there is one)
		"bar_y": (-quad.y * 0.5 - ChromeS.bar_height() - 0.07) if has_chrome else (-quad.y * 0.5 - 0.05),
		"chrome": null,
	}
	wins[id] = rec
	# the shared bar + move pill now hang under every window: lift windows (and drop the dock a little) so that
	# they never sit on top of the dock
	if has_chrome:
		# bottom edges line up (so the bars and pills line up), whatever the window's height
		var ny = WIN_BOTTOM + quad.y * 0.5
		rec["def_y"] = ny
		rec["y"] = ny
	elif id == "dock":
		rec["def_y"] -= 0.04
		rec["y"] -= 0.04
	if has_chrome:
		var ch = ChromeS.new()
		ch.build(self, id, node, quad, rec["title"])
		rec["chrome"] = ch
		gov.register("chrome_" + id, ch.vp, ch.mesh)
	if id == "dock" and tray == null:
		tray = TrayS.new()
		tray.build(self, node, quad)
		gov.register("tray", tray.vp, tray.mesh)
	_make_handles(id)
	_load_one(id)
	if has_chrome:
		_curve_window(id)
	if has_chrome and rec["slot"] >= 0:
		SlotsS.arrange(self, id)
	_apply(id)
	if id == "dock":
		SlotsS.arrange(self)          # the dock may come back turned (saved): the windows go where it is

# ---- curved windows (classic Quest look) ----
func _curve_window(id):
	var w = wins[id]
	var r = CurveS.local_radius(curve_level, main.ui_scale * w["size"])
	w["curve_rl"] = r
	CurveS.apply_r(w["node"], w["quad"], r)
	if w["chrome"] != null:
		w["chrome"].set_curve_r(r)
	CornerS.set_curve_r(w, r)

# Stage YX.1: called from _apply(). Rebuilds the bend only when the size has changed it noticeably (or flipped it between
# flat and curved), so dragging a resize corner does not rebuild meshes on every frame.
func _sync_curve(id):
	var w = wins[id]
	if w["chrome"] == null:
		return
	var r = CurveS.local_radius(curve_level, main.ui_scale * w["size"])
	var old = float(w.get("curve_rl", -1.0))
	var changed = (r == 0.0) != (old == 0.0) or old < 0.0
	if not changed and r > 0.0:
		changed = abs(r - old) > 0.03 * old
	if changed:
		_curve_window(id)

func set_curve(level: int):
	curve_level = int(clamp(level, 0, 2))
	for id in wins:
		if wins[id]["chrome"] != null:
			_curve_window(id)
	apply_all()
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("ui", "curve", curve_level)
	cfg.save("user://settings.cfg")

func _hlist(id) -> Array:
	var out = []
	var mh = wins[id]["move_h"]
	if mh and is_instance_valid(mh):
		out.append(mh)
	for c in wins[id]["corners"]:
		if c and is_instance_valid(c):
			out.append(c)
	return out

func has_window(id: String) -> bool:
	return wins.has(id)

# ---- handles ----
func _make_handles(id):
	var w = wins[id]
	var q = w["quad"]
	w["move_h"] = _handle(id, "move", Vector3(0, w["bar_y"], 0.003), Vector2(0.26, 0.26 * 14.0 / 256.0))
	if w["resizable"]:
		CornerS.build(self, id, ChromeS.bar_height() if w["chrome"] != null else 0.0)

func _handle(id, kind, pos: Vector3, vis_size: Vector2):
	var w = wins[id]
	var body = StaticBody.new()
	body.set_script(HandleBodyS)
	body.wm = self
	body.win_id = id
	body.kind = kind
	body.translation = pos
	var mi = MeshInstance.new()
	var qm = QuadMesh.new()
	qm.size = vis_size
	var m = SpatialMaterial.new()
	m.flags_unshaded = true
	m.flags_transparent = true
	m.flags_no_depth_test = false
	if kind == "move":
		m.albedo_texture = load("res://ui/icons/handle.png")
		m.albedo_color = Color(1, 1, 1, 0.78)   # same resting tone HandleBody._tint() returns to (neutral, never blue)
	else:
		m.albedo_texture = load("res://ui/icons/resize.png") if ResourceLoader.exists("res://ui/icons/resize.png") else null
		m.albedo_color = Color(1, 1, 1, 0.9)
	mi.mesh = qm
	mi.material_override = m
	body.add_child(mi)
	body.visual = mi
	var cs = CollisionShape.new()
	var bx = BoxShape.new()
	# generous hit area so it is easy to point at
	bx.extents = Vector3(max(vis_size.x, 0.12) * 0.5 + 0.03, max(vis_size.y, 0.05) * 0.5 + 0.03, 0.02)
	cs.shape = bx
	body.add_child(cs)
	w["node"].add_child(body)
	return body

const POP_TIME = 0.18

func _pop_time() -> float:
	return POP_TIME * max(0.05, float(Exp.get_val("anim_speed")))

# Short ease-in when a window appears (Experimental > Smooth transitions)
# v50 always fades windows in (V02 22.6 s, V03 15 s), even with Smooth transitions off
func pop_in(id):
	var v50 = preload("res://scripts/UIStyle.gd").is_v50()
	if not wins.has(id) or not (Exp.is_on("transitions") or v50) or float(Exp.get_val("anim_speed")) <= 0.0:
		return
	wins[id]["anim"] = 0.0
	_apply(id)
	_set_alpha(id, 0.0)

func win_alpha() -> float:
	return clamp(float(Exp.get_val("window_alpha")) / 100.0, 0.3, 1.0)

# Experimental Lab > Window transparency (content windows only; the dock stays solid)
func apply_transparency():
	for id in APP_WINS:
		if wins.has(id):
			_set_alpha(id, 1.0)

func _set_alpha(id, a: float):
	a = a * win_alpha() if id in APP_WINS else a
	var n = wins[id]["node"]
	var mat = n.material_override
	if mat == null and n is MeshInstance:
		mat = n.get_surface_material(0)
		if mat == null and n.mesh:
			mat = n.mesh.surface_get_material(0) if n.mesh.get_surface_count() > 0 else null
	if mat is SpatialMaterial:
		if a < 0.999 and not mat.flags_transparent:
			mat.flags_transparent = true
		if mat.flags_transparent:
			var c = mat.albedo_color
			c.a = a
			mat.albedo_color = c

func _process(delta):
	for id in wins:
		var w = wins[id]
		if w["anim"] < 1.0:
			w["anim"] = min(1.0, w["anim"] + delta / _pop_time())
			var e = 1.0 - pow(1.0 - w["anim"], 2.0)
			w["anim"] = max(w["anim"], 0.0)
			_apply(id)
			_set_alpha(id, e)
	if grab != null:
		_update_grab()
	elif Exp.is_on("follow_head"):
		_follow_head(delta)
	_autohide_dock(delta)
	_sync_t += delta
	if _sync_t > 0.2:
		_sync_t = 0.0
		_sync_handles()

# handles of hidden windows must not catch rays
func _sync_handles():
	_sync_viewports()
	for id in wins:
		var w = wins[id]
		var on = w["node"].is_visible_in_tree() and not Exp.is_on("lock_windows")
		for h in _hlist(id):
			var cs = h.get_child(1)
			if cs and cs.disabled == on:
				cs.disabled = not on
			if h.kind == "move":
				h.visible = on

# ---- applying a window's state to its node ----
func _apply(id):
	var w = wins[id]
	if DockedS.is_docked(w):
		DockedS.place(self)       # a locked window has no place of its own: it sits above the dock
	var n = w["node"]
	var rot = Basis(Vector3.UP, w["yaw"])
	var d = eff_dist(w) * distance_scale
	if id == focus_id and id in APP_WINS and open_count() > 1:
		d -= FOCUS_LIFT
	var pos = rot.xform(Vector3(0, 0, -d))
	pos.y = w["y"]
	n.transform = Transform(rot * w["tilt"], pos)
	var s = main.ui_scale * w["size"] * (0.92 + 0.08 * w["anim"])
	# Stage YX.1: uniform scale. The bend is built into the mesh for this size (WindowCurve.local_radius): a fixed radius in
	# the room for big windows, fading to completely flat for small ones (Stage YZ scaled depth by s*s, which kept even
	# tiny windows curved).
	n.scale = Vector3(s, s, s)
	_sync_curve(id)
	if id == "dock":
		for did in DockedS.ids(self):      # the dock moved or changed: its locked windows go with it
			_apply(did)

func apply_all():
	for id in wins:
		_apply(id)

func set_distance_scale(v: float):
	distance_scale = clamp(v, 0.7, 1.5)
	apply_all()
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("ui", "distance", distance_scale)
	cfg.save("user://settings.cfg")

# Recentre: turn everything by the same angle (keeps the layout, like the old recenter)
func recenter(delta_yaw: float):
	for id in wins:
		wins[id]["yaw"] = wins[id]["yaw"] + delta_yaw
		_apply(id)
	_save_all()

# ---- grabbing ----
func handle_clicked(id, kind, corner = Vector2(1, 1)):
	focus(id)
	if grab != null:
		# any click on the carried window's handle drops it
		end_grab(true)
		return
	begin_grab(id, kind, corner)

func begin_grab(id, kind, corner = Vector2(1, 1)):
	if not wins.has(id) or Exp.is_on("lock_windows"):
		return
	if grab != null:
		end_grab(false)   # never leave two grabs / a dangling capture
	var r0 = wins[id]
	var hub = main.pointer_hub
	_pull = 0.0
	grab = {"win": id, "kind": kind, "pose": [r0["yaw"], r0["y"], r0["dist"], r0["size"], r0.get("slot", -1)],
		"t0": OS.get_ticks_msec(), "hold": hub != null and hub.trigger_down(), "dyaw": 0.0, "dy": 0.0,
		"corner": corner, "slot": r0.get("slot", -1), "docked0": DockedS.is_docked(r0)}
	if kind == "move":
		_grab_offsets(id)
	_panel_collision(wins[id]["node"], false)
	if main.pointer_hub:
		# the hub guarantees this ends: next trigger press anywhere, Menu, tab change, timeout (6 s)
		main.pointer_hub.begin_capture("window:" + id, self, "capture_finished", 6.0, true)
	if main.has_method("play_sfx"):
		main.play_sfx("grab")
	for h in _hlist(id):
		h._tint()

func end_grab(save: bool):
	if grab == null:
		return
	var id = grab["win"]
	var kind_of_last_grab = grab["kind"]
	var old_slot = grab.get("slot", -1)
	var lift_before = float(grab.get("lift0", lift))
	grab = null
	_write_plog()
	if save and main.has_method("play_sfx"):
		main.play_sfx("release")
	if not save and abs(lift - lift_before) > 0.0009:
		set_lift(lift_before, false)          # a cancelled drag puts the height back too
	if main.pointer_hub:
		main.pointer_hub.end_capture("window:" + id)
	if wins.has(id):
		var n = wins[id]["node"]
		_panel_collision(n, n.is_visible_in_tree())
		for h in _hlist(id):
			h._tint()
	if wins.has(id) and id in APP_WINS and wins[id].get("slot", -1) >= 0:
		# Stage YZ: windows live in the three fixed slots. A drop (or a cancelled drag) always ends in a slot.
		if save and kind_of_last_grab == "move":
			SlotsS.drop(self, id, int(old_slot))
		else:
			SlotsS.arrange(self)
	elif save and wins.has(id) and kind_of_last_grab == "move" and not DockedS.is_docked(wins[id]):
		_snap(id)
	if id == "dock":
		SlotsS.arrange(self)
	if save and wins.has(id):
		layout = "slots" if id in APP_WINS else "free"
		wins[id]["moved"] = true
		_apply(id)
		_save_all()
		if abs(lift - lift_before) > 0.0009:
			set_lift(lift, true)              # the new height is remembered

# Called by the PointerHub when it ends a capture. press/timeout = drop where it is; anything else = put it back.
func capture_finished(reason: String):
	if grab == null:
		return
	var id = grab["win"]
	if reason == "press" or reason == "timeout":
		end_grab(true)
	else:
		var pose = grab["pose"]
		if wins.has(id):
			if DockedS.is_docked(wins[id]) != bool(grab.get("docked0", false)):
				# cancelled while it was locked / unlocked by the push: put that back too
				wins[id]["docked"] = bool(grab.get("docked0", false))
				wins[id]["slot"] = -1 if wins[id]["docked"] else int(pose[4] if pose.size() > 4 else -1)
				apply_visibility()            # the windows hidden / brought back by the lock go back too
			wins[id]["yaw"] = pose[0]
			wins[id]["y"] = pose[1]
			wins[id]["dist"] = pose[2]
			wins[id]["size"] = pose[3]
			_apply(id)
		end_grab(false)

func _panel_collision(node, on: bool):
	var cs = node.get_node_or_null("StaticBody/CollisionShape")
	if cs:
		cs.disabled = not on

# the ray the user is pointing with: controller laser if it is on, else where the head looks
var ray_override = null   # tests only

func debug_ray(ox, oy, oz, dx, dy, dz):
	ray_override = null if dx == 0 and dy == 0 and dz == 0 else [Vector3(ox, oy, oz), Vector3(dx, dy, dz).normalized()]

func pointer_ray():
	if ray_override != null:
		return ray_override
	var ctrl = null
	if main.arvr_origin:
		ctrl = main.arvr_origin.get_node_or_null("ARVRController")
	if ctrl and ctrl.get("laser_beam") and ctrl.laser_beam.visible and ctrl.get("raycast"):
		var t = ctrl.raycast.global_transform
		return [t.origin, -t.basis.z.normalized()]
	var cam = main.get_viewport().get_camera()
	if cam == null:
		return null
	var ct = cam.global_transform
	return [ct.origin, -ct.basis.z.normalized()]

func _update_grab():
	var id = grab["win"]
	if not wins.has(id):
		grab = null
		return
	if not wins[id]["node"].is_visible_in_tree():
		if main.pointer_hub:
			main.pointer_hub.cancel_capture("hidden")
		else:
			end_grab(false)
		return
	var r = pointer_ray()
	if r == null:
		return
	var w = wins[id]
	var o = r[0]
	var d = r[1]
	if grab["hold"]:
		# real trigger state: dragging while held, released = drop (or carry mode after a quick tap)
		if main.pointer_hub:
			main.pointer_hub.touch_capture()
			if not main.pointer_hub.trigger_down():
				if (OS.get_ticks_msec() - grab["t0"]) / 1000.0 >= HOLD_DROP:
					end_grab(true)
					return
				grab["hold"] = false
	if grab["kind"] == "move" and DockedS.is_docked(w):
		# locked to the dock: the touchpad swipe unlocks it, and so does pointing well above where you grabbed it
		if OS.get_ticks_msec() >= _guard_until:
			var pitch = asin(clamp(d.normalized().y, -1.0, 1.0))
			if not grab.has("pitch0"):
				grab["pitch0"] = pitch
			elif pitch - float(grab["pitch0"]) > PushS.LIFT_OFF:
				_unstrap_grab(id)
		return
	if grab["kind"] == "move":
		var p = _ray_cylinder(o, d, eff_dist(w) * distance_scale)
		if p == null:
			return
		var s = main.ui_scale * w["size"]
		w["yaw"] = atan2(-p.x, -p.z) + grab["dyaw"]
		if id in APP_WINS and w.get("slot", -1) >= 0:
			# a dragged window slides sideways and snaps into a slot on release. Moving the pointer clearly up or down
			# (Stage YX.2) changes the height of the whole row instead; a sideways-only drag never does.
			_drag_lift(p)
			w["y"] = SlotsS.centre_y(self, id)
			var lim = SlotsS.step(self) + 0.35
			var bs = SlotsS.base(self)
			w["yaw"] = bs + clamp(w["yaw"] - bs, -lim, lim)
		else:
			# the grab bar (not the window centre) sits on the ray, so the window hangs off it
			w["y"] = clamp(p.y - w["bar_y"] * s + grab["dy"], 0.3, 3.2)
		_apply(id)
		if id == "dock":
			_carry_row()      # the dock carries every window (user, Z.4: always, strapped or not, however far out they are)
	else:
		var n = w["node"]
		var gt = n.global_transform
		var normal = gt.basis.z.normalized()
		var den = d.dot(normal)
		if abs(den) < 0.01:
			return
		var tt = (gt.origin - o).dot(normal) / den
		if tt < 0.1:
			return
		var hit = o + d * tt
		var p = hit - gt.origin
		var q = w["quad"]
		var us = max(main.ui_scale, 0.1)
		# distance of the pointer from the window's centre line, relative to half the window width
		var s_new = abs(p.dot(gt.basis.x.normalized())) / (q.x * 0.5 * us)
		var cr = grab.get("corner", Vector2(1, 1))
		if cr.y < 0 and id in APP_WINS:
			# a top corner also follows the pointer's height above the shared bottom line
			var sv = (hit.y - bottom()) / (q.y * us)
			s_new = (s_new + sv) * 0.5
		w["size"] = clamp(s_new, SIZE_MIN, SIZE_MAX)
		if id in APP_WINS and w.get("slot", -1) >= 0:
			SlotsS.arrange(self)   # keeps the bottom line and re-spaces the slots for the new width
		else:
			_apply(id)

# Stage Z.1: the dock carries the Left / Middle / Right windows: turning it turns them, lifting it lifts them
func _carry_row():
	if grab != null and grab["win"] == "dock":
		if not grab.has("lift0"):
			grab["lift0"] = lift
		var dy = float(wins["dock"]["y"]) - float(grab["pose"][1])
		lift = clamp(stepify(float(grab["lift0"]) + dy, 0.005), LIFT_MIN, LIFT_MAX)
	SlotsS.arrange(self)

# a locked window comes off the dock (swipe on the pad, or lift the pointer): the hidden windows return
func _unstrap_grab(id):
	var w = wins[id]
	_pull = 0.0
	_guard_until = OS.get_ticks_msec() + 900
	DockedS.undock_window(self, id)
	apply_visibility()
	if int(w.get("slot", -1)) < 0:
		SlotsS.assign_new(self, id)
	grab["slot"] = int(w.get("slot", -1))
	_grab_offsets(id)
	SlotsS.arrange(self)
	_plog("UNLOCKED")
	if main.has_method("play_sfx"):
		main.play_sfx("grab")

# short log of what the pad did while a bar was held: /sdcard/OldUI-Go/window-push-diag.txt (pull it with adb if it misbehaves)
var _push_log = []
func _plog(what: String):
	if _push_log.size() < 80:
		var w = wins.get(grab["win"], null) if grab != null else null
		_push_log.append("%d %s%s" % [OS.get_ticks_msec(), what, "" if w == null else " size=%.2f dist=%.2f docked=%s reverse=%s" % [float(w["size"]), eff_dist(w), str(DockedS.is_docked(w)), str(Exp.is_on("reverse_push"))]])

func _write_plog():
	if _push_log.empty():
		return
	for path in ["user://window-push-diag.txt", "/sdcard/OldUI-Go/window-push-diag.txt"]:
		var f = File.new()
		if f.open(path, File.WRITE) == OK:
			f.store_string(PoolStringArray(_push_log).join("\n") + "\n")
			f.close()
	_push_log = []

# Stage Z.1: the touchpad "push and pull" while a window's bar is held (see WindowPush.gd). amount: pad travel, + = forward.
var _pull = 0.0       # pad travel collected towards locking / unlocking
var suppress_tab_until = 0   # ms: tab changes are ignored until then (the release that ends a dock drag must not click the icon)
var dragout = null
var keep_all_once = false   # the next tab change is a restore from the tray: it must not replace a window
var _guard_until = 0        # ms: right after a lock / unlock the pad is ignored for a moment
var strap_hidden = []       # windows hidden while one window is locked to the dock (they come back when it is unlocked)

func push_window(amount: float):
	if grab == null or grab["kind"] != "move" or amount == 0.0:
		return
	var id = grab["win"]
	if not wins.has(id) or not (id in APP_WINS):
		return
	var w = wins[id]
	if _push_log.size() < 80 and abs(amount) > 0.0:
		_plog("pad %+.3f" % amount)
	if OS.get_ticks_msec() < _guard_until:
		_pull = 0.0                        # the swipe that just locked / unlocked it is still going: it must not undo it
		return
	if DockedS.is_docked(w):
		_pull += abs(amount)               # either way: a swipe in the "wrong" direction must not leave it stuck
		if _pull >= PushS.UNDOCK_PUSH:
			_unstrap_grab(id)
		return
	# Stage Z.4: the pad MOVES the window nearer / further (like pushing it with your hand on the Quest); it never resizes it.
	# Resizing is for the corners. All the way near, pulling on locks it to the dock.
	var d0 = float(w["dist"])
	if amount < 0.0 and d0 <= PushS.NEAR + 0.0005:
		_pull += -amount
		if _pull >= PushS.DOCK_PULL:
			_pull = 0.0
			_guard_until = OS.get_ticks_msec() + 900
			DockedS.dock_window(self, id)
			apply_visibility()                 # locked to the dock: only this window stays, the others close
			SlotsS.arrange(self)
			_apply(id)
			if main.has_method("play_sfx"):
				main.play_sfx("grab")
		return
	_pull = 0.0
	w["dist"] = clamp(d0 * exp(amount * PushS.GAIN), PushS.NEAR, PushS.FAR)
	if w.get("slot", -1) >= 0:
		SlotsS.arrange(self)
	else:
		_apply(id)

func _drag_lift(p: Vector3):
	if not grab.has("ly0"):
		grab["ly0"] = p.y
		grab["lift0"] = lift
		grab["vact"] = false
		return
	var dy = p.y - float(grab["ly0"])
	if not grab["vact"]:
		if abs(dy) < LIFT_DEAD:
			return
		grab["vact"] = true
	dy -= sign(dy) * LIFT_DEAD
	var v = float(grab["lift0"]) + dy
	if Exp.is_on("snap") and abs(v) < LIFT_SNAP:
		v = 0.0
	if abs(v - lift) > 0.002:
		lift = clamp(stepify(v, 0.005), LIFT_MIN, LIFT_MAX)
		for id2 in APP_WINS:
			if id2 != grab["win"] and wins.has(id2) and wins[id2].get("slot", -1) >= 0:
				wins[id2]["y"] = SlotsS.centre_y(self, id2)
				_apply(id2)

# ---- reset / persistence ----
func reset_window(id):
	if not wins.has(id):
		return
	var w = wins[id]
	w["moved"] = false
	w["yaw"] = 0.0
	w["y"] = w["def_y"] + (lift if id in APP_WINS else 0.0)
	w["dist"] = w["def_dist"]
	w["size"] = 1.0
	w["docked"] = false
	if id in APP_WINS:
		w["slot"] = 1 if id == "launcher" else -1
	_apply(id)
	if id == "dock":
		SlotsS.arrange(self)

func reset_all():
	lift = 0.0                      # Stage YX.2: "reset window positions" also puts the height back to standard
	for id in wins:
		reset_window(id)
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("ui", "window_lift", 0.0)
	cfg.save("user://settings.cfg")
	for id in APP_WINS:
		if wins.has(id) and open.get(id, false):
			SlotsS.assign_new(self, id)
	SlotsS.arrange(self)
	_save_all()

func forget_saved():
	var dir = Directory.new()
	if dir.file_exists(CFG):
		dir.remove(CFG)

func _remember() -> bool:
	return Exp.is_on("remember_windows")

func _save_all():
	if not _remember():
		return
	var cfg = ConfigFile.new()
	for id in wins:
		var w = wins[id]
		if not w["moved"]:
			continue   # only windows the user actually placed are remembered
		cfg.set_value(id, "yaw", w["yaw"])
		cfg.set_value(id, "y", w["y"])
		cfg.set_value(id, "dist", w["dist"])
		cfg.set_value(id, "size", w["size"])
		cfg.set_value(id, "slot", int(w.get("slot", -1)))
		cfg.set_value(id, "docked", DockedS.is_docked(w))
	cfg.save(CFG)

func _load_one(id):
	if not _remember():
		return
	var cfg = ConfigFile.new()
	if cfg.load(CFG) != OK or not cfg.has_section(id):
		return
	var w = wins[id]
	w["moved"] = true
	w["yaw"] = float(cfg.get_value(id, "yaw", w["yaw"]))
	w["y"] = clamp(float(cfg.get_value(id, "y", w["y"])), 0.3, 3.2)
	w["dist"] = clamp(float(cfg.get_value(id, "dist", w["dist"])), DIST_MIN, DIST_MAX)
	w["size"] = clamp(float(cfg.get_value(id, "size", w["size"])), SIZE_MIN, SIZE_MAX)
	if id in APP_WINS:
		var sl = int(cfg.get_value(id, "slot", w.get("slot", -1)))
		w["slot"] = sl if sl >= 0 and sl <= 2 else w.get("slot", -1)
		if bool(cfg.get_value(id, "docked", false)):
			w["docked"] = true
			w["slot"] = -1

# state for the settings page / tests
func describe() -> Array:
	var out = []
	for id in wins:
		var w = wins[id]
		out.append({"id": id, "title": w["title"], "yaw_deg": round(rad2deg(w["yaw"])), "y": w["y"], "dist": w["dist"], "size": w["size"]})
	return out

# Where a window opens when the user has never moved it (e.g. Files beside the launcher)
func place_default(id, yaw: float):
	if not wins.has(id) or wins[id]["moved"]:
		return
	wins[id]["yaw"] = yaw
	_apply(id)
	if id == "dock":
		SlotsS.arrange(self)


# ---- ray maths: where the pointer ray meets the cylinder the windows float on ----
# The ray starts at the controller (not at the head), so this uses the real origin of the ray.
func _ray_cylinder(o: Vector3, d: Vector3, radius: float):
	var a = d.x * d.x + d.z * d.z
	if a < 0.0004:
		return null   # pointing straight up/down
	var b = 2.0 * (o.x * d.x + o.z * d.z)
	var c = o.x * o.x + o.z * o.z - radius * radius
	var disc = b * b - 4.0 * a * c
	if disc < 0.0:
		return null
	var sq = sqrt(disc)
	var t = (-b + sq) / (2.0 * a)
	if c > 0.0:
		t = (-b - sq) / (2.0 * a)   # origin outside the circle: nearest hit
	if t < 0.05:
		return null
	return o + d * t

# remember where on the bar the pointer was, so the window does not jump when picked up
func _grab_offsets(id):
	var r = pointer_ray()
	if r == null:
		return
	var w = wins[id]
	var p = _ray_cylinder(r[0], r[1], eff_dist(w) * distance_scale)
	if p == null:
		return
	var s = main.ui_scale * w["size"]
	grab["dyaw"] = fposmod(w["yaw"] - atan2(-p.x, -p.z) + PI, TAU) - PI
	grab["dy"] = w["y"] - (p.y - w["bar_y"] * s)

func _snap(id):
	if not Exp.is_on("snap"):
		return
	var w = wins[id]
	for slot in SNAP_SLOTS:
		if abs(fposmod(w["yaw"] - slot + PI, TAU) - PI) < SNAP_YAW:
			w["yaw"] = slot
	if abs(w["y"] - w["def_y"]) < SNAP_Y:
		w["y"] = w["def_y"]

# ---- which app windows are open, focus, minimise, maximise, close ----
func is_open(id) -> bool:
	return bool(open.get(id, false))

func open_count() -> int:
	var n = 0
	for id in APP_WINS:
		if open[id]:
			n += 1
	return n

func open_ids() -> Array:
	var out = []
	for id in APP_WINS:
		if open[id]:
			out.append(id)
	return out

func focus(id):
	if not (id in APP_WINS) or focus_id == id:
		return
	focus_id = id
	apply_all()

# open (or restore) a window and bring it to the front
func show_window(id):
	if not (id in APP_WINS):
		return
	open[id] = true
	focus_id = id
	apply_visibility()

# MINIMISE: the window disappears but the app stays exactly as it is (page, scroll, tabs, picture, loading).
# It waits in the tray above the dock; restore() puts it back where it was.
func minimize(id, silent: bool = false):
	if not (id in APP_WINS):
		return
	if open[id]:
		minimized[id] = true
		# silent: a window that was replaced by another app keeps its state but gets no button in the tray
		if silent:
			min_order.erase(id)
		elif not (id in min_order):
			min_order.append(id)
	open[id] = false
	if focus_id == id:
		var rest = open_ids()
		focus_id = rest[0] if rest.size() > 0 else "launcher"
	apply_visibility()
	_pause_media(id)

func is_minimized(id) -> bool:
	return bool(minimized.get(id, false))

# bring a minimised window back, unchanged
func restore(id):
	if not (id in APP_WINS):
		return
	if id == "launcher" and main.has_method("restore_launcher"):
		main.restore_launcher()
		return
	show_window(id)

# CLOSE: the window goes away AND the app lets go of what it was showing (see _release)
func close_window(id):
	if not (id in APP_WINS):
		return
	minimized[id] = false
	min_order.erase(id)
	open[id] = false
	if focus_id == id:
		var rest = open_ids()
		focus_id = rest[0] if rest.size() > 0 else "launcher"
	apply_visibility()
	_release(id)

func _release(id):
	if id == "launcher" and main.has_method("release_launcher"):
		main.release_launcher()
	elif id == "files" and main.file_explorer_instance and main.file_explorer_instance.has_method("on_close"):
		main.file_explorer_instance.on_close()
	elif id == "gallery" and main.gallery_instance:
		main.gallery_instance.on_hide()
		if main.gallery_instance.has_method("release"):
			main.gallery_instance.release()
	elif id == "browser" and main.browser_instance:
		main.browser_instance.on_hide()
	elif EXTRA_WINS.has(id) and main.get(EXTRA_WINS[id]):
		main.get(EXTRA_WINS[id]).on_hide()
		if main.get(EXTRA_WINS[id]).has_method("release"):
			main.get(EXTRA_WINS[id]).release()      # X really closes: search text, product page and category are forgotten

func _pause_media(id):
	if id == "files" and main.file_explorer_instance and main.file_explorer_instance.has_method("pause_media"):
		main.file_explorer_instance.pause_media()

# ---- the shared window bar talks to these ----
func chrome_close(id):
	if id == "launcher" and not Exp.is_on("keep_windows"):
		main._on_Tab_pressed("none")
		return
	if id != "launcher" and not open.get("launcher", false) and open_count() <= 1:
		close_window(id)
		main._on_Tab_pressed("apps")      # the last window was closed: bring the launcher back
		return
	close_window(id)
	if id == "launcher":
		main._set_dock_active("none")

func chrome_minimize(id):
	if id == "launcher" and not Exp.is_on("keep_windows"):
		main._on_Tab_pressed("none")
		return
	minimize(id)
	if id == "launcher":
		main._set_dock_active("none")

func chrome_back(id):
	if id == "launcher":
		main._on_back_pressed()

func set_chrome_title(id: String, t: String):
	if wins.has(id) and wins[id]["chrome"] != null:
		wins[id]["chrome"].set_title(t)
		_refresh_tray()

func set_chrome_back(id: String, on: bool):
	if wins.has(id) and wins[id]["chrome"] != null:
		wins[id]["chrome"].set_back(on)

# Stage Z.7: no tab above the dock any more. A minimised app is shown as a dash under its dock icon (DockController.refresh_dashes)
func _refresh_tray():
	if tray != null:
		tray.refresh([], {})
	if main.get("dock") != null and main.dock != null and main.dock.has_method("refresh_dashes"):
		main.dock.refresh_dashes()

func on_theme_changed():
	apply_theme()

func apply_theme():
	for id in wins:
		if wins[id]["chrome"] != null:
			wins[id]["chrome"].apply_theme()
	if tray != null:
		tray._sig = ""
		_refresh_tray()

func close_all():
	for id in APP_WINS:
		open[id] = false
		minimized[id] = false
	min_order.clear()
	apply_visibility()

func toggle_maximize(id):
	if not wins.has(id):
		return
	var w = wins[id]
	if w.has("max_pose"):
		var pz = w["max_pose"]
		w["yaw"] = pz[0]; w["y"] = pz[1]; w["dist"] = pz[2]; w["size"] = pz[3]
		if pz.size() > 4:
			w["slot"] = pz[4]
		w.erase("max_pose")
	else:
		w["max_pose"] = [w["yaw"], w["y"], w["dist"], w["size"], w.get("slot", -1)]
		w["size"] = min(SIZE_MAX, 1.45)
		if id in APP_WINS:
			w["slot"] = 1
			var other = SlotsS.occupant(self, 1, id)
			if other != "":
				wins[other]["slot"] = w["max_pose"][4] if w["max_pose"][4] >= 0 else 2
	layout = "slots"
	if id in APP_WINS:
		SlotsS.arrange(self)
	else:
		_apply(id)
	focus(id)

func is_maximized(id) -> bool:
	return wins.has(id) and wins[id].has("max_pose")

# makes the three windows match the open[] flags (and starts / stops what is inside them)
func apply_visibility(place: bool = true):
	_strap_sync()
	# never more than three windows at once: the oldest one that is not in front is minimised
	while open_count() > 3:
		var drop = ""
		for id in ["files", "gallery", "browser", "store", "events", "launcher"]:
			if open[id] and id != focus_id:
				drop = id
				break
		if drop == "":
			break
		open[drop] = false
		minimized[drop] = true             # minimised, not closed: it waits in the tray with its state
		if not (drop in min_order):
			min_order.append(drop)
		if main.has_method("notify"):
			main.notify("system", "Window minimised", "Only three windows can be open at once, so " + wins[drop]["title"] + " was minimised.", "")
	var cp = main.content_panel
	if cp:
		cp.visible = open["launcher"]
		main._set_panel_collision_enabled(cp, open["launcher"])
	var fx = main.file_explorer_instance
	if fx:
		if open["files"] and not _was_open["files"]:
			if is_minimized("files"):
				fx.visible = true          # restore: same folder, same scroll, same video
			elif fx.has_method("show_file_explorer"):
				fx.show_file_explorer()
			else:
				fx.visible = true
		elif _was_open["files"] and not open["files"]:
			if is_minimized("files"):
				fx.visible = false
			elif fx.has_method("hide_file_explorer"):
				fx.hide_file_explorer()
			else:
				fx.visible = false
		main._set_panel_collision_enabled(fx.get_node_or_null("PanelMesh"), open["files"])
	var gx = main.gallery_instance
	if gx:
		if open["gallery"] and not _was_open["gallery"]:
			if is_minimized("gallery"):
				gx.visible = true          # restore: same folder, same picture
			else:
				gx.open_window()
		elif _was_open["gallery"] and not open["gallery"]:
			gx.visible = false   # keeps the picture you were looking at for when you restore it
		main._set_panel_collision_enabled(gx.panel_mesh, open["gallery"])
	var bx = main.browser_instance
	if bx:
		if open["browser"] and not _was_open["browser"]:
			if is_minimized("browser"):
				bx.on_restore()            # restore: same tabs, same page, a load keeps going
			else:
				bx.open_window()
		elif _was_open["browser"] and not open["browser"]:
			if is_minimized("browser"):
				bx.on_minimize()
			else:
				bx.on_hide()
		main._set_panel_collision_enabled(bx.panel_mesh, open["browser"])
	for xid in EXTRA_WINS:
		var xi = main.get(EXTRA_WINS[xid])
		if xi:
			if open[xid] and not _was_open[xid]:
				if is_minimized(xid):
					xi.visible = true          # restore: same page, same download
				else:
					xi.open_window()
			elif _was_open[xid] and not open[xid]:
				if is_minimized(xid):
					xi.visible = false
				else:
					xi.on_hide()
			main._set_panel_collision_enabled(xi.panel_mesh, open[xid])
	for id in APP_WINS:
		if open[id] and not _was_open[id]:
			if wins.has(id) and not DockedS.is_docked(wins[id]) and (wins[id].get("slot", -1) < 0 or SlotsS.occupant(self, int(wins[id]["slot"]), id) != ""):
				SlotsS.assign_new(self, id)
			pop_in(id)
	_was_open = open.duplicate()
	SlotsS.arrange(self)
	for id in APP_WINS:
		if open[id]:
			minimized[id] = false
			min_order.erase(id)
		if wins.has(id) and wins[id]["chrome"] != null:
			wins[id]["chrome"].set_enabled(open[id])
	_refresh_tray()
	apply_all()
	_sync_viewports()
	gov.wake_all()

# A window locked to the dock is the ONLY window shown: the others close (minimised quietly, they keep their state) and come
# back, where they were, as soon as the window is unlocked.
func _strap_sync():
	var strapped = ""
	for id in APP_WINS:
		if wins.has(id) and open.get(id, false) and DockedS.is_docked(wins[id]):
			strapped = id
			break
	if strapped != "":
		for id in open_ids():
			if id != strapped:
				if not (id in strap_hidden):
					strap_hidden.append(id)
				open[id] = false
				minimized[id] = true
		focus_id = strapped
	elif not strap_hidden.empty():
		for id in strap_hidden:
			if wins.has(id) and not DockedS.is_docked(wins[id]):
				open[id] = true
		strap_hidden = []

# hidden windows do not draw: a viewport that nobody sees must not cost Go GPU time
func _sync_viewports():
	# which viewport belongs to which window; the governor decides when each one really renders
	var vps = {}
	vps["launcher"] = main.content_viewport
	vps["dock"] = main.dock_viewport
	if main.file_explorer_instance:
		vps["files"] = main.file_explorer_instance.get_node_or_null("BrowserViewport")
	if main.gallery_instance:
		vps["gallery"] = main.gallery_instance.get("vp")
	if main.browser_instance:
		vps["browser"] = main.browser_instance.get("vp")
	for xid in EXTRA_WINS:
		if main.get(EXTRA_WINS[xid]):
			vps[xid] = main.get(EXTRA_WINS[xid]).get("vp")
	if main.get("keyboard_window") != null:
		vps["keyboard"] = main.keyboard_window.vp
	for id in vps:
		var vp = vps[id]
		if vp == null or not is_instance_valid(vp) or not wins.has(id):
			continue
		gov.register(id, vp, wins[id]["node"])

# ---- layouts: single / side by side / three-panel / free ----
func set_layout(name: String):
	if name == "free":
		for id in _free_pose:
			if wins.has(id):
				wins[id]["size"] = _free_pose[id][3]
		_free_pose.clear()
		layout = "slots"
		SlotsS.arrange(self)
		return
	if layout == "free" or _free_pose.empty():
		_free_pose.clear()
		for id in APP_WINS:
			if wins.has(id):
				var w0 = wins[id]
				_free_pose[id] = [w0["yaw"], w0["y"], w0["dist"], w0["size"]]
	var ids = []
	var sizes = {}
	if name == "single":
		var one = focus_id if open.get(focus_id, false) else (open_ids()[0] if open_ids().size() > 0 else "launcher")
		ids = [one]
		sizes[one] = 1.0
	elif name == "side":
		var other = "files"
		for id in open_ids():
			if id != "launcher":
				other = id
		ids = ["launcher", other]
		if focus_id != "launcher" and focus_id in APP_WINS:
			ids = ["launcher", focus_id]
		sizes = {"launcher": 0.62, "files": 0.62, "gallery": 0.62, "browser": 0.62, "store": 0.62, "events": 0.62}
	elif name == "three":
		ids = ["files", "launcher", "gallery"]
		sizes = {"files": 0.55, "launcher": 0.72, "gallery": 0.55}
	else:
		return
	for id in APP_WINS:
		open[id] = id in ids
	focus_id = ids[ids.size() / 2] if name == "three" else ids[0]
	# Stage YZ: presets only choose which windows are open and which of the three fixed slots each one takes
	var slot_of = {"single": [1], "side": [1, 2], "three": [0, 1, 2]}[name]
	for i in range(ids.size()):
		var w = wins[ids[i]]
		w["slot"] = slot_of[i]
		w["size"] = sizes[ids[i]]
		w.erase("max_pose")
	layout = name
	apply_visibility(false)

# tests only
func debug_set_pose(id, yaw: float, y: float):
	if wins.has(id):
		wins[id]["yaw"] = yaw
		wins[id]["y"] = y

func debug_hover_corner(id, idx: int, on: bool):
	var c = wins[id]["corners"][idx]
	if on:
		c.handle_gaze_input(Vector3.ZERO, false)
	else:
		c.handle_gaze_exit()

func debug_set_size(id, v: float):
	if wins.has(id):
		wins[id]["size"] = v
		if id in APP_WINS:
			SlotsS.arrange(self)

func debug_drop_at(id, yaw: float, y: float):
	begin_grab(id, "move")
	debug_set_pose(id, yaw, y)
	end_grab(true)


# ---- Experimental Lab behaviours ----
const FOLLOW_DEAD = 0.65     # radians (about 37 degrees) of turning before the windows follow
var _dock_hide_t = 0.0

func _head_yaw() -> float:
	var cam = main.get_viewport().get_camera()
	if cam == null:
		return 0.0
	var f = -cam.global_transform.basis.z
	return atan2(-f.x, -f.z)

# swing every open window round when your head is far from the middle of them
func _follow_head(delta):
	var ids = open_ids()
	if ids.size() == 0:
		return
	var sx = 0.0
	var sz = 0.0
	for id in ids:
		sx += cos(wins[id]["yaw"])
		sz += sin(wins[id]["yaw"])
	var centre = atan2(sz, sx)
	var diff = fposmod(_head_yaw() - centre + PI, TAU) - PI
	if abs(diff) < FOLLOW_DEAD:
		return
	var step = diff * min(1.0, delta * 2.0)
	for id in wins:
		wins[id]["yaw"] += step      # the dock turns too: it carries the windows
		_apply(id)

# the dock is hidden until you look down (about 17 degrees) or point at where it is
# Stage Z.1: the controller's Back button opens / closes the dock (Quest: the Meta button)
var dock_shown = true
var _back_ms = 0
func toggle_dock():
	if OS.get_ticks_msec() - _back_ms < 350:
		return                                  # one press can arrive twice (key event and back request)
	_back_ms = OS.get_ticks_msec()
	dock_shown = not dock_shown
	if main.has_method("play_sfx"):
		main.play_sfx("grab" if dock_shown else "release")
	if main.pointer_hub:
		main.pointer_hub.log_event("BACK", "dock " + ("shown" if dock_shown else "hidden"))

func _autohide_dock(delta):
	var d = wins.get("dock", null)
	if d == null:
		return
	var node = d["node"]
	if not dock_shown:
		if node.visible:
			node.visible = false
			_panel_collision(node, false)
		return
	if not Exp.is_on("dock_autohide"):
		if not node.visible:
			node.visible = true
			_panel_collision(node, true)
		return
	var cam = main.get_viewport().get_camera()
	var look_down = cam != null and (-cam.global_transform.basis.z).y < -0.29
	if look_down:
		_dock_hide_t = 1.5
	else:
		_dock_hide_t = max(0.0, _dock_hide_t - delta)
	var show = _dock_hide_t > 0.0
	if node.visible != show:
		node.visible = show
		_panel_collision(node, show)

func set_dock_height(preset: int):
	if not wins.has("dock"):
		return
	var w = wins["dock"]
	w["y"] = w["def_y"] + [0.0, 0.25, 0.5][int(clamp(preset, 0, 2))]
	w["moved"] = preset != 0
	_apply("dock")
	_save_all()

# test hook: hover (or un-hover) a window's grab handle exactly like a pointer would, return its colour afterwards
func _debug_handle_color(id: String, hover: bool) -> Color:
	var h = wins[id].get("move_h")
	if h == null or h.visual == null:
		return Color(0, 0, 0, 0)
	if hover:
		h.handle_gaze_input(Vector3.ZERO, false)
	else:
		h.handle_gaze_exit()
	return h.visual.material_override.albedo_color

# test hook: how curved is this window right now? (world-space numbers)
func debug_curve_info(id) -> String:
	var n = wins[id]["node"]
	var kind = n.mesh.get_class() if n.mesh else "none"
	var bb = n.mesh.get_aabb() if n.mesh else AABB()
	var ch = wins[id]["chrome"]
	var ch_sag = -1.0
	if ch != null and ch.mesh.mesh:
		ch_sag = ch.mesh.mesh.get_aabb().size.z * n.scale.z
	return "%s size=%.2f scale=%.2f mesh=%s width=%.3f sag_world=%.3f chrome_sag=%.3f coll=%s" % [id, wins[id]["size"], n.scale.x, kind, bb.size.x * n.scale.x, bb.size.z * n.scale.z, ch_sag, str(wins[id].get("curve_rl", "-"))]
