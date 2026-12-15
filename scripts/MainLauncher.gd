extends Spatial

var ovr_init_config = null
var ovr_performance = null

onready var arvr_origin = $ARVROrigin
onready var camera = $ARVROrigin/ARVRCamera
onready var fallback_camera = $ARVROrigin/FallbackCamera
onready var gaze_raycast = $ARVROrigin/ARVRCamera/RayCast
onready var input_manager = $InputManager

onready var content_panel = $ContentPanelMesh
onready var dock_panel = $DockPanelMesh
onready var world_env = $WorldEnvironment
onready var matrix_bg = $MatrixBackground

# Viewports and controls
onready var content_viewport = $ContentViewport
onready var dock_viewport = $DockViewport

onready var title_label = get_node_or_null("DockViewport/Control/Panel/HBox/Brand/TitleLabel")
onready var time_btn = get_node_or_null("DockViewport/Control/Panel/HBox/Status/TimeBtn")
onready var wifi_btn = get_node_or_null("DockViewport/Control/Panel/HBox/Status/WifiBtn")
onready var vol_btn = get_node_or_null("DockViewport/Control/Panel/HBox/Status/VolBtn")
onready var battery_btn = get_node_or_null("DockViewport/Control/Panel/HBox/Status/BatteryBtn")

var tex_wifi = preload("res://ui/icons/icon_wifi.png")
var tex_wifi_off = preload("res://ui/icons/icon_wifi_off.png")
var tex_vol = preload("res://ui/icons/icon_volume.png")
var tex_vol_mute = preload("res://ui/icons/icon_volume_mute.png")
var tex_bat = preload("res://ui/icons/icon_battery.png")
var tex_bat_low = preload("res://ui/icons/icon_battery_low.png")
var tex_bat_crit = preload("res://ui/icons/icon_battery_crit.png")
var tex_bat_charge = preload("res://ui/icons/icon_battery_charge.png")

onready var app_manager = $ContentViewport/Control/Panel/Aplicaciones
onready var settings_tab = $ContentViewport/Control/Panel/Settings
onready var controller_popup = $ContentViewport/Control/Panel/ControllerPopup
onready var uninstall_modal = get_node_or_null("ContentViewport/Control/Panel/UninstallModal")
onready var timezone_modal = get_node_or_null("ContentViewport/Control/Panel/TimezoneModal")
onready var volume_modal = get_node_or_null("ContentViewport/Control/Panel/VolumeModal")

onready var btn_apps = $DockViewport/Control/Panel/HBox/Tabs/BtnApps
onready var btn_settings = $DockViewport/Control/Panel/HBox/Tabs/BtnSettings
onready var btn_file_explorer = $DockViewport/Control/Panel/HBox/Tabs/BtnFileExplorer
onready var file_explorer_instance = get_node_or_null("FileExplorer")
onready var bg_dropdown_button = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BgDropdownContainer/BgDropdownButton")
onready var bg_dropdown_panel = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BgDropdownContainer/BgDropdownPanel")
onready var bg_dropdown_list = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BgDropdownContainer/BgDropdownPanel/ScrollContainer/BgDropdownList")
onready var btn_uninstall_apps = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnUninstallApps")
onready var btn_install_firefox = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnInstallFirefox")
onready var firefox_status_label = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/FirefoxStatusLabel")
onready var firefox_progress_bar = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/FirefoxProgressBar")
onready var wifi_status_label = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/WifiStatusLabel")

var mouse_sensitivity = 0.15
var background_styles = []
var camera_rot_x = 0
var camera_rot_y = 0
var is_vr_active = false
var _resume_recovering = false
var _resume_recover_until = 0.0

# Controller pairing gaze dwell
var pairing_zone = null
var pairing_text = null
var pairing_dwell_time = 0.0
var pairing_dwell_target = 3.0
var pairing_triggered = false
var pairing_help_timer = 0.0
var pairing_hovered = false

# Debug configuration:
# If false: Mouse emulates the camera gaze pointer (standard behavior)
# If true: Mouse emulates the VR joystick controller pointer (showing the violet laser beam)
export(bool) var debug_mouse_as_joystick = true

# Manual gyroscope fallback state
var use_manual_gyro = false
var gyro_drift_compensation = Vector3.ZERO

func _ready():
	get_tree().set_quit_on_go_back(false)     # Back is handled in _back_pressed_key (dock toggle, or quit when that switch is off)
	call_deferred("_session_poll")
	# the dock bar is rounded: its viewport must be see-through around the corners, or the (opaque grey) clear colour
	# shows as a faint rectangle behind the bar
	dock_viewport.transparent_bg = true
	randomize()
	OTheme.load_mode()
	preload("res://scripts/FontSwap.gd").apply()
	_init_modules()
	_sync_auto_return()
	
	# Disable Oculus VrShell to allow full-screen rendering like QuestAppLauncher does
	# COMMENTED OUT: Disabling com.oculus.vrshell turns off the VR compositor on Oculus Go, causing a black screen!
	# _disable_vrshell()
	
	# Diagnostics timer for beep sound (every 4 seconds)
	#var beep_timer = Timer.new()
	#beep_timer.wait_time = 4.0
	#beep_timer.autostart = true
	#beep_timer.connect("timeout", self, "play_beep")
	#add_child(beep_timer)
	
	# First try to find OVRMobile interface (official Oculus Mobile plugin)
	var vr_interface = ARVRServer.find_interface("OVRMobile")
	print("[VR] find_interface OVRMobile result: ", vr_interface)
	
	if vr_interface:
		print("[VR] OVRMobile interface found, preparing configuration...")
		# Load init config before initializing the interface
		ovr_init_config = load("res://addons/godot_ovrmobile/OvrInitConfig.gdns")
		if ovr_init_config:
			ovr_init_config = ovr_init_config.new()
			# Slight supersampling reduces jagged edges on UI/lines (Go Adreno 530)
			ovr_init_config.set_render_target_size_multiplier(1.25)
		
		# Configure the interface init parameters and initialize
		var init_ok = vr_interface.initialize()
		print("[VR] OVRMobile initialize() returned: ", init_ok)
		if init_ok:
			if OS.get_name() == "Android":
				get_viewport().arvr = true
				OS.vsync_enabled = false
				is_vr_active = true
				use_manual_gyro = false
				Engine.iterations_per_second = 72
				
				# Load runtime APIs
				ovr_performance = load("res://addons/godot_ovrmobile/OvrPerformance.gdns")
				if ovr_performance:
					ovr_performance = ovr_performance.new()
				
				_connect_to_ovrmobile_signals()
				print("[VR] OVRMobile VR initialized successfully on Android.")
			else:
				is_vr_active = false
				use_manual_gyro = false
				print("[VR] OVRMobile initialized but NOT enabling arvr on PC (no headset).")
		else:
			vr_interface = null
	
	# Fallback to "Native mobile" or manual gyroscope if OVRMobile isn't active
	if not vr_interface or not is_vr_active:
		print("[VR] OVRMobile not active, checking fallback...")
		vr_interface = ARVRServer.find_interface("Native mobile")
		if vr_interface:
			print("[VR] Native mobile interface found, attempting initialize()...")
			var init_ok = vr_interface.initialize()
			if init_ok and OS.get_name() == "Android":
				get_viewport().arvr = true
				# Configure for Oculus Go display (approximate values in cm)
				vr_interface.display_to_lens = 0.0
				vr_interface.display_width = 11.5
				vr_interface.iod = 6.4
				vr_interface.eye_height = 1.85
				vr_interface.k1 = 0.0
				vr_interface.k2 = 0.0
				vr_interface.oversample = 1.0
				OS.vsync_enabled = false
				is_vr_active = true
				use_manual_gyro = false
				Engine.iterations_per_second = 72
				print("[VR] Native mobile VR fallback initialized successfully.")
			else:
				is_vr_active = false
				use_manual_gyro = true
				print("[VR] Native mobile failed or not on Android. Enabling manual gyroscope fallback.")
		else:
			is_vr_active = false
			use_manual_gyro = true
			print("[VR] No VR interface available. Enabling manual gyroscope fallback.")
	
	# If manual gyro fallback, ensure sensors are active and hide ARVR nodes that won't work
	if use_manual_gyro:
		print("[VR] Manual gyroscope mode: ARVROrigin will be driven by Input.get_gyroscope()")
		# In manual gyro mode, the ARVRCamera won't auto-track, so we rotate the origin manually
		# Keep arvr true so viewport still renders if possible, otherwise standard 3D
		if not is_vr_active:
			# Force at least 3D perspective without stereo
			get_viewport().arvr = false
	
	# Ensure our camera is the active one for the main viewport
	if fallback_camera and is_instance_valid(fallback_camera):
		if is_vr_active:
			# Real VR mode: use ARVRCamera
			camera.make_current()
			print("[VR] ARVRCamera made current (VR active)")
		else:
			# PC/editor or manual gyro: use normal Camera so viewport renders
			fallback_camera.make_current()
			print("[VR] FallbackCamera made current (non-VR mode)")
	
	# Auto-capture mouse on PC/editor for easy camera debugging
	if not is_vr_active and OS.get_name() != "Android":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		print("[DEBUG] Mouse auto-captured. Press ESC, Tab, or Middle-click to release.")
		
		# Reparent gaze pointer and reticle to fallback camera on PC so they align with the active camera
		var reticle_node = get_node_or_null("ARVROrigin/ARVRCamera/Reticle")
		var raycast_node = get_node_or_null("ARVROrigin/ARVRCamera/RayCast")
		if reticle_node and raycast_node and fallback_camera:
			reticle_node.get_parent().remove_child(reticle_node)
			fallback_camera.add_child(reticle_node)
			
			raycast_node.get_parent().remove_child(raycast_node)
			fallback_camera.add_child(raycast_node)
			
			print("[DEBUG] Reparented gaze pointer and reticle to FallbackCamera for PC emulation.")
	
	_apply_viewport_quality()
	call_deferred("apply_lab", false)

	# Connect input signals
	input_manager.connect("short_press_up", self, "_on_volume_up_click")
	input_manager.connect("short_press_down", self, "_on_volume_down_menu")
	
	# Gaze dwell click is handled inside GazePointer (10s ring → click). No look-down popup.
	if gaze_raycast:
		gaze_raycast.connect("gaze_dwell_completed", self, "_on_gaze_dwell_completed")

	# Connect tab buttons
	btn_apps.connect("pressed", self, "_on_Tab_pressed", ["apps"])
	btn_settings.connect("pressed", self, "_on_Tab_pressed", ["settings"])
	if btn_file_explorer:
		btn_file_explorer.connect("pressed", self, "_on_Tab_pressed", ["files"])
	
	# Connect language changes and settings buttons
	Language.connect("language_changed", self, "_on_language_changed")
	update_ui_translations()
	_build_pages()
	_build_chrome()
	_add_handles()
	_restyle_dialogs()
	_load_ui_scale()
	_load_profile()
	_setup_sfx()
	_load_pins()
	app_manager.pinned_packages = pinned_packages
	app_manager.connect("pin_toggled", self, "_on_pin_toggled")
	app_manager.connect("open_own_requested", self, "_on_open_own")
	app_manager.connect("store_details_requested", self, "_on_store_details")
	app_manager.connect("app_permissions_requested", self, "_on_app_permissions")
	app_manager.connect("library_wanted", self, "_on_library_wanted")
	app_manager.connect("apps_changed", self, "_rebuild_pins")
	get_tree().create_timer(1.0).connect("timeout", self, "_rebuild_pins")
	_set_dock_active("apps")
	_update_chrome("apps")
	
	# Connect settings buttons
	var btn_en = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/HBox/English")
	var btn_es = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/HBox/Spanish")
	if btn_en:
		btn_en.connect("pressed", self, "_on_BtnEnglish_pressed")
		btn_en.connect("mouse_entered", self, "_on_BtnEnglish_hovered", [true])
		btn_en.connect("mouse_exited", self, "_on_BtnEnglish_hovered", [false])
	if btn_es:
		btn_es.connect("pressed", self, "_on_BtnSpanish_pressed")
		btn_es.connect("mouse_entered", self, "_on_BtnSpanish_hovered", [true])
		btn_es.connect("mouse_exited", self, "_on_BtnSpanish_hovered", [false])
		
	var btn_ctrl = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnConfigController")
	if btn_ctrl:
		btn_ctrl.connect("pressed", self, "_on_BtnConfigureController_pressed")
		
	_setup_system_settings_buttons()
		
	var btn_pop_config = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/HBox/Configurar")
	var btn_pop_close = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/HBox/Cerrar")
	if btn_pop_config:
		btn_pop_config.connect("pressed", self, "_on_PopupConfigure_pressed")
	if btn_pop_close:
		btn_pop_close.connect("pressed", self, "_on_PopupClose_pressed")
	
	pairing_zone = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/PairingZone")
	pairing_text = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/PairingZone/PairingText")
	if pairing_zone:
		pairing_zone.connect("mouse_entered", self, "_on_pairing_zone_entered")
		pairing_zone.connect("mouse_exited", self, "_on_pairing_zone_exited")
		
	# Connect background dropdown and populate it from res://res
	populate_background_dropdown()
	if bg_dropdown_button:
		bg_dropdown_button.connect("pressed", self, "_on_BgDropdownButton_pressed")
	
	# Show applications tab by default
	_on_Tab_pressed("apps")
	
	# Check configuration settings
	var config = ConfigFile.new()
	var err = config.load("user://settings.cfg")
	var controller_configured = false
	var background_style = "dome"
	var show_gaze_cursor = true
	if err == OK:
		controller_configured = config.get_value("system", "controller_configured", false)
		background_style = EnvManagerS.legacy_style(str(config.get_value("system", "background_style", "")))
		if background_style == "":
			var old_use_360 = config.get_value("system", "use_360_background", false)
			background_style = "landing" if old_use_360 else "dome"
		show_gaze_cursor = config.get_value("system", "show_gaze_cursor", true)
		# One-time: move existing installs off the old matrix grid onto the dome
		if not config.get_value("system", "oldui_bg_migrated", false):
			config.set_value("system", "oldui_bg_migrated", true)
			if background_style == "matrix":
				background_style = "dome"
			config.save("user://settings.cfg")
		# Clear legacy volume-as-input flags (gaze dwell replaced them)
		if config.get_value("system", "use_volume_as_input", false):
			config.set_value("system", "use_volume_as_input", false)
			config.save("user://settings.cfg")

	# Stage YZ.6b: only the Meta environments are offered now. A saved plain 2D background or a custom environment moves to the first Meta one.
	if not (background_style.begins_with("env_") and envm.is_builtin(background_style.substr(4))):
		background_style = "env_desert-trance"
	var startup_pick = load("res://scripts/EnvPacks.gd").new(envm).startup_style(background_style)
	if startup_pick != "":
		background_style = startup_pick
	set_background_style(background_style)
	
	if gaze_raycast:
		# In PC/editor debug mode, always show the gaze reticle since there's no real VR
		if not is_vr_active and OS.get_name() != "Android":
			gaze_raycast.show_gaze_cursor = true
		else:
			gaze_raycast.show_gaze_cursor = show_gaze_cursor
		
	if input_manager:
		input_manager.use_volume_as_input = false

	# Keep rocker as system volume; expose get/set for Settings UI
	if Engine.has_singleton("VolumeKeyPlugin"):
		var vol_plugin = Engine.get_singleton("VolumeKeyPlugin")
		vol_plugin.call("setConsumeVolumeKeys", false)
		print("[VolumeKey] Rocker left to system; volume UI on dock Vol button.")

	var btn_toggle_gaze = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnToggleGaze")
	if btn_toggle_gaze:
		btn_toggle_gaze.pressed = show_gaze_cursor
		btn_toggle_gaze.connect("toggled", self, "_on_BtnToggleGaze_toggled")

	_setup_dock_status_buttons()
	_setup_uninstall_apps_button()
	_setup_firefox_install_button()
	_setup_wifi_dock_timer()
	_apply_saved_timezone()
	_refresh_vol_dock_btn()
	_setup_update_checker()

	if not OTheme.is_dark():
		shell_theme.apply()
	if not controller_configured:
		show_controller_popup()

func _setup_update_checker():
	var checker = load("res://scripts/UpdateChecker.gd").new()
	checker.name = "UpdateChecker"
	add_child(checker)

# Wifi bar characters: level 0-4 mapped to Unicode block segments
# Uses a 4-bar style: dim bars for empty, bright for filled
const WIFI_BARS = ["▂___", "▂▄__", "▂▄▆_", "▂▄▆█"]

func _setup_wifi_dock_timer():
	_update_wifi_dock_label()
	_refresh_battery_dock_btn()
	var timer = Timer.new()
	timer.wait_time = 10.0
	timer.autostart = true
	timer.connect("timeout", self, "_on_dock_status_timer")
	add_child(timer)

func _on_dock_status_timer():
	_update_wifi_dock_label()
	_refresh_battery_dock_btn()

func _update_wifi_dock_label():
	if not wifi_btn:
		return
	if not Engine.has_singleton("AppManagerPlugin"):
		wifi_btn.icon = tex_wifi
		wifi_btn.text = "WiFi"
		return
	var status = Engine.get_singleton("AppManagerPlugin").call("getWifiStatus")
	if status == "disabled" or status == "disconnected" or status == "unknown":
		wifi_btn.icon = tex_wifi_off
		if status == "disabled":
			wifi_btn.text = "Off"
		else:
			wifi_btn.text = "--"
		return
	if status.begins_with("connected:"):
		var parts = status.split(":")
		var ssid = parts[1] if parts.size() >= 2 else ""
		if ssid.length() > 8:
			ssid = ssid.substr(0, 7) + "…"
		wifi_btn.icon = tex_wifi
		wifi_btn.text = ssid if ssid != "" else "WiFi"
		return
	wifi_btn.icon = tex_wifi
	wifi_btn.text = "WiFi"

func _setup_system_settings_buttons():
	var grid = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/SysSettingsGrid")
	if not grid:
		return
	var mappings = [
		["BtnWifi",       "_on_BtnWifi_pressed"],
		["BtnDateTime",   "_on_BtnDateTime_pressed"],
		["BtnBluetooth",  "_on_BtnBluetooth_pressed"],
		["BtnDisplay",    "_on_BtnDisplay_pressed"],
		["BtnStorage",    "_on_BtnStorage_pressed"],
		["BtnDeviceInfo", "_on_BtnDeviceInfo_pressed"],
	]
	for pair in mappings:
		var btn = grid.get_node_or_null(pair[0])
		if btn:
			btn.connect("pressed", self, pair[1])
	# Show current WiFi status
	_refresh_wifi_status()

func _refresh_wifi_status():
	if not wifi_status_label:
		return
	if not Engine.has_singleton("AppManagerPlugin"):
		wifi_status_label.visible = false
		return
	var plugin = Engine.get_singleton("AppManagerPlugin")
	var status = plugin.call("getWifiStatus")
	wifi_status_label.visible = true
	if status.begins_with("connected:"):
		var parts = status.split(":")
		var ssid = parts[1] if parts.size() >= 2 else ""
		var level = int(parts[2]) if parts.size() >= 3 else 0
		var bars = WIFI_BARS[clamp(level, 0, 3)]
		wifi_status_label.text = "WiFi: " + bars + "  " + ssid
	elif status == "disconnected":
		wifi_status_label.text = "WiFi: Not connected"
	elif status == "disabled":
		wifi_status_label.text = "WiFi: Disabled"
	else:
		wifi_status_label.text = ""
	# Also keep dock label in sync
	_update_wifi_dock_label()

func _setup_dock_status_buttons():
	if title_label:
		title_label.add_color_override("font_color", Color(0.55, 0.9, 1.0, 1))
	if time_btn:
		time_btn.connect("pressed", self, "_on_TimeBtn_pressed")
	if wifi_btn:
		wifi_btn.connect("pressed", self, "_on_WifiBtn_pressed")
	if vol_btn:
		vol_btn.connect("pressed", self, "_on_VolBtn_pressed")
	if battery_btn:
		battery_btn.connect("pressed", self, "_on_BatteryBtn_pressed")

func _apply_saved_timezone():
	var config = ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return
	var tz = str(config.get_value("system", "timezone", ""))
	if tz == "":
		return
	if Engine.has_singleton("AppManagerPlugin"):
		Engine.get_singleton("AppManagerPlugin").call("setTimezone", tz)

func _on_TimeBtn_pressed():
	_on_Tab_pressed("quick")

func _on_WifiBtn_pressed():
	_on_Tab_pressed("quick")

func _on_VolBtn_pressed():
	_on_Tab_pressed("quick")

func _on_BatteryBtn_pressed():
	_on_Tab_pressed("quick")

func _setup_uninstall_apps_button():
	if not btn_uninstall_apps:
		return
	btn_uninstall_apps.connect("pressed", self, "_on_BtnUninstallApps_pressed")

func _on_BtnUninstallApps_pressed():
	if uninstall_modal and uninstall_modal.has_method("show_panel"):
		uninstall_modal.show_panel()

func _setup_firefox_install_button():
	if not btn_install_firefox:
		return
	btn_install_firefox.connect("pressed", self, "_on_BtnInstallFirefox_pressed")
	# Check if already installed and update button label
	if Engine.has_singleton("AppManagerPlugin"):
		var plugin = Engine.get_singleton("AppManagerPlugin")
		if plugin.call("isFirefoxRealityInstalled"):
			btn_install_firefox.text = "Firefox Reality - Already Installed"
			btn_install_firefox.disabled = true
		else:
			btn_install_firefox.text = "Install Firefox Reality"
			btn_install_firefox.disabled = false
		# Connect download signals
		plugin.connect("apk_download_progress", self, "_on_firefox_download_progress")
		plugin.connect("apk_download_complete", self, "_on_firefox_download_complete")
		plugin.connect("apk_download_error", self, "_on_firefox_download_error")

func show_controller_popup():
	controller_popup.visible = true
	# Block interactions on the bottom dock viewport
	dock_viewport.get_node("Control").mouse_filter = Control.MOUSE_FILTER_IGNORE
	print("Controller pairing popup shown. Bottom dock disabled.")

func _on_language_changed(locale):
	update_ui_translations()

func update_ui_translations():
	_style_dock()
	# Brand logo + "Go-dot" stay fixed (not language-dependent)
	# Dock tabs are icon-only tiles; keep names as tooltips instead of text
	btn_apps.hint_tooltip = Language.translate("TAB_APPS")
	btn_settings.hint_tooltip = Language.translate("TAB_SETTINGS")
	if btn_file_explorer:
		btn_file_explorer.hint_tooltip = Language.translate("TAB_FILES")
	if btn_gallery:
		btn_gallery.hint_tooltip = "Camera"
	if btn_browser:
		btn_browser.hint_tooltip = "Browser"
	
	var lang_label = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/LangLabel")
	if lang_label:
		lang_label.text = Language.translate("SETTING_LANG")
		
	var btn_ctrl = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnConfigController")
	if btn_ctrl:
		btn_ctrl.text = Language.translate("SETTING_CONFIG_CTRL")
		
	var btn_sys = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnSystemSettings")
	if btn_sys:
		btn_sys.text = Language.translate("SETTING_SYS_SETTINGS")

	if btn_uninstall_apps:
		btn_uninstall_apps.text = Language.translate("SETTING_UNINSTALL_APPS")
		
	var btn_toggle_gaze = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BtnToggleGaze")
	if btn_toggle_gaze:
		btn_toggle_gaze.text = Language.translate("SETTING_SHOW_GAZE")

	var pop_title = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/Title")
	var pop_desc = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/Desc")
	var pop_btn_config = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/HBox/Configurar")
	var pop_btn_close = get_node_or_null("ContentViewport/Control/Panel/ControllerPopup/VBox/HBox/Cerrar")
	
	if pop_title:
		pop_title.text = Language.translate("POPUP_TITLE")
	if pop_desc:
		pop_desc.text = Language.translate("POPUP_DESC")
	if pop_btn_config:
		pop_btn_config.text = Language.translate("BTN_CONFIG")
	if pop_btn_close:
		pop_btn_close.text = Language.translate("BTN_CLOSE")
	
	if pairing_text and not pairing_triggered:
		pairing_text.text = Language.translate("PAIRING_TEXT")
		
	var bg_label = get_node_or_null("ContentViewport/Control/Panel/Settings/VBox/BgLabel")
	if bg_label:
		bg_label.text = Language.translate("SETTING_BG")

func populate_background_dropdown():
	if not bg_dropdown_list:
		return
	background_styles.clear()
	
	# Clear existing buttons
	for child in bg_dropdown_list.get_children():
		child.queue_free()
	
	# Stage YZ.6b: the plain 2D backgrounds are no longer offered (the dome stays only as the fallback when an environment can't load)
	var dir = Directory.new()
	if false and dir.open("res://res") == OK:
		var files = []
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			# Exported builds list imported images as "<name>.jpg.import"
			var scan_name = file_name
			if scan_name.ends_with(".import"):
				scan_name = scan_name.substr(0, scan_name.length() - 7)
			if not dir.current_is_dir() and scan_name.ends_with(".jpg") and scan_name.begins_with("background_"):
				var style_name = scan_name.get_basename().replace("background_", "")
				if style_name != "" and not style_name in background_styles and not style_name in files:
					files.append(style_name)
			file_name = dir.get_next()
		files.sort()
		for style_name in files:
			_add_background_dropdown_item(style_name)
	_scan_env_paths()
	var env_names = env_paths.keys()
	env_names.sort()
	for env_name in env_names:
		if envm.is_builtin(envm.id_from_style(env_name)):
			_add_background_dropdown_item(env_name)

func _style_label(style_name: String) -> String:
	if style_name.begins_with("env_"):
		return "3D: " + envm.display_name(style_name)
	return style_name.capitalize()

# Real 3D environments: drop .glb / .gltf / .scn / .tscn / .obj files into res://environments
var env_paths = {}

func _scan_env_paths():
	envm.scan()
	env_paths = envm.legacy_paths()

func _clear_env_model():
	envm.clear_model()


func _show_env_model(style_name: String) -> bool:
	return envm.show_model_async(style_name)

func _add_background_dropdown_item(style_name: String):
	background_styles.append(style_name)
	var btn = Button.new()
	btn.text = _style_label(style_name)
	btn.rect_min_size = Vector2(0, 36)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.connect("pressed", self, "_on_BgDropdownItem_pressed", [style_name])
	bg_dropdown_list.add_child(btn)

func _on_BgDropdownButton_pressed():
	if bg_dropdown_panel:
		bg_dropdown_panel.visible = not bg_dropdown_panel.visible

func _on_BgDropdownItem_pressed(style_name: String):
	set_background_style(style_name)
	if bg_dropdown_panel:
		bg_dropdown_panel.visible = false

# the launcher's page groups: tapping the dock's Settings icon while the launcher is minimised must bring back the
# Settings page you were on, not the Settings home
func _tab_section(t: String) -> String:
	return "settings" if t in ["settings", "settings_page"] else t

func restore_launcher():
	if windows:
		windows.keep_all_once = true      # bringing a window back from the tray does not replace another one
	_on_Tab_pressed(_launcher_page)

# Close (not minimise): drop what the launcher was showing so a reopen starts clean at the Library
func release_launcher():
	if _launcher_page == "notifs" and notifications != null:
		notifications.mark_all_read()
	_launcher_page = "apps"
	if settings_pages:
		settings_pages.release()
	if app_manager and app_manager.has_method("release_library"):
		app_manager.release_library()

func _on_Tab_pressed(tab_name: String):
	if windows and OS.get_ticks_msec() < windows.suppress_tab_until:
		return          # the release that ends a dock drag is not a click
	if windows and windows.is_minimized("launcher") and not (tab_name in ["files", "gallery", "browser", "store", "events", "none"]):
		if _tab_section(tab_name) == _tab_section(_launcher_page):
			tab_name = _launcher_page
	if pointer_hub:
		pointer_hub.cancel_capture("tab")
	var prev_tab = current_tab
	if prev_tab == "notifs" and tab_name != "notifs" and notifications != null:
		notifications.mark_all_read()      # leaving the list = seen
	current_tab = tab_name
	_tab_sound(prev_tab, tab_name)
	var is_app_tab = tab_name in ["files", "gallery", "browser", "store", "events"]
	var closed = (tab_name == "none")
	# Windows stay open until you close or minimise them (up to 3: launcher, Files, Gallery).
	# With "Keep windows open" off, opening Files or Gallery replaces the launcher like before.
	var multi = Experimental.is_on("keep_windows")
	if not is_app_tab and not closed:
		_launcher_page = tab_name
	var page_tab = tab_name
	if multi and (is_app_tab or closed):
		page_tab = _launcher_page
	app_manager.visible = (page_tab == "apps")
	settings_tab.visible = false
	if settings_grid:
		settings_grid.visible = (page_tab == "settings")
		if page_tab == "settings":
			settings_grid.refresh()
	if settings_pages:
		settings_pages.visible = (page_tab == "settings_page" or page_tab == "notifs")
		if page_tab == "notifs":
			settings_pages.show_page("notiflist")
	if quick_settings:
		quick_settings.visible = (page_tab == "quick")
		if page_tab == "quick":
			quick_settings.refresh()
	_set_dock_active(tab_name)
	_update_chrome(page_tab)
	if windows:
		var o = windows.open
		if multi and not closed and not windows.keep_all_once:
			windows.ReplaceS.prepare(windows, tab_name if is_app_tab else "launcher")   # opening replaces a window, it never adds one
		windows.keep_all_once = false
		if multi:
			if closed:
				o["launcher"] = false
			elif is_app_tab:
				o[tab_name] = true
			else:
				o["launcher"] = true
			windows.focus_id = "launcher" if (not is_app_tab) else tab_name
			if closed:
				windows.focus_id = "launcher"
		else:
			o["launcher"] = not (is_app_tab or closed)
			o["files"] = (tab_name == "files")
			o["gallery"] = (tab_name == "gallery")
			o["browser"] = (tab_name == "browser")
			o["store"] = (tab_name == "store")
			o["events"] = (tab_name == "events")
			windows.focus_id = tab_name if is_app_tab else "launcher"
		if gallery_instance and not o["gallery"] and gallery_instance.visible and not multi:
			gallery_instance.on_hide()
		windows.apply_visibility()
	else:
		if content_panel:
			content_panel.visible = not closed
	if tab_name == "settings_launcher":
		_refresh_wifi_status()
	_refresh_vol_dock_btn()
	print("Switched to tab: ", tab_name)

func _set_panel_collision_enabled(mesh_or_root, enabled: bool):
	if mesh_or_root == null:
		return
	var shape = mesh_or_root.get_node_or_null("StaticBody/CollisionShape")
	if shape == null and mesh_or_root.has_node("PanelMesh/StaticBody/CollisionShape"):
		shape = mesh_or_root.get_node("PanelMesh/StaticBody/CollisionShape")
	if shape:
		shape.disabled = not enabled

func _on_BtnEnglish_pressed():
	print("[DEBUG] English button pressed")
	Language.set_locale("en")

func _on_BtnSpanish_pressed():
	print("[DEBUG] Spanish button pressed")
	Language.set_locale("es")
	
func _on_BtnEnglish_hovered(hovered):
	print("[DEBUG] English button hovered: ", hovered)

func _on_BtnSpanish_hovered(hovered):
	print("[DEBUG] Spanish button hovered: ", hovered)
	
func _on_BtnConfigureController_pressed():
	show_controller_popup()

func _on_BtnSystemSettings_pressed():
	_launch_system_setting("launchSystemSettings")

func _on_BtnWifi_pressed():
	_launch_system_setting("launchWifiSettings")
	# Refresh status label after a short delay so the user sees updated info when they return
	yield(get_tree().create_timer(3.0), "timeout")
	_refresh_wifi_status()

func _on_BtnDateTime_pressed():
	_launch_system_setting("launchDateTimeSettings")

func _on_BtnBluetooth_pressed():
	_launch_system_setting("launchBluetoothSettings")

func _on_BtnDisplay_pressed():
	_launch_system_setting("launchDisplaySettings")

func _on_BtnStorage_pressed():
	_launch_system_setting("launchStorageSettings")

func _on_BtnDeviceInfo_pressed():
	_launch_system_setting("launchDeviceInfoSettings")

func _launch_system_setting(method_name):
	print("[Settings] Launching: ", method_name)
	# Show a temporary hint so the user knows how to come back
	if wifi_status_label:
		wifi_status_label.text = "Tip: Open context menu (Vol Up) → LAUNCHER to return"
		wifi_status_label.visible = true
	if Engine.has_singleton("AppManagerPlugin"):
		# Small delay so the hint is readable before the screen switches
		yield(get_tree().create_timer(1.2), "timeout")
		Engine.get_singleton("AppManagerPlugin").call(method_name)
	else:
		print("[Settings] AppManagerPlugin not available (PC mode) — would call: ", method_name)

func _on_PopupConfigure_pressed():
	_trigger_controller_pairing()

func _on_PopupClose_pressed():
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("system", "controller_configured", true)
	config.save("user://settings.cfg")
	
	controller_popup.visible = false
	dock_viewport.get_node("Control").mouse_filter = Control.MOUSE_FILTER_STOP
	print("Controller configuration popup closed. Bottom dock enabled.")

func set_background_style(style_name: String):
	style_name = EnvManagerS.legacy_style(style_name)
	current_background = style_name
	# Save background style preference
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("system", "background_style", style_name)
	config.set_value("system", "use_360_background", style_name != "matrix")
	config.save("user://settings.cfg")
	
	var floor_node = get_node_or_null("FloorPlatform")
	if floor_node:
		floor_node.visible = (style_name == "matrix")
	_clear_env_model()
	world_env.environment.background_energy = 1.0
	# Apply background mode and wireframe visibility
	if style_name.begins_with("env_"):
		world_env.environment.background_mode = Environment.BG_COLOR
		world_env.environment.background_color = Color(0.03, 0.03, 0.04, 1)
		world_env.environment.background_sky_orientation = Basis()
		matrix_bg.visible = false
		if not _show_env_model(style_name):
			# YZ.7: a map that can't load falls back to Desert Trance (the dome panorama only if even that fails)
			if style_name != "env_desert-trance":
				push_error("3D environment not found/loadable: " + style_name + " - falling back to Desert Trance")
				set_background_style("env_desert-trance")
			else:
				push_error("3D environment not found/loadable: " + style_name + " - falling back to dome")
				set_background_style("dome")
			return
	elif style_name == "matrix":
		world_env.environment.background_mode = Environment.BG_COLOR
		world_env.environment.background_color = Color(0.2, 0.4, 0.8, 1)
		world_env.environment.background_sky_orientation = Basis()
		matrix_bg.visible = true
	else:
		world_env.environment.background_mode = Environment.BG_SKY
		matrix_bg.visible = false
		var tex_path = "res://res/background_" + style_name + ".jpg"
		var tex = load(tex_path)
		if tex:
			# The scene ships with background_mode=Sky but no Sky resource: create it
			var sky = world_env.environment.background_sky
			if sky == null:
				sky = PanoramaSky.new()
				sky.radiance_size = Sky.RADIANCE_SIZE_32
				world_env.environment.background_sky = sky
			sky.panorama = tex
			# Flip panorama horizontally so the scene faces the camera correctly
			world_env.environment.background_sky_orientation = Basis(Vector3(0, 1, 0), PI)
		else:
			push_error("Failed to load background texture: " + tex_path)
		
	# Keep dropdown button text in sync with current style
	if bg_dropdown_button:
		var selected_index = background_styles.find(style_name)
		if selected_index >= 0:
			bg_dropdown_button.text = _style_label(background_styles[selected_index])
		
	print("Background mode updated: ", style_name)

var perform_runtime_config = false

func _ui_aa() -> int:
	return Viewport.MSAA_2X if (Experimental.is_on("ui_msaa") and not Experimental.is_on("perf_mode")) else Viewport.MSAA_DISABLED

# the old key-logging console panel (behind the user) rendered and polled every frame; now off unless asked for
func _apply_debug_console():
	var on = Experimental.is_on("debug_console")
	var dv = get_node_or_null("DebugViewport")
	if dv:
		dv.render_target_update_mode = Viewport.UPDATE_ALWAYS if on else Viewport.UPDATE_DISABLED
		var dc = dv.get_node_or_null("DebugConsole")
		if dc:
			dc.set_process(on)
	var dm = get_node_or_null("DebugPanelMesh")
	if dm:
		dm.visible = on

func _apply_viewport_quality():
	# Sharper UI panels in VR: higher RT resolution + MSAA + filtered sampling
	var ui_viewports = [content_viewport, dock_viewport]
	var debug_vp = get_node_or_null("DebugViewport")
	if debug_vp:
		ui_viewports.append(debug_vp)
	for vp in ui_viewports:
		if vp == null or not is_instance_valid(vp):
			continue
		vp.msaa = _ui_aa()
		vp.hdr = false
		var tex = vp.get_texture()
		if tex:
			tex.flags = Texture.FLAG_FILTER

	# Panel mesh materials: ensure albedo sampling is filtered
	for mesh_path in ["ContentPanelMesh", "DockPanelMesh", "DebugPanelMesh"]:
		var mi = get_node_or_null(mesh_path)
		if mi == null:
			continue
		var mat = mi.get_surface_material(0)
		if mat == null:
			mat = mi.material_override
		if mat and mat is SpatialMaterial and mat.albedo_texture:
			mat.albedo_texture.flags = Texture.FLAG_FILTER

	_apply_debug_console()
	print("[VR] Viewport quality applied (MSAA ", _ui_aa(), ", filtered UI textures).")

# re-applies every Experimental Lab setting that needs more than reading it when used
# UI style (v47 / v49) changed: restyle everything that is built once
func apply_ui_style():
	shell_theme.apply()
	if windows:
		windows.apply_all()
	if app_manager and app_manager.has_method("apply_ui_style"):
		app_manager.apply_ui_style()
	if dock:
		dock._rebuild_pins()
		dock._resize_dock()

func apply_lab(dock_preset: bool = true):
	if windows:
		windows.apply_transparency()
		if dock_preset:
			windows.set_dock_height(int(Experimental.get_val("dock_height")))
		windows.apply_all()
	var aa = _ui_aa()
	_apply_debug_console()
	for vp in [content_viewport, dock_viewport]:
		if vp and is_instance_valid(vp):
			vp.msaa = aa
	if gallery_instance and gallery_instance.get("vp"):
		gallery_instance.vp.msaa = aa
	if app_manager and app_manager.has_method("_relayout_if_needed"):
		app_manager._layout_ready = true
		app_manager._compute_grid_metrics()
		app_manager._rebuild_ui()
	if dock:
		dock._update_dock_clock(OS.get_time())

func _process(delta):
	var t = OS.get_time()
	if time_btn:
		_update_dock_clock(t)
	if Engine.get_frames_drawn() % 120 == 0:
		_refresh_vol_dock_btn()
		_refresh_battery_dock_btn()
	
	if is_vr_active and not perform_runtime_config:
		perform_runtime_config = true
		if ovr_performance:
			# Higher clocks sustain 1.25x supersampling; FFR off (makes UI edges jagged)
			ovr_performance.set_clock_levels(2, 2)
			ovr_performance.set_extra_latency_mode(1) # VRAPI_EXTRA_LATENCY_MODE_ON
			ovr_performance.set_foveation_level(0) # 0 == off; FFR worsens text/line edges
			print("[VR] OVRMobile performance settings applied (ss=1.25, ffr=off).")
		else:
			print("[VR] VR interface active.")
	
	# Manual gyroscope head tracking fallback for when VrApi/MobileVRInterface fail on Oculus Go launcher
	if use_manual_gyro and arvr_origin:
		var gyro = Input.get_gyroscope()
		if gyro.length() > 0.001:
			# Use quaternion integration to avoid gimbal lock.
			# Gyro returns angular velocity in rad/s; integrate over delta.
			var angle = gyro.length() * delta
			var axis = gyro.normalized()
			var q = Quat(axis, angle)
			arvr_origin.transform.basis = arvr_origin.transform.basis * Basis(q)
			
			# Optional: use accelerometer to stabilize pitch/roll drift slowly
			var accel = Input.get_accelerometer()
			if accel.length() > 0.1:
				var target_pitch = atan2(accel.y, sqrt(accel.x * accel.x + accel.z * accel.z))
				var target_roll = atan2(-accel.x, accel.z)
				# Soft nudge toward gravity orientation to prevent drift
				gyro_drift_compensation.x = lerp(gyro_drift_compensation.x, target_pitch, delta * 0.5)
				gyro_drift_compensation.z = lerp(gyro_drift_compensation.z, target_roll, delta * 0.5)
				var current_rot = arvr_origin.rotation
				current_rot.x = lerp(current_rot.x, gyro_drift_compensation.x, delta * 0.5)
				current_rot.z = lerp(current_rot.z, gyro_drift_compensation.z, delta * 0.5)
				arvr_origin.rotation = current_rot
	
	# Auto-hide controller setup popup once the joystick is detected as active
	if controller_popup and controller_popup.visible:
		var ctrl = arvr_origin.get_node_or_null("ARVRController") if arvr_origin else null
		if ctrl and is_instance_valid(ctrl) and ctrl.get_is_active():
			print("[VR] Controller detected — closing setup popup")
			_on_PopupClose_pressed()

	# Controller pairing gaze dwell logic
	if controller_popup and controller_popup.visible and pairing_zone and not pairing_triggered:
		if pairing_hovered:
			pairing_dwell_time += delta
			var progress = pairing_dwell_time / pairing_dwell_target
			pairing_zone.color = Color(0.6, 0.1, 0.22, 1) if progress < 1.0 else Color(0.2, 0.6, 0.2, 1)
			if progress >= 1.0:
				_trigger_controller_pairing()
		else:
			if pairing_dwell_time > 0:
				pairing_dwell_time = 0.0
				pairing_zone.color = Color(0.15, 0.15, 0.15, 1)
	elif pairing_zone and not (controller_popup and controller_popup.visible):
		pairing_dwell_time = 0.0
		pairing_triggered = false
		pairing_hovered = false
		pairing_zone.color = Color(0.15, 0.15, 0.15, 1)
	
	# Revert pairing help text after timeout
	if pairing_triggered and pairing_help_timer > 0:
		pairing_help_timer -= delta
		if pairing_help_timer <= 0 and pairing_text:
			pairing_text.text = Language.translate("PAIRING_TEXT")
			pairing_triggered = false
			pairing_dwell_time = 0.0
			pairing_hovered = false
			if pairing_zone:
				pairing_zone.color = Color(0.15, 0.15, 0.15, 1)

func _on_pairing_zone_entered():
	pairing_hovered = true
	pairing_dwell_time = 0.0

func _on_pairing_zone_exited():
	pairing_hovered = false
	pairing_dwell_time = 0.0
	if pairing_zone and not pairing_triggered:
		pairing_zone.color = Color(0.15, 0.15, 0.15, 1)

func _trigger_controller_pairing():
	pairing_triggered = true
	pairing_help_timer = 60.0
	if pairing_text:
		pairing_text.text = Language.translate("PAIRING_TRIGGERED")
	if pairing_zone:
		pairing_zone.color = Color(0.2, 0.6, 0.2, 1)
	print("Triggering controller pairing via CompanionService")
	if app_manager and app_manager.app_plugin:
		app_manager.app_plugin.launchControllerPairing()
	elif OS.get_name() == "Android":
		var args = ["startservice", "-a", "companion.CONTROLLER_SCAN_AND_PAIR", "-n", "com.oculus.companion.server/.CompanionService"]
		var exec_err = OS.execute("am", args, false)
		if exec_err != OK:
			push_error("Failed to launch controller pairing: " + str(exec_err))
	else:
		print("[SIM] am startservice -a companion.CONTROLLER_SCAN_AND_PAIR -n com.oculus.companion.server/.CompanionService")

# Stage Z.1: the Back button opens / closes the dock instead of closing the launcher (switch: Settings > Experimental)
func _on_back_learned(i):
	notify("system", "Back button learned", "The Back button is button %d. Pressing it now opens / closes the dock." % int(i), "")

func _back_pressed_key():
	if windows and Experimental.is_on("back_dock"):
		windows.toggle_dock()
	else:
		get_tree().quit()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and OS.get_name() == "Android":
		if pointer_hub:
			pointer_hub.log_event("KEY", "scancode %d" % event.scancode)      # shows in input_log.txt which keys the headset sends
		if event.scancode == KEY_BACK:
			_back_pressed_key()
	if not is_vr_active:
		if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			# Emulate head rotation by rotating FallbackCamera in place at Y = 1.5
			camera_rot_y -= event.relative.x * mouse_sensitivity
			camera_rot_x = clamp(camera_rot_x - event.relative.y * mouse_sensitivity, -80, 80)
			if fallback_camera:
				fallback_camera.rotation_degrees = Vector3(camera_rot_x, camera_rot_y, 0)
			print("[DEBUG] Head rotation (emulated): pitch=", camera_rot_x, " yaw=", camera_rot_y)
			
		if event is InputEventMouseButton and event.button_index == BUTTON_LEFT and event.pressed:
			# In debug mode, left-click triggers the gaze pointer click on whatever the camera is looking at
			# (only if mouse is NOT simulating the joystick)
			if not debug_mouse_as_joystick:
				if gaze_raycast:
					gaze_raycast.trigger_click()
					print("[DEBUG] Gaze click triggered via left mouse button")
			else:
				print("[DEBUG] Controller click handled by joystick mouse emulation")
			
		if event is InputEventMouseButton and event.button_index == BUTTON_RIGHT and event.pressed:
			# Right-click toggles the menu on PC
			_on_volume_down_menu()
			print("[DEBUG] Menu toggled via right mouse button")
			
		if event is InputEventMouseButton and (event.button_index == BUTTON_WHEEL_UP or event.button_index == BUTTON_WHEEL_DOWN) and event.pressed:
			# Mouse wheel scrolling on PC
			var scroll_target = null
			if debug_mouse_as_joystick:
				var controller = arvr_origin.get_node_or_null("ARVRController")
				if controller and is_instance_valid(controller):
					scroll_target = controller.last_collider
			else:
				if gaze_raycast:
					scroll_target = gaze_raycast.last_collider
					
			if scroll_target and is_instance_valid(scroll_target) and scroll_target.has_method("handle_scroll"):
				var scroll_dir = 1.0 if event.button_index == BUTTON_WHEEL_UP else -1.0
				scroll_target.handle_scroll(Vector2(0, scroll_dir))
			
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_focus_next") or (event is InputEventMouseButton and event.button_index == BUTTON_MIDDLE and event.pressed):
			if Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				print("[DEBUG] Mouse captured for head emulation")
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
				print("[DEBUG] Mouse released")

func _on_volume_up_click():
	# Volume-Down short press → select under gaze / controller trigger
	print("[VolumeKey] Click action")
	var controller = arvr_origin.get_node_or_null("ARVRController")
	var controller_active = false
	if controller and is_instance_valid(controller):
		controller_active = controller.get_is_active() or (OS.get_name() != "Android" and debug_mouse_as_joystick)

	if controller_active:
		if controller.has_method("trigger_click"):
			controller.trigger_click()
	elif gaze_raycast:
		gaze_raycast.trigger_click()

func _on_volume_down_menu():
	# Volume-Up short press → recenter HMD (no floating menu)
	print("[VolumeKey] Recenter action")
	if controller_popup and controller_popup.visible:
		return
	ARVRServer.center_on_hmd(ARVRServer.RESET_BUT_KEEP_TILT, true)
	recenter_emulated_camera()

func _on_gaze_dwell_completed(collider, collision_point):
	# Click already executed in GazePointer; keep a log breadcrumb only.
	print("[GAZE] Dwell click on ", collider)

func _on_BtnToggleGaze_toggled(button_pressed):
	var config = ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("system", "show_gaze_cursor", button_pressed)
	config.save("user://settings.cfg")
	
	if gaze_raycast:
		gaze_raycast.show_gaze_cursor = button_pressed
	print("Gaze cursor visibility updated: ", button_pressed)

func _refresh_vol_dock_btn():
	if not vol_btn:
		return
	var cur = 0
	var mx = 15
	var muted = false
	if Engine.has_singleton("VolumeKeyPlugin"):
		var vol = Engine.get_singleton("VolumeKeyPlugin")
		cur = int(vol.call("getMusicVolume"))
		mx = max(1, int(vol.call("getMusicVolumeMax")))
		muted = bool(vol.call("isMusicMuted"))
	if muted or cur <= 0:
		vol_btn.icon = tex_vol_mute
		vol_btn.text = "Mute"
	else:
		var pct = int(round(100.0 * float(cur) / float(mx)))
		vol_btn.icon = tex_vol
		vol_btn.text = str(pct) + "%"

var battery_override = ""   # rig only: pretend getBatteryStatus returned this ("85:0")

func _battery_status() -> String:
	if battery_override != "":
		return battery_override
	if not Engine.has_singleton("AppManagerPlugin"):
		return ""
	return str(Engine.get_singleton("AppManagerPlugin").call("getBatteryStatus"))

func _refresh_battery_dock_btn():
	if not battery_btn:
		return
	if battery_override == "" and not Engine.has_singleton("AppManagerPlugin"):
		battery_btn.icon = tex_bat
		battery_btn.text = "--%" if Experimental.is_on("battery_percent") else ""
		return
	var status = _battery_status()
	if status == "unknown" or status == "":
		battery_btn.icon = tex_bat
		battery_btn.text = "--%" if Experimental.is_on("battery_percent") else ""
		return
	var parts = status.split(":")
	var pct = int(parts[0]) if parts.size() >= 1 else 0
	var charging = parts.size() >= 2 and parts[1] == "1"
	pct = clamp(pct, 0, 100)
	if charging:
		battery_btn.icon = tex_bat_charge
	elif pct <= 15:
		battery_btn.icon = tex_bat_crit
	elif pct <= 35:
		battery_btn.icon = tex_bat_low
	else:
		battery_btn.icon = tex_bat
	battery_btn.text = (str(pct) + "%") if Experimental.is_on("battery_percent") else ""

func _ensure_camera_active():
	if not camera or not is_instance_valid(camera):
		return
	
	# If in manual gyro mode (editor/PC fallback), ARVRCamera may not render properly.
	# Use the existing FallbackCamera to guarantee the viewport renders.
	if use_manual_gyro and not is_vr_active:
		if fallback_camera and is_instance_valid(fallback_camera):
			fallback_camera.transform = camera.transform
			fallback_camera.make_current()
			print("[VR] FallbackCamera set to current for non-VR mode")
	else:
		camera.make_current()
		print("[VR] ARVRCamera set to current for VR mode")

func _on_BtnInstallFirefox_pressed():
	if not Engine.has_singleton("AppManagerPlugin"):
		print("[Firefox] AppManagerPlugin not available (not on device)")
		return
	var plugin = Engine.get_singleton("AppManagerPlugin")
	if plugin.call("isFirefoxRealityInstalled"):
		print("[Firefox] Already installed, nothing to do")
		return
	# Show progress UI
	if firefox_status_label:
		firefox_status_label.text = "Downloading Firefox Reality..."
		firefox_status_label.visible = true
	if firefox_progress_bar:
		firefox_progress_bar.value = 0
		firefox_progress_bar.visible = true
	if btn_install_firefox:
		btn_install_firefox.disabled = true
		btn_install_firefox.text = "Downloading..."
	# Firefox Reality 12.2 – oculusvr build (no entitlement check, works on SW-unlocked Go)
	var url = "https://github.com/MozillaReality/FirefoxReality/releases/download/v12.2/FirefoxReality-12.2-143501448-oculusvr-arm64-release-signed.apk"
	plugin.call("downloadAndInstallApk", url)

func _on_firefox_download_progress(percent):
	if firefox_progress_bar:
		firefox_progress_bar.value = percent
	if firefox_status_label:
		firefox_status_label.text = "Downloading... " + str(percent) + "%"

func _on_firefox_download_complete(_path):
	if firefox_status_label:
		firefox_status_label.text = "Download complete. Follow the install prompt."
	if firefox_progress_bar:
		firefox_progress_bar.visible = false
	if btn_install_firefox:
		btn_install_firefox.text = "Firefox Reality - Install prompted"

func _on_firefox_download_error(error_msg):
	if firefox_status_label:
		firefox_status_label.text = "Error: " + error_msg
	if firefox_progress_bar:
		firefox_progress_bar.visible = false
	if btn_install_firefox:
		btn_install_firefox.disabled = false
		btn_install_firefox.text = "Install Firefox Reality (Retry)"

func _disable_vrshell():
	if OS.get_name() == "Android":
		# Attempt to disable Oculus VrShell so our app can render full-screen
		# This mirrors what QuestAppLauncher does via root commands
		var output = []
		var exit_code = OS.execute("su", ["-c", "pm disable com.oculus.vrshell"], true, output)
		print("[VR] VrShell disable exit_code: ", exit_code, " output: ", output)

func _notification(what):
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST:
		if pointer_hub:
			pointer_hub.log_event("BACK", "go-back request from Android")
		_back_pressed_key()
	elif what == MainLoop.NOTIFICATION_WM_QUIT_REQUEST:
		# Re-enable VrShell before exiting so the system returns to normal
		if OS.get_name() == "Android":
			var output = []
			OS.execute("su", ["-c", "pm enable com.oculus.vrshell"], true, output)
		get_tree().quit()
	elif what == NOTIFICATION_APP_RESUMED:
		print("[VR] APP_RESUMED — recovering UI after Oculus/Home or other app")
		perform_runtime_config = false # Redo runtime configuration on wake
		call_deferred("_recover_after_resume")
		call_deferred("_check_session_menu")
		if app_manager:
			app_manager.call_deferred("refresh_usage")


# Stage YZ.5: when a trigger (Menu Lab) brought OldUI-Go forward over another app, a request is waiting; show the session card for that app
# Stage YZ.6c: every step is written to the Menu Lab log ("YOU" lines starting with "card:"), and the check also runs on a timer,
# because on the headset the resume notification alone did not open the card.
const SysAppsM = preload("res://scripts/SystemApps.gd")
var _card_busy = false

# rig only: runs the card flow with a stand-in API
func debug_card_flow(path: String = "res://tools/perf/fake_card_api.gd"):
	_check_session_menu(load(path).new())

# The app the card manages. The service says which app was in front before OldUI-Go; if that is empty, OldUI-Go itself,
# or a system package (Meta's own menu), fall back to the app that was opened most recently (from OldUI-Go or by Android's usage list).
func _card_target(pk: String, api) -> String:
	var own = "aaa.oculusgodotlauncher.app"
	var bad = (pk == "" or pk == own or pk.begins_with("com.oculus.") or pk.begins_with("android") or pk.begins_with("com.android."))
	if not bad and app_manager:
		for a in app_manager.apps_data:
			if str(a.get("package", "")) == pk and str(a.get("role", "")) == SysAppsM.ROLE_SYSTEM:
				bad = true
	if not bad:
		return pk
	if app_manager:
		var rec = app_manager.get_recent_apps(1)
		if rec.size() > 0:
			var np = str(rec[0].get("package", ""))
			api.note("card: the service said '" + pk + "', which is not an app to manage; using the most recent app instead: " + np)
			return np
	api.note("card: the service said '" + pk + "' and no recent app is known")
	return pk if pk != own else ""

func _session_poll():
	if OS.get_name() != "Android":
		return
	var api = load("res://scripts/MenuLabApi.gd").new()
	while true:
		yield(get_tree().create_timer(0.5), "timeout")   # YZ.7: was 1.5 s
		if api.available() and api.flag("menu_on_trigger"):
			_check_session_menu(api)

func _check_session_menu(api = null):
	if api == null:
		if OS.get_name() != "Android":
			return
		api = load("res://scripts/MenuLabApi.gd").new()
	if not api.available() or _card_busy:
		return
	var p = api.pending()
	if p.empty():
		return
	_card_busy = true
	api.clear_pending()
	api.note("card: request found (app " + str(p.get("pkg", "")) + ", from " + str(p.get("source", "")) + "); opening now")
	yield(get_tree().create_timer(0.1), "timeout")   # YZ.7: was 1.2 s
	if session_card == null:
		api.note("card: FAILED, the card window does not exist")
		_card_busy = false
		return
	var target = _card_target(str(p.get("pkg", "")), api)
	open_session_card(target, str(p.get("source", "")), true)
	api.note("card: opened as its own window for '" + target + "' (open=" + str(session_card != null and session_card.is_open()) + ", tab '" + str(current_tab) + "')")
	yield(get_tree().create_timer(1.5), "timeout")
	_card_busy = false

# The Meta-button card. observed = the Meta button was just pressed while this app was in front, so it is known to be open.
func open_session_card(pkg: String, source: String = "", observed: bool = false):
	if session_card == null:
		return
	if observed and pkg != "":
		running.mark(pkg)
		if dock:
			dock.call_deferred("_rebuild_pins")
	session_card.open_card(pkg, source)

func close_session_card():
	if session_card != null:
		session_card.close_card()

func _recover_after_resume():
	# Debounce: Oculus button fires APP_RESUMED + InputFocus + EnterVrMode together
	var now = OS.get_ticks_msec() / 1000.0
	if _resume_recovering or now < _resume_recover_until:
		return
	_resume_recovering = true
	_resume_recover_until = now + 2.0
	print("[VR] Resume recovery start")
	# Returning via Oculus/Home often leaves a black frame until VR + camera are reasserted
	_ensure_camera_active()
	if windows and windows.gov:
		windows.gov.wake_all(2.0)      # the governor puts every visible window back to full rate for a moment
	else:
		if content_viewport:
			content_viewport.render_target_update_mode = Viewport.UPDATE_ALWAYS
		if dock_viewport:
			dock_viewport.render_target_update_mode = Viewport.UPDATE_ALWAYS
	# Soft task bring-to-front (no HOME intent — that caused resume loops)
	if Engine.has_singleton("AppManagerPlugin"):
		Engine.get_singleton("AppManagerPlugin").call("bringLauncherToFront")
	# Re-fetch apps (covers uninstall) and re-sort by recent use
	if app_manager and app_manager.has_method("refresh_app_list"):
		app_manager.refresh_app_list()
	elif app_manager and app_manager.has_method("_rebuild_ui"):
		app_manager._rebuild_ui()
	if store_instance != null:
		store_instance.on_resume()
	# Second camera nudge after compositor settles
	yield(get_tree().create_timer(0.5), "timeout")
	_ensure_camera_active()
	perform_runtime_config = false
	_resume_recovering = false
	print("[VR] Resume recovery done")

func _connect_to_ovrmobile_signals():
	if Engine.has_singleton("OVRMobile"):
		var singleton = Engine.get_singleton("OVRMobile")
		print("[VR] Connecting to OVRMobile signals")
		singleton.connect("HeadsetMounted", self, "_on_headset_mounted")
		singleton.connect("HeadsetUnmounted", self, "_on_headset_unmounted")
		singleton.connect("InputFocusGained", self, "_on_input_focus_gained")
		singleton.connect("InputFocusLost", self, "_on_input_focus_lost")
		singleton.connect("EnterVrMode", self, "_on_enter_vr_mode")
		singleton.connect("LeaveVrMode", self, "_on_leave_vr_mode")
	else:
		print("[VR] Unable to load OVRMobile singleton for signals.")

func _on_headset_mounted():
	print("[VR] Headset mounted")
	call_deferred("_recover_after_resume")

func _on_headset_unmounted():
	print("[VR] Headset unmounted")

func _on_input_focus_gained():
	print("[VR] Input focus gained")
	call_deferred("_recover_after_resume")

func _on_input_focus_lost():
	print("[VR] Input focus lost")

func _on_enter_vr_mode():
	print("[VR] Entered Oculus VR mode")
	call_deferred("_recover_after_resume")

func _on_leave_vr_mode():
	print("[VR] Left Oculus VR mode")

func recenter_emulated_camera():
	camera_rot_x = 0
	camera_rot_y = 0
	if fallback_camera:
		fallback_camera.rotation = Vector3.ZERO
	if arvr_origin:
		arvr_origin.rotation = Vector3.ZERO
	print("[DEBUG] Emulated camera recentered on PC")


func play_beep():
	print("[DEBUG] Playing diagnostic beep...")
	var sample = AudioStreamSample.new()
	sample.format = AudioStreamSample.FORMAT_8_BITS
	sample.loop_mode = AudioStreamSample.LOOP_DISABLED
	sample.mix_rate = 8000
	
	var data = PoolByteArray()
	var duration = 0.25 # 250 ms
	var frequency = 880 # A5 note
	var num_samples = int(duration * sample.mix_rate)
	data.resize(num_samples)
	
	for i in range(num_samples):
		var val = sin(2.0 * PI * frequency * i / sample.mix_rate)
		var int_val = int((val + 1.0) * 127.5)
		data[i] = int_val
		
	sample.data = data
	
	var player = AudioStreamPlayer.new()
	add_child(player)
	player.stream = sample
	player.play()
	
	yield (get_tree().create_timer(duration + 0.1), "timeout")
	player.queue_free()

# ---------------- OldUI-Go: dock, window bar and pages ----------------
const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const Experimental = preload("res://scripts/Experimental.gd")
const PROFILE_COLORS = [Color(0.55, 0.42, 0.95), Color(0.2, 0.55, 0.95), Color(0.1, 0.7, 0.65), Color(0.95, 0.6, 0.15), Color(0.9, 0.35, 0.55), Color(0.35, 0.75, 0.35), Color(0.45, 0.47, 0.52)]
var current_tab = "apps"
# ---- modules (see scripts/*Controller.gd, ShellTheme.gd, EnvManager.gd, WindowManager.gd)
const DockControllerS = preload("res://scripts/DockController.gd")
const ProfileControllerS = preload("res://scripts/ProfileController.gd")
const SoundControllerS = preload("res://scripts/SoundController.gd")
const ChromeControllerS = preload("res://scripts/ChromeController.gd")
const ShellThemeS = preload("res://scripts/ShellTheme.gd")
const EnvManagerS = preload("res://scripts/EnvManager.gd")
const WindowManagerS = preload("res://scripts/WindowManager.gd")
const PointerHubS = preload("res://scripts/PointerHub.gd")
const NotificationsS = preload("res://scripts/Notifications.gd")
const RecoveryS = preload("res://scripts/Recovery.gd")
const PerfRecorderS = preload("res://scripts/PerfRecorder.gd")
const WorkspacesS = preload("res://scripts/Workspaces.gd")
const FocusPolicyS = preload("res://scripts/FocusPolicy.gd")
const DebugOverlayS = preload("res://scripts/DebugOverlay.gd")
const GalleryWindowS = preload("res://scripts/GalleryWindow.gd")
const BrowserWindowS = preload("res://scripts/BrowserWindow.gd")
const StoreWindowS = preload("res://scripts/StoreWindow.gd")
const EventsWindowS = preload("res://scripts/EventsWindow.gd")
const AutoReturnS = preload("res://scripts/AutoReturn.gd")

# Stage YX.3: hand the saved startup / return options to the Android side (its boot receiver can't read settings.cfg)
func _sync_auto_return():
	var ar = AutoReturnS.new()
	ar.load_options()
	ar.sync()
const DOCK_TILE = 54
const DOCK_H = 92
var dock = null
var profile = null
var sound = null
var chrome = null
var shell_theme = null
var envm = null
var keyboard_window = null
var windows = null
var pointer_hub = null
var focus_policy = null
var notifications = null
var notif_toast = null     # Stage Z.6: the pop-up banner (NotifToast.gd); the list itself is the launcher page "notifs"
var sleep_timer = null
var transfer = null
const DockBadgeS = preload("res://scripts/DockBadge.gd")
var dock_badge = null
var recovery = null
var perf_rec = null
var workspaces = null
var _launcher_page = "apps"   # what the launcher window is showing (apps / settings pages)
var debug_overlay = null
var gallery_instance = null
var browser_instance = null
var store_instance = null     # Stage YX.2: the Store, its own window
var events_instance = null    # Stage YX.2: Events, its own window
var session_card = null       # Horizon Classic: the Meta-button card, its own floating window (not one of the three app windows)
var running = load("res://scripts/RunningApps.gd").new()   # apps seen open (dock bar under the icon)
var btn_gallery = null
var btn_browser = null
var btn_store = null
var btn_bell = null
var profile_color = 0
var sounds_enabled = true
var sound_volume = 60
var settings_grid = null
var settings_pages = null

# Library entry for one of OldUI-Go's own applications (Files, Settings, Store ...)
func _on_open_own(id):
	if settings_pages:
		settings_pages.open_own(str(id))

var current_background = "dome"
var show_dock_recents = true
var ui_scale = 1.0
var quick_settings = null
var pinned_packages = []
var ui_yaw = 0.0











# ---- pages ----
func _build_pages():
	var panel = get_node_or_null("ContentViewport/Control/Panel")
	if panel == null:
		return
	settings_grid = Control.new()
	settings_grid.set_script(load("res://scripts/SettingsGrid.gd"))
	settings_grid.main = self
	panel.add_child(settings_grid)
	settings_pages = Control.new()
	settings_pages.set_script(load("res://scripts/SettingsPages.gd"))
	settings_pages.main = self
	panel.add_child(settings_pages)
	quick_settings = Control.new()
	quick_settings.set_script(load("res://scripts/QuickSettings.gd"))
	quick_settings.main = self
	panel.add_child(quick_settings)

# Browser: opens the headset's own browser (Firefox Reality if installed, else the system one)
func open_browser(url: String = "https://www.google.com"):
	var p = null
	if Engine.has_singleton("AppManagerPlugin"):
		p = Engine.get_singleton("AppManagerPlugin")
	if p:
		p.call("launchBrowser", url)
	elif OS.get_name() != "Android":
		OS.shell_open(url)
	else:
		print("[Browser] AppManagerPlugin not available")

func open_launcher_settings():
	open_settings_page("personalization")

# the bell: the notification list opens in the MIDDLE window like any app (it takes the launcher window, replacing whatever the
# middle was) and the bell again closes it. It is not an app, not a Settings page and has no tab of its own.
func open_notifications():
	var np = settings_pages._np_state() if settings_pages != null else null
	if np != null:
		np.filter_open = false
		np.open_menu = -1
	_on_Tab_pressed("notifs")

func close_notifications():
	if notifications != null and current_tab == "notifs":
		notifications.mark_all_read()      # seen: the bell's dot goes away

func toggle_notifications():
	if current_tab == "notifs" and windows != null and windows.open.get("launcher", false):
		windows.chrome_close("launcher")
	else:
		open_notifications()

func _notifs_changed():
	if current_tab == "notifs" and windows != null and windows.open.get("launcher", false) and settings_pages != null and settings_pages.page_id == "notiflist":
		var sv = settings_pages.scroll.scroll_vertical
		settings_pages.show_page("notiflist")
		settings_pages.scroll.scroll_vertical = sv

func open_settings_page(id: String):
	_on_Tab_pressed("settings_page")
	if settings_pages:
		settings_pages.show_page(id)

func show_timezone():
	open_settings_page("timezone")

# ---- window bar (X / minimise / title / back), like Quest panels ----





# ---- windows: grab bars + corner handles come from the WindowManager ----
func _add_handles():
	if windows == null:
		return
	windows.register("launcher", content_panel, Vector2(1.8, 1.0825), true, "Library", true)
	windows.register("dock", dock_panel, Vector2(1.0, 0.115), false, "Dock")
	if file_explorer_instance:
		var fm = file_explorer_instance.get_node_or_null("PanelMesh")
		if fm:
			windows.register("files", fm, Vector2(1.8, 1.0), true, "Files", true)
	gallery_instance = GalleryWindowS.new()
	add_child(gallery_instance)
	gallery_instance.add_to_group("themed")
	gallery_instance.setup(self)
	windows.register("gallery", gallery_instance.panel_mesh, Vector2(1.6, 1.2), true, "Camera", true)
	browser_instance = BrowserWindowS.new()
	add_child(browser_instance)
	browser_instance.add_to_group("themed")
	browser_instance.setup(self)
	windows.register("browser", browser_instance.panel_mesh, Vector2(1.8, 1.125), true, "Browser", true)
	store_instance = StoreWindowS.new()
	add_child(store_instance)
	store_instance.add_to_group("themed")
	store_instance.setup(self)
	windows.register("store", store_instance.panel_mesh, Vector2(1.8, 1.0825), true, "Store", true)
	events_instance = EventsWindowS.new()
	add_child(events_instance)
	events_instance.add_to_group("themed")
	events_instance.setup(self)
	windows.register("events", events_instance.panel_mesh, Vector2(1.8, 1.0825), true, "Explore", true)
	session_card = load("res://scripts/SessionCardWindow.gd").new()
	add_child(session_card)
	session_card.setup(self)
	keyboard_window = load("res://scripts/KeyboardWindow.gd").new()      # Stage Z.4: the one on-screen keyboard
	add_child(keyboard_window)
	keyboard_window.setup(self)
	keyboard_window.register()
	_update_chrome("apps")

# ---- recenter: turn the whole UI to face where you are looking now ----
func recenter_ui():
	var cam = get_viewport().get_camera()
	if cam == null:
		return
	var yaw = cam.global_transform.basis.get_euler().y
	var delta = yaw - ui_yaw
	if windows:
		windows.recenter(delta)
	ui_yaw = yaw

# ---- pinned apps: saved to user://dock.cfg, survive restarts ----



# ---- clock: "1:13 AM" with a smaller AM/PM, like the Quest dock ----

# ---- the dock is only as wide as what it holds (like Quest) ----


# ---- interface size (Settings > System), saved ----
func set_ui_scale(v: float):
	ui_scale = clamp(v, 0.7, 1.3)
	if windows:
		windows.apply_all()
	var cfg = ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("ui", "scale", ui_scale)
	cfg.save("user://settings.cfg")

func _load_ui_scale():
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		var v = float(cfg.get_value("ui", "scale", 1.0))
		if abs(v - 1.0) > 0.001:
			set_ui_scale(v)

# ---- restyle the in-app dialogs to match the rest of the UI ----



# ---------------- profile picture ----------------



# Returns true if a custom picture was found

# ---------------- interface sounds ----------------







# plays a sound and mutes the generic click for the same press





# ---------------- thin wrappers: keep every old call site and signal target working ----------------
func _init_modules():
	profile = ProfileControllerS.new()
	profile.setup(self)
	dock = DockControllerS.new()
	dock.setup(self)
	sound = SoundControllerS.new()
	sound.setup(self)
	chrome = ChromeControllerS.new()
	chrome.setup(self)
	shell_theme = ShellThemeS.new()
	shell_theme.setup(self)
	envm = EnvManagerS.new()
	add_child(envm)
	envm.setup(self)
	focus_policy = FocusPolicyS.new()
	add_child(focus_policy)
	focus_policy.setup(self)
	pointer_hub = PointerHubS.new()
	add_child(pointer_hub)
	pointer_hub.setup(self)
	pointer_hub.connect("back_pressed", self, "_back_pressed_key")
	pointer_hub.connect("back_learned", self, "_on_back_learned")
	debug_overlay = DebugOverlayS.new()
	add_child(debug_overlay)
	debug_overlay.setup(self, pointer_hub)
	windows = WindowManagerS.new()
	add_child(windows)
	windows.setup(self)
	dock._wire_dragout()
	notifications = NotificationsS.new()
	add_child(notifications)
	notifications.setup(self)
	notifications.connect("changed", self, "_notifs_changed")
	notif_toast = load("res://scripts/NotifToast.gd").new()
	add_child(notif_toast)
	notif_toast.setup(self)
	sleep_timer = load("res://scripts/SleepTimer.gd").new()
	add_child(sleep_timer)
	sleep_timer.setup(self)
	transfer = load("res://scripts/TransferServer.gd").new()
	add_child(transfer)
	transfer.setup(self)
	dock_badge = DockBadgeS.new()
	dock_badge.attach(self)
	workspaces = WorkspacesS.new()
	workspaces.setup(self)
	recovery = RecoveryS.new()
	add_child(recovery)
	recovery.setup(self)
	perf_rec = PerfRecorderS.new()
	add_child(perf_rec)
	perf_rec.setup(self)

# anything in OldUI-Go can tell the user something: kind = system|storage|error|env|update|download|install
func notify(kind: String, title: String, body: String = "", action: String = ""):
	if notifications:
		notifications.post(kind, title, body, action)

func _dock_tile_style(path: String, tint: Color = Color(1, 1, 1, 1)):
	return dock._dock_tile_style(path, tint)

func _style_dock_tile(btn, path: String):
	return dock._style_dock_tile(btn, path)

func _place(btn, pos: Vector2, size: Vector2):
	return dock._place(btn, pos, size)

func _style_flat_status(btn, icon_only: bool):
	return dock._style_flat_status(btn, icon_only)

func _build_dock_structure():
	return dock._build_dock_structure()

func _style_dock():
	return dock._style_dock()

func _set_dock_active(tab_name: String):
	return dock._set_dock_active(tab_name)

func _rebuild_pins():
	return dock._rebuild_pins()

func _make_pin(a):
	return dock._make_pin(a)

func _on_pin_pressed(app_name: String, pkg: String):
	return dock._on_pin_pressed(app_name, pkg)

func _load_pins():
	return dock._load_pins()

func _save_pins():
	return dock._save_pins()

# a locked app was opened from the dock while the Library window is closed or minimised: bring it back so the PIN pad shows
func _on_library_wanted():
	if windows and not bool(windows.open.get("launcher", false)):
		windows.restore("launcher")

# Library "..." > See Details: the Store's product page for that app (an app the catalog doesn't list gets a page built from what
# Android knows about it)
func _on_store_details(pkg: String, display_name: String):
	if store_instance == null:
		return
	store_instance.core.show_installed(pkg, display_name, app_manager.find_app(pkg))
	_on_Tab_pressed("store")
	store_instance.show_page("store_app")

# Library "..." > Permissions: Settings > Apps > this app's permissions
func _on_app_permissions(pkg: String, display_name: String):
	if settings_pages == null:
		return
	settings_pages.APPSUI.open_perms(settings_pages, display_name, pkg)

func _on_pin_toggled(pkg: String, make_pinned: bool):
	return dock._on_pin_toggled(pkg, make_pinned)

func _update_dock_clock(t):
	return dock._update_dock_clock(t)

func _resize_dock():
	return dock._resize_dock()

func set_show_recents(on: bool):
	return dock.set_show_recents(on)

func _load_profile():
	return profile._load_profile()

func set_profile_color(i: int):
	return profile.set_profile_color(i)

func _custom_avatar_texture():
	return profile._custom_avatar_texture()

func refresh_avatar():
	return profile.refresh_avatar()

func _setup_sfx():
	return sound._setup_sfx()

func _hook_buttons(node):
	return sound._hook_buttons(node)

func _on_node_added(n):
	return sound._on_node_added(n)

func _hook_button(b):
	return sound._hook_button(b)

func _sfx_click():
	return sound._sfx_click()

func _sfx_hover(b):
	return sound._sfx_hover(b)

func play_sfx(sound_name: String):
	return sound.play_sfx(sound_name)

func _play_exclusive(sound_name: String):
	return sound._play_exclusive(sound_name)

func _tab_sound(prev: String, now: String):
	return sound._tab_sound(prev, now)

func set_sounds_enabled(on: bool):
	return sound.set_sounds_enabled(on)

func set_sound_volume(v: int):
	return sound.set_sound_volume(v)

func _chrome_button(icon_path: String, x: float):
	return chrome._chrome_button(icon_path, x)

func _build_chrome():
	return chrome._build_chrome()

func _update_chrome(tab_name: String):
	return chrome._update_chrome(tab_name)

func set_chrome_title(text: String):
	return chrome.set_chrome_title(text)

func _on_back_pressed():
	return chrome._on_back_pressed()


func _restyle_dialogs():
	return shell_theme.restyle_dialogs()

# Light/Dark (Settings > Experimental > Display theme)
func set_theme_mode(mode: String):
	OTheme.set_mode(mode)
	shell_theme.apply()
	play_sfx("confirm")

# tests only: what the Experimental Lab is set to right now
func lab_state() -> Dictionary:
	var d = {}
	for f in Experimental.OLDUI:
		d[f[0]] = Experimental.is_on(f[0])
	for k in Experimental.VALS:
		d[k] = Experimental.get_val(k)
	return d

# rig only: scroll the scroll container under a point of the launcher window by px pixels
func debug_scroll_px(px: float, x: float = 500.0, y: float = 300.0):
	var sf = load("res://scripts/ScrollFix.gd")
	var sc = sf.find_at(content_viewport, Vector2(x, y))
	if sc == null:
		return "no scroll container"
	var before = sc.scroll_vertical
	var after = sf.scroll_by(sc, px)
	return [before, after, sf.max_scroll(sc)]
