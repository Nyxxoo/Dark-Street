class_name VehicleConfig
extends Resource

@export var vehicle_id: String = "toyota_shas_70"
@export var vehicle_name: String = "Toyota Land Cruiser 70 (Shas)"
@export var brand: String = "Toyota"
@export var category: String = "PICKUP_TRUCK" # SPORTS_CAR, LUXURY_SEDAN, SUPERCAR, SUV, OFFROAD_4X4, PICKUP_TRUCK
@export var drivetrain: String = "AWD_4X4" # RWD, FWD, AWD, AWD_4X4
@export var awd_front_bias: float = 0.5
@export var price_credits: int = 0
@export var mass_kg: float = 2280.0
@export var max_speed_kmh: float = 195.0
@export var peak_torque_nm: float = 430.0
@export var engine_braking_nm: float = 150.0
@export var final_drive_ratio: float = 3.85
@export var gear_ratios: PackedFloat32Array = PackedFloat32Array([3.4, 2.2, 1.6, 1.2, 0.95, 0.78])
@export var shift_up_rpm: float = 6400.0
@export var shift_down_rpm: float = 2100.0
@export var idle_rpm: float = 950.0
@export var redline_rpm: float = 6900.0
@export var drag_coeff: float = 0.36
@export var downforce_coeff: float = 0.40
@export var brake_torque_nm: float = 4900.0
@export var steer_angle_deg: float = 32.0
@export var lateral_grip: float = 8.0
@export var drift_grip_multiplier: float = 0.48
@export var abs_enabled: bool = true
@export var tcs_enabled: bool = true
@export var esc_enabled: bool = true
@export var rest_suspension_m: float = 0.42
@export var spring_stiffness: float = 44000.0
@export var damping_coeff: float = 5600.0
@export var anti_roll_stiffness: float = 14000.0
@export var audio_profile_id: String = "toyota_shas"
@export var model_path: String = "res://vehicles/toyota/land_cruiser_70_shas/model.glb"
## False while the car is only a placeholder box. Such a car can never be the one
## the player drives, because the whole suspension is fitted to the model size.
@export var model_ready: bool = true
@export var paint_color: Color = Color(0.78, 0.75, 0.68, 1.0)
## True for the low-poly CC0 bodies, which have a single texture and no separate
## paint slot: the paint colour is multiplied over the body so the cars in the
## garage read as different vehicles.
@export var tint_model: bool = false
## Some CC0 bodies are exported at a different unit and axis; these put the model
## into metres with its nose toward -Z before the rig measures it.
@export var model_scale: float = 1.0
@export var model_rotation_degrees: Vector3 = Vector3.ZERO

func sample_torque(rpm_value: float) -> float:
	var norm = clamp((rpm_value - idle_rpm) / max(1.0, redline_rpm - idle_rpm), 0.0, 1.0)
	var shape = 1.0 - pow((norm - 0.55) * 1.45, 2.0)
	return peak_torque_nm * clamp(shape, 0.42, 1.0)
