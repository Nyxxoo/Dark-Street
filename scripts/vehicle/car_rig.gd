class_name CarRig
extends Node3D

## Attaches the selected vehicle model to the physics body and keeps it aligned.
##
## The physics body origin is the tyre contact plane (local y = 0 is the ground the
## car stands on). Every model is shifted at load time so its lowest point sits on
## that plane, and the body's collision box / suspension rays are refitted to the
## real size of the model. That is what keeps every car on the road instead of
## sinking into it or floating above it.

@export var car_path: NodePath
@export var body_holder_path: NodePath = ^"BodyHolder"
@export var steering_wheel_path: NodePath
@export var wheel_fl_path: NodePath = ^"wheel_fl"
@export var wheel_fr_path: NodePath = ^"wheel_fr"
@export var wheel_rl_path: NodePath = ^"wheel_rl"
@export var wheel_rr_path: NodePath = ^"wheel_rr"
@export var brake_lights: Array[NodePath] = []
@export var paint_material: Material

@onready var car: CarPhysics = get_node_or_null(car_path) as CarPhysics
@onready var body_holder: Node3D = get_node_or_null(body_holder_path) as Node3D
@onready var steering_wheel: Node3D = get_node_or_null(steering_wheel_path) as Node3D

var _wheels: Dictionary = {}
var _wheel_base_y: Dictionary = {}
var _wheel_spin: float = 0.0
const FALLBACK_MODEL: String = "res://vehicles/bmw/m4_g82/model/scene.gltf"

var _smoke: GPUParticles3D = null
var _lights_built: bool = false
var _loaded_model_path: String = ""
var _model_root: Node3D = null

func _ready() -> void:
	for key in ["fl", "fr", "rl", "rr"]:
		var p: NodePath = wheel_fl_path
		if key == "fr":
			p = wheel_fr_path
		elif key == "rl":
			p = wheel_rl_path
		elif key == "rr":
			p = wheel_rr_path
		var w: Node3D = get_node_or_null(p) as Node3D
		_wheels[key] = w
		if w != null:
			_wheel_base_y[key] = w.position.y
	# CarPhysics resolves its config in _ready(), which runs after this node (children
	# are ready before parents), so the first model load has to wait one idle frame.
	apply_customization.call_deferred()
	_setup_smoke()
	_setup_lights()

func apply_customization() -> void:
	if car == null:
		return
	var cfg: VehicleConfig = car.config
	if cfg == null:
		return
	if cfg.model_path != "" and cfg.model_path != _loaded_model_path:
		_load_model(cfg.model_path)
	var col: Color = cfg.paint_color
	if typeof(GameState) != TYPE_NIL:
		var palette: Array[Color] = GameState.PAINT_PALETTE
		if palette.size() > 0:
			col = palette[clampi(GameState.paint_index, 0, palette.size() - 1)]
	if paint_material is StandardMaterial3D:
		var paint: StandardMaterial3D = paint_material as StandardMaterial3D
		paint.albedo_color = col
		# Metallic paint with a clearcoat, so the body picks up the street lights.
		# The compatibility renderer has no reflection probes, so a high metallic paint
		# reflects nothing and reads as black. Keep the metal low, lift the albedo, and
		# let the key light below do the shaping.
		paint.albedo_color = Color(minf(col.r * 1.7 + 0.07, 1.0), minf(col.g * 1.7 + 0.07, 1.0), minf(col.b * 1.7 + 0.07, 1.0))
		paint.metallic = 0.22
		paint.metallic_specular = 0.55
		paint.roughness = 0.36
		paint.clearcoat_enabled = false

func _load_model(path: String) -> void:
	if body_holder == null or not ResourceLoader.exists(path):
		return
	var packed: PackedScene = ResourceLoader.load(path) as PackedScene
	if packed == null:
		return
	for child in body_holder.get_children():
		body_holder.remove_child(child)
		child.queue_free()
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return
	var cfg2: VehicleConfig = car.config if car != null else null
	if cfg2 != null:
		inst.scale = Vector3.ONE * cfg2.model_scale
	body_holder.add_child(inst)
	if cfg2 != null and not cfg2.model_rotation_degrees.is_zero_approx():
		inst.rotation_degrees = cfg2.model_rotation_degrees
	_model_root = inst
	_loaded_model_path = path
	if cfg2 != null and cfg2.tint_model:
		_tint_model(inst, cfg2.paint_color)
	if OS.get_environment("DS_CULL_OFF") == "1":
		_set_culling(inst, false)
	var box: AABB = _combined_aabb(inst)
	# A placeholder shell is a one metre box. Fitting the suspension to it gives a car
	# that floats above the road and cannot steer, so fall back to the real model.
	if (box.size.y < 1.1 or box.size.z < 3.0) and path != FALLBACK_MODEL and ResourceLoader.exists(FALLBACK_MODEL):
		_load_model(FALLBACK_MODEL)
		return
	_fit_model(inst)

## The car is the subject of the shot, so it needs its own light: headlight beams
## that reach the road, red tail lights, and a weak rim light so the bodywork reads
## against the dark street instead of being a silhouette.
func _setup_lights() -> void:
	if car == null or _lights_built:
		return
	_lights_built = true
	for sx in [-0.62, 0.62]:
		var head := SpotLight3D.new()
		head.position = Vector3(sx, 0.78, -1.75)
		head.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		head.spot_range = 55.0
		head.spot_angle = 33.0
		head.spot_angle_attenuation = 0.9
		head.light_energy = 7.0
		head.light_color = Color(1.0, 0.95, 0.84)
		head.shadow_enabled = false
		add_child(head)
		var glow := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.34, 0.16, 0.06)
		glow.mesh = gm
		glow.position = Vector3(sx, 0.72, -2.06)
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.emission_enabled = true
		gmat.albedo_color = Color(1.0, 0.96, 0.86)
		gmat.emission = Color(1.0, 0.95, 0.82)
		gmat.emission_energy_multiplier = 3.0
		glow.material_override = gmat
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
	# Two slim bars per side instead of one fat block, so the rear reads as tail
	# lights with a gap and a shape rather than a single red smear.
	for sx in [-0.74, 0.74]:
		for ty in [0.88, 0.735]:
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.36, 0.075, 0.05)
			tail.mesh = tm
			tail.position = Vector3(sx, ty, 2.02)
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.emission_enabled = true
			tmat.albedo_color = Color(0.9, 0.10, 0.09)
			tmat.emission = Color(1.0, 0.09, 0.07)
			tmat.emission_energy_multiplier = 1.5
			tail.material_override = tmat
			tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(tail)
	var tail_light := OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.85, 2.3)
	tail_light.omni_range = 3.5
	tail_light.light_energy = 0.85
	tail_light.light_color = Color(1.0, 0.15, 0.12)
	tail_light.shadow_enabled = false
	add_child(tail_light)
	var level: int = 1
	if typeof(GameState) != TYPE_NIL:
		level = GameState.quality_level
	if level > 0:
		var rim := OmniLight3D.new()
		rim.position = Vector3(0.0, 2.6, 0.4)
		rim.omni_range = 8.0
		rim.light_energy = 1.2
		rim.light_color = Color(0.62, 0.76, 1.0)
		rim.shadow_enabled = false
		add_child(rim)
	# Key light: a soft short-range lamp that rides above and behind the car, so the
	# bodywork, panels and wheels read even when no street lamp is overhead.
	var key := OmniLight3D.new()
	key.name = "KeyLight"
	key.position = Vector3(0.0, 3.3, 0.9)
	key.omni_range = 9.0
	key.omni_attenuation = 1.4
	key.light_energy = 2.4
	key.light_color = Color(1.0, 0.94, 0.86)
	key.shadow_enabled = false
	add_child(key)

## Tyre smoke on a drift: a cheap particle burst at the rear axle, only where the
## quality setting can afford the extra fill.
func _setup_smoke() -> void:
	var level: int = 1
	if typeof(GameState) != TYPE_NIL:
		level = GameState.quality_level
	if level <= 0 or car == null:
		return
	var puff := GPUParticles3D.new()
	puff.name = "TyreSmoke"
	puff.amount = 26
	puff.lifetime = 1.2
	puff.local_coords = false
	puff.emitting = false
	puff.position = Vector3(0.0, 0.28, 1.35)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.55, 1.0)
	pm.spread = 38.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, 0.9, 0.0)
	pm.damping_min = 1.4
	pm.damping_max = 2.6
	pm.scale_min = 0.55
	pm.scale_max = 1.5
	pm.color = Color(0.80, 0.80, 0.84, 0.42)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.55))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	puff.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_texture = _smoke_texture()
	smoke_mat.albedo_color = Color(0.85, 0.85, 0.88, 0.5)
	quad.material = smoke_mat
	puff.draw_pass_1 = quad
	add_child(puff)
	_smoke = puff

func _smoke_texture() -> ImageTexture:
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var dx: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var d: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(d, 1.5)))
	return ImageTexture.create_from_image(img)

## Multiplies a colour over every surface of a low-poly body, so the garage cars read
## as different vehicles instead of four copies of the same blue.
func _tint_model(root: Node3D, tint: Color) -> void:
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			var count: int = mi.get_surface_override_material_count()
			if count == 0 and mi.mesh != null:
				count = mi.mesh.get_surface_count()
			for i in range(count):
				var m: Material = mi.get_surface_override_material(i)
				if m == null and mi.mesh != null:
					m = mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dup: StandardMaterial3D = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					# These bodies carry a single flat texture, so the paint replaces it
					# rather than multiplying it (a blue texture times a tint stays blue).
					dup.albedo_texture = null
					dup.albedo_color = tint
					dup.roughness = 0.45
					dup.metallic = 0.25
					mi.set_surface_override_material(i, dup)
		for c in n.get_children():
			stack.append(c)

## Diagnostic switch: turns face culling off on every surface of a model, to tell a
## flipped-winding problem apart from a missing mesh.
func _set_culling(root: Node3D, on: bool) -> void:
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			var count: int = mi.get_surface_override_material_count()
			if count == 0 and mi.mesh != null:
				count = mi.mesh.get_surface_count()
			for i in range(count):
				var m: Material = mi.get_surface_override_material(i)
				if m == null and mi.mesh != null:
					m = mi.mesh.surface_get_material(i)
				if m is StandardMaterial3D:
					var dup: StandardMaterial3D = (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_BACK if on else BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(i, dup)
		for c in n.get_children():
			stack.append(c)

## Measures the loaded model and reports its size to the physics body.
func _fit_model(root: Node3D) -> void:
	var box: AABB = _combined_aabb(root)
	if box.size.y <= 0.05:
		return
	body_holder.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z)
	if car != null:
		car.apply_model_bounds(box.size)

func _combined_aabb(root: Node3D) -> AABB:
	var result: AABB = AABB()
	var has_box: bool = false
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			var rel: Transform3D = root.global_transform.affine_inverse() * mi.global_transform
			var box: AABB = rel * mi.get_aabb()
			if has_box:
				result = result.merge(box)
			else:
				result = box
				has_box = true
		for c in n.get_children():
			stack.append(c)
	return result

func _process(delta: float) -> void:
	if car == null:
		return
	_wheel_spin += (car.get_speed_kmh() / 3.6 / 0.38) * delta
	var steer_rad: float = car.get_current_steer_rad()
	for key in ["fl", "fr"]:
		var w: Node3D = _wheels.get(key) as Node3D
		if w != null:
			w.rotation.y = -steer_rad
			w.rotation.x = -_wheel_spin
			w.position.y = float(_wheel_base_y.get(key, w.position.y)) + (float(car.wheel_compression.get(key, 0.0)) - 0.5) * 0.12
	for key in ["rl", "rr"]:
		var w: Node3D = _wheels.get(key) as Node3D
		if w != null:
			w.rotation.x = -_wheel_spin
			w.position.y = float(_wheel_base_y.get(key, w.position.y)) + (float(car.wheel_compression.get(key, 0.0)) - 0.5) * 0.12
	if _smoke != null:
		var drifting: bool = car.is_drifting or car.slip_ratio > 0.62
		_smoke.emitting = drifting and car.get_speed_kmh() > 18.0
	if steering_wheel != null:
		steering_wheel.rotation.z = steer_rad * 2.2
	if body_holder != null:
		body_holder.rotation.x = lerp(body_holder.rotation.x, car.pitch_angle, clampf(delta * 9.0, 0.0, 1.0))
		body_holder.rotation.z = lerp(body_holder.rotation.z, car.roll_angle, clampf(delta * 9.0, 0.0, 1.0))
	for p in brake_lights:
		var l: Light3D = get_node_or_null(p) as Light3D
		if l != null:
			l.light_energy = 4.2 if car.brake_input > 0.15 else 0.9
