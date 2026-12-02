extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const BONES := {"hat": "J_Bip_C_Head", "glasses": "J_Bip_C_Head", "backpack": "J_Bip_C_UpperChest"}
static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _materials: Dictionary[Color, StandardMaterial3D] = {}

static func mount(rig: Skeleton3D, slot: String, id: String, layer: int) -> Node3D:
	var entry := Wardrobe.item(slot, id)
	if entry.is_empty():
		return null
	var bone: int = rig.find_bone(BONES[slot])
	if bone < 0:
		return null
	if not _meshes.has(id):
		var models := Node3D.new()
		match slot:
			"hat": _hat(models, id, entry[2], entry[3])
			"glasses": _glasses(models, id, entry[2], entry[3])
			"backpack": _backpack(models, id, entry[2], entry[3])
		_meshes[id] = _bake(models)
		models.free()
	var attachment := BoneAttachment3D.new()
	attachment.name = "Wear%s" % slot.capitalize()
	attachment.bone_idx = bone
	attachment.set_meta("item_id", id)
	rig.add_child(attachment)
	var surface := MeshInstance3D.new()
	surface.mesh = _meshes[id]
	surface.layers = layer
	surface.basis = rig.get_bone_global_rest(bone).basis.inverse()
	attachment.add_child(surface)
	return attachment

static func _hat(root: Node3D, id: String, tint: Color, binding: Color) -> void:
	if id == "field_hat":
		_disc(root, Vector3(0, 0.145, 0.006), Vector3(0.226, 0.010, 0.218), tint.darkened(0.12))
		_disc(root, Vector3(0, 0.155, 0.006), Vector3(0.223, 0.007, 0.216), tint)
		_disc(root, Vector3(0, 0.196, 0.006), Vector3(0.166, 0.088, 0.155), tint, 0.88)
		_ball(root, Vector3(0, 0.237, 0.006), Vector3(0.146, 0.053, 0.138), tint)
		_disc(root, Vector3(0, 0.170, 0.006), Vector3(0.168, 0.023, 0.157), binding)
		_box(root, Vector3(0.064, 0.173, -0.145), Vector3(0.032, 0.020, 0.009), Color("#debf8c"))
	elif id == "navy_cap":
		_ball(root, Vector3(0, 0.195, 0.012), Vector3(0.160, 0.088, 0.155), tint)
		_disc(root, Vector3(0, 0.164, 0.013), Vector3(0.158, 0.021, 0.151), tint.darkened(0.25))
		_disc(root, Vector3(0, 0.152, -0.104), Vector3(0.136, 0.012, 0.144), tint.darkened(0.07))
		_box(root, Vector3(0, 0.204, -0.139), Vector3(0.049, 0.019, 0.008), binding)
		_ball(root, Vector3(0, 0.282, 0.010), Vector3(0.012, 0.009, 0.012), binding)
	else:
		_ball(root, Vector3(0, 0.201, 0.016), Vector3(0.151, 0.123, 0.156), tint)
		_disc(root, Vector3(0, 0.151, 0.016), Vector3(0.154, 0.038, 0.158), tint.darkened(0.20))
		for i in 18:
			var angle := TAU * i / 18.0
			var point := Vector3(sin(angle) * 0.154, 0.15, 0.016 + cos(angle) * 0.158)
			_rod(root, point - Vector3.UP * 0.014, point + Vector3.UP * 0.014, 0.0022, tint.lightened(0.24))
		_ball(root, Vector3(0.006, 0.321, 0.024), Vector3.ONE * 0.042, binding)

static func _glasses(root: Node3D, id: String, tint: Color, shine: Color) -> void:
	var squared := id == "square_ink"
	var oval := id == "oval_teal"
	var y_radius := 0.029 if oval else 0.036
	var width := 0.044 if squared else 0.041
	for side: float in [-1, 1]:
		var lens := Vector3(side * 0.053, -0.003, -0.118)
		for i in 24:
			var here := TAU * i / 24.0
			var next := TAU * (i + 1) / 24.0
			var a := _lens_point(here, width, y_radius, squared)
			var b := _lens_point(next, width, y_radius, squared)
			_rod(root, lens + a, lens + b, 0.0034 if squared else 0.00265, tint)
		var hinge := lens + Vector3(side * (width + 0.003), 0.013, 0.0)
		_ball(root, hinge, Vector3(0.007, 0.0045, 0.0042), shine)
		_rod(root, hinge, Vector3(side * 0.112, 0.009, -0.019), 0.0031, tint)
		_rod(root, Vector3(side * 0.112, 0.009, -0.019), Vector3(side * 0.103, -0.008, 0.023), 0.0031, tint)
	_rod(root, Vector3(-0.018, 0.014, -0.121), Vector3(0, 0.018, -0.128), 0.003, tint)
	_rod(root, Vector3(0, 0.018, -0.128), Vector3(0.018, 0.014, -0.121), 0.003, tint)

static func _lens_point(angle: float, width: float, height: float, squared: bool) -> Vector3:
	var x := cos(angle)
	var y := sin(angle)
	if squared:
		x = signf(x) * pow(absf(x), 0.45)
		y = signf(y) * pow(absf(y), 0.45)
	return Vector3(x * width, y * height, 0.0)

static func _backpack(root: Node3D, id: String, tint: Color, trim: Color) -> void:
	var city := id == "violet_pack"
	var mail := id == "sand_pack"
	var body := Vector3(0.0, -0.115, 0.228)
	var width := 0.299 if mail else 0.259
	var depth := 0.143 if city else 0.148
	var height := 0.289 if mail else 0.326
	_rounded(root, body, Vector3(width, height, depth), tint, 0.031)
	_rounded(root, body + Vector3(0, -0.048, depth * 0.42), Vector3(width * 0.74, 0.129, 0.058), tint.darkened(0.16), 0.019)
	var lid := body + Vector3(0, height * 0.315, depth * 0.32)
	_rounded(root, lid, Vector3(width * 0.94, 0.088, depth * 0.73), tint.lightened(0.13), 0.019)
	_rod(root, body + Vector3(-0.092, -0.034, depth * 0.72), body + Vector3(0.092, -0.034, depth * 0.72), 0.0034, trim)
	_box(root, body + Vector3(0.072, -0.041, depth * 0.748), Vector3(0.009, 0.019, 0.007), trim)
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.365
		var path := PackedVector3Array([
			body + Vector3(x, 0.128, depth * 0.32), Vector3(x, 0.085, 0.088),
			Vector3(x, 0.106, 0.007), Vector3(x, 0.070, -0.073),
			Vector3(x * 1.08, 0.009, -0.135), Vector3(x * 1.10, -0.054, -0.152),
			Vector3(x, -0.132, -0.121), Vector3(x * 1.12, -0.215, -0.100),
			Vector3(x * 1.31, -0.251, 0.023), body + Vector3(x, -0.132, 0.003),
		])
		for i in range(1, path.size()):
			_ribbon(root, path[i - 1], path[i], 0.028, trim.darkened(0.47))
		_box(root, Vector3(x * 1.06, -0.166, -0.116), Vector3(0.034, 0.024, 0.009), trim.darkened(0.18))
		_rounded(root, body + Vector3(side * width * 0.48, -0.088, 0.008), Vector3(0.061, 0.109, 0.097), tint.darkened(0.21), 0.012)
		if not city:
			var latch := lid + Vector3(side * 0.076, -0.057, depth * 0.44)
			_rounded(root, latch, Vector3(0.026, 0.055, 0.009), trim, 0.004)
	var y := body.y + height * 0.52
	_rod(root, Vector3(-0.047, y, body.z), Vector3(-0.046, y + 0.023, body.z), 0.008, trim)
	_rod(root, Vector3(0.047, y, body.z), Vector3(0.046, y + 0.023, body.z), 0.008, trim)
	_rod(root, Vector3(-0.046, y + 0.023, body.z), Vector3(0.046, y + 0.023, body.z), 0.008, trim)
	_rounded(root, body + Vector3(0, -0.064, depth * 0.747), Vector3(0.050, 0.025, 0.009), trim, 0.005)

static func _ribbon(root: Node3D, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var strap := _box(root, (a + b) * 0.5, Vector3(width, a.distance_to(b), 0.015), tint)
	strap.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

static func _rounded(root: Node3D, at: Vector3, size: Vector3, tint: Color, bevel: float) -> void:
	_box(root, at, Vector3(size.x - bevel * 2, size.y, size.z), tint)
	_box(root, at, Vector3(size.x, size.y - bevel * 2, size.z), tint)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var edge := _disc(root, at + Vector3(x * (size.x * 0.5 - bevel), y * (size.y * 0.5 - bevel), 0),
				Vector3(bevel, size.z, bevel), tint)
			edge.rotation.x = PI * 0.5

static func _disc(root: Node3D, at: Vector3, dimensions: Vector3, tint: Color, taper := 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 22
	mesh.top_radius = taper
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	var part := _part(root, mesh, at, tint)
	part.scale = dimensions
	return part

static func _ball(root: Node3D, at: Vector3, radii: Vector3, tint: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 22
	mesh.rings = 10
	mesh.radius = 1.0
	mesh.height = 2.0
	_part(root, mesh, at, tint).scale = radii

static func _rod(root: Node3D, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 7
	mesh.top_radius = width
	mesh.bottom_radius = width
	mesh.height = a.distance_to(b)
	_part(root, mesh, (a + b) * 0.5, tint).quaternion = Quaternion(Vector3.UP, (b - a).normalized())

static func _box(root: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _part(root, mesh, at, tint)

static func _part(root: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.roughness = 0.70
		_materials[tint] = paint
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _materials[tint]
	root.add_child(instance)
	return instance

static func _bake(root: Node3D) -> ArrayMesh:
	var groups: Dictionary = {}
	for instance: MeshInstance3D in root.get_children():
		var paint := instance.material_override
		if not groups.has(paint):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[paint] = tool
		var brush: SurfaceTool = groups[paint]
		brush.append_from(instance.mesh, 0, instance.transform)
	var result := ArrayMesh.new()
	for paint: Material in groups:
		var brush: SurfaceTool = groups[paint]
		brush.set_material(paint)
		brush.commit(result)
	return result
