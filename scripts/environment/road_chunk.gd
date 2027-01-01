extends Node3D

## Builds one 25 m piece of highway in code: asphalt, markings, guardrails,
## shoulder and lamp posts, merged into a single mesh with a handful of surfaces.
##
## The old asset had a concrete wall crossing the road at every section boundary
## and its own gravel shell, which is what made the road look broken. Generating
## it here keeps the road flat, seamless and cheap to draw on a phone.

@export var chunk_length: float = 25.0
@export var road_width: float = 24.0
@export var road_height: float = 0.30

var _asphalt: StandardMaterial3D
var _sand: StandardMaterial3D
var _line_white: StandardMaterial3D
var _line_yellow: StandardMaterial3D
var _rail: StandardMaterial3D
var _lamp: StandardMaterial3D

func _ready() -> void:
	_make_materials()
	var mesh := ArrayMesh.new()
	_build_ground(mesh)
	_build_asphalt(mesh)
	_build_markings(mesh)
	_build_rails(mesh)
	_build_lamps(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "RoadMesh"
	mi.mesh = mesh
	# The road never needs to cast shadows; doing so makes the huge ground tiles
	# throw shadow acne across the asphalt at this low sun angle.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _make_materials() -> void:
	var coastal: bool = typeof(GameState) != TYPE_NIL and GameState.selected_map == "coast"
	_asphalt = StandardMaterial3D.new()
	_asphalt.albedo_texture = load("res://assets/textures/asphalt_dry.png")
	_asphalt.albedo_color = Color(0.42, 0.44, 0.50) if coastal else Color(0.62, 0.60, 0.58)
	# Unshaded: the road is flat, so it takes no dynamic lighting. That also removes
	# the half-width colour split the directional light was causing.
	_asphalt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_sand = StandardMaterial3D.new()
	_sand.albedo_texture = load("res://assets/textures/desert_sand.png")
	_sand.albedo_color = Color(0.14, 0.26, 0.34) if coastal else Color(0.92, 0.84, 0.72)
	_sand.roughness = 0.96

	_line_white = StandardMaterial3D.new()
	_line_white.albedo_color = Color(0.93, 0.94, 0.92)
	_line_white.roughness = 0.7
	_line_white.emission_enabled = true
	_line_white.emission = Color(0.75, 0.78, 0.80)
	_line_white.emission_energy_multiplier = 0.35

	_line_yellow = StandardMaterial3D.new()
	_line_yellow.albedo_color = Color(0.92, 0.72, 0.18)
	_line_yellow.roughness = 0.7

	_rail = StandardMaterial3D.new()
	_rail.albedo_color = Color(0.74, 0.76, 0.80)
	_rail.metallic = 0.15
	_rail.roughness = 0.55

	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color(0.10, 0.10, 0.11)
	_lamp.emission_enabled = true
	_lamp.emission = Color(1.0, 0.80, 0.52)
	_lamp.emission_energy_multiplier = 6.0 if coastal else 3.2

# ------------------------------------------------------------------ geometry

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_scale: float) -> void:
	# Two triangles that together cover the whole quad. They used to be emitted with
	# a broken vertex order, so only one of the two was ever drawn: that is what left
	# triangular holes in the ground and in the road, and the sky showing through them.
	var n: Vector3 = (b - a).cross(d - a).normalized()
	var uv_a: Vector2 = Vector2(a.x, a.z) * uv_scale
	var uv_b: Vector2 = Vector2(b.x, b.z) * uv_scale
	var uv_c: Vector2 = Vector2(c.x, c.z) * uv_scale
	var uv_d: Vector2 = Vector2(d.x, d.z) * uv_scale
	_add_vert(st, a, n, uv_a)
	_add_vert(st, c, n, uv_c)
	_add_vert(st, b, n, uv_b)
	_add_vert(st, a, n, uv_a)
	_add_vert(st, d, n, uv_d)
	_add_vert(st, c, n, uv_c)

func _add_vert(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)

func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var x0: float = center.x - h.x
	var x1: float = center.x + h.x
	var y0: float = center.y - h.y
	var y1: float = center.y + h.y
	var z0: float = center.z - h.z
	var z1: float = center.z + h.z
	# top
	_quad(st, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), 0.2)
	# bottom
	_quad(st, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), 0.2)
	# +x
	_quad(st, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), 0.2)
	# -x
	_quad(st, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), 0.2)
	# +z
	_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), 0.2)
	# -z
	_quad(st, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), 0.2)

func _cylinder(st: SurfaceTool, base: Vector3, radius: float, height: float, segments: int) -> void:
	var step: float = TAU / float(segments)
	for i in range(segments):
		var a0: float = step * float(i)
		var a1: float = step * float(i + 1)
		var p0: Vector3 = base + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = base + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var p2: Vector3 = p1 + Vector3(0.0, height, 0.0)
		var p3: Vector3 = p0 + Vector3(0.0, height, 0.0)
		var n: Vector3 = ((p0 - p1).cross(p3 - p1)).normalized()
		for v in [p0, p1, p2, p0, p2, p3]:
			st.set_normal(n)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v)

func _build_ground(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hl: float = chunk_length * 0.5
	# Desert floor for this section, then the gravel shoulder up to the asphalt.
	# Emitted as a grid of 20 m tiles: one giant quad loses the depth test against
	# the road in the compatibility renderer and the sand bleeds over the asphalt.
	var y: float = road_height - 0.14
	# Sand is built as two side strips that stop outside the shoulder. Nothing is
	# emitted under the asphalt, so no sand can ever show through the road surface
	# no matter how the depth buffer behaves on the phone GPU.
	var inner: float = road_width * 0.5 + 3.6
	var x: float = -200.0
	while x < -inner:
		var x2: float = minf(x + 20.0, -inner)
		_quad(st, Vector3(x, y, hl), Vector3(x2, y, hl), Vector3(x2, y, -hl), Vector3(x, y, -hl), 0.05)
		x = x2
	x = inner
	while x < 200.0:
		var x2: float = minf(x + 20.0, 200.0)
		_quad(st, Vector3(x, y, hl), Vector3(x2, y, hl), Vector3(x2, y, -hl), Vector3(x, y, -hl), 0.05)
		x = x2
	_quad(st, Vector3(-road_width * 0.5 - 4.0, road_height - 0.04, hl), Vector3(-road_width * 0.5, road_height - 0.04, hl), Vector3(-road_width * 0.5, road_height - 0.02, -hl), Vector3(-road_width * 0.5 - 4.0, road_height - 0.02, -hl), 0.3)
	_quad(st, Vector3(road_width * 0.5, road_height - 0.04, hl), Vector3(road_width * 0.5 + 4.0, road_height - 0.04, hl), Vector3(road_width * 0.5 + 4.0, road_height - 0.02, -hl), Vector3(road_width * 0.5, road_height - 0.02, -hl), 0.3)
	st.set_material(_sand)
	st.commit(mesh)

func _build_asphalt(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hl: float = chunk_length * 0.5
	var hw: float = road_width * 0.5
	_quad(st, Vector3(-hw, road_height, hl), Vector3(hw, road_height, hl), Vector3(hw, road_height, -hl), Vector3(-hw, road_height, -hl), 0.22)
	st.set_material(_asphalt)
	st.commit(mesh)

func _build_markings(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var hw: float = road_width * 0.5
	var y: float = road_height + 0.006
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Solid edge lines.
	for side in [-1.0, 1.0]:
		var x: float = side * (hw - 0.55)
		_quad(st, Vector3(x - 0.09, y, hl), Vector3(x + 0.09, y, hl), Vector3(x + 0.09, y, -hl), Vector3(x - 0.09, y, -hl), 0.0)
	# Dashed lane lines.
	for lane in [-1.0, 1.0]:
		var lx: float = lane * (hw * 0.42)
		var z: float = hl - 1.0
		while z > -hl:
			var z1: float = maxf(-hl, z - 3.2)
			_quad(st, Vector3(lx - 0.09, y, z), Vector3(lx + 0.09, y, z), Vector3(lx + 0.09, y, z1), Vector3(lx - 0.09, y, z1), 0.0)
			z -= 8.0
	st.set_material(_line_white)
	st.commit(mesh)

	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for off in [-0.16, 0.16]:
		_quad(st2, Vector3(off - 0.07, y, hl), Vector3(off + 0.07, y, hl), Vector3(off + 0.07, y, -hl), Vector3(off - 0.07, y, -hl), 0.0)
	st2.set_material(_line_yellow)
	st2.commit(mesh)

func _build_rails(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var hw: float = road_width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.55)
		_box(st, Vector3(x, road_height + 0.62, 0.0), Vector3(0.10, 0.34, chunk_length))
		var z: float = hl - 1.5
		while z > -hl:
			_box(st, Vector3(x, road_height + 0.42, z), Vector3(0.09, 0.84, 0.09))
			z -= 6.25
	st.set_material(_rail)
	st.commit(mesh)

func _build_lamps(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array[Vector3] = [Vector3(-13.8, road_height, 0.0), Vector3(13.8, road_height, -chunk_length * 0.5)]
	for p in spots:
		_cylinder(st, p, 0.10, 7.0, 6)
		var inward: float = 1.0 if p.x < 0.0 else -1.0
		_box(st, Vector3(p.x + inward * 0.65, p.y + 7.0, p.z), Vector3(1.3, 0.10, 0.10))
	st.set_material(_rail)
	st.commit(mesh)

	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in spots:
		var inward: float = 1.0 if p.x < 0.0 else -1.0
		_box(st2, Vector3(p.x + inward * 1.25, p.y + 6.94, p.z), Vector3(0.55, 0.14, 0.26))
	st2.set_material(_lamp)
	st2.commit(mesh)
