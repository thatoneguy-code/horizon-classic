extends Spatial

# Small gaze dwell indicator: circle + progress bar, always drawn on top.
# Sized ~half an app icon on the main panel (~7–8 cm).

onready var mesh_instance = $MeshInstance
onready var viewport = $Viewport
onready var progress_bar = $Viewport/Root/Circle/VBox/ProgressBar
onready var circle_panel = $Viewport/Root/Circle

const RING_WORLD_SIZE = 0.075 # meters (~half icon)

func _ready():
	visible = false
	if mesh_instance and mesh_instance.mesh is QuadMesh:
		mesh_instance.mesh.size = Vector2(RING_WORLD_SIZE, RING_WORLD_SIZE)
	_apply_overlay_material()
	set_progress(0.0)

func _apply_overlay_material():
	if not mesh_instance:
		return
	var mat = mesh_instance.get_surface_material(0)
	if mat == null:
		mat = mesh_instance.get_active_material(0)
	if mat and mat is SpatialMaterial:
		var overlay = mat.duplicate()
		overlay.flags_unshaded = true
		overlay.flags_transparent = true
		overlay.flags_no_depth_test = true
		overlay.flags_albedo_tex_force_srgb = true
		overlay.render_priority = 127
		mesh_instance.set_surface_material(0, overlay)

func show_at_local(local_origin: Vector3, distance_scale: float = 1.0):
	translation = local_origin
	# Quad faces +Z by default; flip so it faces the camera (parent)
	rotation_degrees = Vector3(0, 180, 0)
	var s = clamp(distance_scale, 0.6, 1.6)
	scale = Vector3(s, s, s)
	visible = true

func hide_ring():
	visible = false
	set_progress(0.0)

func set_progress(rate: float):
	var r = clamp(rate, 0.0, 1.0)
	if progress_bar:
		progress_bar.value = r * 100.0
	if circle_panel:
		# Mild highlight as charge fills
		var style = circle_panel.get_stylebox("panel")
		if style and style is StyleBoxFlat:
			var s = style.duplicate()
			s.border_color = Color(0.2 + 0.8 * r, 0.85, 0.3 + 0.4 * (1.0 - r), 1.0)
			circle_panel.add_stylebox_override("panel", s)
