extends Control

# Built-in video player shown over a window. Godot 3.2.2 only decodes Ogg Theora (.ogv); every other format is
# handed to a player app by the caller. Godot 3.2 cannot report a video's length, so there is no seek bar:
# play/pause, restart and the elapsed time. The Theora decoder in 3.2 cannot seek, so there is no skip.

const UIKit = preload("res://scripts/UIKit.gd")
signal closed

var player = null
var pic = null
var start_ms = 0
var checked = false
var time_lbl = null
var title_lbl = null
var play_btn = null
var status_lbl = null
var path = ""

func _init():
	name = "VideoOverlay"
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)
	player = VideoPlayer.new()
	# the VideoPlayer node only decodes; its texture is drawn by a TextureRect that keeps the video's shape
	player.expand = false
	player.rect_min_size = Vector2(0, 0)
	player.modulate = Color(1, 1, 1, 0)
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(player)
	pic = TextureRect.new()
	pic.anchor_right = 1.0
	pic.anchor_bottom = 1.0
	pic.margin_bottom = -110
	pic.expand = true
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	status_lbl = Label.new()
	status_lbl.anchor_right = 1.0
	status_lbl.anchor_bottom = 1.0
	status_lbl.margin_bottom = -110
	status_lbl.align = Label.ALIGN_CENTER
	status_lbl.valign = Label.VALIGN_CENTER
	status_lbl.autowrap = true
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_lbl)
	var bar = HBoxContainer.new()
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.margin_top = -100
	bar.margin_left = 20
	bar.margin_right = -20
	bar.margin_bottom = -16
	bar.add_constant_override("separation", 14)
	add_child(bar)
	bar.add_child(_btn("Close", "_on_close"))
	bar.add_child(_btn("Restart", "_on_restart"))
	play_btn = _btn("Pause", "_on_play")
	bar.add_child(play_btn)
	time_lbl = Label.new()
	time_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_lbl.align = Label.ALIGN_RIGHT
	time_lbl.valign = Label.VALIGN_CENTER
	bar.add_child(time_lbl)
	set_process(false)

func _btn(text: String, method: String) -> Button:
	var b = Button.new()
	b.text = text
	b.rect_min_size = Vector2(150, 76)
	UIKit.style_button(b, Color(0.215, 0.22, 0.23, 1), Color(0.29, 0.295, 0.31, 1), Color(0.36, 0.365, 0.38, 1), 38)
	b.connect("pressed", self, method)
	return b

static func can_play(p: String) -> bool:
	return p.get_extension().to_lower() == "ogv"

func play(p: String):
	path = p
	status_lbl.text = ""
	visible = true
	var s = VideoStreamTheora.new()
	s.file = p
	player.stream = s
	start_ms = OS.get_ticks_msec()
	checked = false
	player.play()
	pic.texture = player.get_video_texture()
	play_btn.text = "Pause"
	set_process(true)

func _process(_d):
	# a file that is missing or not Theora starts "playing" but never advances
	if not checked and OS.get_ticks_msec() - start_ms > 2500 and player.stream != null and not player.paused and player.stream_position <= 0.0:
		checked = true
		status_lbl.text = "This video could not be played. Only Ogg Theora (.ogv) works in the built-in player."
		play_btn.text = "Play"
	if not checked and OS.get_ticks_msec() - start_ms > 2500:
		checked = true
	var t = int(player.stream_position)
	time_lbl.text = "%d:%02d" % [t / 60, t % 60]
	if visible and player.stream != null and not player.is_playing() and not player.paused and status_lbl.text == "":
		time_lbl.text += "  (finished)"

func _on_play():
	if player.is_playing() and not player.paused:
		player.paused = true
		play_btn.text = "Play"
	else:
		if player.paused:
			player.paused = false
		else:
			player.play()
		play_btn.text = "Pause"

func _on_restart():
	if player.stream:
		var st = player.stream
		player.stop()
		player.stream = st
		start_ms = OS.get_ticks_msec()
		checked = false
		player.paused = false
		player.play()
		play_btn.text = "Pause"

func _on_close():
	player.stop()
	player.stream = null
	visible = false
	set_process(false)
	emit_signal("closed")
