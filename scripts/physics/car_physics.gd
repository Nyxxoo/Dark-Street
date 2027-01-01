class_name CarPhysics
extends RigidBody3D

signal gear_shifted(new_gear: int)
signal impact_occurred(severity: float)

@export var config: VehicleConfig
@export var surface: SurfaceConfig
@export var wheel_ray_paths: Array[NodePath] = []
@export var center_of_mass_offset: Vector3 = Vector3(0.0, -0.35, 0.0)

var gear: int = 1
var rpm: float = 950.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var handbrake_input: float = 0.0
var steer_input: float = 0.0
var is_drifting: bool = false
var slip_ratio: float = 0.0
var abs_active: bool = false
var tcs_active: bool = false
var driving_enabled: bool = true

var pitch_angle: float = 0.0
var roll_angle: float = 0.0
var wheel_compression: Dictionary = {"fl": 0.0, "fr": 0.0, "rl": 0.0, "rr": 0.0}

## Size of the visual model (set by CarRig once the model is measured). The body
## origin sits on the tyre contact plane, so local y = 0 is the road surface.
var model_size: Vector3 = Vector3(1.95, 1.85, 5.0)
var wheel_radius: float = 0.37
var rest_len: float = 0.43

var _current_steer: float = 0.0
var _prev_compression: Dictionary = {"fl": 0.0, "fr": 0.0, "rl": 0.0, "rr": 0.0}
var _shift_cooldown: float = 0.0
var _rays: Array[RayCast3D] = []
var _keys = ["fl", "fr", "rl", "rr"]

func _ready() -> void:
	if config == null and typeof(VehicleDatabase) != TYPE_NIL:
		var start_id: String = GameState.selected_vehicle_id if typeof(GameState) != TYPE_NIL else "toyota_shas_70"
		config = VehicleDatabase.get_by_id(start_id)
	if config == null: config = VehicleConfig.new()
	if surface == null: surface = SurfaceConfig.new()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	mass = config.mass_kg
	contact_monitor = true; max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_collect_rays()
	_update_suspension_geometry()
	_apply_class_com()
	# Spawn guard: the car always starts centred on the road, never out on the
	# shoulder or on top of the guardrail, whatever the scene or save says.
	var on_city: bool = typeof(GameState) != TYPE_NIL and GameState.selected_map != "desert"
	if on_city:
		# City layout: raised median down the middle, so start in the right-hand
		# lane (median 2.2 m wide, 3.4 m lanes) instead of on the median itself.
		position.x = 1.1 + 3.4 * 0.5
		position.z = 0.0
		position.y = 0.35
	else:
		position.x = clampf(position.x, -8.0, 8.0)
		position.y = maxf(position.y, 0.35)

func _collect_rays() -> void:
	_rays.clear()
	for p in wheel_ray_paths:
		var r: RayCast3D = get_node_or_null(p) as RayCast3D
		if r != null: _rays.append(r)

## Called by CarRig with the measured size of the loaded model. Everything the
## physics needs (collision box, wheel hub height, spring rest length) is derived
## from it, so each car sits exactly on the road instead of a fixed guess.
func apply_model_bounds(size: Vector3) -> void:
	if size.y <= 0.05: return
	model_size = size
	wheel_radius = clampf(size.y * 0.20, 0.28, 0.55)
	if _rays.is_empty(): _collect_rays()
	var box: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if box != null:
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(size.x * 0.90, size.y * 0.78, size.z * 0.94)
		box.shape = shape
		# Bottom of the box rides 0.12 m above the contact plane so the springs,
		# not the chassis, carry the car.
		box.position = Vector3(0.0, shape.size.y * 0.5 + 0.12, 0.0)
	var half_w: float = maxf(0.5, size.x * 0.5 - 0.10)
	var front_z: float = -size.z * 0.33
	var rear_z: float = size.z * 0.33
	var offsets: Array[Vector3] = [
		Vector3(-half_w, wheel_radius, front_z),
		Vector3(half_w, wheel_radius, front_z),
		Vector3(-half_w, wheel_radius, rear_z),
		Vector3(half_w, wheel_radius, rear_z),
	]
	for i in range(mini(_rays.size(), 4)):
		var ray: RayCast3D = _rays[i]
		ray.position = offsets[i]
		ray.target_position = Vector3(0.0, -(wheel_radius + 0.32), 0.0)
	_update_suspension_geometry()
	_apply_class_com()

## Rest length is solved so that, at static load, the spring carries the car with
## the tyres exactly on the ground: the wheel hub sits `wheel_radius` above the
## contact plane when compression is the static sag.
func _update_suspension_geometry() -> void:
	var k: float = maxf(1.0, config.spring_stiffness)
	var static_load: float = mass * 9.81 * 0.25
	var sag: float = clampf(static_load / k, 0.04, 0.45)
	rest_len = clampf(wheel_radius / (1.0 - sag), 0.12, 1.6)

func _apply_class_com() -> void:
	var h: float = model_size.y * 0.78
	match config.category:
		"SUPERCAR": center_of_mass = Vector3(0.0, h * 0.34, 0.05)
		"SPORTS_CAR": center_of_mass = Vector3(0.0, h * 0.38, 0.0)
		"SUV", "OFFROAD_4X4": center_of_mass = Vector3(0.0, h * 0.46, -0.05)
		"PICKUP_TRUCK": center_of_mass = Vector3(0.0, h * 0.44, 0.10)
		_: center_of_mass = Vector3(0.0, h * 0.42, 0.0)

func apply_config(new_config: VehicleConfig) -> void:
	if new_config == null: return
	config = new_config
	mass = config.mass_kg
	_update_suspension_geometry()
	_apply_class_com()

func shift_up_manual() -> void:
	if gear < config.gear_ratios.size():
		gear += 1; gear_shifted.emit(gear)

func shift_down_manual() -> void:
	if gear > 1:
		gear -= 1; gear_shifted.emit(gear)

func _on_body_entered(body: Node) -> void:
	if body == self: return
	var spd = linear_velocity.length()
	if spd > 3.5: impact_occurred.emit(clamp(spd / 28.0, 0.12, 1.0))

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt = state.step
	if dt <= 0.0: return
	if _shift_cooldown > 0.0: _shift_cooldown -= dt

	var xform = state.transform
	var forward = -xform.basis.z.normalized()
	var right = xform.basis.x.normalized()
	var up = xform.basis.y.normalized()
	var forward_speed = linear_velocity.dot(forward)
	var lateral_speed = linear_velocity.dot(right)

	var susp_lvl = GameState.suspension_level if typeof(GameState) != TYPE_NIL else 1
	var eng_lvl = GameState.engine_level if typeof(GameState) != TYPE_NIL else 1
	var tire_lvl = GameState.tires_level if typeof(GameState) != TYPE_NIL else 1
	var brk_lvl = GameState.brakes_level if typeof(GameState) != TYPE_NIL else 1
	if not (typeof(GameState) != TYPE_NIL and GameState.manual_gear):
		_update_gearbox(forward_speed, dt)

	var spring_k: float = config.spring_stiffness * (1.0 + (susp_lvl - 1) * 0.12)
	var damp_c: float = config.damping_coeff * (1.0 + (susp_lvl - 1) * 0.08)
	var rest: float = maxf(0.12, rest_len)
	var grounded: int = 0
	var up_speed: float = state.linear_velocity.dot(up)
	var force_cap: float = mass * 9.81 * 0.85

	for i in range(mini(_rays.size(), _keys.size())):
		var key: String = _keys[i]
		var ray: RayCast3D = _rays[i]
		ray.force_raycast_update()
		var comp: float = 0.0
		if ray.is_colliding():
			grounded += 1
			var dist: float = ray.get_collision_point().distance_to(ray.global_position)
			comp = clampf(1.0 - (dist / rest), 0.0, 1.0)
			# Damper works on the body's speed along the suspension axis, not on the
			# frame-to-frame change of compression, which explodes on spawn or on a
			# single dropped frame.
			var f: float = clampf(comp * spring_k - up_speed * damp_c, 0.0, force_cap)
			state.apply_force(up * f, ray.global_position - global_position)
		_prev_compression[key] = comp
		wheel_compression[key] = lerp(float(wheel_compression[key]), comp, clampf(dt * 18.0, 0.0, 1.0))

	var roll_diff: float = (wheel_compression["fl"] - wheel_compression["fr"]) + (wheel_compression["rl"] - wheel_compression["rr"])
	state.apply_torque(forward * roll_diff * config.anti_roll_stiffness * 0.25)

	var thr = throttle_input if driving_enabled else 0.0
	var brk = brake_input if driving_enabled else 0.0
	var hbrk = handbrake_input if driving_enabled else 0.0
	_current_steer = lerp(_current_steer, steer_input if driving_enabled else 0.0, clampf(dt * 12.0, 0.0, 1.0))

	var ratio: float = config.gear_ratios[clamp(gear - 1, 0, config.gear_ratios.size() - 1)] * config.final_drive_ratio
	var torque_eng = config.sample_torque(rpm) * (1.0 + (eng_lvl - 1) * 0.08)

	is_drifting = hbrk > 0.5 and abs(forward_speed) > 9.0
	var raw_slip = abs(lateral_speed) / max(1.0, abs(forward_speed) * 0.45)
	slip_ratio = clamp(sin(min(raw_slip, 1.57) * 1.25), 0.0, 1.0)
	tcs_active = config.tcs_enabled and slip_ratio > 0.55 and hbrk < 0.3
	abs_active = config.abs_enabled and brk > 0.65 and forward_speed > 18.0

	if grounded >= 2:
		var drive_f = (torque_eng * ratio * (thr * (0.65 if tcs_active else 1.0))) / 0.38 if thr > 0.0 else (-(config.engine_braking_nm * ratio) / 0.38 if forward_speed > 1.0 else 0.0)
		var eff_brk = (0.78 + 0.14 * sin(Time.get_ticks_msec() * 0.04)) if abs_active else brk
		var brake_f = -sign(forward_speed) * (config.brake_torque_nm * (1.0 + (brk_lvl - 1) * 0.08) / 0.38) * eff_brk if eff_brk > 0.0 else 0.0
		var aero_drag = 0.5 * 1.225 * config.drag_coeff * 2.35 * forward_speed * abs(forward_speed)
		var roll_drag = mass * 9.81 * surface.rolling_resistance * sign(forward_speed)
		state.apply_central_force(forward * clamp(drive_f + brake_f - aero_drag - roll_drag, -mass * 14.0, mass * 14.0))

		var surf_grip = surface.get_effective_grip(config.category, config.drivetrain)
		var lat_coeff = config.lateral_grip * surf_grip * (1.0 + (tire_lvl - 1) * 0.06) * (config.drift_grip_multiplier if is_drifting else 1.0)
		state.apply_central_force(-right * lateral_speed * mass * clampf(lat_coeff * 0.30, 0.40, 3.6))

		var speed_t = clamp((abs(forward_speed) * 3.6) / 230.0, 0.0, 1.0)
		var steer_scale: float = lerpf(1.0, 0.36, speed_t)
		var dir = 1.0 if forward_speed >= 0.0 else -1.0
		var yaw_t: float = -_current_steer * mass * 3.6 * steer_scale * dir
		if config.esc_enabled and not is_drifting: yaw_t -= angular_velocity.y * mass * 0.32
		state.apply_torque(up * yaw_t)
		state.apply_central_force(-up * (0.5 * 1.225 * config.downforce_coeff * 2.35 * forward_speed * forward_speed))

	pitch_angle = lerp(pitch_angle, clamp(-forward_speed * 0.0005, -0.06, 0.06), clamp(dt * 8.0, 0.0, 1.0))
	roll_angle = lerp(roll_angle, clamp(-lateral_speed * 0.012, -0.14, 0.14), clamp(dt * 8.0, 0.0, 1.0))

func _update_gearbox(forward_speed: float, dt: float) -> void:
	var speed_kmh = abs(forward_speed) * 3.6
	var gears = config.gear_ratios.size()
	var ratio: float = config.gear_ratios[clamp(gear - 1, 0, gears - 1)] * config.final_drive_ratio
	var wheel_rpm = (abs(forward_speed) * 60.0) / max(0.1, 2.0 * PI * 0.38)
	var target_rpm = clamp(wheel_rpm * ratio * 0.28 + config.idle_rpm, config.idle_rpm, config.redline_rpm)
	if _shift_cooldown <= 0.0:
		if target_rpm >= config.shift_up_rpm and gear < gears:
			gear += 1; _shift_cooldown = 0.22; target_rpm *= 0.72; gear_shifted.emit(gear)
		elif target_rpm <= config.shift_down_rpm and gear > 1 and speed_kmh > 10.0:
			gear -= 1; _shift_cooldown = 0.22; target_rpm *= 1.18; gear_shifted.emit(gear)
	rpm = lerp(rpm, target_rpm, clamp(dt * 10.0, 0.0, 1.0))

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func get_current_steer_rad() -> float:
	return deg_to_rad(config.steer_angle_deg) * _current_steer
