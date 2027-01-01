extends Node3D

## One 40 m piece of night city street, generated in code.
##
## Everything here is low-poly boxes, cylinders and quads merged into a handful of
## surfaces, with two tiny textures built at runtime (lit windows and a soft glow).
## No external art, nothing to download, and the whole chunk is about a dozen draw
## calls so it stays cheap on a phone.

@export var chunk_length: float = 40.0
@export var lane_width: float = 3.4
@export var lanes_each_way: int = 2
@export var median_width: float = 2.2
@export var kerb_height: float = 0.18
@export var sidewalk_width: float = 5.0
@export var road_height: float = 0.0

var _half_road: float = 0.0
var _asphalt: StandardMaterial3D
var _white: StandardMaterial3D
var _yellow: StandardMaterial3D
var _kerb: StandardMaterial3D
var _building: StandardMaterial3D
var _lamp: StandardMaterial3D
var _tree: StandardMaterial3D
var _metal: StandardMaterial3D
var _sign_a: StandardMaterial3D
var _sign_b: StandardMaterial3D
var _sign_c: StandardMaterial3D
var _glow: StandardMaterial3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = int(round(global_position.z * 7.0)) + 991
	_half_road = lanes_each_way * lane_width
	_make_materials()
	var mesh := ArrayMesh.new()
	_build_road(mesh)
	_build_markings(mesh)
	_build_kerbs(mesh)
	_build_buildings(mesh)
	_build_furniture(mesh)
	# The wet-road reflections are additive quads over the whole carriageway: cheap
	# geometry, expensive pixels. LOW skips them, which is the biggest single win on
	# a phone GPU at 720x1560.
	if _quality_level() > 0:
		_build_glow(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "CityMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _quality_level() -> int:
	if typeof(GameState) == TYPE_NIL:
		return 1
	return GameState.quality_level

# ------------------------------------------------------------------ materials

func _make_materials() -> void:
	# Real asphalt from Poly Haven (CC0): albedo, normal and roughness at 1K.
	# The mesh bakes UVs in metres (0.25 = one texture tile every 4 m), so the
	# aggregate reads at the right size from behind the wheel.
	_asphalt = StandardMaterial3D.new()
	_asphalt.albedo_color = Color(0.55, 0.56, 0.60)
	_asphalt.albedo_texture = load("res://assets/textures/city/asphalt_02_diff_1k.jpg")
	_asphalt.normal_enabled = true
	_asphalt.normal_texture = load("res://assets/textures/city/asphalt_02_nor_gl_1k.jpg")
	_asphalt.normal_scale = 0.85
	_asphalt.roughness_texture = load("res://assets/textures/city/asphalt_02_rough_1k.jpg")
	_asphalt.roughness = 1.0
	_asphalt.metallic = 0.0
	_asphalt.metallic_specular = 0.62
	_asphalt.texture_repeat = true

	_white = StandardMaterial3D.new()
	_white.albedo_color = Color(0.86, 0.88, 0.92)
	_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_white.emission_enabled = true
	_white.emission = Color(0.80, 0.83, 0.88)
	_white.emission_energy_multiplier = 0.55

	_yellow = StandardMaterial3D.new()
	_yellow.albedo_color = Color(0.92, 0.72, 0.20)
	_yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_yellow.emission_enabled = true
	_yellow.emission = Color(0.95, 0.72, 0.18)
	_yellow.emission_energy_multiplier = 0.55

	# Paving / concrete for the kerbs, the median and the sidewalk (CC0).
	_kerb = StandardMaterial3D.new()
	_kerb.albedo_color = Color(0.42, 0.43, 0.46)
	_kerb.albedo_texture = load("res://assets/textures/city/concrete_floor_02_diff_1k.jpg")
	_kerb.normal_enabled = true
	_kerb.normal_texture = load("res://assets/textures/city/concrete_floor_02_nor_gl_1k.jpg")
	_kerb.roughness_texture = load("res://assets/textures/city/concrete_floor_02_rough_1k.jpg")
	_kerb.roughness = 1.0
	_kerb.texture_repeat = true

	_building = StandardMaterial3D.new()
	# The facade image itself carries the lit windows: dark concrete with warm
	# windows punched into it, so the buildings read at night without a light.
	var facade: ImageTexture = _window_texture()
	_building.albedo_color = Color(0.55, 0.56, 0.60)
	_building.albedo_texture = facade
	_building.roughness = 0.9
	_building.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_building.emission_enabled = true
	_building.emission_texture = facade
	_building.emission = Color(0.45, 0.40, 0.33)
	_building.emission_energy_multiplier = 0.55
	_building.texture_repeat = true

	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color(0.10, 0.10, 0.11)
	_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp.emission_enabled = true
	_lamp.emission = Color(1.0, 0.86, 0.62)
	_lamp.emission_energy_multiplier = 7.0

	_tree = StandardMaterial3D.new()
	_tree.albedo_color = Color(0.10, 0.20, 0.13)
	_tree.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.18, 0.19, 0.21)
	_metal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_sign_a = _sign_material(Color(0.10, 0.55, 0.95))
	_sign_b = _sign_material(Color(0.95, 0.25, 0.55))
	_sign_c = _sign_material(Color(1.0, 0.62, 0.16))

	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.62, 0.60, 0.55, 0.45)
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.albedo_texture = _glow_texture()
	_glow.emission_enabled = true
	_glow.emission_texture = _glow.albedo_texture
	_glow.emission = Color(0.85, 0.78, 0.62)
	_glow.emission_energy_multiplier = 0.42
	_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

func _sign_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.2

	return m

## A facade block: 8 x 8 windows with a mix of lit, dim and dark cells, so the
## buildings read as buildings at night instead of a flat grid of identical squares.
func _window_texture() -> ImageTexture:
	var size := 512
	var cell := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var concrete := Color(0.115, 0.122, 0.148)
	for y in range(size):
		for x in range(size):
			img.set_pixel(x, y, concrete)
	for cy in range(8):
		for cx in range(8):
			var seed_i: int = cx * 31 + cy * 57 + cx * cy * 7
			var kind: float = float(seed_i % 100) / 100.0
			# 0.00-0.38 dark, 0.38-0.52 dim, 0.52-0.86 warm lit, above that cool lit.
			var lit: bool = kind > 0.58
			var warm: bool = kind <= 0.86
			var bright: float = 0.34 + float((seed_i * 13) % 34) / 100.0
			var col := Color(0.0, 0.0, 0.0)
			if lit and warm:
				col = Color(1.0 * bright, 0.84 * bright, 0.58 * bright)
			elif lit:
				col = Color(0.72 * bright, 0.86 * bright, 1.0 * bright)
			# Window frame: 6 px of concrete on every side, a 4 px mullion down the middle.
			var x0: int = cx * cell + 6
			var y0: int = cy * cell + 6
			var x1: int = cx * cell + cell - 7
			var y1: int = cy * cell + cell - 7
			for yy in range(y0, y1):
				for xx in range(x0, x1):
					var mid: int = cx * cell + cell / 2
					if absi(xx - mid) < 2:
						continue
					if lit:
						img.set_pixel(xx, yy, col)
	return ImageTexture.create_from_image(img)

## Radial falloff for the halo around a neon sign.
func _halo_texture() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var dx: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var d: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(d, 2.2)))
	return ImageTexture.create_from_image(img)

## Soft vertical falloff used for the wet-road reflections under every light.
func _glow_texture() -> ImageTexture:
	var w := 8
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var t: float = float(y) / float(h - 1)
		var a: float = pow(1.0 - t, 1.6)
		for x in range(w):
			var dx: float = absf(float(x) / float(w - 1) - 0.5) * 2.0
			var edge: float = clampf(1.0 - dx, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * edge))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------ geometry helpers

func _add(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_scale: float) -> void:
	var n: Vector3 = (b - a).cross(d - a).normalized()
	var ua: Vector2 = Vector2(a.x, a.z) * uv_scale
	var ub: Vector2 = Vector2(b.x, b.z) * uv_scale
	var uc: Vector2 = Vector2(c.x, c.z) * uv_scale
	var ud: Vector2 = Vector2(d.x, d.z) * uv_scale
	_add(st, a, n, ua)
	_add(st, c, n, uc)
	_add(st, b, n, ub)
	_add(st, a, n, ua)
	_add(st, d, n, ud)
	_add(st, c, n, uc)

## A vertical wall from p0 to p1 (both at ground level) with the given height and
## UVs measured in metres so the window grid stays the same size on every building.
func _wall(st: SurfaceTool, p0: Vector3, p1: Vector3, height: float, u0: float) -> void:
	var n: Vector3 = (p1 - p0).normalized().cross(Vector3.UP).normalized()
	if n.length_squared() < 0.01:
		n = Vector3.FORWARD
	var up := Vector3.UP * height
	var width: float = p0.distance_to(p1)
	# One texture tile = 8 windows x 8 floors, about 17.6 m across and 25.6 m up,
	# so a window reads at roughly 2.2 x 3.2 m on the facade.
	var uv0 := Vector2(u0 / 17.6, 0.0)
	var uv1 := Vector2((u0 + width) / 17.6, height / 25.6)
	_add(st, p0, n, uv0)
	_add(st, p0 + up, n, uv1)
	_add(st, p1 + up, n, Vector2(uv1.x, uv1.y))
	_add(st, p0, n, uv0)
	_add(st, p1 + up, n, Vector2(uv1.x, uv1.y))
	_add(st, p1, n, Vector2(uv1.x, 0.0))

func _box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var x0: float = center.x - h.x
	var x1: float = center.x + h.x
	var y0: float = center.y - h.y
	var y1: float = center.y + h.y
	var z0: float = center.z - h.z
	var z1: float = center.z + h.z
	_quad(st, Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0), 0.25)
	_quad(st, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1), 0.25)
	_quad(st, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), 0.25)
	_quad(st, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), 0.25)
	_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), 0.25)
	_quad(st, Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), 0.25)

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
		_add(st, p0, n, Vector2(0, 0))
		_add(st, p2, n, Vector2(0, 1))
		_add(st, p1, n, Vector2(1, 0))
		_add(st, p0, n, Vector2(0, 0))
		_add(st, p3, n, Vector2(0, 1))
		_add(st, p2, n, Vector2(1, 1))

func _cone(st: SurfaceTool, base: Vector3, radius: float, height: float, segments: int) -> void:
	var step: float = TAU / float(segments)
	var apex: Vector3 = base + Vector3(0.0, height, 0.0)
	for i in range(segments):
		var a0: float = step * float(i)
		var a1: float = step * float(i + 1)
		var p0: Vector3 = base + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1: Vector3 = base + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var n: Vector3 = ((p1 - p0).cross(apex - p0)).normalized()
		_add(st, p0, n, Vector2(0, 0))
		_add(st, apex, n, Vector2(0.5, 1))
		_add(st, p1, n, Vector2(1, 0))

# ------------------------------------------------------------------ the street

func _build_road(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hl: float = chunk_length * 0.5
	var y: float = road_height
	# Asphalt on both sides of the raised median.
	for side in [-1.0, 1.0]:
		var inner: float = side * median_width * 0.5
		var outer: float = side * _half_road
		_quad(st, Vector3(minf(inner, outer), y, hl), Vector3(maxf(inner, outer), y, hl), Vector3(maxf(inner, outer), y, -hl), Vector3(minf(inner, outer), y, -hl), 0.25)
	st.set_material(_asphalt)
	st.commit(mesh)

func _build_markings(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var y: float = road_height + 0.008
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lane dashes between the two lanes of each direction.
	for side in [-1.0, 1.0]:
		var lane_x: float = side * (median_width * 0.5 + lane_width)
		var z: float = hl - 1.0
		while z > -hl:
			var z1: float = maxf(-hl, z - 3.0)
			_quad(st, Vector3(lane_x - 0.075, y, z), Vector3(lane_x + 0.075, y, z), Vector3(lane_x + 0.075, y, z1), Vector3(lane_x - 0.075, y, z1), 0.0)
			z -= 8.0
		# Solid edge line at the kerb.
		var edge_x: float = side * (_half_road - 0.35)
		_quad(st, Vector3(edge_x - 0.08, y, hl), Vector3(edge_x + 0.08, y, hl), Vector3(edge_x + 0.08, y, -hl), Vector3(edge_x - 0.08, y, -hl), 0.0)
	# Crosswalk at one end of the chunk, on every second chunk.
	if int(round(absf(global_position.z) / chunk_length)) % 2 == 0:
		var x: float = -_half_road + 0.5
		while x < _half_road - 0.3:
			if absf(x) > median_width * 0.5 + 0.2:
				_quad(st, Vector3(x, y, hl - 0.8), Vector3(x + 0.55, y, hl - 0.8), Vector3(x + 0.55, y, hl - 3.6), Vector3(x, y, hl - 3.6), 0.0)
			x += 1.05
	st.set_material(_white)
	st.commit(mesh)

	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Double yellow line hugging the median on both sides.
	for side in [-1.0, 1.0]:
		for off in [0.22, 0.52]:
			var lx: float = side * (median_width * 0.5 + off)
			_quad(st2, Vector3(lx - 0.07, y, hl), Vector3(lx + 0.07, y, hl), Vector3(lx + 0.07, y, -hl), Vector3(lx - 0.07, y, -hl), 0.0)
	st2.set_material(_yellow)
	st2.commit(mesh)

func _build_kerbs(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kh: float = kerb_height
	# Raised median with a planted top.
	_box(st, Vector3(0.0, kh * 0.5, 0.0), Vector3(median_width, kh, chunk_length))
	# Kerb and sidewalk on both sides.
	for side in [-1.0, 1.0]:
		var inner: float = side * _half_road
		var outer: float = side * (_half_road + sidewalk_width)
		_box(st, Vector3((inner + outer) * 0.5, kh * 0.5, 0.0), Vector3(sidewalk_width, kh, chunk_length))
	st.set_material(_kerb)
	st.commit(mesh)

func _build_buildings(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var z: float = hl
		var u: float = 0.0
		while z > -hl:
			var width: float = _rng.randf_range(9.0, 17.0)
			var depth: float = _rng.randf_range(9.0, 18.0)
			var height: float = _rng.randf_range(11.0, 44.0)
			var setback: float = _rng.randf_range(0.5, 4.0)
			var z1: float = maxf(-hl, z - width)
			var front: float = side * (_half_road + sidewalk_width + setback)
			var back: float = front + side * depth
			_wall(st, Vector3(front, 0.0, z), Vector3(front, 0.0, z1), height, u)
			_wall(st, Vector3(back, 0.0, z1), Vector3(back, 0.0, z), height, u + 3.0)
			# Roof.
			_quad(st, Vector3(minf(front, back), height, z), Vector3(maxf(front, back), height, z), Vector3(maxf(front, back), height, z1), Vector3(minf(front, back), height, z1), 0.12)
			# The side facing along the street, so gaps do not show through.
			_wall(st, Vector3(back, 0.0, z), Vector3(front, 0.0, z), height, u)
			_wall(st, Vector3(front, 0.0, z1), Vector3(back, 0.0, z1), height, u)
			# A darker parapet cap so the roof line reads at a distance.
			_box(st, Vector3((front + back) * 0.5, height + 0.25, (z + z1) * 0.5), Vector3(depth + 0.4, 0.5, width + 0.4))
			u += width + 6.0
			z = z1 - _rng.randf_range(0.4, 2.5)
	# Distant skyline silhouette, two rows, no windows lit on the far one.
	for side in [-1.0, 1.0]:
		var z2: float = hl
		while z2 > -hl:
			var w: float = _rng.randf_range(14.0, 26.0)
			var h: float = _rng.randf_range(30.0, 78.0)
			var d: float = _rng.randf_range(14.0, 30.0)
			var x: float = side * _rng.randf_range(46.0, 78.0)
			_box(st, Vector3(x, h * 0.5, z2 - w * 0.5), Vector3(d, h, w))
			z2 -= w + _rng.randf_range(4.0, 14.0)
	st.set_material(_building)
	st.commit(mesh)

func _build_furniture(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Street lamps on the median, both arms over the carriageway.
	var z: float = hl - 10.0
	while z > -hl:
		_cylinder(st, Vector3(0.0, kerb_height, z), 0.11, 8.4, 6)
		for side in [-1.0, 1.0]:
			_box(st, Vector3(side * 1.6, 8.5, z), Vector3(3.4, 0.16, 0.16))
			_box(st, Vector3(side * 3.2, 8.32, z), Vector3(0.7, 0.22, 0.34))
		z -= 13.5
	# Traffic lights at the chunk ends.
	for zt in [hl - 1.5, -hl + 1.5]:
		for side in [-1.0, 1.0]:
			var px: float = side * (_half_road + 0.8)
			_cylinder(st, Vector3(px, kerb_height, zt), 0.09, 3.6, 5)
			_box(st, Vector3(px - side * 1.5, 3.75, zt), Vector3(3.0, 0.12, 0.12))
			_box(st, Vector3(px - side * 2.9, 3.4, zt), Vector3(0.34, 0.9, 0.28))
	# Bollards along the kerb.
	for side in [-1.0, 1.0]:
		var z3: float = hl - 2.0
		while z3 > -hl:
			_cylinder(st, Vector3(side * (_half_road + 0.55), kerb_height, z3), 0.07, 0.85, 4)
			z3 -= 4.5
	# Trees on the sidewalk.
	for side in [-1.0, 1.0]:
		var z4: float = hl - 8.0
		while z4 > -hl:
			var tx: float = side * (_half_road + 2.4)
			_cylinder(st, Vector3(tx, kerb_height, z4), 0.16, 2.6, 5)
			z4 -= 9.0
	st.set_material(_metal)
	st.commit(mesh)

	# Lamp heads glow, foliage is its own surface.
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z5: float = hl - 10.0
	while z5 > -hl:
		for side in [-1.0, 1.0]:
			_box(st2, Vector3(side * 3.2, 8.28, z5), Vector3(0.66, 0.12, 0.30))
		z5 -= 13.5
	st2.set_material(_lamp)
	st2.commit(mesh)

	var st3 := SurfaceTool.new()
	st3.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var z6: float = hl - 8.0
		while z6 > -hl:
			var tx: float = side * (_half_road + 2.4)
			_cone(st3, Vector3(tx, 2.2, z6), 1.5, 2.8, 6)
			_cone(st3, Vector3(tx, 3.4, z6), 1.1, 2.2, 6)
			z6 -= 9.0
	st3.set_material(_tree)
	st3.commit(mesh)

	# Lit shop signs and billboards on the building faces.
	var signs := [_sign_a, _sign_b, _sign_c]
	for side in [-1.0, 1.0]:
		for i in range(3):
			var mat: StandardMaterial3D = signs[i]
			var st4 := SurfaceTool.new()
			st4.begin(Mesh.PRIMITIVE_TRIANGLES)
			var sz: float = hl - 7.0 - float(i) * 12.0
			var sx: float = side * (_half_road + sidewalk_width + 0.15)
			var h0: float = _rng.randf_range(4.0, 12.0)
			var w: float = _rng.randf_range(3.4, 6.0)
			var hh: float = _rng.randf_range(1.6, 3.0)
			var n: Vector3 = Vector3(-side, 0.0, 0.0)
			# Three neon bars with gaps between them, not one flat rectangle.
			var bars: int = 3
			var gap: float = hh * 0.18
			var bar_h: float = (hh - gap * float(bars - 1)) / float(bars)
			for b_i in range(bars):
				var by: float = h0 + float(b_i) * (bar_h + gap)
				var bar_w: float = w * (1.0 if b_i == 1 else 0.72)
				var cx0: float = sz - bar_w * 0.5
				var cx1: float = sz + bar_w * 0.5
				var a := Vector3(sx, by, cx0)
				var b := Vector3(sx, by, cx1)
				var c := Vector3(sx, by + bar_h, cx1)
				var d := Vector3(sx, by + bar_h, cx0)
				_add(st4, a, n, Vector2(0, 0))
				_add(st4, c, n, Vector2(1, 1))
				_add(st4, b, n, Vector2(1, 0))
				_add(st4, a, n, Vector2(0, 0))
				_add(st4, d, n, Vector2(0, 1))
				_add(st4, c, n, Vector2(1, 1))
			st4.set_material(mat)
			st4.commit(mesh)
			# Soft halo in front of the sign, only where the quality can afford it.
			if _quality_level() > 0:
				var st5 := SurfaceTool.new()
				st5.begin(Mesh.PRIMITIVE_TRIANGLES)
				var ox: float = -side * 0.35
				var hw: float = w * 0.95
				var hh2: float = hh * 1.25
				var hy: float = h0 + hh * 0.5
				var q0 := Vector3(sx + ox, hy - hh2 * 0.5, sz - hw)
				var q1 := Vector3(sx + ox, hy - hh2 * 0.5, sz + hw)
				var q2 := Vector3(sx + ox, hy + hh2 * 0.5, sz + hw)
				var q3 := Vector3(sx + ox, hy + hh2 * 0.5, sz - hw)
				var hn: Vector3 = Vector3(-side, 0.0, 0.0)
				_add(st5, q0, hn, Vector2(0, 0))
				_add(st5, q2, hn, Vector2(1, 1))
				_add(st5, q1, hn, Vector2(1, 0))
				_add(st5, q0, hn, Vector2(0, 0))
				_add(st5, q3, hn, Vector2(0, 1))
				_add(st5, q2, hn, Vector2(1, 1))
				var halo := _sign_material(mat.albedo_color)
				halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				halo.albedo_texture = _halo_texture()
				halo.albedo_color = Color(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b, 0.35)
				halo.emission_energy_multiplier = 0.9
				halo.emission_texture = halo.albedo_texture
				halo.cull_mode = BaseMaterial3D.CULL_DISABLED
				halo.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				st5.set_material(halo)
				st5.commit(mesh)

func _build_glow(mesh: ArrayMesh) -> void:
	var hl: float = chunk_length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y: float = road_height + 0.02
	# Wet-road reflection under every lamp arm: an additive streak that fades out.
	var z: float = hl - 10.0
	while z > -hl:
		for side in [-1.0, 1.0]:
			var x: float = side * 3.2
			var a := Vector3(x - 0.55, y, z + 1.2)
			var b := Vector3(x + 0.55, y, z + 1.2)
			var c := Vector3(x + 0.55, y, z - 7.0)
			var d := Vector3(x - 0.55, y, z - 7.0)
			_add(st, a, Vector3.UP, Vector2(0, 0))
			_add(st, c, Vector3.UP, Vector2(1, 1))
			_add(st, b, Vector3.UP, Vector2(1, 0))
			_add(st, a, Vector3.UP, Vector2(0, 0))
			_add(st, d, Vector3.UP, Vector2(0, 1))
			_add(st, c, Vector3.UP, Vector2(1, 1))
		z -= 13.5
	# A warm wash spilling from each sign onto the asphalt.
	for side in [-1.0, 1.0]:
		for i in range(3):
			var sz: float = hl - 7.0 - float(i) * 12.0
			var x0: float = side * (_half_road - 0.2)
			var x1: float = side * (_half_road - 3.4)
			var a2 := Vector3(x0, y, sz - 3.0)
			var b2 := Vector3(x1, y, sz - 3.0)
			var c2 := Vector3(x1, y, sz + 3.0)
			var d2 := Vector3(x0, y, sz + 3.0)
			_add(st, a2, Vector3.UP, Vector2(0, 0))
			_add(st, c2, Vector3.UP, Vector2(1, 1))
			_add(st, b2, Vector3.UP, Vector2(1, 0))
			_add(st, a2, Vector3.UP, Vector2(0, 0))
			_add(st, d2, Vector3.UP, Vector2(0, 1))
			_add(st, c2, Vector3.UP, Vector2(1, 1))
	st.set_material(_glow)
	st.commit(mesh)
