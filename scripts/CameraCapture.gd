extends Reference

# Camera: what a screenshot or a recording of OldUI-Go can capture.
# Real: the launcher's own windows (each window is drawn by Godot into its own picture). Not captured: other apps, the 3D
# room, and a Browser page (Android draws that itself). No sound.

const Screenshot = preload("res://scripts/Screenshot.gd")
const VIDEO_ANDROID = "/sdcard/Movies/OldUI-Go"
const VIDEO_PC = "user://videos"
const GAP = 24
const MAX_W = 2560

static func video_dir() -> String:
	return VIDEO_ANDROID if OS.get_name() == "Android" else VIDEO_PC

static func viewport_of(main, id: String):
	if main == null:
		return null
	match id:
		"launcher":
			return main.content_viewport
		"files":
			return main.file_explorer_instance.get_node_or_null("BrowserViewport") if main.file_explorer_instance else null
		"gallery":
			return main.gallery_instance.get("vp") if main.gallery_instance else null
		"browser":
			return main.browser_instance.get("vp") if main.browser_instance else null
		"store":
			return main.store_instance.get("vp") if main.store_instance else null
		"events":
			return main.events_instance.get("vp") if main.events_instance else null
	return null

# open windows sorted by slot (left, middle, right)
static func order_by_slot(main, ids: Array) -> Array:
	var wm = main.windows
	var keyed = []
	for id in ids:
		var slot = 1
		if wm and wm.wins.has(id):
			slot = int(wm.wins[id].get("slot", 1))
		keyed.append([slot, id])
	keyed.sort()
	var out = []
	for k in keyed:
		out.append(k[1])
	return out

# every open window side by side, like the row you see on the headset
static func shot_windows(main):
	var wm = main.windows if main else null
	var ids = []
	if wm:
		for id in wm.APP_WINS:
			if id != "gallery" and wm.open.get(id, false) and not wm.minimized.get(id, false):
				ids.append(id)
	if ids.empty():
		ids = ["launcher"]
	ids = order_by_slot(main, ids)
	var imgs = []
	for id in ids:
		var im = Screenshot.grab(viewport_of(main, id))
		if im != null:
			imgs.append(im)
	if imgs.empty():
		return null
	if imgs.size() == 1:
		return imgs[0]
	var total_w = GAP * (imgs.size() + 1)
	var max_h = 0
	for im in imgs:
		total_w += im.get_width()
		max_h = int(max(max_h, im.get_height()))
	var canvas = Image.new()
	canvas.create(total_w, max_h + GAP * 2, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.06, 0.07, 0.1, 1))
	var x = GAP
	for im in imgs:
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		var y = GAP + (max_h - im.get_height()) / 2
		canvas.blit_rect(im, Rect2(0, 0, im.get_width(), im.get_height()), Vector2(x, y))
		x += im.get_width() + GAP
	if canvas.get_width() > MAX_W:
		var f = float(MAX_W) / canvas.get_width()
		canvas.resize(MAX_W, int(canvas.get_height() * f), Image.INTERPOLATE_BILINEAR)
	return canvas

# an Image fitted (not stretched) into w x h on a black canvas
static func fit(img, w: int, h: int):
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() == w and img.get_height() == h:
		return img
	var s = min(float(w) / img.get_width(), float(h) / img.get_height())
	var nw = int(max(2, img.get_width() * s))
	var nh = int(max(2, img.get_height() * s))
	img.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	var out = Image.new()
	out.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 1))
	out.blit_rect(img, Rect2(0, 0, nw, nh), Vector2((w - nw) / 2, (h - nh) / 2))
	return out
