class_name SurfaceConfig
extends Resource

enum SurfaceType { DRY_ASPHALT, WET_ASPHALT, SAND, DIRT, GRAVEL, ROCK, MUD }

@export var surface_type: SurfaceType = SurfaceType.DRY_ASPHALT
@export var grip_multiplier: float = 1.0
@export var rolling_resistance: float = 0.018
@export var offroad_bonus_for_4x4: float = 1.28

func get_effective_grip(category: String, drivetrain: String) -> float:
	var is_4x4 = drivetrain.contains("4X4") or category == "OFFROAD_4X4" or category == "PICKUP_TRUCK"
	var mult = grip_multiplier
	if surface_type in [SurfaceType.SAND, SurfaceType.DIRT, SurfaceType.GRAVEL, SurfaceType.ROCK, SurfaceType.MUD]:
		mult *= (offroad_bonus_for_4x4 if is_4x4 else 0.78)
	return mult
