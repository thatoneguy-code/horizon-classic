extends Reference

# The three big buttons at the top of the Camera window: Screenshot, Record video, Send to PC.
# Screenshot and recording capture OldUI-Go's own windows (not other apps, not the 3D room, no sound).

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Screenshot = preload("res://scripts/Screenshot.gd")
const Capture = preload("res://scripts/CameraCapture.gd")
const RecorderS = preload("res://scripts/CameraRecorder.gd")
const ShareS = preload("res://scripts/PcShare.gd")
const PluginHas = preload("res://scripts/PluginHas.gd")

var gal = null
var row = null
var shot_btn = null
var rec_btn = null
var share_btn = null
var note = null
var recorder = null
var share = null

func build(g, parent):
	gal = g
	recorder = RecorderS.new()
	recorder.name = "Recorder"
	recorder.main = gal.main
	gal.add_child(recorder)
	recorder.connect("changed", self, "refresh")
	share = ShareS.new()
	share.name = "PcShare"
	gal.add_child(share)
	share.connect("changed", self, "refresh")
	row = HBoxContainer.new()
	row.name = "CameraActions"
	row.rect_position = Vector2(30, 76)
	row.rect_size = Vector2(gal.VW - 60, 84)
	row.add_constant_override("separation", 12)
	parent.add_child(row)
	shot_btn = _big("Screenshot", "res://ui/v47/g_photo.png", "_shot")
	rec_btn = _big("Record video", "res://ui/v47/g_record.png", "_rec")
	share_btn = _big("Send to PC", "res://ui/v47/g_link.png", "_share")
	note = UIKit.label("", "f_tiny", OTheme.c("text_dim"))
	note.name = "CameraNote"
	note.rect_position = Vector2(30, 162)
	note.rect_size = Vector2(gal.VW - 60, 24)
	note.clip_text = true
	parent.add_child(note)
	refresh()

func _big(text, icon, method) -> Button:
	var b = Button.new()
	b.text = "          " + text
	b.align = Button.ALIGN_LEFT
	b.rect_min_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_font_override("font", UIKit.font("f_small"))
	var ic = UIKit.icon(icon, 30)
	ic.name = "Glyph"
	ic.rect_position = Vector2(22, 27)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	b.connect("pressed", self, method)
	row.add_child(b)
	return b

func _style(b, fill, hover, text_col):
	UIKit.style_button(b, fill, hover, UIKit.card_pressed(), 16)
	for k in ["normal", "hover", "pressed"]:
		var sbx = b.get_stylebox(k)
		if sbx is StyleBoxFlat:
			sbx.content_margin_left = 20
	b.add_color_override("font_color", text_col)
	b.add_color_override("font_color_hover", text_col)
	b.add_color_override("font_color_pressed", text_col)
	var gl = b.get_node_or_null("Glyph")
	if gl:
		gl.modulate = text_col

func refresh():
	if shot_btn == null:
		return
	var white = Color(1, 1, 1, 1)
	_style(shot_btn, UIKit.card(), UIKit.card_hover(), OTheme.c("text"))
	if recorder.recording:
		rec_btn.text = "        Stop  " + recorder.clock()
		_style(rec_btn, Color(0.78, 0.16, 0.16, 1), Color(0.88, 0.22, 0.22, 1), white)
		note.text = "Recording the " + str(recorder.target) + " window. Come back here and press Stop."
	else:
		rec_btn.text = "        Record video"
		_style(rec_btn, UIKit.card(), UIKit.card_hover(), OTheme.c("text"))
	if share.running:
		share_btn.text = "        Stop sharing"
		_style(share_btn, UIKit.blue(), UIKit.blue(), white)
		var u = share.url()
		note.text = ("On your PC (same Wi-Fi) open  " + u) if u != "" else "Sharing is on, but the headset has no Wi-Fi address."
	else:
		share_btn.text = "        Send to PC"
		_style(share_btn, UIKit.card(), UIKit.card_hover(), OTheme.c("text"))
	if not recorder.recording and not share.running:
		note.text = "Screenshot and Record capture your Horizon Classic windows (not other apps or the room)."

func _say(kind: String, title: String, body: String):
	if gal.main:
		gal.main.notify(kind, title, body, "")

func _shot():
	var img = Capture.shot_windows(gal.main)
	var r = Screenshot.save_image(img)
	if r["ok"]:
		_scan(r["path"])
		_say("system", "Screenshot saved", r["path"])
		gal.on_new_file()
	else:
		_say("error", "Screenshot failed", r["error"])

func _rec():
	if recorder.recording:
		var r = recorder.stop()
		gal.on_new_file()
		return
	var err = recorder.start()
	if err != "":
		_say("error", "Can't record", err)
	else:
		_say("system", "Recording started", "Use Stop in the Camera window to finish.")
	refresh()

func _share():
	if share.running:
		share.stop()
		return
	share.folders = gal.share_folders()
	var err = share.start()
	if err != "":
		_say("error", "Can't share", err)
	elif share.last_error != "":
		_say("error", "Sharing", share.last_error)
	refresh()

func _scan(path: String):
	if Engine.has_singleton("AppManagerPlugin"):
		var p = Engine.get_singleton("AppManagerPlugin")
		if PluginHas.has(p, "scanMedia"):
			p.call("scanMedia", path)

# rig only: swap the Java plugin for a stand-in (see tools/perf/fake_rec_api.gd)
func debug_fake(path: String = "res://tools/perf/fake_rec_api.gd"):
	var f = load(path).new()
	recorder.plugin_override = f
	share.plugin_override = f
	return f
