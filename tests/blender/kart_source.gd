extends Node3D

const Tires := Color("#1c2234")
const Chrome := Color("#c5d9e2")
const Tail := Color("#ff6d81")
const Beam := Color("#ddfff3")
const Jet := Color("#58f1ff")
const WHEEL_CENTER := Vector3(0, 0.99, -0.34)

var wheels: Array[Node3D] = []
var front: Array[Node3D] = []
var jets: Array[MeshInstance3D] = []
var _smoke: CPUParticles3D

func build(tint: Color) -> void:
	var body := _surface(tint, 0.24)
	body.resource_name = "BodyPaint"
	body.metallic = 0.36
	body.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim := _surface(tint.darkened(0.29), 0.35)
	trim.resource_name = "BodyTrim"
	var pearl := _surface(Color("#f4f3e9"), 0.28)
	pearl.metallic = 0.23
	var tire := _surface(Tires, 0.81)
	var rim := _surface(Chrome, 0.32)
	var white := _surface(Beam, 0.29, 0.52)
	var tail := _surface(Tail, 0.33, 0.75)
	var blue := _surface(Jet, 0.27, 1.4)

	_skin(body)
	_box(self, Vector3(0, 0.39, -1.72), Vector3(1.75, 0.11, 0.26), tire)
	_fairing(0.0, [
		Vector4(-1.84, 0.16, 0.46, 0.049), Vector4(-1.73, 0.47, 0.50, 0.095),
		Vector4(-1.48, 0.58, 0.56, 0.15), Vector4(-1.08, 0.51, 0.64, 0.19),
		Vector4(-0.75, 0.37, 0.67, 0.18), Vector4(-0.50, 0.25, 0.65, 0.11),
		Vector4(-0.43, 0.11, 0.63, 0.04)], pearl)
	_box(self, Vector3(0, 0.48, 0.19), Vector3(0.64, 0.10, 0.82), tire)
	var seat := _box(self, Vector3(0, 0.69, 0.67), Vector3(0.68, 0.55, 0.13), tire)
	seat.rotation.x = -0.13
	_box(self, Vector3(0, 0.76, 1.18), Vector3(1.31, 0.13, 0.48), body)
	_box(self, Vector3(0, 1.12, 1.66), Vector3(1.93, 0.12, 0.39), trim)
	_box(self, Vector3(0, 1.17, 1.68), Vector3(1.94, 0.043, 0.27), white)
	_box(self, Vector3(0, 0.4, 1.71), Vector3(1.79, 0.19, 0.19), tire)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.127
	ring.outer_radius = 0.176
	ring.rings = 12
	ring.ring_segments = 8
	var steering := MeshInstance3D.new()
	steering.mesh = ring
	steering.material_override = tire
	steering.position = WHEEL_CENTER
	steering.rotation.x = -1.25
	add_child(steering)
	for side: float in [-1.0, 1.0]:
		_fairing(side * 0.75, [
			Vector4(-1.01, 0.074, 0.48, 0.049), Vector4(-0.78, 0.18, 0.54, 0.12),
			Vector4(-0.42, 0.22, 0.57, 0.14), Vector4(0.23, 0.20, 0.61, 0.15),
			Vector4(0.69, 0.17, 0.64, 0.14), Vector4(0.95, 0.092, 0.63, 0.064)], pearl)
		for vent in 4:
			var slit := _box(self, Vector3(side * 0.74, 0.755, 0.25 + vent * 0.088),
				Vector3(0.22, 0.018, 0.034), tire)
			slit.rotation.z = side * 0.11
		for fin in 3:
			var blade := _box(self, Vector3(side * (0.17 + fin * 0.17), 0.37, 1.73),
				Vector3(0.051, 0.18, 0.31), tire)
			blade.rotation.x = -0.23
		_box(self, Vector3(side * 0.86, 0.52, -0.10), Vector3(0.08, 0.09, 1.33), white)
		_box(self, Vector3(side * 0.69, 0.60, -1.61), Vector3(0.34, 0.11, 0.18), white)
		_box(self, Vector3(side * 0.69, 0.66, 1.55), Vector3(0.39, 0.12, 0.09), tail)
		_box(self, Vector3(side * 0.67, 0.93, 1.65), Vector3(0.12, 0.35, 0.16), trim)
		_box(self, Vector3(side * 0.91, 1.14, 1.67), Vector3(0.09, 0.24, 0.37), pearl)
		for axle: float in [-1.11, 1.02]:
			_wheel(Vector3(side * 0.89, 0.345, axle), side, axle < 0, tire, rim, trim)
		var flame := CylinderMesh.new()
		flame.rings = 0
		flame.top_radius = 0.11
		flame.bottom_radius = 0.015
		flame.height = 0.89
		flame.radial_segments = 11
		var burst := MeshInstance3D.new()
		burst.mesh = flame
		burst.material_override = blue
		burst.position = Vector3(side * 0.39, 0.48, 2.14)
		burst.rotation.x = -PI * 0.5
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.hide()
		add_child(burst)
		jets.append(burst)


# Each longitudinal station defines distance, half-width, centre height and half-height.
func _fairing(center_x: float, stations: Array[Vector4], surface: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	for section in stations:
		var ring := PackedVector3Array()
		for spoke in 24:
			var angle := TAU * spoke / 24.0
			ring.append(Vector3(center_x + section.y * cos(angle), section.z + section.w * sin(angle), section.x))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings.size() - 1:
		for j in 24:
			var k := (j + 1) % 24
			for point: Vector3 in [rings[i][j], rings[i + 1][j], rings[i][k],
					rings[i][k], rings[i + 1][j], rings[i + 1][k]]:
				tool.add_vertex(point)
	for i: int in [0, rings.size() - 1]:
		var tip := Vector3(center_x, stations[i].z, stations[i].x)
		for j in 24:
			var k := (j + 1) % 24
			tool.add_vertex(tip)
			tool.add_vertex(rings[i][j if i == 0 else k])
			tool.add_vertex(rings[i][k if i == 0 else j])
	tool.generate_normals()
	tool.index()
	var shell := MeshInstance3D.new()
	shell.mesh = tool.commit()
	shell.material_override = surface
	add_child(shell)

func _skin(surface: Material) -> void:
	var stations := [
		Vector3(0.71, 0.51, -1.72), Vector3(0.88, 0.59, -1.41),
		Vector3(0.94, 0.57, -0.54), Vector3(0.88, 0.59, 0.81), Vector3(0.79, 0.54, 1.63),
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(stations.size() - 1):
		var at: Vector3 = stations[i]
		var next: Vector3 = stations[i + 1]
		var a := [Vector3(-at.x, 0.29, at.z), Vector3(-at.x * 0.93, at.y, at.z),
			Vector3(at.x * 0.93, at.y, at.z), Vector3(at.x, 0.29, at.z)]
		var b := [Vector3(-next.x, 0.29, next.z), Vector3(-next.x * 0.93, next.y, next.z),
			Vector3(next.x * 0.93, next.y, next.z), Vector3(next.x, 0.29, next.z)]
		for side in 3:
			for vertex: Vector3 in [a[side], b[side], a[side + 1], b[side], b[side + 1], a[side + 1]]:
				tool.add_vertex(vertex)
	tool.generate_normals()
	var shell := MeshInstance3D.new()
	shell.mesh = tool.commit()
	shell.material_override = surface
	add_child(shell)

func _wheel(position_3d: Vector3, side: float, turns: bool, tire: Material, rim: Material, trim: Material) -> void:
	var swivel := Node3D.new()
	swivel.position = position_3d
	add_child(swivel)
	if turns:
		front.append(swivel)
	var hub := Node3D.new()
	swivel.add_child(hub)
	wheels.append(hub)
	_disc(hub, 0.345, 0.30, 0.0, tire)
	_disc(hub, 0.246, 0.042, side * 0.151, rim)
	_disc(hub, 0.101, 0.038, side * 0.177, trim)
	for i in 5:
		var angle := float(i) * TAU / 5.0
		var spoke := _box(hub, Vector3(side * 0.179, cos(angle) * 0.143, sin(angle) * 0.143),
			Vector3(0.023, 0.102, 0.038), trim)
		spoke.rotation.x = angle

func _disc(parent: Node3D, radius: float, length: float, x: float, tint: Material) -> void:
	var disc := CylinderMesh.new()
	disc.rings = 0
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = length
	disc.radial_segments = 16
	var part := MeshInstance3D.new()
	part.mesh = disc
	part.material_override = tint
	part.rotation.z = PI * 0.5
	part.position.x = x
	parent.add_child(part)

func _box(parent: Node3D, position_3d: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = position_3d
	parent.add_child(part)
	return part

func _surface(tint: Color, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	if emission > 0.0:
		surface.emission_enabled = true
		surface.emission = tint
		surface.emission_energy_multiplier = emission
	return surface
