extends RefCounted
## An oak canopy, forked bole and wave-worn granite, each extracted once.
## All dimensions are metres. Planting coordinates are (east, south, scale).

const Mesher := preload("res://engine/geometry/sdf_mesher.gd")
const Leaves := preload("res://games/princess/island/grove_leaves.gdshader")
const Surface := preload("res://games/princess/island/grove_surface.gdshader")
const BUSH_SINK := 3.38
const BUSH_SCALE := 0.36
const PINE_RINGS := [
	Vector4(1.51,.27,.26,0), Vector4(1.93,1.74,1.54,.03), Vector4(2.64,1.05,1.12,.04),
	Vector4(2.96,1.49,1.56,-.05), Vector4(3.64,.80,.89,.02),
	Vector4(3.95,1.27,1.15,.08), Vector4(4.48,.62,.73,.04),
	Vector4(4.82,.95,.90,-.02), Vector4(5.36,.51,.46,-.03),
	Vector4(5.58,.62,.71,.03), Vector4(6.16,.32,.28,.02), Vector4(6.85,.05,.04,0),
]
# Shadow, cool and warm midtones, cool and warm sunlit tips, in display RGB.
const PALETTES := {
	"pine": ["11373b", "196053", "266d46", "3b9567", "79ab51"],
	"cedar": ["18344b", "275268", "376c71", "6a9da6", "8cb6ae"],
	"willow": ["1a5042", "378350", "559632", "83b550", "b5c85b"],
	"autumn": ["632536", "ae3e25", "be7324", "ed7834", "f5b73e"],
	"cherry": ["803e63", "be637f", "d9808c", "f7b6cf", "ffcfcb"],
}
static var _species: Dictionary[String, Dictionary] = {}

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

## Shared meshes use a ground-level pivot. Bind bark to the trunk and leaves
## to the crown at both distances. The tips material is for close sprigs only.
## Request on the main thread and leave the returned resources unmodified.
static func species(kind: String = "oak") -> Dictionary:
	if _species.has(kind): return _species[kind]
	var base := {}
	match kind:
		"oak":
			var bark := ShaderMaterial.new()
			bark.shader = Surface
			bark.set_shader_parameter("bark", true)
			base = _parts(_cluster(_bole(), 0.092), _cluster(_canopy(), 0.245), bark, kind)
		"pine":
			base = _parts(_pine_trunk(), _pine_crown(), species("oak").bark, kind)
		"willow":
			base = species("oak").duplicate()
			base.sprigs = _sprigs(base.crown, kind)
			base.crown_far = _willow_lod(base.crown_far)
		"bush":
			var oak := species("oak")
			var low := _cluster(oak.crown, 0.465)
			var data := low.surface_get_arrays(0)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for i in points.size(): points[i] = (points[i] - Vector3.UP * BUSH_SINK) * BUSH_SCALE
			data[Mesh.ARRAY_VERTEX] = points
			var shrub := ArrayMesh.new()
			shrub.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
			base = _parts(null, shrub, oak.bark, kind)
		"cedar", "cherry", "autumn":
			# Seasonal colours share the full vertex and index buffers.
			base = species("pine" if kind == "cedar" else "oak").duplicate()
		_:
			return species("oak")
	var leaves := ShaderMaterial.new()
	leaves.shader = Leaves
	if PALETTES.has(kind):
		var names := ["shade", "leaf_cool", "leaf_warm", "sun_cool", "sun_warm"]
		for i in names.size():
			var color := Color(PALETTES[kind][i])
			leaves.set_shader_parameter(names[i], Vector3(color.r, color.g, color.b))
	if kind == "bush":
		leaves.set_shader_parameter("shrub_scale", BUSH_SCALE)
		leaves.set_shader_parameter("shrub_sink", BUSH_SINK)
	if kind in ["pine", "cedar"]:
		leaves.set_shader_parameter("light_band", Vector2(1.62, 6.7))
		leaves.set_shader_parameter("snow", kind == "cedar")
	var tips := leaves.duplicate() as ShaderMaterial
	tips.set_shader_parameter("sprigs", true)
	base.leaves = leaves
	base.tips = tips
	base.make_read_only()
	_species[kind] = base
	return base

static func _parts(trunk: ArrayMesh, crown: ArrayMesh, bark: Material, kind: String) -> Dictionary:
	var bounds := crown.get_aabb()
	return {
		"trunk": trunk, "crown": crown, "sprigs": _sprigs(crown, kind), "bark": bark,
		"height": bounds.end.y, "crown_base": bounds.position.y,
		"trunk_far": _distant_trunk(kind == "pine") if trunk != null else null,
		"crown_far": _pine_lod() if kind == "pine" else _cluster(crown, 0.365 if kind == "bush" else 0.89),
	}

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
	var oak := species("oak")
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
					crowns.append(bush.translated_local(Vector3.DOWN * BUSH_SINK))
			else:
				var size := rng.randf_range(0.11, 0.33)
				var chip := _frame(rng, Vector3(t.x, t.y, size), y)
				# Don't perch loose chips on near-vertical cliff faces.
				if normal.y > 0.76:
					pebbles.append(_bed_stone(chip, normal, size))
	var slate := ShaderMaterial.new()
	slate.shader = Surface
	_batch(grove, "GroveBark", trunks, oak.trunk, oak.bark)
	_batch(grove, "GroveCrowns", crowns, oak.crown, oak.leaves)
	_batch(grove, "GroveSprigs", crowns, oak.sprigs, oak.tips, false)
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
	var data: Array
	if mesh.surface_get_array_index_len(0) > 0:
		data = mesh.surface_get_arrays(0)
	else:
		var surface := SurfaceTool.new()
		surface.create_from(mesh, 0)
		surface.index()
		data = surface.commit_to_arrays()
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
	return terrain.path_distance(x, z) > radius and terrain.courtyard_distance(x, z) > radius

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

static func _pine_trunk() -> ArrayMesh:
	var limbs := [_limb(Vector3.DOWN * .38, Vector3.UP * 2.78, .302, .126)]
	for i in 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5.0)
		limbs.append(_limb(Vector3.UP * .34, root * .74 - Vector3.UP * .23, .173, .062))
		var branch := Vector3.UP * (1.47 + i * .083)
		limbs.append(_limb(branch, branch + root * 1.13 + Vector3.UP * .33, .117, .079))
	return _cluster(Mesher.build_mesh({"op":"smooth_union", "children":limbs, "smoothness":.105},
		AABB(Vector3(-1.38,-.82,-1.38), Vector3(2.76,3.95,2.76)), .115), .116)

static func _pine_crown() -> ArrayMesh:
	# Overlapping, tapered branch whorls with uneven outlines and drooping tips.
	var raw := Mesher.build_mesh({"op":"loft","sections":PINE_RINGS},
		AABB(Vector3(-2.03,1.24,-1.95), Vector3(4.06,5.87,3.9)), .18)
	var data := _cluster(raw, .213).surface_get_arrays(0)
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in p.size(): p[i] = _pine_outline(p[i])
	data[Mesh.ARRAY_VERTEX] = p
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

static func _pine_outline(v: Vector3) -> Vector3:
	var angle := atan2(v.z, v.x)
	var wave := sin(angle * 7.0 + v.y * 1.72) * .082 + cos(angle * 4.0 - v.y * 2.26) * .057
	var tip := Vector2(v.x,v.z).length()
	return Vector3(v.x * (1.0 + wave), v.y - (wave + .085) * tip, v.z * (1.0 + wave))

static func _pine_lod() -> ArrayMesh:
	# Voxel collapse across whorls loses the snow shelves. Sample the very
	# same radial profile, retaining the shadow below each projecting lip.
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 9
	for i in PINE_RINGS.size():
		var ring: Vector4 = PINE_RINGS[i]
		var prev: Vector4 = PINE_RINGS[maxi(i-1,0)]
		var up := (prev.y - ring.y) / maxf(ring.x - prev.x, .01)
		for side in SIDES:
			var dir := Vector2.from_angle(TAU * side / SIDES)
			fan.set_normal(Vector3(dir.x, up, dir.y).normalized())
			fan.add_vertex(_pine_outline(Vector3(dir.x * ring.y, ring.x, dir.y * ring.z + ring.w)))
		if i > 0: _join_rings(fan, (i-1) * SIDES, SIDES)
	return fan.commit()

static func _distant_trunk(pine: bool) -> ArrayMesh:
	# A coarse voxel is wider than the trunk, so retain its centre line and
	# merge the upper fork into the canopy instead of leaving isolated slivers.
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [Vector4(0,-.32,0,.39), Vector4(.04,.34,0,.28), Vector4(.10,1.38,0,.20),
		Vector4(-.19,2.67,.19,.14), Vector4(.10,1.38,0,.165), Vector4(.97,2.74,-.23,.11)]
	if pine:
		rings = [Vector4(0,-.32,0,.37), Vector4(0,.37,0,.26), Vector4(0,2.31,0,.165)]
	const SIDES := 6
	for i in rings.size():
		var r: Vector4 = rings[i]
		for side in SIDES:
			var normal := Vector3.RIGHT.rotated(Vector3.UP, -TAU * side / SIDES)
			fan.set_normal(normal)
			fan.add_vertex(Vector3(r.x,r.y,r.z) + normal * r.w)
		if i > 0 and i != 4: _join_rings(fan, (i-1) * SIDES, SIDES)
	return fan.commit()

static func _join_rings(fan: SurfaceTool, start: int, sides: int) -> void:
	for side in sides:
		var a := start + side
		var b := start + (side + 1) % sides
		for id: int in [a,b,a+sides,b,b+sides,a+sides]: fan.add_index(id)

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

static func _sprigs(canopy: ArrayMesh, kind: String) -> ArrayMesh:
	# Sprays follow the actual zero surface, including hollows between lobes.
	# The shader clips each spray against a group of pointed leaf fields.
	var data := canopy.surface_get_arrays(0)
	var p: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9861
	var count := 218 if kind == "bush" else 546 if kind == "willow" else 820
	var scale := BUSH_SCALE if kind == "bush" else 1.0
	for i in count:
		var j := rng.randi_range(0, p.size()-1)
		var normal := n[j]
		var axis := normal.cross(Vector3.UP if absf(normal.y) < 0.90 else Vector3.RIGHT).normalized()
		axis = axis.rotated(normal, rng.randf_range(0.0,TAU))
		var length := rng.randf_range(0.25,0.50) * scale
		var stem := (normal * 0.60 + normal.cross(axis) * 0.80).normalized()
		var base := p[j] - normal * 0.06 * scale
		if kind == "pine":
			stem = (stem + Vector3.DOWN * .40).normalized()
			axis *= .64
		for uv: Vector2 in [Vector2(0,0), Vector2(1,0), Vector2(0,1), Vector2(1,1)]:
			fan.set_uv(uv)
			fan.set_normal(normal)
			fan.add_vertex(base + (axis * (uv.x - 0.5) + stem * uv.y) * length)
		for offset: int in [0,1,2,2,1,3]: fan.add_index(i * 4 + offset)
	if kind == "willow":
		_willow_trails(fan, p, n, rng, count * 4)
	return fan.commit()

static func _willow_lod(oak: ArrayMesh) -> ArrayMesh:
	# Distant branches should still sweep down after the individual shoots
	# disappear. Stretch the outer lower lobes, leaving the centre open.
	var data := oak.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var v := points[i]
		var rim := smoothstep(1.05,1.85,Vector2(v.x,v.z).length()) * (1.0 - smoothstep(2.45,3.52,v.y))
		points[i] = v + rim * Vector3(.105*v.x, -.76 + .28*sin(8.0*v.x + 3.2*v.z), .105*v.z)
	data[Mesh.ARRAY_VERTEX] = points
	var canopy := ArrayMesh.new()
	canopy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return canopy

static func _willow_trails(fan: SurfaceTool, p: PackedVector3Array, n: PackedVector3Array,
		rng: RandomNumberGenerator, start: int) -> void:
	# Anchor hanging shoots to the outer lobes. The second UV strip carries
	# alternating narrow leaflets plus their continuous flexible central vein.
	var anchors := PackedInt32Array()
	for i in p.size():
		if p[i].y > 3.84 or p[i].y < 2.61: continue
		if Vector2(p[i].x, p[i].z).length() > 1.6 and n[i].y < .36:
			anchors.append(i)
	if anchors.is_empty(): return
	for i in 156:
		var j := anchors[rng.randi_range(0,anchors.size()-1)]
		var outward := Vector3(p[j].x, 0.0, p[j].z).normalized()
		var axis := outward.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-1.1,1.1))
		var drop := minf(p[j].y - .68, rng.randf_range(1.15,2.44))
		var width := rng.randf_range(.18,.36)
		var arch := rng.randf_range(.24,.64)
		for row in 4:
			var t := float(row) / 3.0
			var point := p[j] - n[j]*.022 + outward*arch*sin(t*2.40) + Vector3.DOWN*drop*t
			for side in 2:
				fan.set_normal((outward + Vector3.UP*(.12 - .38*t)).normalized())
				fan.set_uv(Vector2(2.0+side,t))
				fan.add_vertex(point + axis * (side - .5) * width * (1.0 - .66*t*t))
			if row < 3:
				for corner: int in [0,1,2,2,1,3]: fan.add_index(start + i*8 + row*2 + corner)
