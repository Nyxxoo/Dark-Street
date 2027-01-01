class_name DuskEnvironment
extends Node

## Builds the look of the road: sky, sun, ambient light and distance haze.
##
## The sky is generated (ProceduralSkyMaterial) instead of using the 4K HDR
## panorama the project shipped with. A 25 MB HDR sky is heavy on a phone and, with
## ETC2/ASTC VRAM compression enabled for the mobile renderer, it imported as a
## broken texture - which is why the game showed a flat colour instead of a sky.

@export var world_environment_path: NodePath
@export var sun_light_path: NodePath
@export var night_mode: bool = false
@export var wet_road: bool = false
@export var quality_preset: int = 1

func _ready() -> void:
	var coastal: bool = false
	if typeof(GameState) != TYPE_NIL:
		wet_road = GameState.wet_road
		night_mode = GameState.night_mode
		quality_preset = GameState.quality_preset
		coastal = GameState.selected_map != "desert"
	if coastal:
		night_mode = true
		apply_city()
		return
	apply_environment()

## Night city: dark blue sky with a warm haze at the horizon, city glow, fog that
## picks up the street lights, and a weak moon for the shadows.
func apply_city() -> void:
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	var sun: DirectionalLight3D = get_node_or_null(sun_light_path) as DirectionalLight3D
	if env_node == null:
		return
	var env: Environment = env_node.environment
	if env == null:
		env = Environment.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.004, 0.006, 0.016)
	sky_mat.sky_horizon_color = Color(0.028, 0.030, 0.055)
	sky_mat.sky_curve = 0.10
	sky_mat.ground_bottom_color = Color(0.010, 0.012, 0.018)
	sky_mat.ground_horizon_color = Color(0.090, 0.075, 0.080)
	sky_mat.sun_angle_max = 8.0
	sky_mat.sun_curve = 0.05
	# A flat night sky instead of a procedural one: on the compatibility renderer
	# the procedural sky came out white, and a night street does not need it.
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.020, 0.026, 0.048)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.40, 0.62)
	env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.075, 0.082, 0.120)
	env.fog_density = 0.0115
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.ssao_enabled = false
	env_node.environment = env
	_build_sky_dome()
	if sun != null:
		sun.rotation_degrees = Vector3(-52.0, 34.0, 0.0)
		sun.light_color = Color(0.52, 0.62, 0.90)
		sun.light_energy = 0.55
		sun.shadow_enabled = false
		sun.directional_shadow_max_distance = 90.0

func apply_coast() -> void:
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	var sun: DirectionalLight3D = get_node_or_null(sun_light_path) as DirectionalLight3D
	if env_node == null:
		return
	var env: Environment = env_node.environment
	if env == null:
		env = Environment.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.04, 0.10)
	sky_mat.sky_horizon_color = Color(0.06, 0.22, 0.30)
	sky_mat.sky_curve = 0.16
	sky_mat.ground_bottom_color = Color(0.02, 0.05, 0.08)
	sky_mat.ground_horizon_color = Color(0.06, 0.16, 0.20)
	sky_mat.sun_angle_max = 10.0
	sky_mat.sun_curve = 0.06
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.07, 0.16, 0.22)
	env.fog_density = 0.0030
	env.fog_sky_affect = 0.12
	env.fog_aerial_perspective = 0.0
	env.ssao_enabled = false
	env.glow_enabled = false
	env_node.environment = env
	_build_sky_dome()
	if sun != null:
		sun.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
		sun.light_color = Color(0.55, 0.70, 1.0)
		sun.light_energy = 0.85
		sun.shadow_enabled = false
		sun.directional_shadow_max_distance = 120.0

## A gradient sky dome. The compatibility renderer drew a procedural sky as flat
## white, so the sky is a plain sphere with a vertical gradient: dark overhead,
## a faint city glow at the horizon, which also separates the rooftops from the sky.
func _build_sky_dome() -> void:
	if get_node_or_null("SkyDome") != null:
		return
	var dome := MeshInstance3D.new()
	dome.name = "SkyDome"
	dome.set_script(load("res://scripts/environment/sky_dome.gd"))
	# Small enough to stay inside the far plane on every preset; it follows the
	# camera, so the size never shows.
	var sphere := SphereMesh.new()
	sphere.radius = 110.0
	sphere.height = 220.0
	sphere.radial_segments = 24
	sphere.rings = 12
	dome.mesh = sphere
	# On a sphere v = 0 is straight up and v = 0.5 is the horizon, so the city glow
	# has to sit just above 0.5 or the whole visible sky reads as black.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.052, 0.062, 0.115))
	grad.set_color(1, Color(0.020, 0.020, 0.026))
	grad.add_point(0.28, Color(0.070, 0.080, 0.130))
	grad.add_point(0.42, Color(0.125, 0.120, 0.150))
	grad.add_point(0.495, Color(0.225, 0.185, 0.165))
	grad.add_point(0.54, Color(0.070, 0.066, 0.076))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 8
	tex.height = 128
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.disable_receive_shadows = true
	# Fog over the dome would wash the gradient into a flat colour, which is exactly
	# what made the sky look plain on LOW.
	mat.disable_fog = true
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)

func apply_quality(shadows: bool) -> void:
	var sun: DirectionalLight3D = get_node_or_null(sun_light_path) as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = shadows
	# Glow is a full-screen blur chain: on LOW it is the first thing to go.
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var level: int = 1
		if typeof(GameState) != TYPE_NIL:
			level = GameState.quality_level
		env_node.environment.glow_enabled = level > 0
		env_node.environment.ssao_enabled = level > 0
		if level > 0:
			env_node.environment.ssao_radius = 1.2
			env_node.environment.ssao_intensity = 1.4
		if level == 0:
			env_node.environment.fog_density = minf(env_node.environment.fog_density, 0.005)

func apply_environment() -> void:
	var env_node: WorldEnvironment = get_node_or_null(world_environment_path) as WorldEnvironment
	var sun: DirectionalLight3D = get_node_or_null(sun_light_path) as DirectionalLight3D
	if env_node == null:
		return
	var env: Environment = env_node.environment
	if env == null:
		env = Environment.new()

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	if night_mode:
		sky_mat.sky_top_color = Color(0.02, 0.03, 0.09)
		sky_mat.sky_horizon_color = Color(0.10, 0.14, 0.28)
		sky_mat.sky_curve = 0.20
		sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.16)
		sky_mat.ground_horizon_color = Color(0.10, 0.13, 0.20)
		sky_mat.sun_angle_max = 12.0
		sky_mat.sun_curve = 0.08
	else:
		sky_mat.sky_top_color = Color(0.10, 0.14, 0.32)
		sky_mat.sky_horizon_color = Color(0.96, 0.52, 0.28)
		sky_mat.sky_curve = 0.12
		sky_mat.ground_bottom_color = Color(0.30, 0.22, 0.18)
		sky_mat.ground_horizon_color = Color(0.58, 0.42, 0.34)
		sky_mat.sun_angle_max = 22.0
		sky_mat.sun_curve = 0.10
	sky_mat.energy_multiplier = 1.0

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.50 if not night_mode else 0.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	if night_mode:
		env.fog_light_color = Color(0.10, 0.13, 0.22)
		env.fog_density = 0.0035
	else:
		env.fog_light_color = Color(0.62, 0.44, 0.36)
		env.fog_density = 0.0022 if not wet_road else 0.0032
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.0
	env.fog_height = 0.0
	env.fog_height_density = 0.0

	# The mobile renderer supports these cheaply; SSAO/SSIL stay off on purpose.
	env.ssao_enabled = false
	env.glow_enabled = false

	env_node.environment = env

	if sun != null:
		sun.rotation_degrees = Vector3(-30.0 if not night_mode else -24.0, -38.0, 0.0)
		sun.light_color = Color(1.0, 0.89, 0.76) if not night_mode else Color(0.42, 0.58, 0.95)
		sun.light_energy = 1.9 if not night_mode else 0.6
		sun.shadow_enabled = false
		sun.directional_shadow_max_distance = 120.0
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
