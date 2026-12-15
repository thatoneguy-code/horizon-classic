extends Node

# Short, quiet interface sounds. Throttled so they never pile up:
# at most 3 sounds at once, hover ticks never interrupt anything.

const SOUNDS = {
	"hover": "res://res/sfx/hover.wav",
	"click": "res://res/sfx/click.wav",
	"open": "res://res/sfx/click.wav",   # YZ.7: only the sounds the developer supplied (click, hover)
	"close": "res://res/sfx/click.wav",
	"confirm": "res://res/sfx/click.wav",
	"error": "res://res/sfx/error.wav",
	"grab": "res://res/sfx/grab.wav",       # picking up a window / the dock (laser turns blue), from the developer's clip
	"release": "res://res/sfx/release.wav", # letting go (laser back to white)
}
const MIN_GAP_MS = {"hover": 110, "click": 70, "open": 160, "close": 160, "confirm": 140, "error": 220, "grab": 120, "release": 120}

var enabled = true
var volume = 0.6   # 0..1 (relative to a deliberately quiet base level)
var players = []
var streams = {}
var last_ms = {}

func _ready():
	for i in range(3):
		var p = AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		players.append(p)
	for k in SOUNDS.keys():
		streams[k] = load(SOUNDS[k])

func play(sound_name: String):
	if not enabled or not streams.has(sound_name) or streams[sound_name] == null:
		return
	var now = OS.get_ticks_msec()
	if now - int(last_ms.get(sound_name, -1000)) < int(MIN_GAP_MS.get(sound_name, 80)):
		return
	var slot = null
	for p in players:
		if not p.playing:
			slot = p
			break
	if slot == null:
		if sound_name == "hover":
			return
		slot = players[0]
	last_ms[sound_name] = now
	slot.stream = streams[sound_name]
	slot.volume_db = linear2db(clamp(volume, 0.0, 1.0) * 0.5 + 0.0001)
	slot.play()
