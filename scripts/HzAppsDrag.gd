extends Reference
# Horizon OS 2.10 beta: what a press on an app icon does. Tap = open. Hold still = popup menu. Hold and move = pick it up:
# let go on an empty spot to move it, on another app to make a folder, on a folder to put it in. The Go's pointer sends press AND
# release the moment the trigger goes down, so (like DockDragOut) the real trigger state decides how long it was held.

const UI = preload("res://scripts/HzUI.gd")
const IconS = preload("res://scripts/HzIcon.gd")
const TAP_MIN = 0.12
const DRAG_MIN = 0.12
const HOLD_MENU = 0.6
const MOVE_PX = 16.0
const NEAR = 85.0

var ap = null
var held = null
var carrying = null
var _forced = false
var _ghost = null
var _target = null

func setup(a):
	ap = a

func debug_hold(on: bool):
	_forced = on

func _trigger() -> bool:
	if _forced:
		return true
	var h = ap.main.pointer_hub
	return h != null and h.trigger_down()

func _pos() -> Vector2:
	return ap.mouse

func down(idx: int, _btn):
	if ap.cards.blocking() or carrying != null:
		return
	held = {"idx": idx, "t0": OS.get_ticks_msec(), "p0": _pos()}

func cancel():
	held = null
	_end_carry()

func capture_finished(_reason: String):
	if carrying != null:
		_end_carry()
		ap.rebuild()

func tick(_d):
	if carrying != null:
		_follow()
		if not _trigger():
			_drop()
		return
	if held == null:
		return
	var age = (OS.get_ticks_msec() - int(held["t0"])) / 1000.0
	if not _trigger():
		if age >= TAP_MIN:
			var i = int(held["idx"])
			held = null
			ap.open_item(i)
		return
	if age >= DRAG_MIN and _pos().distance_to(held["p0"]) > MOVE_PX:
		_begin()
	elif age >= HOLD_MENU:
		var j = int(held["idx"])
		held = null
		ap.cards.hold_menu(j)

func _begin():
	var idx = int(held["idx"])
	held = null
	if idx >= ap.view.size():
		return
	carrying = {"idx": idx}
	var it = ap.view[idx]
	if ap.open_folder != "":
		_target = UI.panel(Vector2(ap.VW * 0.5 - 150, 650), Vector2(300, 70), 35, Color(0.22, 0.23, 0.26, 0.95))
		var l = UI.label("Remove from folder", "f_small", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
		l.rect_size = Vector2(300, 70)
		l.valign = Label.VALIGN_CENTER
		_target.add_child(l)
		ap.panel.root.add_child(_target)
	_ghost = IconS.make(ap, it, ap.ICON * 1.1)
	_ghost.modulate = Color(1, 1, 1, 0.92)
	ap.panel.root.add_child(_ghost)
	var t = ap.panel.root.get_node_or_null("Grid/T" + str(idx))
	if t != null:
		t.modulate = Color(1, 1, 1, 0.25)
	var h = ap.main.pointer_hub
	if h != null:
		h.begin_capture("hzcarry", self, "capture_finished", 12.0, false)
	ap.panel.wake(1.0)
	_follow()

func _follow():
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.rect_position = _pos() - _ghost.rect_size * 0.5
		ap.panel.wake(0.3)
	if _target != null and is_instance_valid(_target):
		var on = _over_remove(_pos())
		_target.modulate = Color(1.3, 1.3, 1.3, 1) if on else Color(1, 1, 1, 1)

func _over_remove(p: Vector2) -> bool:
	return Rect2(ap.VW * 0.5 - 170, 630, 340, 110).has_point(p)

func _end_carry():
	if carrying == null:
		return
	carrying = null
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	if _target != null and is_instance_valid(_target):
		_target.queue_free()
	_ghost = null
	_target = null
	var h = ap.main.pointer_hub
	if h != null:
		h.end_capture("hzcarry")

func _drop():
	var idx = int(carrying["idx"])
	var p = _pos()
	_end_carry()
	if idx < ap.view.size():
		_apply(idx, p)
	ap.rebuild()

# the cell number (0..11 on this page) nearest to a point, and its distance
func _nearest(p: Vector2) -> Array:
	var best = 0
	var bd = 1.0e9
	for i in range(ap.PER):
		var c = Vector2(ap.CX[i % 4], ap.CY[i / 4] - 5.0)
		var d = p.distance_to(c)
		if d < bd:
			bd = d
			best = i
	return [best, bd]

func _apply(idx: int, p: Vector2):
	var it = ap.view[idx]
	var fo = ap.fo
	if ap.open_folder != "":
		if _over_remove(p) and it["kind"] == "app":
			fo.remove_from(ap.open_folder, it["pkg"])
			if not fo.folders.has(ap.open_folder):
				ap.open_folder = ""
		return
	if ap.category != "all" or ap.search != "":
		return
	var nr = _nearest(p)
	var j = ap.page * ap.PER + int(nr[0])
	if j < ap.view.size() and j != idx and nr[1] < NEAR and it["kind"] == "app":
		var tg = ap.view[j]
		if tg["kind"] == "folder":
			fo.add_to(tg["fid"], it["pkg"])
			return
		fo.make_folder(it["pkg"], tg["pkg"])
		return
	if j >= ap.view.size():
		fo.move(it["key"], "")
	elif j > idx:
		fo.move(it["key"], ap.view[j + 1]["key"] if j + 1 < ap.view.size() else "")
	elif j < idx:
		fo.move(it["key"], ap.view[j]["key"])
