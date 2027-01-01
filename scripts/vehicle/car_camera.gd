class_name CarCamera
extends Camera3D

## Chase / hood / cockpit / cinematic camera for the mobile racing view.

enum CameraMode { CHASE, HOOD, COCKPIT, CINEMATIC }

@export var target_path: NodePath
@export var mode: CameraMode = CameraMode.CHASE
@export var chase_height: float = 2.15
@export var chase_distance: float = 6.6

@onready var target: Node3D = get_node_or_null(target_path) as Node3D

var _orbit_angle: float = 0.0
var _look_point: Vector3 = Vector3.ZERO
var _initialised: bool = false

func toggle_mode() -> void:
	mode = ((int(mode) + 1) % 4) as CameraMode
	_initialised = false

func get_mode_label() -> String:
	match mode:
		CameraMode.CHASE: return "CHASE"
		CameraMode.HOOD: return "HOOD"
		CameraMode.COCKPIT: return "COCKPIT"
		CameraMode.CINEMATIC: return "CINEMATIC"
	return "CHASE"

func _process(delta: float) -> void:
	if target == null:
		return
	var speed_t: float = 0.0
	var car: CarPhysics = target as CarPhysics
	if car != null:
		speed_t = clampf(car.get_speed_kmh() / 220.0, 0.0, 1.0)

	# Portrait phones are tall and narrow: keeping the vertical FOV would squeeze the
	# horizontal view until the car filled the screen, so portrait keeps the width
	# and lets the extra height show sky and road instead.
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var portrait: bool = vp.y > vp.x * 1.05
	keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
	var height_extra: float = 0.55 if portrait else 0.0
	var distance_extra: float = 1.1 if portrait else 0.0

	var offset: Vector3 = Vector3(0.0, chase_height + height_extra, chase_distance + distance_extra + speed_t * 1.1)
	var look_ahead: Vector3 = Vector3(0.0, 1.05, -14.0 - speed_t * 8.0)
	var responsiveness: float = 7.5
	var want_fov: float = (78.0 if portrait else 68.0) + speed_t * 8.0
	match mode:
		CameraMode.HOOD:
			offset = Vector3(0.0, 1.30, -0.55)
			look_ahead = Vector3(0.0, 1.15, -26.0)
			responsiveness = 26.0
			want_fov = 74.0 + speed_t * 8.0
		CameraMode.COCKPIT:
			offset = Vector3(-0.34, 1.16, 0.30)
			look_ahead = Vector3(-0.10, 1.10, -24.0)
			responsiveness = 30.0
			want_fov = 76.0
		CameraMode.CINEMATIC:
			_orbit_angle += delta * 0.45
			offset = Vector3(sin(_orbit_angle) * 8.0, 2.9, cos(_orbit_angle) * 8.0)
			look_ahead = Vector3(0.0, 1.0, -3.0)
			responsiveness = 5.0
			want_fov = 62.0

	var want_pos: Vector3 = target.global_transform * offset
	if not _initialised:
		global_position = want_pos
		_look_point = target.global_transform * look_ahead
		fov = want_fov
		_initialised = true
	else:
		global_position = global_position.lerp(want_pos, clampf(delta * responsiveness, 0.0, 1.0))
		_look_point = _look_point.lerp(target.global_transform * look_ahead, clampf(delta * responsiveness, 0.0, 1.0))
		fov = lerpf(fov, want_fov, clampf(delta * 3.0, 0.0, 1.0))
	if global_position.distance_to(_look_point) > 0.05:
		look_at(_look_point, Vector3.UP)
