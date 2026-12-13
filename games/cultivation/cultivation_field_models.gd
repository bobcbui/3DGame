extends RefCounted
## Builds reusable local-space meshes. Placement, gameplay and collisions belong to the caller.

enum Model { PINE, BROADLEAF, WILLOW, STONES, GRASS, FLOWERS, CRATE }

const TREE_SHADER := preload("res://games/cultivation/assets/meadow_tree.gdshader")
const GRASS_SHADER := preload("res://games/cultivation/assets/grass.gdshader")
const NAMES := ["MountainPine", "Broadleaf", "LakesideWillow", "StoneCluster", "FieldGrass", "Wildflowers", "SupplyCrate"]
const PINE := [Color("254b50"), Color("81ae96")]
const BROADLEAF := [Color("425f48"), Color("c1b66e")]
const WILLOW := [Color("3c695d"), Color("aaca82")]
const BARK := Color("645143")
const VARIANTS := 3

static var _library: MeshLibrary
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
	if _library == null:
		_library = load("res://games/cultivation/assets/models/landscape.res")
	return _library.get_item_mesh(model * VARIANTS + posmod(variation, VARIANTS))

static func source_mesh(model: Model, variation := 0) -> ArrayMesh:
	var key := Vector2i(model, posmod(variation, VARIANTS))
	if _meshes.has(key):
		return _meshes[key]
	_prepare_materials()
	if model == Model.WILLOW:
		var imported_willow := _willow_asset_mesh(key.y)
		if imported_willow != null:
			_meshes[key] = imported_willow
			return imported_willow
	var rng := RandomNumberGenerator.new()
	rng.seed = 39121 + key.x * 8821 + key.y * 3719
	var geometry := Builder.new()
	var material: Material = _solid_paint
	match model:
		Model.PINE, Model.BROADLEAF, Model.WILLOW:
			_tree(geometry, rng, model)
			material = _tree_paint
		Model.STONES:
			_stones(geometry, rng, key.y)
			var stone := ShaderMaterial.new()
			stone.shader = preload("res://engine/rendering/landscape/field_stone.gdshader")
			stone.set_shader_parameter("stone_paint", preload("res://games/cultivation/assets/yunling_limestone.webp"))
			stone.set_shader_parameter("lichen", 1.0 if key.y == 0 else 0.12)
			stone.set_shader_parameter("polish", 1.0 if key.y == 2 else 0.0)
			material = stone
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

static func _willow_asset_mesh(variation: int) -> ArrayMesh:
	var path := "res://games/cultivation/assets/models/lakeside_willow/lakeside_willow_%d.glb" % variation
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(ProjectSettings.globalize_path(path), state)
	if error != OK:
		push_warning("Could not read Blender willow asset %s (%s)" % [path, error_string(error)])
		return null
	var instance := document.generate_scene(state)
	if instance == null:
		return null
	var source := _find_mesh_instance(instance)
	if source == null or not source.mesh is ArrayMesh:
		instance.free()
		return null
	var result := (source.mesh as ArrayMesh).duplicate(true) as ArrayMesh
	for surface in result.get_surface_count():
		result.surface_set_material(surface, _tree_paint)
	result.resource_name = "%s_%d" % [NAMES[Model.WILLOW], variation + 1]
	instance.free()
	return result

static func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null

static func stone_placement(spot: Vector2, height: float, normal: Vector3, angle: float, size: float) -> Transform3D:
	var frame := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, angle)
	var foot := Vector3(spot.x, height, spot.y) - normal * (0.045 * size)
	return Transform3D(frame.scaled(Vector3.ONE * size), foot)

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
	batch_mesh(parent, NAMES[model], mesh(model, variation), placements, sight)

static func batch_mesh(parent: Node3D, title: String, geometry: Mesh, placements: Array[Transform3D], sight: float,
		paint: Material = null) -> void:
	if placements.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = geometry
	instances.instance_count = placements.size()
	for i in placements.size():
		instances.set_instance_transform(i, placements[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = instances
	node.material_override = paint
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
		if willow:
			_willow_bough(g, rng, tip, forward, spread, palette)
			continue
		var crown := Vector3(spread, spread * (0.30 if pine else 0.66), spread * 0.86)
		_crown(g, tip, crown, palette, rng)
		for cluster in (3 if pine else 4):
			var swing := (cluster - 1.3) * 0.58
			var fringe := tip + forward * (0.34 + absf(swing) * 0.22) + side * swing * spread
			fringe.y += rng.randf_range(-0.13, 0.23)
			var extent := crown * rng.randf_range(0.35, 0.57)
			_crown(g, fringe, extent, palette, rng, 9, 4)
			for twig in 4:
				var axis := (forward + side * (twig * 0.46 - 0.69)).normalized()
				var start := fringe + axis * extent.x * 0.67
				var spray_length := rng.randf_range(0.27, 0.47)
				_leaf_spray(g, start, axis, spray_length, model, palette)
	if willow:
		for i in 3:
			var angle := phase + TAU * i / 3.0
			_willow_bough(g, rng, trunk[-1], Vector3(cos(angle), 0, sin(angle)), 0.76, palette)
		return
	var crown_peak := Vector3(0.82, 0.45, 0.77) if pine else Vector3(1.29, 0.87, 1.11)
	_crown(g, trunk[-1] + Vector3.UP * 0.24, crown_peak, palette, rng)

# Each hanging spray grows from a visible twig. Open space between boughs
# shows sky and branches through the canopy from either bank of the lake.
static func _willow_bough(g: Builder, rng: RandomNumberGenerator, tip: Vector3, forward: Vector3, spread: float, palette: Array) -> void:
	var side := forward.cross(Vector3.UP)
	for fork in range(-1, 2):
		var axis := (forward + side * (fork * 0.86 + rng.randf_range(-0.15, 0.15))).normalized()
		var length := spread * rng.randf_range(0.77, 1.20)
		var elbow := tip + (axis * 0.46 + Vector3.UP * 0.27) * length
		var end := tip + (axis + Vector3.UP * rng.randf_range(0.04, 0.24)) * length
		_tube(g, [tip, elbow, end], [0.035, 0.021, 0.004], 5, BARK)
		for spray in 5:
			var t := (spray + rng.randf_range(0.12,0.86)) / 5.0
			var start := tip.lerp(elbow, 2.0*t) if t < 0.5 else elbow.lerp(end, 2.0*t-1.0)
			var lateral := -1.0 if spray % 2 == 0 else 1.0
			var fall := rng.randf_range(0.86, 1.58) * (0.73 + 0.33*t)
			_leaf_spray(g, start, (axis + side * lateral * 0.72).normalized(), fall, Model.WILLOW, palette)

static func _leaf_spray(g: Builder, start: Vector3, axis: Vector3, length: float, model: Model, palette: Array) -> void:
	var across := axis.cross(Vector3.UP)
	var willow := model == Model.WILLOW
	var needle := model == Model.PINE
	var prev := start
	for i in range(1, 8):
		var t := i / 7.0
		var point := start + length * (axis * (0.39 if willow else 1.0) * t + Vector3.UP * (0.16 * sin(t * PI) - (0.97 if willow else 0.26) * t * t))
		var stem := across * 0.012 * (1.15 - t * 0.5)
		var tone: Color = palette[0].lerp(palette[1], 0.36 + t * 0.53)
		var uv := Vector2(0.95, t)
		g.quad(g.vertex(prev - stem, Vector3.UP, tone, uv), g.vertex(prev + stem, Vector3.UP, tone, uv),
				g.vertex(point + stem, Vector3.UP, tone, uv), g.vertex(point - stem, Vector3.UP, tone, uv))
		for side: float in [-1.0, 1.0]:
			var width := 0.018 if needle else (0.031 if willow else 0.068)
			var tip := point + across * side * (0.12 if willow else 0.23) + axis * 0.075 + Vector3.UP * (-0.26 if willow else (0.055 if needle else -0.08))
			var mid := point.lerp(tip, 0.52)
			var edge := axis * width
			g.quad(g.vertex(point, Vector3.UP, tone.darkened(0.12), uv), g.vertex(mid + edge, Vector3.UP, tone, uv),
					g.vertex(tip, Vector3.UP, tone.lightened(0.12), Vector2(1.0,t)), g.vertex(mid - edge, Vector3.UP, tone, uv))
		prev = point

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

# Blocky granite, dipping slate and water-worn cobbles share one indexed surface per cluster.
static func _stones(g: Builder, rng: RandomNumberGenerator, kind: int) -> void:
	var dimensions: Vector3 = [Vector3(0.58, 0.72, 0.50), Vector3(0.83, 0.44, 0.48), Vector3(0.57, 0.36, 0.44)][kind]
	var count: int = [5, 5, 7][kind]
	for i in count:
		var angle := i * 2.399 + rng.randf_range(-0.28, 0.28)
		var offset := Vector3(cos(angle), 0, sin(angle)) * (0.12 if i == 0 else 0.58 + 0.085 * i)
		var size := dimensions * (1.0 if i == 0 else rng.randf_range(0.24, 0.67))
		_stone(g, offset, size, rng, kind)

static func _stone(g: Builder, center: Vector3, size: Vector3, rng: RandomNumberGenerator, kind: int) -> void:
	var sides: int = [9, 10, 12][kind]
	var rock: Color = [Color("7b837d"), Color("617379"), Color("788583")][kind]
	rock = rock.lerp(Color("9c937f"), rng.randf_range(0.0, 0.24))
	var profile: Array = [
		[Vector2(-0.30, 0.82), Vector2(0.12, 1.0), Vector2(0.61, 0.89), Vector2(0.88, 0.70), Vector2(1.04, 0.35)],
		[Vector2(-0.27, 0.79), Vector2(0.14, 1.0), Vector2(0.39, 0.92), Vector2(0.46, 1.02), Vector2(0.78, 0.90), Vector2(0.89, 0.60)],
		[Vector2(-0.32, 0.66), Vector2(0.04, 0.94), Vector2(0.32, 1.0), Vector2(0.65, 0.86), Vector2(0.89, 0.59), Vector2(1.0, 0.24)]
	][kind]
	var rings: Array[PackedVector3Array] = []
	var phase := rng.randf() * TAU
	var tilt := rng.randf_range(0.09, 0.26)
	for level: Vector2 in profile:
		var ring := PackedVector3Array()
		for side in sides:
			var a := phase + TAU * side / sides
			var radius := level.y * (1.0 + 0.12 * sin(3.0 * a + phase) + 0.07 * cos(5.0 * a - level.x))
			var offset := Vector3(cos(a) * radius + 0.12 * level.x, level.x + tilt * cos(a) * radius, sin(a) * radius)
			ring.append(center + size * offset)
		rings.append(ring)
	for layer in range(1, rings.size()):
		for side in sides:
			var next := (side + 1) % sides
			var a := rings[layer - 1][side]
			var b := rings[layer - 1][next]
			var c := rings[layer][next]
			var d := rings[layer][side]
			var upper := float(layer) / (rings.size() - 1)
			var tone := rock.darkened(0.22 * (1.0 - upper)).lightened(0.06 * upper)
			if kind == 1 and layer == 3:
				tone = tone.lerp(Color("afad96"), 0.66)
			if kind == 0 and upper > 0.65:
				tone = tone.lerp(Color("9caa75"), maxf(0.0, sin(phase + side * 0.73)) * 0.56)
			var normal := (c - a).cross(b - a).normalized()
			var indices := PackedInt32Array()
			for p: Vector3 in [a, b, c, d]:
				var n := normal
				if kind == 2:
					var local := (p - center) / size
					n = normal.lerp((Vector3(local.x, (local.y - 0.27) * 2.0, local.z) / size).normalized(), 0.80).normalized()
				indices.append(g.vertex(p, n, tone))
			g.quad(indices[0], indices[1], indices[2], indices[3])
	var cap := center + size * Vector3(0.12, profile[-1].x + 0.04, 0.0)
	for side in sides:
		var next := (side + 1) % sides
		var top_color := rock.lerp(Color("a9af87"), 0.44 if kind == 0 else 0.16)
		g.face(cap, rings[-1][side], rings[-1][next], top_color)
		g.face(center - Vector3.UP * size.y * 0.34, rings[0][next], rings[0][side], rock.darkened(0.22))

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
		for side: float in [-1, 1]:
			var mid := foot.lerp(top,0.35 if side < 0 else 0.60)
			var axis := Vector3(cos(angle+side),0,sin(angle+side))
			var tip_leaf := mid + axis*0.072 + Vector3.UP*0.055
			var width := axis.cross(Vector3.UP)*0.017
			var keel := mid.lerp(tip_leaf,0.48)+Vector3.UP*0.009
			g.face(mid,keel+width,tip_leaf,Color("799c61"))
			g.face(mid,tip_leaf,keel-width,Color("517c56"))
		for i in 5:
			var a := TAU * float(i) / 5.0 + angle
			var axis := Vector3(cos(a), 0, sin(a))
			var span := axis.cross(Vector3.UP)
			var left := top + axis * 0.039 - span * 0.023 + Vector3.UP * 0.015
			var right := top + axis * 0.039 + span * 0.023 + Vector3.UP * 0.015
			var tip := top + axis * rng.randf_range(0.064, 0.074) + Vector3.UP * 0.022
			var keel := top.lerp(tip,.60) - Vector3.UP*.006
			var rim_a := left.lerp(tip,.64) + span*.006 + Vector3.UP*.008
			var rim_b := right.lerp(tip,.64) - span*.006 + Vector3.UP*.008
			g.face(top,left,keel,petal.darkened(.14))
			g.face(top,keel,right,petal.darkened(.06))
			g.face(left,rim_a,keel,petal)
			g.face(keel,rim_a,tip,petal.lightened(.14))
			g.face(keel,tip,rim_b,petal.lightened(.22))
			g.face(keel,rim_b,right,petal.lightened(.08))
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
