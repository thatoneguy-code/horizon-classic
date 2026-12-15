extends Control

# Modal from dock volume button: − / + / mute / 10% / 50% / 100%.

onready var title_label = $Panel/VBox/Title
onready var status_label = $Panel/VBox/Status
onready var volume_bar = $Panel/VBox/VolumeBar
onready var btn_down = $Panel/VBox/RowAdjust/BtnDown
onready var btn_mute = $Panel/VBox/RowAdjust/BtnMute
onready var btn_up = $Panel/VBox/RowAdjust/BtnUp
onready var btn_p10 = $Panel/VBox/RowPresets/Btn10
onready var btn_p50 = $Panel/VBox/RowPresets/Btn50
onready var btn_p100 = $Panel/VBox/RowPresets/Btn100
onready var btn_close = $Panel/VBox/BtnClose

var vol_plugin = null
var _pc_volume = 8  # 0..15 editor fallback
const PC_MAX = 15

func _ready():
	visible = false
	if Engine.has_singleton("VolumeKeyPlugin"):
		vol_plugin = Engine.get_singleton("VolumeKeyPlugin")
	if btn_down:
		btn_down.connect("pressed", self, "_on_down")
	if btn_up:
		btn_up.connect("pressed", self, "_on_up")
	if btn_mute:
		btn_mute.connect("pressed", self, "_on_mute")
	if btn_p10:
		btn_p10.connect("pressed", self, "_on_percent", [10])
	if btn_p50:
		btn_p50.connect("pressed", self, "_on_percent", [50])
	if btn_p100:
		btn_p100.connect("pressed", self, "_on_percent", [100])
	if btn_close:
		btn_close.connect("pressed", self, "hide_panel")
	Language.connect("language_changed", self, "_on_language_changed")
	_update_labels()

func _on_language_changed(_locale):
	_update_labels()
	if visible:
		refresh_ui()

func _update_labels():
	if title_label:
		title_label.text = Language.translate("SETTING_VOLUME")
	if btn_down:
		btn_down.text = Language.translate("SETTING_VOL_DOWN")
	if btn_up:
		btn_up.text = Language.translate("SETTING_VOL_UP")
	if btn_p10:
		btn_p10.text = Language.translate("VOL_PRESET_10")
	if btn_p50:
		btn_p50.text = Language.translate("VOL_PRESET_50")
	if btn_p100:
		btn_p100.text = Language.translate("VOL_PRESET_100")
	if btn_close:
		btn_close.text = Language.translate("BTN_CLOSE")
	_update_mute_label()

func show_panel():
	visible = true
	_update_labels()
	refresh_ui()

func hide_panel():
	visible = false

func _get_levels():
	var cur = 0
	var mx = PC_MAX
	var muted = false
	if vol_plugin:
		cur = int(vol_plugin.call("getMusicVolume"))
		mx = max(1, int(vol_plugin.call("getMusicVolumeMax")))
		muted = bool(vol_plugin.call("isMusicMuted"))
	else:
		cur = _pc_volume
		mx = PC_MAX
		muted = cur <= 0
	return [cur, mx, muted]

func refresh_ui():
	var levels = _get_levels()
	var cur = levels[0]
	var mx = levels[1]
	var muted = levels[2]
	if volume_bar:
		volume_bar.max_value = mx
		volume_bar.value = cur
	var pct = 0
	if mx > 0:
		pct = int(round(100.0 * float(cur) / float(mx)))
	if status_label:
		if muted or cur <= 0:
			status_label.text = Language.translate("VOL_STATUS_MUTED")
		else:
			status_label.text = Language.translate("SETTING_VOL_LEVEL") % [cur, mx] + "  (" + str(pct) + "%)"
	_update_mute_label()
	_mirror_godot_bus(cur, mx)
	var scene = get_tree().current_scene
	if scene and scene.has_method("_refresh_vol_dock_btn"):
		scene._refresh_vol_dock_btn()

func _update_mute_label():
	if not btn_mute:
		return
	var muted = false
	if vol_plugin:
		muted = bool(vol_plugin.call("isMusicMuted"))
	else:
		muted = _pc_volume <= 0
	if muted:
		btn_mute.text = Language.translate("VOL_UNMUTE")
	else:
		btn_mute.text = Language.translate("VOL_MUTE")

func _mirror_godot_bus(cur, mx):
	var master_idx = AudioServer.get_bus_index("Master")
	if master_idx == -1:
		return
	var db = lerp(-40.0, 0.0, float(cur) / float(max(1, mx)))
	AudioServer.set_bus_volume_db(master_idx, db)

func _on_down():
	if vol_plugin:
		vol_plugin.call("adjustMusicVolume", -1)
	else:
		_pc_volume = max(0, _pc_volume - 1)
	refresh_ui()

func _on_up():
	if vol_plugin:
		vol_plugin.call("adjustMusicVolume", 1)
	else:
		_pc_volume = min(PC_MAX, _pc_volume + 1)
	refresh_ui()

func _on_mute():
	if vol_plugin:
		vol_plugin.call("toggleMusicMute")
	else:
		if _pc_volume <= 0:
			_pc_volume = 8
		else:
			_pc_volume = 0
	refresh_ui()

func _on_percent(pct):
	if vol_plugin:
		vol_plugin.call("setMusicVolumePercent", pct)
	else:
		_pc_volume = int(round(PC_MAX * (pct / 100.0)))
	refresh_ui()
