class_name DuskEnvironment
extends Node

@export var world_environment_path: NodePath
@export var sun_light_path: NodePath
@export var hdri_path: String = "res://assets/env/nowhere_road_4k.hdr"
@export var wet_road: bool = false
@export var night_mode: bool = false
@export var quality_preset: int = 1

func _ready() -> void:
	if typeof(GameState) != TYPE_NIL:
		wet_road = GameState.wet_road; night_mode = GameState.night_mode; quality_preset = GameState.quality_preset
	apply_environment()

func apply_environment() -> void:
	var env_node := get_node_or_null(world_environment_path) as WorldEnvironment
	var sun := get_node_or_null(sun_light_path) as DirectionalLight3D
	if env_node == null: return
	var env := env_node.environment if env_node.environment != null else Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if ResourceLoader.exists(hdri_path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = ResourceLoader.load(hdri_path)
		pano.energy_multiplier = 0.28 if night_mode else 0.85
		sky.sky_material = pano
	env.sky = sky
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.20, 0.30) if night_mode else Color(0.86, 0.48, 0.28)
	env.fog_density = 0.0022 * (1.35 if wet_road else 1.0)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	if sun != null:
		sun.rotation_degrees = Vector3(-18.0 if night_mode else -7.5, -35.0, 0.0)
		sun.light_color = Color(0.45, 0.62, 0.95) if night_mode else Color(1.0, 0.62, 0.34)
		sun.light_energy = 0.45 if night_mode else 2.6
