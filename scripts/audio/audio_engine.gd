class_name AudioEngine
extends Node

@export var car_path: NodePath
@export var idle_player_path: NodePath
@export var engine_player_path: NodePath
@export var tire_player_path: NodePath
@export var road_player_path: NodePath
@export var wind_player_path: NodePath
@export var impact_player_path: NodePath

@onready var car: CarPhysics = get_node_or_null(car_path)
@onready var idle_player: AudioStreamPlayer = get_node_or_null(idle_player_path)
@onready var engine_player: AudioStreamPlayer = get_node_or_null(engine_player_path)
@onready var tire_player: AudioStreamPlayer = get_node_or_null(tire_player_path)
@onready var road_player: AudioStreamPlayer = get_node_or_null(road_player_path)
@onready var wind_player: AudioStreamPlayer = get_node_or_null(wind_player_path)
@onready var impact_player: AudioStreamPlayer = get_node_or_null(impact_player_path)

var _active_profile: String = ""

func _ready() -> void:
	if car != null:
		if car.has_signal("impact_occurred"): car.impact_occurred.connect(_on_impact)
		if car.has_signal("gear_shifted"): car.gear_shifted.connect(_on_gear_shift)
	sync_vehicle_profile()
	for p in [idle_player, engine_player, tire_player, road_player, wind_player]:
		if p != null and p.stream != null and not p.playing: p.play()

func sync_vehicle_profile() -> void:
	if car == null or car.config == null: return
	var prof := car.config.audio_profile_id
	if prof == _active_profile or prof == "": return
	_active_profile = prof
	var idle_p := "res://assets/audio/profiles/%s_idle.wav" % prof
	var loop_p := "res://assets/audio/profiles/%s_loop.wav" % prof
	if ResourceLoader.exists(idle_p) and idle_player != null:
		idle_player.stream = ResourceLoader.load(idle_p); idle_player.play()
	if ResourceLoader.exists(loop_p) and engine_player != null:
		engine_player.stream = ResourceLoader.load(loop_p); engine_player.play()

func _process(_delta: float) -> void:
	if car == null: return
	sync_vehicle_profile()
	var muted := typeof(GameState) != TYPE_NIL and GameState.audio_muted
	var speed_t := clamp(car.get_speed_kmh() / 260.0, 0.0, 1.0)
	var rpm_norm := clamp((car.rpm - 900.0) / 6000.0, 0.0, 1.0)
	if muted:
		for p in [idle_player, engine_player, tire_player, road_player, wind_player]:
			if p != null: p.volume_db = -80.0
		return
	if idle_player != null: idle_player.volume_db = linear_to_db(lerp(0.35, 0.04, rpm_norm))
	if engine_player != null:
		engine_player.pitch_scale = lerp(0.72, 2.65, rpm_norm)
		engine_player.volume_db = linear_to_db(lerp(0.16, 0.95, clamp(car.throttle_input * 0.72 + rpm_norm * 0.28, 0.0, 1.0)))
	if tire_player != null:
		var slip := car.is_drifting or car.slip_ratio > 0.42
		tire_player.volume_db = linear_to_db(clamp(car.slip_ratio * 0.65, 0.02, 0.75)) if slip else -45.0
	if road_player != null: road_player.volume_db = linear_to_db(lerp(0.02, 0.35, speed_t))
	if wind_player != null:
		wind_player.pitch_scale = lerp(0.85, 1.65, speed_t)
		wind_player.volume_db = linear_to_db(lerp(0.01, 0.42, pow(speed_t, 1.4)))

func _on_impact(severity: float) -> void:
	if typeof(GameState) != TYPE_NIL and GameState.audio_muted: return
	if impact_player != null and impact_player.stream != null:
		impact_player.volume_db = linear_to_db(clamp(severity, 0.25, 1.0)); impact_player.play()

func _on_gear_shift(_new_gear: int) -> void:
	if engine_player != null: engine_player.pitch_scale *= 0.88
