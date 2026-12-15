extends Reference

# Applies Light/Dark to the parts of the shell that are built once (dock, window bar, dialogs,
# library header, quick settings, settings grid). Pages built on demand (settings pages) follow OTheme
# automatically because UIKit reads it every time they are built.

const UIKit = preload("res://scripts/UIKit.gd")
const OTheme = preload("res://scripts/OTheme.gd")
const UIStyle = preload("res://scripts/UIStyle.gd")
const V50Look = preload("res://scripts/V50Look.gd")

var main = null

func setup(main_node):
	main = main_node

# Light mode inverts the white-overlay styles the shared theme uses.
func _overlay(alpha: float) -> Color:
	return Color(1, 1, 1, alpha) if OTheme.is_dark() else Color(0, 0, 0, alpha * 0.9)

func _flat_overlay(alpha: float, radius: int = 16, border: bool = false) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = _overlay(alpha)
	sb.set_corner_radius_all(radius)
	if border:
		sb.set_border_width_all(3)
		sb.border_color = OTheme.c("text")
	return sb

func apply():
	var root = main.get_node_or_null("ContentViewport/Control")
	if root and root.theme:
		var th = root.theme
		th.set_color("font_color", "Button", OTheme.c("text"))
		th.set_color("font_color_hover", "Button", OTheme.c("text"))
		th.set_color("font_color_pressed", "Button", OTheme.c("text"))
		th.set_color("font_color", "Label", OTheme.c("text"))
		th.set_stylebox("normal", "Button", _flat_overlay(0.06))
		th.set_stylebox("hover", "Button", _flat_overlay(0.18))
		th.set_stylebox("pressed", "Button", _flat_overlay(0.3))
		th.set_stylebox("focus", "Button", _flat_overlay(0.1, 16, true))
		var pb = StyleBoxFlat.new()
		pb.bg_color = OTheme.c("bg")
		pb.set_corner_radius_all(OTheme.rad(20))
		pb.set_border_width_all(1)
		pb.border_color = OTheme.c("dialog_border")
		pb.shadow_color = Color(0, 0, 0, 0.45 if OTheme.is_dark() else 0.22)
		pb.shadow_size = 14
		th.set_stylebox("panel", "Panel", pb)
		if UIStyle.is_v50() and OTheme.is_dark():
			th.set_stylebox("panel", "Panel", V50Look.window_style(OTheme.rad(26)))
	if main.dock:
		main.dock.apply_theme()
	if main.chrome:
		main.chrome.apply_theme()
	if main.app_manager and main.app_manager.has_method("apply_theme"):
		main.app_manager.apply_theme()
	if main.settings_grid and main.settings_grid.has_method("rebuild"):
		main.settings_grid.rebuild()
	if main.quick_settings and main.quick_settings.has_method("rebuild"):
		main.quick_settings.rebuild()
	if main.settings_pages and main.settings_pages.page_id != "":
		main.settings_pages.show_page(main.settings_pages.page_id)
	restyle_dialogs()
	if main.file_explorer_instance and main.file_explorer_instance.has_method("apply_theme"):
		main.file_explorer_instance.apply_theme()
	main.get_tree().call_group("themed", "on_theme_changed")

# a v47 window body: square bottom corners (the window bar is glued under it), small rounded top corners
static func window_body(col: Color) -> StyleBoxFlat:
	var pb = StyleBoxFlat.new()
	pb.bg_color = col
	pb.set_corner_radius_all(OTheme.rad(26))
	pb.corner_radius_bottom_left = 0
	pb.corner_radius_bottom_right = 0
	return pb

func _dlg_title(l):
	if l:
		l.add_font_override("font", load("res://ui/fonts/f_name.tres"))
		l.add_color_override("font_color", OTheme.c("text"))
		l.align = Label.ALIGN_CENTER

func _dlg_text(l):
	if l:
		l.add_font_override("font", load("res://ui/fonts/f_small.tres"))
		l.add_color_override("font_color", OTheme.c("text_dim"))

func restyle_dialogs():
	var panel = main.get_node_or_null("ContentViewport/Control/Panel")
	if panel == null:
		return
	var cp = panel.get_node_or_null("ControllerPopup")
	if cp:
		cp.add_stylebox_override("panel", UIKit.dialog_style())
		var vb = cp.get_node_or_null("VBox")
		if vb:
			vb.add_constant_override("separation", 18)
		_dlg_title(cp.get_node_or_null("VBox/Title"))
		_dlg_text(cp.get_node_or_null("VBox/Desc"))
		_dlg_text(cp.get_node_or_null("VBox/PairingZone/PairingText"))
		var sep = cp.get_node_or_null("VBox/HSeparator")
		if sep:
			sep.visible = false
		var b1 = cp.get_node_or_null("VBox/HBox/Configurar")
		var b2 = cp.get_node_or_null("VBox/HBox/Cerrar")
		if b1:
			UIKit.dialog_button(b1, true)
		if b2:
			UIKit.dialog_button(b2, false)
		var hb = cp.get_node_or_null("VBox/HBox")
		if hb:
			hb.add_constant_override("separation", 16)
	var um = panel.get_node_or_null("UninstallModal")
	if um:
		var dim = um.get_node_or_null("Dim")
		if dim:
			dim.color = Color(0, 0, 0, 0.62)
		var up = um.get_node_or_null("Panel")
		if up:
			up.add_stylebox_override("panel", UIKit.dialog_style())
		var vb2 = um.get_node_or_null("Panel/VBox")
		if vb2:
			vb2.add_constant_override("separation", 14)
		_dlg_title(um.get_node_or_null("Panel/VBox/Title"))
		_dlg_text(um.get_node_or_null("Panel/VBox/Hint"))
		_dlg_text(um.get_node_or_null("Panel/VBox/Status"))
		var bc = um.get_node_or_null("Panel/VBox/BtnClose")
		if bc:
			UIKit.dialog_button(bc, false)
		var cfp = um.get_node_or_null("ConfirmPanel")
		if cfp:
			cfp.add_stylebox_override("panel", UIKit.dialog_style())
		var cv = um.get_node_or_null("ConfirmPanel/VBox")
		if cv:
			cv.add_constant_override("separation", 18)
		_dlg_title(um.get_node_or_null("ConfirmPanel/VBox/ConfirmText"))
		var yes = um.get_node_or_null("ConfirmPanel/VBox/HBox/BtnYes")
		var no = um.get_node_or_null("ConfirmPanel/VBox/HBox/BtnNo")
		if yes:
			UIKit.dialog_button(yes, false, true)
		if no:
			UIKit.dialog_button(no, false)
