extends RefCounted

const Cosmetics := preload("res://games/cultivation/cultivation_wish_cosmetics.gd")
const GOLD := Color("d7ad6e")
const ICE := Color("a9dcef")
const BONE_BY_SLOT := {
	"head": "J_Bip_C_Head", "hair": "J_Bip_C_Head", "face": "J_Bip_C_Head", "waist": "J_Bip_C_Hips",
	"robe": "J_Bip_C_UpperChest", "back": "J_Bip_C_UpperChest",
}

static var _costumes: Dictionary = {}
static var _materials: Dictionary = {}
static var _rod_shape: CylinderMesh
static var _jewel: ArrayMesh
static var _sphere: SphereMesh

static func mount(skeleton: Skeleton3D, id: String) -> BoneAttachment3D:
	if not is_instance_valid(skeleton) or not Cosmetics.ITEMS.has(id):
		return null
	var bone: String = BONE_BY_SLOT[Cosmetics.ITEMS[id].slot]
	if skeleton.find_bone(bone) < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.name = "Wish%s" % id.to_pascal_case()
	holder.bone_name = bone
	holder.set_meta("cosmetic_id", id)
	skeleton.add_child(holder)
	var part := MeshInstance3D.new()
	part.name = "Costume"
	part.mesh = model(id)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(part)
	return holder

static func model(id: String) -> ArrayMesh:
	if not Cosmetics.ITEMS.has(id):
		return null
	if not _costumes.has(id):
		var baked := preload("res://games/cultivation/cultivation_ornaments.gd").mesh(id)
		_costumes[id] = baked if baked else _shape(id)
	return _costumes[id]

static func _shape(id: String) -> ArrayMesh:
	var pieces := Node3D.new()
	match id:
		"frost_crown": _crown(pieces)
		"frost_mantle": _frost_mantle(pieces)
		"crane_plume": _plume(pieces)
		"grove_robe", "ember_robe", "pine_robe": _robe(pieces, id)
		"tide_halo": _halo(pieces)
		"fox_mask": _mask(pieces)
		"star_bells": _bells(pieces)
		"mirror_glass": _mirror(pieces)
		"star_veil": _veil(pieces)
	var surfaces: Dictionary = {}
	for piece: MeshInstance3D in pieces.get_children():
		var paint := piece.material_override
		if not surfaces.has(paint):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[paint] = surface
		var surface: SurfaceTool = surfaces[paint]
		surface.append_from(piece.mesh, 0, piece.transform)
	var baked := ArrayMesh.new()
	for paint: Material in surfaces:
		var tool: SurfaceTool = surfaces[paint]
		tool.set_material(paint)
		tool.commit(baked)
	pieces.free()
	return baked

# The imported shared skeleton keeps its original forward direction (-Z).
static func _crown(root: Node3D) -> void:
	var silver := Color("b4c8d1")
	var cool := Color("72a9ce")
	var previous := Vector3.ZERO
	for i in 17:
		var angle := lerpf(-1.78, 1.78, float(i) / 16.0)
		var point := Vector3(sin(angle) * 0.126, 0.170 - absf(angle) * 0.014,
			0.017 - cos(angle) * 0.168)
		if i > 0:
			_rod(root, previous, point, 0.009, silver)
		previous = point
	for side: float in [-1.0, 0.0, 1.0]:
		var base := Vector3(side * 0.061, 0.169, -0.146 + absf(side) * 0.015)
		var tip := Vector3(side * 0.081, 0.279 - absf(side) * 0.038, -0.136 + absf(side) * 0.016)
		_blade(root, base, tip, 0.033 if side == 0.0 else 0.026, cool, ICE)
		_bead(root, base + Vector3(0, 0.007, -0.013), Vector3(0.029, 0.030, 0.018), ICE)
	for side: float in [-1.0, 1.0]:
		var mount_point := Vector3(side * 0.118, 0.151, -0.043)
		var tip := mount_point + Vector3(side * 0.013, -0.050, -0.008)
		_rod(root, mount_point, tip, 0.005, silver)
		_bead(root, tip, Vector3(0.022, 0.031, 0.024), ICE)

static func _frost_mantle(root: Node3D) -> void:
	var hems := [Vector3(0, 0.080, 0.087), Vector3(0, 0.021, 0.175),
		Vector3(0, -0.141, 0.231), Vector3(0, -0.338, 0.294), Vector3(0, -0.432, 0.307)]
	var widths := [0.111, 0.222, 0.255, 0.265, 0.229]
	_drape(root, hems, widths, Color("527b9c"), Color("2c455f"), 0.018)
	_edge(root, hems, widths, 0.010, ICE)
	var collar := [Vector3(0, 0.094, 0.074), Vector3(0, 0.050, 0.163), Vector3(0, -0.032, 0.192)]
	_drape(root, collar, [0.117, 0.226, 0.224], Color("e6f1e9"), Color("a6bbc9"), 0.016)
	for side: float in [-1.0, 1.0]:
		_leaf(root, Vector3(side * 0.099, -0.182, 0.263), Vector3(side * 0.191, -0.308, 0.299),
			0.042, ICE, Color("bfd7e9"))
		_bead(root, Vector3(side * 0.168, -0.407, 0.323), Vector3(0.032, 0.061, 0.025), ICE)
	_bead(root, Vector3(0, -0.451, 0.322), Vector3(0.031, 0.061, 0.025), ICE)

static func _plume(root: Node3D) -> void:
	var quill := Color("ecb36f")
	var feathers := [
		[Vector3(0.157, 0.05, 0.202), Vector3(0.226, 0.389, 0.284), 0.050],
		[Vector3(0.166, 0.022, 0.231), Vector3(0.344, 0.324, 0.297), 0.064],
		[Vector3(0.169, -0.012, 0.246), Vector3(0.435, 0.229, 0.278), 0.064],
		[Vector3(0.153, -0.015, 0.261), Vector3(0.440, 0.090, 0.329), 0.050],
	]
	for index in feathers.size():
		var feather: Array = feathers[index]
		var base: Vector3 = feather[0]
		var end: Vector3 = feather[1]
		_leaf(root, base, end, feather[2], Color("b74d54").lightened(0.05 * index), Color("773749"))
		_rod(root, base + Vector3.BACK * 0.017, base.lerp(end, 0.85) + Vector3.BACK * 0.017, 0.007, quill)
	_gem(root, Vector3(0.161, 0.02, 0.231), Vector3(0.072, 0.087, 0.050), GOLD)
	_rod(root, Vector3(0.106, 0.063, 0.133), Vector3(0.161, 0.021, 0.231), 0.017, Color("533e48"))

static func _robe(root: Node3D, id: String) -> void:
	var colors: Array[Color]
	match id:
		"grove_robe": colors = [Color("6c9a72"), Color("2b5654"), Color("b7cf81"), Color("47896b")]
		"ember_robe": colors = [Color("b65d51"), Color("613348"), Color("ffc386"), Color("d48356")]
		_: colors = [Color("5d7773"), Color("34474f"), Color("d7b679"), Color("788f83")]
	# Slim open flanks keep the original rigged sleeves and stride unobstructed.
	var tabard := [Vector3(0.019, 0.089, -0.087), Vector3(-0.012, -0.030, -0.173),
		Vector3(0, -0.189, -0.203), Vector3(0.006, -0.374, -0.245), Vector3(0.030, -0.554, -0.288)]
	var widths := [0.105, 0.163, 0.142, 0.162, 0.190]
	_drape(root, tabard, widths, colors[0], colors[1], -0.013)
	_edge(root, tabard, widths, 0.013, colors[2], -1.0)
	var dorsum := [Vector3(-0.006, 0.097, 0.055), Vector3(0.014, -0.077, 0.167),
		Vector3(0, -0.252, 0.215), Vector3(-0.034, -0.507, 0.291)]
	_drape(root, dorsum, [0.109, 0.168, 0.140, 0.177], colors[0], colors[1], 0.019)
	_edge(root, dorsum, [0.109, 0.168, 0.140, 0.177], 0.010, colors[2])
	for side: float in [-1.0, 1.0]:
		var shoulder := [Vector3(side * 0.095, 0.107, 0.033), Vector3(side * 0.173, 0.046, -0.053),
			Vector3(side * 0.153, -0.036, -0.157)]
		_drape(root, shoulder, [0.036, 0.066, 0.032], colors[3], colors[0], -0.016)
		_rod(root, shoulder[0] + Vector3.FORWARD * 0.008, shoulder[1] + Vector3.FORWARD * 0.014, 0.011, colors[2])
	var collar := [Vector3(-0.099, 0.083, -0.105), Vector3(0.010, -0.063, -0.196), Vector3(0.106, -0.170, -0.224)]
	_drape(root, collar, [0.030, 0.027, 0.023], colors[2], colors[3], -0.006)
	match id:
		"grove_robe":
			for side: float in [-1.0, 1.0]:
				_leaf(root, Vector3(side * 0.023, -0.327, -0.260), Vector3(side * 0.112, -0.201, -0.245),
					0.032, colors[2], colors[3], -1.0)
		"ember_robe":
			for side: float in [-1.0, 1.0]:
				_blade(root, Vector3(side * 0.073, -0.444, -0.284), Vector3(side * 0.044, -0.242, -0.250),
					0.036, colors[2], colors[3], -1.0)
		_:
			_gem(root, Vector3(0.010, -0.071, -0.214), Vector3(0.065, 0.065, 0.023), colors[2])
			for row in 3:
				_rod(root, Vector3(-0.052, -0.287 - 0.037 * row, -0.268),
					Vector3(0.062, -0.304 - 0.039 * row, -0.268), 0.012, colors[3])

static func _halo(root: Node3D) -> void:
	var tide := Color("79c6c5")
	var bronze := Color("4f8188")
	var center := Vector3(0.018, 0.010, 0.313)
	var outer := _ring(root, center, 0.327, 0.017, bronze)
	outer.rotation = Vector3(PI * 0.5 - 0.13, -0.13, 0.16)
	var inner := _ring(root, center + Vector3.BACK * 0.024, 0.264, 0.010, tide)
	inner.rotation = Vector3(PI * 0.5 + 0.15, 0.22, -0.19)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var point := center + Vector3(sin(angle) * 0.328, cos(angle) * 0.325, 0.022 * sin(angle))
		var mark := _gem(root, point, Vector3(0.046, 0.068, 0.041), tide)
		mark.rotation.z += -angle
		if i % 2 == 1:
			_rod(root, point, center + Vector3(sin(angle) * 0.268, cos(angle) * 0.267, 0.022), 0.008, GOLD)
	_bead(root, center + Vector3.BACK * 0.026, Vector3(0.084, 0.084, 0.061), Color("bbebe1"))
	_rod(root, Vector3(0, 0.015, 0.084), center, 0.018, bronze)

static func _mask(root: Node3D) -> void:
	var ivory := Color("f0e4ce")
	var porcelain := Color("e0c6ac")
	var red := Color("b54f55")
	var bridge := [Vector3(0, -0.002, -0.153), Vector3(0.029, 0.062, -0.148),
		Vector3(0, 0.132, -0.150), Vector3(-0.029, 0.062, -0.148)]
	_panel(root, bridge, ivory)
	for side: float in [-1.0, 1.0]:
		var brow := [Vector3(side * 0.018, 0.089, -0.154), Vector3(side * 0.090, 0.086, -0.114),
			Vector3(side * 0.112, 0.177, -0.081), Vector3(side * 0.063, 0.135, -0.127),
			Vector3(side * 0.025, 0.125, -0.144)]
		var cheek := [Vector3(side * 0.017, 0.026, -0.154), Vector3(side * 0.050, 0.004, -0.139),
			Vector3(side * 0.102, 0.040, -0.094), Vector3(side * 0.091, 0.086, -0.113),
			Vector3(side * 0.073, 0.048, -0.127), Vector3(side * 0.026, 0.049, -0.151)]
		_panel(root, brow, ivory)
		_panel(root, cheek, porcelain)
		_rod(root, Vector3(side * 0.037, 0.099, -0.151), Vector3(side * 0.085, 0.119, -0.119), 0.010, red)
		_rod(root, Vector3(side * 0.052, 0.026, -0.146), Vector3(side * 0.085, 0.044, -0.122), 0.008, red)
		_rod(root, Vector3(side * 0.097, 0.066, -0.100), Vector3(side * 0.112, 0.072, 0.022), 0.006,
			Color("785552"))
	_gem(root, Vector3(0, 0.110, -0.157), Vector3(0.023, 0.029, 0.010), red)

static func _mirror(root: Node3D) -> void:
	var brass := Color("d4ae71")
	var teal := Color("488c99")
	var center := Vector3(0.046, 0.063, -0.133)
	var frame := _ring(root, center, 0.044, 0.0065, brass)
	frame.rotation.x = PI * 0.5
	var inset := _ring(root, center + Vector3.FORWARD * 0.006, 0.039, 0.0028, teal)
	inset.rotation.x = PI * 0.5
	var lens := Color(0.29, 0.75, 0.78, 0.38)
	_drum(root, center, 0.039, 0.039, 0.006, lens, 16).rotation.x = PI * 0.5
	_rod(root, Vector3(0.092, 0.069, -0.129), Vector3(0.115, 0.064, -0.024), 0.005, brass)
	for index in 5:
		var at := Vector3(0.075 + index * 0.008, 0.034 - index * 0.015, -0.137 + index * 0.013)
		_bead(root, at, Vector3(0.012, 0.019, 0.012), brass)
	_gem(root, Vector3(0.111, -0.049, -0.075), Vector3(0.018, 0.029, 0.017), Color("82c8cf"))

static func _bells(root: Node3D) -> void:
	var bronze := Color("9c746e")
	var wine := Color("a04e61")
	var clasp := Vector3(0.171, 0.044, -0.225)
	_gem(root, clasp, Vector3(0.073, 0.052, 0.032), GOLD)
	for i in 3:
		var base := Vector3(0.067 + 0.067 * i, -0.055 - i * 0.024, -0.245 - float(i % 2) * 0.024)
		_rod(root, clasp, base, 0.008, GOLD)
		_drum(root, base, 0.023, 0.037, 0.053 + i * 0.010, bronze, 9)
		_ring(root, base - Vector3.UP * (0.023 + i * 0.004), 0.034, 0.0052, GOLD)
		_rod(root, base - Vector3.UP * 0.025, base - Vector3.UP * (0.066 + i * 0.010), 0.006, wine)
		_bead(root, base - Vector3.UP * (0.057 + i * 0.010), Vector3(0.023, 0.035, 0.023), wine)

static func _veil(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var length := 0.62 if side < 0 else 0.46
		var rows := [Vector3(side * 0.141, 0.085, 0.189), Vector3(side * 0.201, -0.077, 0.243),
			Vector3(side * 0.250, -length * 0.65, 0.313), Vector3(side * 0.263, -length, 0.341)]
		var widths := [0.045, 0.073, 0.064, 0.038]
		var upper := Color("8878a7") if side < 0.0 else Color("b591b5")
		_drape(root, rows, widths, upper, Color("56486b"), 0.018)
		_edge(root, rows, widths, 0.008, GOLD)
		var previous: Vector3 = rows[0] + Vector3.BACK * 0.029
		for i in range(1, rows.size()):
			var star: Vector3 = rows[i] + Vector3(0.018 * side if i == 2 else -0.009 * side, 0.027, 0.031)
			_rod(root, previous, star, 0.006, GOLD)
			_gem(root, star, Vector3(0.029, 0.041, 0.016), Color("efd4ad"))
			previous = star
		var tip: Vector3 = rows[3] + Vector3(0, -0.038, 0.027)
		_rod(root, previous, tip, 0.006, GOLD)
		_bead(root, tip, Vector3(0.018, 0.026, 0.014), Color("d0b4d4"))

static func _drape(root: Node3D, rows: Array, widths: Array, top: Color, bottom: Color, fold: float) -> void:
	const COLUMNS := 6
	for row in range(1, rows.size()):
		var dye := top.lerp(bottom, float(row - 1) / float(rows.size() - 2))
		var stripes := SurfaceTool.new()
		stripes.begin(Mesh.PRIMITIVE_TRIANGLES)
		for column in COLUMNS:
			var low := lerpf(-1.0, 1.0, float(column) / COLUMNS)
			var high := lerpf(-1.0, 1.0, float(column + 1) / COLUMNS)
			var a := _fold_point(rows[row - 1], widths[row - 1], low, fold)
			var b := _fold_point(rows[row - 1], widths[row - 1], high, fold)
			var c := _fold_point(rows[row], widths[row], high, fold)
			var d := _fold_point(rows[row], widths[row], low, fold)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				stripes.add_vertex(vertex)
		stripes.generate_normals()
		_mesh(root, stripes.commit(), Vector3.ZERO, _paint(dye, true))

static func _fold_point(center: Vector3, width: float, across: float, fold: float) -> Vector3:
	return center + Vector3(width * across, 0.008 * across * across, fold * (0.8 + 0.2 * cos(PI * across * 2.0)))

static func _edge(root: Node3D, rows: Array, widths: Array, thickness: float, tint: Color, depth := 1.0) -> void:
	for side: float in [-1.0, 1.0]:
		for i in range(1, rows.size()):
			var start := _fold_point(rows[i - 1], widths[i - 1], side * 0.97, depth * 0.022)
			var end := _fold_point(rows[i], widths[i], side * 0.97, depth * 0.022)
			_rod(root, start, end, thickness, tint)
	var last := rows.size() - 1
	_rod(root, _fold_point(rows[last], widths[last], -0.96, depth * 0.020),
		_fold_point(rows[last], widths[last], 0.96, depth * 0.020), thickness, tint)

static func _blade(root: Node3D, start: Vector3, tip: Vector3, width: float,
		left: Color, right: Color, face := -1.0) -> void:
	var direction := tip - start
	var axis := Vector3(-direction.y, direction.x, 0).normalized() * width
	var waist := start.lerp(tip, 0.37)
	var fold := waist + Vector3.BACK * width * face * 0.39
	_panel(root, [start, waist + axis, tip, fold], left)
	_panel(root, [start, fold, tip, waist - axis], right)

static func _leaf(root: Node3D, start: Vector3, tip: Vector3, width: float,
		left: Color, right: Color, face := 1.0) -> void:
	var shift := tip - start
	var axis := Vector3(-shift.y, shift.x, 0).normalized() * width
	var flank := start.lerp(tip, 0.39)
	var shoulder := start.lerp(tip, 0.70)
	var spine := shoulder + Vector3.BACK * face * width * 0.34
	_panel(root, [start, flank + axis, shoulder + axis * 0.73, tip, spine], left)
	_panel(root, [start, spine, tip, shoulder - axis * 0.63, flank - axis], right)

static func _panel(root: Node3D, border: Array, tint: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, border.size() - 1):
		tool.add_vertex(border[0])
		tool.add_vertex(border[i])
		tool.add_vertex(border[i + 1])
	tool.generate_normals()
	_mesh(root, tool.commit(), Vector3.ZERO, _paint(tint, true))

static func _rod(root: Node3D, start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	var axis := end - start
	if _rod_shape == null:
		_rod_shape = CylinderMesh.new()
		_rod_shape.radial_segments = 8
		_rod_shape.rings = 0
		_rod_shape.height = 1.0
	var line := _mesh(root, _rod_shape, start.lerp(end, 0.5), _paint(tint))
	line.basis = Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(Vector3(width, axis.length(), width))

static func _gem(root: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if _jewel == null:
		var facets := SurfaceTool.new()
		facets.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			var angle := TAU*i/8.0
			var a := Vector3(cos(angle)*0.62, sin(angle)*0.72, 0)
			var b := Vector3(cos(angle+PI/4)*0.62, sin(angle+PI/4)*0.72, 0)
			for p: Vector3 in [b,a,Vector3.BACK*0.47,a,b,Vector3.FORWARD*0.39]:
				facets.add_vertex(p)
		facets.generate_normals()
		_jewel = facets.commit()
	var gem := _mesh(root, _jewel, at, _paint(tint))
	gem.scale = size
	return gem

static func _bead(root: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radial_segments = 8
		_sphere.rings = 4
	var bead := _mesh(root, _sphere, at, _paint(tint))
	bead.scale = size
	return bead

static func _drum(root: Node3D, at: Vector3, top: float, bottom: float, height: float,
		tint: Color, sides: int) -> MeshInstance3D:
	var drum := CylinderMesh.new()
	drum.rings = 0
	drum.top_radius = top
	drum.bottom_radius = bottom
	drum.height = height
	drum.radial_segments = sides
	return _mesh(root, drum, at, _paint(tint))

static func _ring(root: Node3D, at: Vector3, radius: float, width: float, tint: Color) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width
	torus.outer_radius = radius + width
	torus.rings = 32
	torus.ring_segments = 6
	return _mesh(root, torus, at, _paint(tint))

static func _mesh(root: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	piece.material_override = paint
	root.add_child(piece)
	return piece

static func _paint(tint: Color, two_sided := false) -> StandardMaterial3D:
	var key := tint.to_html() + str(two_sided)
	if not _materials.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.roughness = 0.82
		if two_sided:
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tint.a < 1.0:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = paint
	return _materials[key]
