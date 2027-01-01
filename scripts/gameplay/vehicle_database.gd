class_name VehicleDatabaseManager
extends Node

const CONFIG_PATHS: Array[String] = [
	"res://vehicles/toyota/land_cruiser_70_shas/config.tres",
	"res://vehicles/bmw/m4_g82/config.tres",
	"res://vehicles/mercedes/g63_amg/config.tres",
	"res://vehicles/nissan/patrol_y62/config.tres",
	"res://vehicles/supercars/huracan_evo/config.tres",
]

var entries: Array[VehicleConfig] = []

func _ready() -> void:
	reload_database()

func reload_database() -> void:
	entries.clear()
	for p in CONFIG_PATHS:
		if ResourceLoader.exists(p):
			var cfg := ResourceLoader.load(p) as VehicleConfig
			if cfg != null: entries.append(cfg)

func get_by_id(vehicle_id: String) -> VehicleConfig:
	for e in entries:
		if e.vehicle_id == vehicle_id: return e
	return entries[0] if not entries.is_empty() else null

func filter_vehicles(brand_filter: String = "ALL", category_filter: String = "ALL") -> Array[VehicleConfig]:
	var out: Array[VehicleConfig] = []
	for e in entries:
		if brand_filter != "ALL" and e.brand != brand_filter: continue
		if category_filter != "ALL" and e.category != category_filter: continue
		out.append(e)
	return out
