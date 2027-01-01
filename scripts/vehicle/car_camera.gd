class_name CarCamera
extends Camera3D

enum CameraMode { CHASE, HOOD, COCKPIT, CINEMATIC }

@export var target_path: NodePath
@export var mode: CameraMode = CameraMode.CHASE
@onready var target: Node3D = get_node_or_null(target_path)
var _orbit_angle: float = 0.0

func toggle_mode() -> void:
	mode = ((int(mode) + 1) % 4) as CameraMode

func get_mode_label() -> String:
	match mode:
		CameraMode.CHASE: return "CHASE"
		CameraMode.HOOD: return "HOOD"
		CameraMode.COCKPIT: return "COCKPIT"
		CameraMode.CINEMATIC: return "CINEMATIC"
	return "CHASE"

func _process(delta: float) -> void:
	if target == null: return
	var offset := Vector3(0.0, 2.9, 7.8)
	var look_ahead := Vector3(0.0, 1.35, -18.0)
	var speed_p := 9.5
	match mode:
		CameraMode.HOOD: offset = Vector3(0.0, 1.48, -0.85); look_ahead = Vector3(0.0, 1.15, -24.0); speed_p = 30.0
		CameraMode.COCKPIT: offset = Vector3(-0.36, 1.36, 0.25); look_ahead = Vector3(-0.15, 1.15, -22.0); speed_p = 36.0
		CameraMode.CINEMATIC:
			_orbit_angle += delta * 0.55
			offset = Vector3(sin(_orbit_angle) * 8.8, 3.6, cos(_orbit_angle) * 8.8); look_ahead = Vector3(0.0, 1.2, -4.0); speed_p = 6.0
	global_position = global_position.lerp(target.global_transform * offset, clamp(delta * speed_p, 0.0, 1.0))
	look_at(target.global_transform * look_ahead, Vector3.UP)
