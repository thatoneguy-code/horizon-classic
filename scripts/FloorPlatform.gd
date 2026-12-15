extends MeshInstance

onready var camera = get_node_or_null("../ARVRCamera")

func _ready():
	# Keep the platform perfectly horizontal regardless of parent rotation
	global_transform.basis = Basis()

func _process(delta):
	if camera:
		var camera_pos = camera.global_transform.origin
		global_transform.origin = Vector3(camera_pos.x, 0.0, camera_pos.z)
