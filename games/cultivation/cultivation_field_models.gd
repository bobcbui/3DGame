extends RefCounted
## Builds reusable local-space meshes. Placement, gameplay and collisions belong to the caller.

enum Model { PINE, BROADLEAF, WILLOW, STONES, GRASS, FLOWERS, CRATE }

const TREE_SHADER := preload("res://games/cultivation/assets/meadow_tree.gdshader")
const GRASS_SHADER := preload("res://games/cultivation/assets/grass.gdshader")
const NAMES := ["MountainPine", "Broadleaf", "LakesideWillow", "StoneCluster", "FieldGrass", "Wildflowers", "SupplyCrate"]
const PINE := [Color("294945"), Color("779f79")]
const BROADLEAF := [Color("37574a"), Color("99ad6b")]
const WILLOW := [Color("405b3d"), Color("a8b879")]
const BARK := Color("645143")
const VARIANTS := 3

static var _meshes: Dictionary[Vector2i, ArrayMesh] = {}
static var _tree_paint: ShaderMaterial
static var _grass_paint: ShaderMaterial
static var _solid_paint: StandardMaterial3D
static var _petal_paint: StandardMaterial3D

class Builder extends RefCounted:
	var surface := SurfaceTool.new()
	var vertex_count := 0

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vertex(point: Vector3, normal: Vector3, color: Color, uv := Vector2.ZERO) -> int:
		surface.set_color(color)
		surface.set_normal(normal)
		surface.set_uv(uv)
		surface.add_vertex(point)
		vertex_count += 1
		return vertex_count - 1

	func triangle(a: int, b: int, c: int) -> void:
		surface.add_index(a)
		surface.add_index(b)
		surface.add_index(c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		triangle(a, b, c)
		triangle(a, c, d)

	func face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		triangle(vertex(a, n, color), vertex(b, n, color), vertex(c, n, color))

	func finish(material: Material) -> ArrayMesh:
		surface.set_material(material)
		return surface.commit()

static func mesh(model: Model, variation := 0) -> ArrayMesh:
	var key := Vector2i(model, posmod(variation, VARIANTS))
	if _meshes.has(key):
		return _meshes[key]
	_prepare_materials()
	var rng := RandomNumberGenerator.new()
	rng.seed = 39121 + key.x * 8821 + key.y * 3719
	var geometry := Builder.new()
	var material: Material = _solid_paint
	match model:
		Model.PINE, Model.BROADLEAF, Model.WILLOW:
			_tree(geometry, rng, model)
			material = _tree_paint
		Model.STONES:
			_stones(geometry, rng)
		Model.GRASS:
			_grass(geometry, rng)
			material = _grass_paint
		Model.FLOWERS:
			_flowers(geometry, rng, key.y)
			material = _petal_paint
		Model.CRATE:
			_crate(geometry, rng)
	var result := geometry.finish(material)
	result.resource_name = "%s_%d" % [NAMES[model], key.y + 1]
	_meshes[key] = result
	return result

static func place(parent: Node3D, model: Model, point: Vector3, size := Vector3.ONE, yaw := 0.0,
		variation := 0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = NAMES[model]
	node.mesh = mesh(model, variation)
	node.position = point
	node.scale = size
	node.rotation.y = yaw
	parent.add_child(node, true)
	return node

static func batch(parent: Node3D, model: Model, placements: Array[Transform3D], variation := 0,
		sight := 44.0) -> void:
	if placements.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh(model, variation)
	instances.instance_count = placements.size()
	for i in placements.size():
		instances.set_instance_transform(i, placements[i])
	var node := MultiMeshInstance3D.new()
	node.name = NAMES[model]
	node.multimesh = instances
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = sight
	node.visibility_range_end_margin = 4.0
	parent.add_child(node, true)

static func _prepare_materials() -> void:
	if _solid_paint != null:
		return
	_tree_paint = ShaderMaterial.new()
	_tree_paint.shader = TREE_SHADER
	_grass_paint = ShaderMaterial.new()
	_grass_paint.shader = GRASS_SHADER
	_solid_paint = StandardMaterial3D.new()
	_solid_paint.vertex_color_use_as_albedo = true
	_solid_paint.roughness = 0.93
	_petal_paint = _solid_paint.duplicate()
	_petal_paint.cull_mode = BaseMaterial3D.CULL_DISABLED

static func _tree(g: Builder, rng: RandomNumberGenerator, model: Model) -> void:
	var pine := model == Model.PINE
	var willow := model == Model.WILLOW
	var palette := PINE if pine else (WILLOW if willow else BROADLEAF)
	var lean := rng.randf_range(-0.68, 0.72)
	var bend := rng.randf_range(-0.32, 0.53)
	var trunk := [Vector3(0, -0.19, 0), Vector3(-0.04, 0.38, 0), Vector3(-lean * 0.26, 1.55, bend * 0.19),
		Vector3(lean * 0.32, 2.68, bend * 0.52), Vector3(lean, 3.79, bend),
		Vector3(lean + 0.47, 4.75 if pine else 4.18, bend + 0.19)]
	_tube(g, trunk, [0.39, 0.31, 0.235, 0.18, 0.112, 0.033], 9, BARK)
	for i in 5:
		var angle := TAU * float(i) / 5.0 + rng.randf_range(-0.26, 0.26)
		var root := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.56, 0.78)
		_tube(g, [Vector3.UP * 0.43, root * 0.55 + Vector3.UP * 0.09, root - Vector3.UP * 0.06],
			[0.13, 0.10, 0.026], 6, BARK)
	var phase := rng.randf_range(0.0, TAU)
	var arms := 7 if pine else 6
	for i in arms:
		var angle := phase + i * 2.399 + rng.randf_range(-0.30, 0.30)
		var forward := Vector3(cos(angle), 0, sin(angle))
		var side := forward.cross(Vector3.UP)
		var t := float(i) / float(arms - 1)
		var base: Vector3 = trunk[2].lerp(trunk[4], t * (1.0 if pine else 0.60))
		var length := (lerpf(1.84, 0.73, t) if pine else 1.57) * rng.randf_range(0.78, 1.17)
		var elbow := base + forward * length * 0.61 + side * 0.16 + Vector3.UP * 0.28
		var tip := base + forward * length + side * 0.23 + Vector3.UP * (0.71 if pine else 1.12)
		_tube(g, [base, elbow, tip], [lerpf(0.14, 0.073, t), 0.070, 0.027], 7, BARK)
		var spread := (lerpf(1.24, 0.69, t) if pine else 1.17) * rng.randf_range(0.88, 1.15)
		var crown := Vector3(spread, spread * (0.30 if pine else 0.66), spread * 0.86)
		_crown(g, tip, crown, palette, rng)
		for cluster in (3 if pine else 4):
			var swing := (cluster - 1.3) * 0.58
			var fringe := tip + forward * (0.34 + absf(swing) * 0.22) + side * swing * spread
			fringe.y += rng.randf_range(-0.13, 0.23)
			var extent := crown * rng.randf_range(0.35, 0.57)
			if willow:
				fringe.y -= rng.randf_range(0.49, 0.91)
				extent.y = rng.randf_range(0.69, 1.08)
			_crown(g, fringe, extent, palette, rng, 9, 4)
	var crown_peak := Vector3(0.82, 0.45, 0.77) if pine else Vector3(1.29, 0.87, 1.11)
	_crown(g, trunk[-1] + Vector3.UP * 0.24, crown_peak, palette, rng)

static func _tube(g: Builder, points: Array, radii: Array, sides: int, bark: Color) -> void:
	var first := g.vertex_count
	for row in points.size():
		var point: Vector3 = points[row]
		var axis: Vector3 = (points[mini(row + 1, points.size() - 1)] - points[maxi(row - 1, 0)]).normalized()
		var tangent := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.91 else Vector3.RIGHT).normalized()
		var cross := tangent.cross(axis)
		for side in sides:
			var angle := TAU * float(side) / float(sides)
			var normal := tangent * cos(angle) + cross * sin(angle)
			var grain := 0.84 + 0.11 * sin(angle * 3.0 + row * 0.17) + 0.09 * cos(angle)
			g.vertex(point + normal * float(radii[row]), normal, bark * grain)
		if row > 0:
			_join_rings(g, first + (row - 1) * sides, sides)

static func _crown(g: Builder, center: Vector3, size: Vector3, paint: Array, rng: RandomNumberGenerator,
		sides := 14, rings := 6) -> void:
	var phase := rng.randf_range(0.0, TAU)
	var first := g.vertex_count
	var dark: Color = paint[0]
	var light: Color = paint[1]
	for row in range(rings + 1):
		var latitude := lerpf(-PI * 0.499, PI * 0.499, float(row) / float(rings))
		var height := sin(latitude)
		var span := cos(latitude)
		for side in sides:
			var angle := TAU * float(side) / float(sides)
			var shape := _crown_edge(angle, height, phase)
			var radial := Vector3(cos(angle) * span, height, sin(angle) * span)
			var point := radial * Vector3(shape, 1.0, shape)
			point.y += span * 0.12 * sin(angle * 3.0 + phase)
			var tone := clampf(0.40 + 0.35 * height + 0.13 * cos(angle - phase) + 0.09 * sin(angle * 5.0 + phase), 0.0, 1.0)
			g.vertex(center + point * size, radial, dark.lerp(light, tone), Vector2(0.82, tone))
		if row > 0:
			_join_rings(g, first + (row - 1) * sides, sides)
	var spray_count := sides * (2 if rings > 4 else 1)
	for i in spray_count:
		var angle := TAU * float(i) / float(spray_count) + rng.randf_range(-0.17, 0.17)
		var height := rng.randf_range(-0.54, 0.62)
		var span := sqrt(1.0 - height * height)
		var along := Vector3(cos(angle), 0, sin(angle))
		var across := along.cross(Vector3.UP)
		var offset := along * span * _crown_edge(angle, height, phase)
		offset.y = height + span * 0.12 * sin(angle * 3.0 + phase)
		var anchor := center + offset * size
		var normal := (along * 0.53 + Vector3.UP * (0.42 + height)).normalized()
		var tone := clampf(0.57 + height * 0.30 + rng.randf_range(-0.13, 0.18), 0.0, 1.0)
		var spray := size.x * rng.randf_range(0.15, 0.29)
		for fan: float in [-1.0, 0.0, 1.0]:
			var tip := anchor + (along + across * fan * 0.49 - Vector3.UP * (0.20 + absf(fan) * 0.19)) * spray
			var middle := anchor.lerp(tip, 0.58) + Vector3.UP * (spray * 0.15)
			var width := across * spray * (0.19 - absf(fan) * 0.05)
			var uv := Vector2(0.88, tone)
			var a := g.vertex(anchor, normal, dark.lerp(light, tone - 0.15), uv)
			var b := g.vertex(middle - width, normal, dark.lerp(light, tone), uv)
			var c := g.vertex(tip, normal, dark.lerp(light, minf(1.0, tone + 0.15)), Vector2(1.0, tone))
			var d := g.vertex(middle + width, normal, dark.lerp(light, tone), uv)
			g.quad(a, b, c, d)

static func _crown_edge(angle: float, height: float, phase: float) -> float:
	return 1.0 + 0.15 * sin(angle * 3.0 + phase + height) + 0.087 * cos(angle * 5.0 - phase) \
		+ 0.035 * sin(angle * 10.0 + phase + height * 2.0)

static func _join_rings(g: Builder, start: int, sides: int) -> void:
	for side in sides:
		var a := start + side
		var b := start + (side + 1) % sides
		g.quad(a, b, b + sides, a + sides)

static func _stones(g: Builder, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var size := Vector3(rng.randf_range(0.45, 0.63), rng.randf_range(0.33, 0.55), rng.randf_range(0.34, 0.56))
		var angle := i * 2.399 + rng.randf()
		var center := Vector3(cos(angle), 0, sin(angle)) * (0.28 + i * 0.18)
		if i > 0:
			size *= rng.randf_range(0.32, 0.62)
		_stone(g, center, size, rng)

static func _stone(g: Builder, center: Vector3, size: Vector3, rng: RandomNumberGenerator) -> void:
	var rings: Array[PackedVector3Array] = []
	var phase := rng.randf_range(0.0, TAU)
	var base := Color("777d78").lerp(Color("556764"), rng.randf())
	var moss := Color("8c9870")
	for level: Vector2 in [Vector2(-0.15, 0.79), Vector2(0.22, 1.0), Vector2(0.62, 0.83), Vector2(0.95, 0.43)]:
		var ring := PackedVector3Array()
		for side in 7:
			var angle := phase + TAU * side / 7.0
			var edge := level.y * rng.randf_range(0.88, 1.12)
			ring.append(center + size * Vector3(cos(angle) * edge, level.x + rng.randf_range(-0.12, 0.10), sin(angle) * edge))
		rings.append(ring)
	for layer in range(1, rings.size()):
		var bottom := rings[layer - 1]
		var top := rings[layer]
		for side in 7:
			var next := (side + 1) % 7
			var paint := base.lerp(moss, rng.randf_range(0.35, 0.65) if layer == 3 else 0.04)
			paint *= rng.randf_range(0.83, 1.18)
			g.face(bottom[side], bottom[next], top[next], paint)
			g.face(bottom[side], top[next], top[side], paint * 1.035)
	for side in 7:
		g.face(center + Vector3.UP * size.y * 0.96, rings[-1][side], rings[-1][(side + 1) % 7], moss * rng.randf_range(0.88, 1.05))

static func _grass(g: Builder, rng: RandomNumberGenerator) -> void:
	for i in 11:
		var angle := i * 2.399 + rng.randf_range(-0.38, 0.38)
		var axis := Vector3(cos(angle), 0, sin(angle))
		var cross := axis.cross(Vector3.UP)
		var root := axis * rng.randf_range(0.015, 0.16)
		var height := rng.randf_range(0.16, 0.35)
		var sweep := height * rng.randf_range(0.30, 0.79)
		var width := rng.randf_range(0.012, 0.023)
		var shade := Color(rng.randf_range(0.78, 0.99), 0.94, 0.82)
		var start := g.vertex_count
		for section: Vector2 in [Vector2(0.0, 0.55), Vector2(0.46, 1.0), Vector2(0.78, 0.51)]:
			var center := root + Vector3.UP * height * section.x + axis * sweep * section.x * section.x
			for side: float in [-1.0, 1.0]:
				g.vertex(center + cross * width * section.y * side, Vector3.UP, shade, Vector2(0.5 + 0.5 * side, section.x))
		g.quad(start, start + 1, start + 3, start + 2)
		g.quad(start + 2, start + 3, start + 5, start + 4)
		g.triangle(start + 4, start + 5, g.vertex(root + Vector3.UP * height + axis * sweep, Vector3.UP, shade, Vector2(0.5, 1)))

static func _flowers(g: Builder, rng: RandomNumberGenerator, variation: int) -> void:
	var petal: Color = [Color("f1e5bd"), Color("ceaaa7"), Color("abb7db")][variation]
	for stalk in 3:
		var angle := stalk * 2.399 + rng.randf()
		var foot := Vector3(cos(angle), -0.015, sin(angle)) * 0.09
		var top := foot * 1.35 + Vector3.UP * rng.randf_range(0.24, 0.37)
		_tube(g, [foot, foot.lerp(top, 0.65), top], [0.013, 0.009, 0.007], 4, Color("71855b"))
		for i in 5:
			var a := TAU * float(i) / 5.0 + angle
			var axis := Vector3(cos(a), 0, sin(a))
			var span := axis.cross(Vector3.UP)
			var left := top + axis * 0.039 - span * 0.023 + Vector3.UP * 0.015
			var right := top + axis * 0.039 + span * 0.023 + Vector3.UP * 0.015
			var tip := top + axis * rng.randf_range(0.064, 0.074) + Vector3.UP * 0.022
			g.face(top, left, right, petal.darkened(0.12))
			g.face(left, tip, right, petal)
		_box(g, top + Vector3.UP * 0.014, Vector3(0.037, 0.024, 0.037), Color("dfb16b"))

static func _crate(g: Builder, rng: RandomNumberGenerator) -> void:
	var wood := Color("947455").lerp(Color("735f4b"), rng.randf())
	var frame := wood.darkened(0.26)
	var iron := Color("655f53")
	_box(g, Vector3(0, 0.47, 0), Vector3(0.91, 0.89, 0.88), frame.darkened(0.15))
	for i in 4:
		var height := 0.14 + i * 0.23
		var board := wood * rng.randf_range(0.90, 1.12)
		for side: float in [-1.0, 1.0]:
			_box(g, Vector3(0, height, side * 0.458), Vector3(0.96, 0.217, 0.056), board)
			_box(g, Vector3(side * 0.468, height, 0), Vector3(0.056, 0.217, 0.93), board.darkened(0.08))
		_box(g, Vector3((i - 1.5) * 0.238, 0.96, 0), Vector3(0.225, 0.055, 0.973), board.lightened(0.09))
	for x: float in [-0.43, 0.43]:
		for z: float in [-0.44, 0.44]:
			_box(g, Vector3(x, 0.48, z), Vector3(0.13, 0.97, 0.13), frame)
			for y: float in [0.16, 0.82]:
				_box(g, Vector3(x, y, z + signf(z) * 0.069), Vector3(0.044, 0.044, 0.016), iron)
	_box(g, Vector3(0, 0.55, 0.496), Vector3(0.29, 0.102, 0.022), frame.darkened(0.22))

static func _box(g: Builder, center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for normal: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var u := normal.cross(Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD)
		var v := u.cross(normal)
		var origin := center + normal * half
		var du := u * half
		var dv := v * half
		var paint := color * (0.93 + 0.08 * normal.y + 0.05 * normal.x)
		g.face(origin - du - dv, origin + du - dv, origin + du + dv, paint)
		g.face(origin - du - dv, origin + du + dv, origin - du + dv, paint)
