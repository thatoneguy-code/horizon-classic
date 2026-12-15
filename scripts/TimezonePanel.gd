extends Control

# Modal opened from the dock clock — sync NTP + pick timezone (not in Settings).

onready var title_label = $Panel/VBox/Title
onready var status_label = $Panel/VBox/Status
onready var btn_sync = $Panel/VBox/BtnSync
onready var btn_close = $Panel/VBox/BtnClose
onready var tz_grid = $Panel/VBox/TimezoneGrid

const TZ_BUTTONS = {
	"BtnTzAR": "America/Argentina/Buenos_Aires",
	"BtnTzUY": "America/Montevideo",
	"BtnTzCL": "America/Santiago",
	"BtnTzMX": "America/Mexico_City",
	"BtnTzUSE": "America/New_York",
	"BtnTzES": "Europe/Madrid",
	"BtnTzUTC": "UTC",
}

const TZ_LABEL_KEYS = {
	"BtnTzAR": "SETTING_TZ_AR",
	"BtnTzUY": "SETTING_TZ_UY",
	"BtnTzCL": "SETTING_TZ_CL",
	"BtnTzMX": "SETTING_TZ_MX",
	"BtnTzUSE": "SETTING_TZ_US_E",
	"BtnTzES": "SETTING_TZ_ES",
	"BtnTzUTC": "SETTING_TZ_UTC",
}

func _ready():
	visible = false
	if btn_close:
		btn_close.connect("pressed", self, "hide_panel")
	if btn_sync:
		btn_sync.connect("pressed", self, "_on_sync_pressed")
	if tz_grid:
		for btn_name in TZ_BUTTONS.keys():
			var b = tz_grid.get_node_or_null(btn_name)
			if b:
				b.connect("pressed", self, "_on_timezone_pressed", [TZ_BUTTONS[btn_name]])
	Language.connect("language_changed", self, "_on_language_changed")
	_update_labels()

func _on_language_changed(_locale):
	_update_labels()
	if visible:
		refresh_status()

func _update_labels():
	if title_label:
		title_label.text = Language.translate("SETTING_TIME")
	if btn_sync:
		btn_sync.text = Language.translate("SETTING_TIME_SYNC")
	if btn_close:
		btn_close.text = Language.translate("BTN_CLOSE")
	if tz_grid:
		for btn_name in TZ_LABEL_KEYS.keys():
			var b = tz_grid.get_node_or_null(btn_name)
			if b:
				b.text = Language.translate(TZ_LABEL_KEYS[btn_name])

func show_panel():
	visible = true
	_update_labels()
	refresh_status()

func hide_panel():
	visible = false

func refresh_status():
	if not status_label:
		return
	var t = OS.get_time()
	var clock = "%02d:%02d" % [t["hour"], t["minute"]]
	var tz_name = "—"
	if Engine.has_singleton("AppManagerPlugin"):
		var info = str(Engine.get_singleton("AppManagerPlugin").call("getTimeInfo"))
		var parts = info.split("|")
		if parts.size() >= 1 and parts[0] != "":
			tz_name = parts[0]
	status_label.text = Language.translate("SETTING_TIME_STATUS") % [clock, tz_name]

func _on_sync_pressed():
	if not Engine.has_singleton("AppManagerPlugin"):
		return
	var result = str(Engine.get_singleton("AppManagerPlugin").call("syncNetworkTime"))
	if status_label:
		if result == "ok":
			status_label.text = Language.translate("SETTING_TIME_SYNC_OK")
		else:
			status_label.text = Language.translate("SETTING_TIME_SYNC_FAIL")
	yield(get_tree().create_timer(1.0), "timeout")
	refresh_status()

func _on_timezone_pressed(tz_id):
	if not Engine.has_singleton("AppManagerPlugin"):
		return
	var result = str(Engine.get_singleton("AppManagerPlugin").call("setTimezone", tz_id))
	if result == "ok":
		var config = ConfigFile.new()
		config.load("user://settings.cfg")
		config.set_value("system", "timezone", tz_id)
		config.save("user://settings.cfg")
		if status_label:
			status_label.text = Language.translate("SETTING_TZ_SET_OK") % tz_id
	else:
		if status_label:
			status_label.text = Language.translate("SETTING_TZ_SET_FAIL")
	yield(get_tree().create_timer(0.8), "timeout")
	refresh_status()
