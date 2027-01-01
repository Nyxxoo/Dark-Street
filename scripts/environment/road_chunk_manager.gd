class_name RoadChunkManager
extends Node3D

@export var car_path: NodePath
@export var chunk_length: float = 40.0
@export var recycle_margin: float = 20.0
@export var chunk_count: int = 8
## Heading change per chunk, in degrees. Alternates sign so the road snakes and
## stays near the car instead of wandering away from it. 0 keeps it straight.
@export var curve_degrees: float = 4.0
## How far each chunk overlaps the one behind it, hiding the join on a curve.
@export var overlap: float = 2.0

const CITY_CHUNK_PATH: String = "res://scenes/environment/city_chunk.tscn"
const DESERT_CHUNK_PATH: String = "res://scenes/environment/road_chunk.tscn"

@onready var car: Node3D = get_node_or_null(car_path)
var chunks: Array[Node3D] = []
var _recycled: int = 0

func _ready() -> void:
	var map_id: String = "city"
	if typeof(GameState) != TYPE_NIL:
		map_id = GameState.selected_map
	var path: String = DESERT_CHUNK_PATH if map_id == "desert" else CITY_CHUNK_PATH
	if not ResourceLoader.exists(path):
		path = DESERT_CHUNK_PATH
	var packed: PackedScene = load(path) as PackedScene
	if map_id == "desert":
		curve_degrees = 0.0
	if packed != null and get_child_count() == 0:
		var step: float = chunk_length - overlap
		var pos := Vector3.ZERO
		var heading: float = 0.0
		for i in range(chunk_count):
			var c: Node3D = packed.instantiate() as Node3D
			c.position = pos
			c.rotation.y = heading
			add_child(c)
			pos += Vector3(-sin(heading), 0.0, -cos(heading)) * step
			# Three sections one way, three the other: a long readable bend that
			# always comes back toward the car instead of spiralling off.
			var dir: float = 1.0 if int(i / 3) % 2 == 0 else -1.0
			heading += deg_to_rad(curve_degrees) * dir
	for child in get_children():
		if child is Node3D:
			chunks.append(child)
	# Index 0 is the section furthest ahead (most negative Z).
	chunks.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.z < b.global_position.z
	)

func _process(_delta: float) -> void:
	if car == null or chunks.size() < 2:
		return

	var step: float = chunk_length - overlap
	for chunk in chunks.duplicate():
		# The car drives toward negative Z. Recycle sections once they are behind it,
		# placing them ahead of the front section and turning them by one step of the
		# curve so the chain keeps its shape instead of unrolling into a straight line.
		if car.to_local(chunk.global_position).z > recycle_margin:
			var front: Node3D = chunks[0]
			var fwd: Vector3 = -front.global_transform.basis.z
			_recycled += 1
			var dir: float = 1.0 if int(_recycled / 3) % 2 == 0 else -1.0
			var turn: float = deg_to_rad(curve_degrees) * dir
			chunk.global_position = front.global_position + fwd * step
			chunk.rotation.y = front.rotation.y + turn
			chunks.erase(chunk)
			chunks.push_front(chunk)
