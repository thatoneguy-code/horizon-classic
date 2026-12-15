extends Reference
# Horizon OS 2.10 beta: draws one app / folder icon (a square, no tile around it).

const LibS = preload("res://scripts/LibraryV50.gd")
const UIKit = preload("res://scripts/UIKit.gd")
const UI = preload("res://scripts/HzUI.gd")

static func make(ap, it: Dictionary, px: float) -> Control:
	var c = Control.new()
	c.rect_min_size = Vector2(px, px)
	c.rect_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if it["kind"] == "folder":
		_folder(ap, c, it, px)
	else:
		_app(ap, c, it["app"], px)
	return c

static func _app(ap, c: Control, a: Dictionary, px: float):
	var pkg = str(a["package"])
	var id = pkg.substr(6) if pkg.begins_with("oldui:") else ""
	if LibS.BUILTIN.has(id):
		var b = LibS.BUILTIN[id]
		var lib = LibS.new()
		var f = lib._fill(LibS._grad(b[0], b[1]), 18)
		c.add_child(f)
		var gs = px * 0.5
		var ic = UIKit.icon(b[2], int(gs), false)
		ic.rect_position = Vector2((px - gs) * 0.5, (px - gs) * 0.5)
		ic.rect_size = Vector2(gs, gs)
		c.add_child(ic)
		return
	var tex = ap.am._resolve_icon(str(a.get("icon", "")))
	if tex != null:
		var t = TextureRect.new()
		t.texture = tex
		t.expand = true
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.rect_size = Vector2(px, px)
		t.material = UIKit.rounded_material(0.22)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(t)
		return
	var p = UI.panel(Vector2(0, 0), Vector2(px, px), int(px * 0.22), Color(0.3, 0.34, 0.42, 1))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(p)
	var l = UI.label(str(a["name"]).substr(0, 1).to_upper(), "f_letter", Color(1, 1, 1, 1), Label.ALIGN_CENTER)
	l.rect_size = Vector2(px, px)
	l.valign = Label.VALIGN_CENTER
	c.add_child(l)

static func _folder(ap, c: Control, it: Dictionary, px: float):
	var bg = UI.panel(Vector2(0, 0), Vector2(px, px), int(px * 0.24), Color(0.5, 0.52, 0.56, 0.6))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	var n = 0
	var mp = px * 0.38
	for p in ap.fo.folders[it["fid"]]["apps"]:
		if not ap._visible(p) or n >= 4:
			continue
		var sub = Control.new()
		sub.rect_position = Vector2(px * 0.08 + (n % 2) * px * 0.46, px * 0.08 + (n / 2) * px * 0.46)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(sub)
		var mini = make(ap, {"kind": "app", "app": ap.by_pkg[p]}, mp)
		sub.add_child(mini)
		n += 1
