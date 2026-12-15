extends Control

# Quest-style settings home: the same tiles, in the same order, as the Quest.
# Tiles for Quest-only services are dimmed and say so.

const UIKit = preload("res://scripts/UIKit.gd")
var main = null
var tiles = {}

# Order and wording of the v47 Settings home (reference screenshot). Guardian, Accounts, Privacy and Security are left
# out: they need Quest hardware or Meta's servers, so they could only ever be empty pages on the Go.
const ENTRIES = [
	["system", "res://ui/icons/g_display.png", "System", "Display, Sound, Time, Power, About"],
	["wifi", "res://ui/icons/g_wifi.png", "Wi-Fi", ""],
	["personalization", "res://ui/icons/g_personalization.png", "Personalization", "Virtual Environment"],
	["storage", "res://ui/icons/g_storage.png", "Storage", ""],
	["apps", "res://ui/icons/g_apps.png", "Apps", "Permissions, App Locks, Installed Apps"],
	["notifications", "res://ui/icons/g_bell.png", "Notifications", ""],
	["hands", "res://ui/icons/g_controller.png", "Hands and Controllers", "Controller, Bluetooth"],
	["accessibility", "res://ui/icons/g_accessibility.png", "Accessibility", "Gaze selection"],
	["experimental", "res://ui/icons/g_experimental.png", "Experimental", "Features in development"],
]

func _ready():
	anchor_right = 1.0
	anchor_bottom = 1.0
	margin_left = 0
	margin_top = 0
	margin_right = 0
	margin_bottom = 0
	visible = false
	_build()

func _build():
	# "Search Settings" field centred on top, like the v47 Settings home
	var sf = UIKit.search_field("Search Settings", 54)
	sf.anchor_left = 0.5
	sf.anchor_right = 0.5
	sf.margin_left = -290
	sf.margin_right = 290
	sf.margin_top = 26
	sf.margin_bottom = 80
	sf.connect("pressed", self, "_on_search")
	add_child(sf)
	var sc = ScrollContainer.new()
	sc.anchor_right = 1.0
	sc.anchor_bottom = 1.0
	sc.margin_left = 48
	sc.margin_right = -26
	sc.margin_top = 104
	sc.margin_bottom = -10
	sc.scroll_horizontal_enabled = false
	UIKit.style_scroll(sc)
	add_child(sc)
	var grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_constant_override("hseparation", 18)
	grid.add_constant_override("vseparation", 18)
	sc.add_child(grid)
	for e in ENTRIES:
		var title = e[2]
		var sub = e[3]
		if e[0] == "hands" and preload("res://scripts/UIStyle.gd").is_v50():
			# v50 renamed "Hands and Controllers" to "Devices" (V09 2 s)
			title = "Devices"
			sub = "Bluetooth, Controllers"
		var t = UIKit.tile(e[1], title, sub, 160)
		t.connect("pressed", self, "_on_tile", [e[0]])
		tiles[e[0]] = t
		grid.add_child(t)
	var pad = Control.new()
	pad.rect_min_size = Vector2(0, 12)
	grid.add_child(pad)

func _on_search():
	if main and main.settings_pages and main.settings_pages.has_method("open_search"):
		main.settings_pages.open_search()

func rebuild():
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	tiles.clear()
	_build()
	refresh()

func refresh():
	# live subtitles, like "53.85 GB free of 256.00 GB" on the Quest
	if main == null or main.settings_pages == null:
		return
	if tiles.has("wifi"):
		tiles["wifi"].get_node("Subtitle").text = main.settings_pages.wifi_summary()
	if tiles.has("notifications") and main.notifications:
		var u = main.notifications.unread()
		tiles["notifications"].get_node("Subtitle").text = (str(u) + " new") if u > 0 else "No new notices"
	if tiles.has("storage"):
		tiles["storage"].get_node("Subtitle").text = main.settings_pages.storage_summary()

func _on_tile(id: String):
	if main:
		main.open_settings_page(id)
