class_name CarRig
extends Node3D

@export var car_path: NodePath
@export var body_holder_path: NodePath = ^"BodyHolder"
@export var steering_wheel_path: NodePath
@export var wheel_fl_path: NodePath = ^"wheel_fl"
@export var wheel_fr_path: NodePath = ^"wheel_fr"
@export var wheel_rl_path: NodePath = ^"wheel_rl"
@export var wheel_rr_path: NodePath = ^"wheel_rr"
@export var brake_lights: Array[NodePath] = []
@export var paint_material: Material

@onready var car: CarPhysics = get_node_or_null(car_path)
@onready var body_holder: Node3D = get_node_or_null(body_holder_path)
@onready var steering_wheel: Node3D = get_node_or_null(steering_wheel_path)

var _wheels: Dictionary = {}
var _wheel_base_y: Dictionary = {}
var _wheel_spin: float = 0.0
var _loaded_model_path: String = ""

func _ready() -> void:
	for key in ["fl", "fr", "rl", "rr"]:
		var p := wheel_fl_path if key == "fl" else (wheel_fr_path if key == "fr" else (wheel_rl_path if key == "rl" else wheel_rr_path))
		var w := get_node_or_null(p) as Node3D
		_wheels[key] = w
		if w != null: _wheel_base_y[key] = w.position.y
	apply_customization()

func apply_customization() -> void:
	if car == null or car.config == null: return
	if body_holder != null and car.config.model_path != "" and car.config.model_path != _loaded_model_path:
		if ResourceLoader.exists(car.config.model_path):
			var packed := ResourceLoader.load(car.config.model_path) as PackedScene
			if packed != null:
				for child in body_holder.get_children(): child.queue_free()
				var inst := packed.instantiate()
				body_holder.add_child(inst)
				_loaded_model_path = car.config.model_path
	var col := car.config.paint_color
	if typeof(GameState) != TYPE_NIL:
		col = GameState.PAINT_PALETTE[clamp(GameState.paint_index, 0, GameState.PAINT_PALETTE.size() - 1)]
	if paint_material is StandardMaterial3D:
		(paint_material as StandardMaterial3D).albedo_color = col

func _process(delta: float) -> void:
	if car == null: return
	_wheel_spin += (car.get_speed_kmh() / 3.6 / 0.38) * delta
	var steer_rad := car.get_current_steer_rad()
	for key in ["fl", "fr"]:
		var w: Node3D = _wheels.get(key)
		if w != null:
			w.rotation.y = -steer_rad; w.rotation.x = -_wheel_spin
			w.position.y = _wheel_base_y.get(key, w.position.y) + (car.wheel_compression.get(key, 0.0) - 0.5) * 0.12
	for key in ["rl", "rr"]:
		var w: Node3D = _wheels.get(key)
		if w != null:
			w.rotation.x = -_wheel_spin
			w.position.y = _wheel_base_y.get(key, w.position.y) + (car.wheel_compression.get(key, 0.0) - 0.5) * 0.12
	if steering_wheel != null: steering_wheel.rotation.z = steer_rad * 2.2
	if body_holder != null:
		body_holder.rotation.x = lerp(body_holder.rotation.x, car.pitch_angle, clamp(delta * 9.0, 0.0, 1.0))
		body_holder.rotation.z = lerp(body_holder.rotation.z, car.roll_angle, clamp(delta * 9.0, 0.0, 1.0))
	for p in brake_lights:
		var l := get_node_or_null(p) as Light3D
		if l != null: l.light_energy = 4.2 if car.brake_input > 0.15 else 0.9
