extends RefCounted
## An oak canopy, forked bole and wave-worn granite, each extracted once.
## All dimensions are metres. Planting coordinates are (east, south, scale).

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Leaves := preload("res://games/sdf/grove_leaves.gdshader")
const Surface := preload("res://games/sdf/grove_surface.gdshader")

const TREES := [
	Vector3(-5.3, 15.0, 1.08), Vector3(-7.8, 12.7, 0.72), Vector3(-4.2, 8.9, 0.70),
	Vector3(5.5, 12.2, 1.02), Vector3(8.6, 13.2, 0.67), Vector3(6.9, 17.0, 0.80),
	Vector3(-12.1, 6.0, 1.18), Vector3(-14.4, 8.0, 0.81), Vector3(-17.0, -1.8, 1.05),
	Vector3(-13.0, -4.5, 0.76), Vector3(-13.1, -13.5, 1.11), Vector3(-6.6, -16.8, 0.85),
	Vector3(-3.3, -18.5, 0.70), Vector3(5.4, -17.4, 1.02), Vector3(12.5, -13.2, 0.85),
	Vector3(16.2, -7.0, 1.16), Vector3(13.9, -5.0, 0.77), Vector3(14.0, 3.5, 1.14),
	Vector3(15.7, 5.7, 0.78), Vector3(11.6, 9.1, 0.63),
]
const OUTCROPS := [
	Vector3(-3.9, 19.0, 0.83), Vector3(-6.6, 15.8, 1.25), Vector3(-4.4, 12.6, 0.66),
	Vector3(4.0, 16.9, 0.92), Vector3(6.2, 15.8, 1.31), Vector3(6.2, 8.6, 0.86),
	Vector3(-10.4, 11.0, 1.65), Vector3(-16.3, 6.7, 1.16), Vector3(-17.0, -6.5, 1.85),
	Vector3(-15.1, -8.1, 1.07), Vector3(-9.3, -16.3, 1.35), Vector3(1.5, -17.9, 1.83),
	Vector3(8.6, -15.1, 0.83), Vector3(13.8, -10.0, 1.45), Vector3(14.7, 0.1, 1.53),
	Vector3(15.7, 9.8, 1.22), Vector3(11.3, 14.7, 1.02), Vector3(8.2, 19.0, 0.69),
]

static func populate(parent: Node3D, terrain) -> Array[Vector3]:
	var exclusions: Array[Vector3] = []
	var grove := Node3D.new()
	grove.name = "IslandGrove"
	parent.add_child(grove)
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.seed_value ^ 14539
	var solid := StaticBody3D.new()
	solid.name = "GroveCollisions"
	grove.add_child(solid)
	var bole := _cluster(_bole(), 0.092)
	var canopy := _cluster(_canopy(), 0.245)
	var granite := _cluster(_granite(0.148), 0.17)
	var rock_hull := granite.create_convex_shape(true, true)
	for tree: Vector3 in TREES:
		var h: float = terrain.height_at(tree.x, tree.y)
		if h < terrain.sea_level + 0.68 or not _clear(terrain, tree.x, tree.y, 1.35): continue
		if terrain.normal_at(tree.x, tree.y).y < 0.76: continue
		var frame := _frame(rng, tree, h - 0.06)
		trunks.append(frame)
		crowns.append(frame)
		exclusions.append(Vector3(tree.x, tree.y, 0.38 * tree.z))
		var trunk := CapsuleShape3D.new()
		trunk.radius = 0.225 * tree.z
		trunk.height = 2.6 * tree.z
		_collide(solid, trunk, Transform3D(Basis.IDENTITY, frame * Vector3(0.07, 1.17, 0)))
	for stone: Vector3 in OUTCROPS:
		var h: float = terrain.height_at(stone.x, stone.y)
		if h < terrain.sea_level - 0.2 or not _clear(terrain, stone.x, stone.y, 1.25 * stone.z): continue
		var frame := _frame(rng, stone, h)
		frame = _bed_stone(frame, terrain.normal_at(stone.x, stone.y), stone.z)
		rocks.append(frame)
		_collide(solid, rock_hull, frame)
		exclusions.append(Vector3(stone.x, stone.y, 0.81 * stone.z))
		# Broken fragments and small bushes follow the local slope individually.
		for j in 6:
			var angle := j * 2.4 + frame.origin.x
			var t := Vector2(stone.x, stone.y) + Vector2.from_angle(angle) * stone.z * rng.randf_range(0.92, 1.48)
			var y: float = terrain.height_at(t.x, t.y)
			if not _clear(terrain, t.x, t.y, 0.42) or y < terrain.sea_level: continue
			var normal: Vector3 = terrain.normal_at(t.x, t.y)
			if j < 2 and y > terrain.sea_level + 0.64:
				var bush := _frame(rng, Vector3(t.x, t.y, rng.randf_range(0.27, 0.45)), y)
				# The canopy is authored in the same coordinates as the trunk.
				if normal.y > 0.68:
					crowns.append(bush.translated_local(Vector3.DOWN * 3.38))
			else:
				var size := rng.randf_range(0.11, 0.33)
				var chip := _frame(rng, Vector3(t.x, t.y, size), y)
				# Don't perch loose chips on near-vertical cliff faces.
				if normal.y > 0.76:
					pebbles.append(_bed_stone(chip, normal, size))
	var bark := ShaderMaterial.new()
	bark.shader = Surface
	bark.set_shader_parameter("bark", true)
	var slate := ShaderMaterial.new()
	slate.shader = Surface
	var leaves := ShaderMaterial.new()
	leaves.shader = Leaves
	var tips := leaves.duplicate() as ShaderMaterial
	tips.set_shader_parameter("sprigs", true)
	_batch(grove, "GroveBark", trunks, bole, bark)
	_batch(grove, "GroveCrowns", crowns, canopy, leaves)
	_batch(grove, "GroveSprigs", crowns, _sprigs(canopy), tips, false)
	_batch(grove, "ShoreOutcrops", rocks, granite, slate)
	_batch(grove, "ShorePebbles", pebbles, _cluster(_granite(0.325), 0.36), slate, false)
	return exclusions

static func _bed_stone(frame: Transform3D, normal: Vector3, size: float) -> Transform3D:
	# Sink along the ground normal so the broad cut face follows the bank.
	frame.basis = Basis(Quaternion(Vector3.UP, normal)) * frame.basis
	frame.origin -= normal * (0.20 * size)
	return frame

static func _cluster(mesh: ArrayMesh, span: float) -> ArrayMesh:
	# Collapse neighbouring SDF crossings onto their centroid. Keep the mean
	# field gradient so large triangles retain the smooth zero-surface lighting.
	var surface := SurfaceTool.new()
	surface.create_from(mesh, 0)
	surface.index()
	var data := surface.commit_to_arrays()
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var cells: Dictionary[Vector3i, int] = {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var count := PackedInt32Array()
	var remap := PackedInt32Array()
	for i in p.size():
		var cell := Vector3i((p[i] / span).floor())
		if not cells.has(cell):
			cells[cell] = vertices.size()
			vertices.append(Vector3.ZERO)
			normals.append(Vector3.ZERO)
			count.append(0)
		var id := cells[cell]
		vertices[id] += p[i]
		normals[id] += n[i]
		count[id] += 1
		remap.append(id)
	for i in vertices.size():
		vertices[i] /= count[i]
		normals[i] = normals[i].normalized()
	var faces := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := remap[indices[i]]
		var b := remap[indices[i+1]]
		var c := remap[indices[i+2]]
		if a == b or a == c or b == c: continue
		faces.append(a)
		faces.append(b)
		faces.append(c)
	var output := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return output

static func _frame(rng: RandomNumberGenerator, place: Vector3, y: float) -> Transform3D:
	var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * place.z)
	return Transform3D(basis, Vector3(place.x, y, place.y))

static func _clear(terrain, x: float, z: float, radius: float) -> bool:
	return terrain.path_distance(x, z) > radius and terrain.castle_distance(x, z) > radius

static func _collide(body: StaticBody3D, shape: Shape3D, frame: Transform3D) -> void:
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.transform = frame
	body.add_child(hit)

static func _batch(parent: Node3D, title: String, frames: Array[Transform3D], mesh: Mesh,
		paint: Material, shadow := true) -> void:
	# A MultiMesh is culled as a unit. Keep plants on opposite shores apart.
	var groups := {}
	for frame in frames:
		var cell := Vector2i(floori(frame.origin.x / 12.0), floori(frame.origin.z / 12.0))
		if not groups.has(cell): groups[cell] = []
		groups[cell].append(frame)
	for cell: Vector2i in groups:
		_cell(parent, title + "_%d_%d" % [cell.x, cell.y], groups[cell], mesh, paint, shadow)

static func _cell(parent: Node3D, title: String, frames: Array, mesh: Mesh,
		paint: Material, shadow: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = frames.size()
	for i in frames.size(): batch.set_instance_transform(i, frames[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = paint
	node.extra_cull_margin = 0.25
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 28.0
		node.visibility_range_end_margin = 2.0
	parent.add_child(node)

static func _limb(a: Vector3, b: Vector3, r: float, tip: float) -> Dictionary:
	return {"op":"segment", "start":a, "end":b, "radius":r, "tip_radius":tip}

static func _bole() -> ArrayMesh:
	var fork := Vector3(0.11, 1.47, 0.0)
	var branches := [
		_limb(Vector3(0, -0.46, 0), fork, 0.35, 0.18),
		_limb(fork, Vector3(-0.26, 2.35, 0.23), 0.19, 0.13),
		_limb(Vector3(-0.26, 2.35, 0.23), Vector3(0.14, 3.6, 0.05), 0.14, 0.08),
		_limb(Vector3(0.05, 1.26, 0), Vector3(0.91, 2.04, -0.20), 0.17, 0.12),
		_limb(Vector3(0.91, 2.04, -0.20), Vector3(1.27, 2.87, -0.43), 0.12, 0.09),
		_limb(Vector3(-0.10, 2.01, 0.13), Vector3(-1.36, 2.96, 0.26), 0.14, 0.09),
		_limb(fork, Vector3(-0.67, 2.95, -1.01), 0.14, 0.09),
		_limb(Vector3(-0.26, 2.35, 0.23), Vector3(0.33, 3.05, 1.35), 0.13, 0.08),
	]
	for i in 5:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5.0)
		branches.append(_limb(Vector3.UP * 0.38, axis * 0.86 + Vector3.DOWN * 0.28, 0.21, 0.075))
	return Mesher.build_mesh({"op":"smooth_union","smoothness":0.11,"children":branches},
		AABB(Vector3(-1.60,-0.93,-1.23), Vector3(3.1,4.8,2.84)), 0.108)

static func _canopy() -> ArrayMesh:
	var domes := []
	for lobe: Vector4 in [
		Vector4(0.24, 4.05, -0.16, 1.52), Vector4(-0.77, 3.79, 0.35, 1.30),
		Vector4(-1.30, 3.03, 0.31, 1.01), Vector4(-0.42, 3.18, -1.05, 1.22),
		Vector4(1.31, 2.99, -0.49, 1.15), Vector4(1.35, 3.64, 0.25, 0.91),
		Vector4(0.55, 3.13, 1.22, 0.98), Vector4(-0.52, 3.24, 1.20, 0.81),
		Vector4(0.35, 3.96, 1.03, 0.75), Vector4(-1.42, 3.37, -0.62, 0.83),
	]:
		domes.append({"op":"ellipsoid", "offset":Vector3(lobe.x, lobe.y, lobe.z),
			"radii":Vector3(1.0, 0.79, 0.92) * lobe.w})
	return Mesher.build_mesh({"op":"smooth_union","children":domes,"smoothness":0.16},
		AABB(Vector3(-2.6,1.80,-2.48), Vector3(5.4,3.74,4.89)), 0.225)

static func _granite(step: float) -> ArrayMesh:
	# Plane cuts expose a tilted top and distinct fracture faces before
	# rounding the silhouette into an eroded outcrop.
	var cuts := [
		{"op":"ellipsoid", "radii":Vector3(1.20, 0.94, 0.88)},
		{"op":"plane", "normal":Vector3(-0.25, 1.0, 0.16), "height":0.57},
		{"op":"plane", "normal":Vector3(0.44, 0.23, 1.0), "height":0.73},
		{"op":"plane", "normal":Vector3(-0.97, 0.72, -0.25), "height":0.78},
		{"op":"plane", "normal":Vector3(1.0, -0.05, -0.28), "height":0.96},
		{"op":"plane", "normal":Vector3(-0.27, 0.41, -1.0), "height":0.65},
	]
	return Mesher.build_mesh({"op":"intersection", "children":cuts},
		AABB(Vector3(-1.36,-1.1,-1.0), Vector3(2.72,2.13,2.0)), step)

static func _sprigs(canopy: ArrayMesh) -> ArrayMesh:
	# Sprays follow the actual zero surface, including hollows between lobes.
	# The shader clips each spray against a group of pointed leaf fields.
	var data := canopy.surface_get_arrays(0)
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9861
	for i in 820:
		var j := rng.randi_range(0, p.size()-1)
		var normal := n[j]
		var axis := normal.cross(Vector3.UP if absf(normal.y) < 0.90 else Vector3.RIGHT).normalized()
		axis = axis.rotated(normal, rng.randf_range(0.0,TAU))
		var length := rng.randf_range(0.25,0.50)
		var stem := (normal * 0.60 + normal.cross(axis) * 0.80).normalized()
		var base := p[j] - normal * 0.06
		for uv: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(0,1), Vector2(1,1)]:
			fan.set_uv(uv)
			fan.set_normal(normal)
			fan.add_vertex(base + (axis * (uv.x - 0.5) + stem * uv.y) * length)
		for offset: int in [0,1,2,2,1,3]: fan.add_index(i * 4 + offset)
	return fan.commit()
