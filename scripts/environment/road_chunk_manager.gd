class_name RoadChunkManager
extends Node3D

@export var car_path: NodePath
@export var chunk_length: float = 25.0
@export var recycle_margin: float = 18.0

@onready var car: Node3D = get_node_or_null(car_path)
var chunks: Array[Node3D] = []

func _ready() -> void:
	for child in get_children():
		if child is Node3D:
			chunks.append(child)
	chunks.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.z > b.global_position.z
	)

func _process(_delta: float) -> void:
	if car == null or chunks.size() < 2:
		return

	var span := chunk_length * chunks.size()
	for chunk in chunks:
		# The car drives toward negative Z. Recycle sections once they are behind it.
		if chunk.global_position.z > car.global_position.z + recycle_margin:
			chunk.global_position.z -= span
