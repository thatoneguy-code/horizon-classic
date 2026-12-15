extends Node

# Stage Z.1: hold an app in the dock and pull it out to put it in a window spot. Hold the trigger on the icon (0.45 s), the
# three ghost boxes appear, point at the spot you want and let go. Letting go back over the dock puts it back (nothing opens).
# Only the apps that live in a window here (Library, Settings, Store, Files, Camera, Browser, Events) can be dragged: other
# apps start in their own full screen, they have no window.

const GhostsS = preload("res://scripts/WindowGhosts.gd")
const DropS = preload("res://scripts/WindowDrop.gd")

const HOLD_S = 0.45
const OUT_ABOVE_DOCK = 0.28     # the pointer must be this far above the dock (metres, on the window cylinder) to count as "out"
const TABS = ["apps", "settings", "store", "files", "gallery", "browser", "events"]

var wm = null
var ghosts = GhostsS.new()
var held = null           # {"tab", "t0"}: a dock icon is pressed
var carrying = null       # {"tab"}
var last_slot = -1
var icon = null           # the picture of the app that follows the pointer while it is carried

func setup(wm_):
	wm = wm_
	name = "DockDragOut"

# connect the press / release of the dock buttons (called every time the dock rebuilds its pins; safe to repeat)
func wire(dock):
	var m = wm.main
	var pairs = [[m.btn_apps, "apps"], [m.btn_store, "store"], [m.btn_file_explorer, "files"], [m.btn_settings, "settings"],
		[m.btn_gallery, "gallery"], [m.btn_browser, "browser"]]
	for grp in [dock.dock_pins, dock.dock_recents]:
		if grp == null or not is_instance_valid(grp):
			continue
		for c in grp.get_children():
			var pkg = str(c.get_meta("pkg")) if c.has_meta("pkg") else ""
			if pkg.begins_with("oldui:") and pkg.substr(6) in TABS:
				pairs.append([c, pkg.substr(6)])
	for pr in pairs:
		attach(pr[0], pr[1])

# hold-to-drag for one button (a dock icon or a Library tile)
func attach(b, tab: String):
	if b == null or not is_instance_valid(b) or b.is_connected("button_down", self, "_down"):
		return
	b.connect("button_down", self, "_down", [tab, b])
	# (no button_up hook: the pointer sends press AND release in one go when the trigger goes down, so button_up arrives
	# in the same instant: the hold is judged by the real trigger state in _process instead)

# a Library tile of one of our own apps (package "oldui:<id>")
func attach_tile(b, id: String):
	var tab = "apps" if id == "launcher" else id
	if tab in TABS:
		attach(b, tab)

# Stage Z.4: the Go's pointer injects the click (press + release) the moment the trigger goes down, so the app used to open
# at once and the hold was lost. Now the click on these icons is held back (suppress_tab_until) until we know: trigger let go
# quickly = it was a tap, the click is replayed; held 0.45 s = carry it out.
const TAP_MIN = 0.12      # the trigger state is read a frame late: do not judge before this
func _down(tab, b = null):
	held = {"tab": tab, "t0": OS.get_ticks_msec(), "btn": b}
	wm.suppress_tab_until = OS.get_ticks_msec() + 600000

func _tap():
	var b = held["btn"] if held != null else null
	held = null
	wm.suppress_tab_until = 0
	if b != null and is_instance_valid(b) and b.is_inside_tree():
		b.emit_signal("pressed")          # the click that was held back

func _hub():
	return wm.main.get("pointer_hub")

var _forced = false       # tests only: pretend the trigger is held
func debug_hold(on: bool):
	_forced = on

func _trigger() -> bool:
	if _forced:
		return true
	var h = _hub()
	return h != null and h.trigger_down()

func _process(_d):
	if wm == null:
		return
	if carrying != null:
		_update()
	elif held != null:
		var age = (OS.get_ticks_msec() - int(held["t0"])) / 1000.0
		if not _trigger():
			if age >= TAP_MIN:
				_tap()
		elif (OS.get_ticks_msec() - int(held["t0"])) / 1000.0 >= HOLD_S:
			begin(str(held["tab"]))

func begin(tab: String):
	held = null
	carrying = {"tab": tab}
	last_slot = -1
	wm.suppress_tab_until = OS.get_ticks_msec() + 600000     # the release over the icon must not also "click" it
	ghosts.show_for(wm)
	_show_icon(tab)
	var h = _hub()
	if h != null:
		h.begin_capture("carry", self, "capture_finished", 12.0, false)
	if wm.main.has_method("play_sfx"):
		wm.main.play_sfx("grab")

# the spot under the pointer, or -1 when it is still down on the dock
func slot_at_pointer() -> int:
	var r = wm.pointer_ray()
	if r == null:
		return -1
	var p = wm._ray_cylinder(r[0], r[1], 1.0 * wm.distance_scale)
	if p == null:
		return -1
	var dock_y = float(wm.wins["dock"]["y"]) if wm.wins.has("dock") else 0.9
	if p.y < dock_y + OUT_ABOVE_DOCK:
		return -1
	return ghosts.nearest(wm, atan2(-p.x, -p.z))

func _update():
	_move_icon()
	last_slot = slot_at_pointer()
	ghosts.set_target(last_slot)
	if not _trigger():
		finish(last_slot)

func finish(slot: int):
	if carrying == null:
		return
	var tab = str(carrying["tab"])
	carrying = null
	ghosts.hide()
	_hide_icon()
	var h = _hub()
	if h != null:
		h.end_capture("carry")
	wm.suppress_tab_until = 0
	var note = "put back"
	if slot >= 0:
		note = DropS.drop(wm, tab, slot)
		if wm.main.has_method("play_sfx"):
			wm.main.play_sfx("release")
	if h != null:
		h.log_event("DROP", tab + ": " + note)
	wm.suppress_tab_until = OS.get_ticks_msec() + 400        # the trigger release can still arrive on the icon

# Menu button / tab change / timeout: the carry is cancelled, nothing opens
func capture_finished(_reason: String):
	if carrying != null:
		carrying = null
		ghosts.hide()
		_hide_icon()
		wm.suppress_tab_until = OS.get_ticks_msec() + 400

# ---- the carried icon ----
func icon_path(tab: String) -> String:
	var d = wm.main.dock
	if tab == "events":
		return d.V49S.tile_path("events", "res://ui/v47/dock_explore.png")
	return d._tp("camera" if tab == "gallery" else tab)

func _show_icon(tab: String):
	if icon == null:
		icon = MeshInstance.new()
		icon.name = "CarriedIcon"
		var qm = QuadMesh.new()
		qm.size = Vector2(0.16, 0.16)
		icon.mesh = qm
		var m = SpatialMaterial.new()
		m.flags_unshaded = true
		m.flags_transparent = true
		m.flags_no_depth_test = true          # always on top of the windows and the boxes
		m.params_billboard_mode = SpatialMaterial.BILLBOARD_ENABLED
		m.render_priority = 5
		icon.material_override = m
		wm.main.add_child(icon)
	var tex = load(icon_path(tab))
	icon.material_override.albedo_texture = tex
	icon.visible = true
	_move_icon()

# on the window cylinder under the pointer, a little in front of it (or in the air in front of the controller)
func _move_icon():
	if icon == null:
		return
	var r = wm.pointer_ray()
	if r == null:
		icon.visible = false
		return
	icon.visible = true
	var p = wm._ray_cylinder(r[0], r[1], 1.0 * wm.distance_scale)
	if p == null:
		icon.translation = r[0] + r[1].normalized() * 0.9
	else:
		icon.translation = Vector3(p.x * 0.94, p.y, p.z * 0.94)

func _hide_icon():
	if icon != null:
		icon.visible = false
