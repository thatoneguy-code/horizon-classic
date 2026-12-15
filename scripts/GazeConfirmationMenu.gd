extends Spatial

signal confirmed
signal cancelled

onready var viewport = $Viewport
onready var title_label = $Viewport/Control/Panel/VBoxContainer/Title
onready var instruction_label = $Viewport/Control/Panel/VBoxContainer/Instruction
onready var progress_bar = $Viewport/Control/Panel/VBoxContainer/ProgressBar
onready var mesh_instance = $MeshInstance

# Local offset on the active camera: slightly down + close so it stays readable
# while looking down to confirm (does not sit behind the apps panel).
const LOCAL_POS = Vector3(0.0, -0.22, -0.72)
const LOCAL_PITCH_DEG = 12.0

var _host_camera = null
var _home_parent = null

func _ready():
	visible = false
	_home_parent = get_parent()
	_set_collisions_enabled(false)
	_apply_overlay_material()
	Language.connect("language_changed", self, "_on_language_changed")
	_update_labels()

func _apply_overlay_material():
	if not mesh_instance:
		return
	var mat = mesh_instance.get_surface_material(0)
	if mat == null and mesh_instance.mesh:
		mat = mesh_instance.get_active_material(0)
	if mat and mat is SpatialMaterial:
		var overlay = mat.duplicate()
		overlay.flags_unshaded = true
		overlay.flags_transparent = true
		overlay.flags_no_depth_test = true
		overlay.render_priority = 127
		mesh_instance.set_surface_material(0, overlay)

func _on_language_changed(locale):
	_update_labels()

func _update_labels():
	if title_label:
		title_label.text = Language.translate("GAZE_CONFIRM_TITLE")
	if instruction_label:
		instruction_label.text = Language.translate("GAZE_CONFIRM_INSTRUCTION")

func show_for(camera_node):
	if camera_node == null or not is_instance_valid(camera_node):
		return
	_host_camera = camera_node
	# Reparent under the camera so the panel stays in view when looking down
	if get_parent() != camera_node:
		if get_parent():
			get_parent().remove_child(self)
		camera_node.add_child(self)
	transform = Transform.IDENTITY
	translation = LOCAL_POS
	rotation_degrees = Vector3(LOCAL_PITCH_DEG, 0, 0)
	visible = true
	_set_collisions_enabled(true)
	if progress_bar:
		progress_bar.value = 0
	print("[GAZE] Confirmation overlay shown on camera")

func hide_menu():
	visible = false
	_set_collisions_enabled(false)
	_host_camera = null
	# Return to original parent (MainLauncher) so the scene tree stays clean
	if _home_parent and is_instance_valid(_home_parent) and get_parent() != _home_parent:
		if get_parent():
			get_parent().remove_child(self)
		_home_parent.add_child(self)
		transform = Transform.IDENTITY

func set_progress(rate: float):
	if progress_bar:
		progress_bar.value = clamp(rate * 100.0, 0.0, 100.0)

func _set_collisions_enabled(enabled: bool):
	if has_node("StaticBody/CollisionShape"):
		$StaticBody/CollisionShape.disabled = not enabled
