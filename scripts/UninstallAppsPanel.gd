extends Control

const UIKit = preload("res://scripts/UIKit.gd")

# Modal: list user-installed apps and silently uninstall (no 2D system dialog).

onready var list_box = $Panel/VBox/Scroll/List
onready var title_label = $Panel/VBox/Title
onready var hint_label = $Panel/VBox/Hint
onready var btn_close = $Panel/VBox/BtnClose
onready var confirm_panel = $ConfirmPanel
onready var confirm_label = $ConfirmPanel/VBox/ConfirmText
onready var btn_confirm_yes = $ConfirmPanel/VBox/HBox/BtnYes
onready var btn_confirm_no = $ConfirmPanel/VBox/HBox/BtnNo
onready var status_label = $Panel/VBox/Status

const SELF_PACKAGE = "aaa.oculusgodotlauncher.app"
const ICON_SIZE = Vector2(40, 40)

var pending_package = ""
var pending_name = ""
var app_plugin = null

func _ready():
	visible = false
	if confirm_panel:
		confirm_panel.visible = false
	if Engine.has_singleton("AppManagerPlugin"):
		app_plugin = Engine.get_singleton("AppManagerPlugin")
	if btn_close:
		btn_close.connect("pressed", self, "hide_panel")
	if btn_confirm_yes:
		btn_confirm_yes.connect("pressed", self, "_on_confirm_yes")
	if btn_confirm_no:
		btn_confirm_no.connect("pressed", self, "_on_confirm_no")
	Language.connect("language_changed", self, "_on_language_changed")
	_update_labels()

func _on_language_changed(_locale):
	_update_labels()
	if visible:
		refresh_list()

func _update_labels():
	if title_label:
		title_label.text = Language.translate("UNINSTALL_TITLE")
	if hint_label:
		hint_label.text = Language.translate("UNINSTALL_HINT")
	if btn_close:
		btn_close.text = Language.translate("BTN_CLOSE")
	if btn_confirm_yes:
		btn_confirm_yes.text = Language.translate("UNINSTALL_YES")
	if btn_confirm_no:
		btn_confirm_no.text = Language.translate("UNINSTALL_NO")

func show_panel():
	visible = true
	if confirm_panel:
		confirm_panel.visible = false
	_update_labels()
	refresh_list()

func hide_panel():
	visible = false
	pending_package = ""
	pending_name = ""
	if confirm_panel:
		confirm_panel.visible = false

func refresh_list():
	if list_box == null:
		return
	for c in list_box.get_children():
		c.queue_free()
	if status_label:
		status_label.text = ""

	if app_plugin == null:
		_show_status(Language.translate("UNINSTALL_NO_PLUGIN"))
		return

	var json_str = app_plugin.call("getUninstallableAppsJson")
	var parsed = JSON.parse(str(json_str))
	if parsed.error != OK or typeof(parsed.result) != TYPE_ARRAY:
		_show_status(Language.translate("UNINSTALL_LOAD_ERROR"))
		return

	var apps = parsed.result
	apps.sort_custom(self, "_cmp_name")
	if apps.size() == 0:
		_show_status(Language.translate("UNINSTALL_EMPTY"))
		return

	for app in apps:
		if typeof(app) != TYPE_DICTIONARY:
			continue
		var app_name = str(app.get("name", "?"))
		var pkg = str(app.get("package", ""))
		if pkg == "" or pkg == SELF_PACKAGE:
			continue
		var icon_b64 = str(app.get("icon", ""))
		var size_bytes = float(app.get("size_bytes", 0))
		_add_row(app_name, pkg, icon_b64, size_bytes)

func _cmp_name(a, b):
	return str(a.get("name", "")).to_lower() < str(b.get("name", "")).to_lower()

func _fmt_size(size_bytes):
	if size_bytes <= 0:
		return "?"
	var mb = size_bytes / 1048576.0
	if mb >= 1.0:
		return "%.1f MB" % mb
	var kb = size_bytes / 1024.0
	return "%.0f KB" % kb

func _texture_from_b64(base64_str):
	if base64_str == null or str(base64_str) == "":
		return null
	var image = Image.new()
	var bytes = Marshalls.base64_to_raw(str(base64_str))
	var err = image.load_jpg_from_buffer(bytes)
	if err != OK:
		err = image.load_png_from_buffer(bytes)
	if err != OK:
		return null
	var tex = ImageTexture.new()
	tex.create_from_image(image)
	return tex

func _add_row(display_name, package_name, icon_b64, size_bytes):
	var row = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set("custom_constants/separation", 10)

	var icon = TextureRect.new()
	icon.rect_min_size = ICON_SIZE
	icon.expand = true
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex = _texture_from_b64(icon_b64)
	if tex:
		icon.texture = tex
	row.add_child(icon)

	var text_col = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.set("custom_constants/separation", 2)

	var name_btn = Button.new()
	name_btn.text = display_name
	name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_btn.align = Button.ALIGN_LEFT
	name_btn.clip_text = true
	name_btn.rect_min_size = Vector2(0, 36)
	name_btn.flat = true
	name_btn.add_font_override("font", UIKit.font("f_name"))
	name_btn.add_stylebox_override("normal", StyleBoxEmpty.new())
	name_btn.add_stylebox_override("focus", StyleBoxEmpty.new())
	name_btn.add_stylebox_override("hover", UIKit.flat(Color(1, 1, 1, 0.1), 12))
	name_btn.connect("pressed", self, "_ask_uninstall", [display_name, package_name])

	var size_label = Label.new()
	size_label.text = _fmt_size(size_bytes)
	size_label.modulate = Color(0.75, 0.78, 0.85, 1)

	text_col.add_child(name_btn)
	text_col.add_child(size_label)
	row.add_child(text_col)

	var del_btn = Button.new()
	del_btn.text = Language.translate("UNINSTALL_BTN")
	UIKit.dialog_button(del_btn, false, true)
	del_btn.rect_min_size = Vector2(170, 54)
	del_btn.connect("pressed", self, "_ask_uninstall", [display_name, package_name])
	row.add_child(del_btn)

	list_box.add_child(row)

func _ask_uninstall(display_name, package_name):
	if package_name == SELF_PACKAGE:
		return
	pending_name = display_name
	pending_package = package_name
	if confirm_label:
		confirm_label.text = Language.translate("UNINSTALL_CONFIRM") % display_name
	if confirm_panel:
		confirm_panel.visible = true

func _on_confirm_no():
	pending_package = ""
	pending_name = ""
	if confirm_panel:
		confirm_panel.visible = false

func _on_confirm_yes():
	if pending_package == "" or app_plugin == null:
		_on_confirm_no()
		return
	var pkg = pending_package
	var app_name = pending_name
	_on_confirm_no()
	print("[Uninstall] Silent uninstall for ", app_name, " (", pkg, ")")
	var result = str(app_plugin.call("uninstallApp", pkg))
	if result == "ok":
		_show_status(Language.translate("UNINSTALL_OK") % app_name)
		# Rebuild list after a short delay so PackageManager settles
		yield(get_tree().create_timer(0.4), "timeout")
		refresh_list()
		var scene = get_tree().current_scene
		if scene:
			var am = scene.get("app_manager")
			if am != null and am.has_method("refresh_app_list"):
				am.refresh_app_list()

	elif result == "self":
		_show_status(Language.translate("UNINSTALL_FAILED") % app_name)
	else:
		_show_status(Language.translate("UNINSTALL_FAILED_ADB") % app_name)

func _show_status(msg):
	if status_label:
		status_label.text = msg
