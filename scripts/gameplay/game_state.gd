class_name GameStateManager
extends Node

const SAVE_PATH := "user://dark_street_v8_world_save.cfg"

enum GameMode { FREE_ROAM, STREET_RACE, HIGHWAY_RACE, DRIFT_CHALLENGE, OFFROAD_CHALLENGE, TIME_TRIAL, CHECKPOINT_CHALLENGE }

var current_mode: GameMode = GameMode.FREE_ROAM
var selected_vehicle_id: String = "bmw_m4_g82"
## The BMW F22 is the CC-BY showcase car, so it is owned from the start.
## Only cars with a real model may be the driven car: the collision box, wheel hubs
## and spring rest length are all fitted from the model, so a placeholder box gives
## a car that floats, does not steer and cannot grip.
const DEFAULT_VEHICLE_ID: String = "bmw_m4_g82"
const STARTER_VEHICLES: Array[String] = ["bmw_m4_g82"]
var unlocked_vehicles: Array[String] = ["bmw_m4_g82"]
var credits: int = 35000
var best_time_sec: float = -1.0
var best_drift_score: int = 0
var engine_level: int = 1
var suspension_level: int = 1
var tires_level: int = 1
var brakes_level: int = 1
var paint_index: int = 0
var wheel_style: int = 0
var quality_preset: int = 1
var wet_road: bool = false
var night_mode: bool = false
var manual_gear: bool = false
var touch_sensitivity: float = 1.0
var audio_muted: bool = false
var quality_level: int = 0          # 0 low, 1 medium, 2 high. LOW first: a phone
                                    # should be smooth before it is pretty.
var show_fps: bool = true           # frame counter on the HUD, off in settings
var steer_on_right: bool = false    # control layout
var selected_map: String = "city"   # city | desert

const PAINT_PALETTE: Array[Color] = [
	Color(0.78, 0.75, 0.68, 1.0),
	Color(0.14, 0.24, 0.42, 1.0),
	Color(0.11, 0.12, 0.14, 1.0),
	Color(0.82, 0.56, 0.08, 1.0),
]

func _ready() -> void:
	load_game()

func save_game() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("player", "credits", credits)
	cfg.set_value("player", "selected_vehicle_id", selected_vehicle_id)
	cfg.set_value("player", "unlocked_vehicles", unlocked_vehicles)
	cfg.set_value("records", "best_time_sec", best_time_sec)
	cfg.set_value("records", "best_drift_score", best_drift_score)
	cfg.set_value("upgrades", "engine_level", engine_level)
	cfg.set_value("upgrades", "suspension_level", suspension_level)
	cfg.set_value("upgrades", "tires_level", tires_level)
	cfg.set_value("upgrades", "brakes_level", brakes_level)
	cfg.set_value("custom", "paint_index", paint_index)
	cfg.set_value("custom", "wheel_style", wheel_style)
	cfg.set_value("settings", "quality_preset", quality_preset)
	cfg.set_value("settings", "wet_road", wet_road)
	cfg.set_value("settings", "night_mode", night_mode)
	cfg.set_value("settings", "manual_gear", manual_gear)
	cfg.set_value("settings", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("settings", "audio_muted", audio_muted)
	cfg.set_value("settings", "quality_level", quality_level)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.set_value("settings", "steer_on_right", steer_on_right)
	cfg.set_value("settings", "selected_map", selected_map)
	cfg.save(SAVE_PATH)

func load_game() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return
	credits = int(cfg.get_value("player", "credits", 35000))
	selected_vehicle_id = str(cfg.get_value("player", "selected_vehicle_id", DEFAULT_VEHICLE_ID))
	# A save written by an older build can name a car that is still only a placeholder.
	# The vehicle database is a separate autoload and may not have loaded yet while this
	# runs, so the check is deferred: doing it here silently threw away a good saved car
	# on every launch and always came back to the BMW.
	_validate_saved_vehicle.call_deferred()
	var unlocked_raw = cfg.get_value("player", "unlocked_vehicles", ["toyota_shas_70"])
	unlocked_vehicles.clear()
	for v in unlocked_raw: unlocked_vehicles.append(str(v))
	for starter in STARTER_VEHICLES:
		if not unlocked_vehicles.has(starter): unlocked_vehicles.append(starter)
	best_time_sec = float(cfg.get_value("records", "best_time_sec", -1.0))
	best_drift_score = int(cfg.get_value("records", "best_drift_score", 0))
	engine_level = int(cfg.get_value("upgrades", "engine_level", 1))
	suspension_level = int(cfg.get_value("upgrades", "suspension_level", 1))
	tires_level = int(cfg.get_value("upgrades", "tires_level", 1))
	brakes_level = int(cfg.get_value("upgrades", "brakes_level", 1))
	paint_index = int(cfg.get_value("custom", "paint_index", 0))
	wheel_style = int(cfg.get_value("custom", "wheel_style", 0))
	quality_preset = int(cfg.get_value("settings", "quality_preset", 1))
	wet_road = bool(cfg.get_value("settings", "wet_road", false))
	night_mode = bool(cfg.get_value("settings", "night_mode", false))
	manual_gear = bool(cfg.get_value("settings", "manual_gear", false))
	touch_sensitivity = float(cfg.get_value("settings", "touch_sensitivity", 1.0))
	audio_muted = bool(cfg.get_value("settings", "audio_muted", false))
	quality_level = int(cfg.get_value("settings", "quality_level", 0))
	show_fps = bool(cfg.get_value("settings", "show_fps", true))
	steer_on_right = bool(cfg.get_value("settings", "steer_on_right", false))
	selected_map = str(cfg.get_value("settings", "selected_map", "city"))
	if selected_map != "city" and selected_map != "desert":
		selected_map = "city"

func _validate_saved_vehicle() -> void:
	if typeof(VehicleDatabase) == TYPE_NIL:
		return
	if not is_drivable(selected_vehicle_id):
		selected_vehicle_id = DEFAULT_VEHICLE_ID
		save_game()

## True when this car has a real model and can therefore be the car on the road.
func is_drivable(vehicle_id: String) -> bool:
	if typeof(VehicleDatabase) == TYPE_NIL:
		return vehicle_id == DEFAULT_VEHICLE_ID
	var cfg: VehicleConfig = VehicleDatabase.get_by_id(vehicle_id)
	if cfg == null or cfg.vehicle_id != vehicle_id:
		return false
	return cfg.model_ready

func buy_or_select_vehicle(vehicle_id: String, price: int) -> bool:
	if not is_drivable(vehicle_id):
		return false
	if unlocked_vehicles.has(vehicle_id):
		selected_vehicle_id = vehicle_id
		save_game()
		return true
	if credits < price: return false
	credits -= price
	unlocked_vehicles.append(vehicle_id)
	selected_vehicle_id = vehicle_id
	save_game()
	return true

func upgrade_stat(stat_name: String) -> bool:
	var lvl = 1
	match stat_name:
		"engine": lvl = engine_level
		"suspension": lvl = suspension_level
		"tires": lvl = tires_level
		"brakes": lvl = brakes_level
		_: return false
	if lvl >= 5: return false
	var cost = lvl * 3500
	if credits < cost: return false
	credits -= cost
	match stat_name:
		"engine": engine_level += 1
		"suspension": suspension_level += 1
		"tires": tires_level += 1
		"brakes": brakes_level += 1
	save_game()
	return true
