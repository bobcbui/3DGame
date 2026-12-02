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
	body.metallic = 0.36
	body.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim := _surface(tint.darkened(0.29), 0.35)
	var tire := _surface(Tires, 0.81)
	var rim := _surface(Chrome, 0.32)
	var white := _surface(Beam, 0.29, 0.52)
	var tail := _surface(Tail, 0.33, 0.75)
	var blue := _surface(Jet, 0.27, 1.4)

	_skin(body)
	_box(self, Vector3(0, 0.39, -1.72), Vector3(1.75, 0.11, 0.26), tire)
	_box(self, Vector3(0, 0.64, -1.22), Vector3(1.23, 0.20, 0.89), body)
	_box(self, Vector3(0, 0.70, -1.31), Vector3(0.25, 0.12, 0.74), white)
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
		_box(self, Vector3(side * 0.74, 0.58, -0.12), Vector3(0.31, 0.22, 1.69), trim)
		_box(self, Vector3(side * 0.86, 0.52, -0.10), Vector3(0.08, 0.09, 1.33), white)
		_box(self, Vector3(side * 0.69, 0.60, -1.61), Vector3(0.34, 0.11, 0.18), white)
		_box(self, Vector3(side * 0.69, 0.66, 1.55), Vector3(0.39, 0.12, 0.09), tail)
		_box(self, Vector3(side * 0.67, 0.93, 1.65), Vector3(0.12, 0.35, 0.16), trim)
		_box(self, Vector3(side * 0.91, 1.14, 1.67), Vector3(0.09, 0.24, 0.37), body)
		for axle: float in [-1.11, 1.02]:
			_wheel(Vector3(side * 0.89, 0.345, axle), side, axle < 0, tire, rim, trim)
		var flame := CylinderMesh.new()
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
	_build_smoke()

func step(delta: float, speed: float, steer: float, drifting: bool, boosting: bool) -> void:
	for wheel in wheels:
		wheel.rotate_x(-speed * delta / 0.345)
	for wheel in front:
		wheel.rotation.y = lerpf(wheel.rotation.y, -steer * 0.39, minf(1.0, delta * 13.0))
	for jet in jets:
		jet.visible = boosting
		if boosting:
			jet.scale.y = 0.92 + sin(float(Time.get_ticks_msec()) * 0.024) * 0.22
	_smoke.emitting = drifting

func place_driver(driver: MorphAvatar) -> void:
	driver.position = Vector3(0, 0.36, 0.18)
	driver.rotation = Vector3(0, PI, 0)
	driver.scale *= 0.84
	driver.motion.seat_driver(to_global(WHEEL_CENTER + Vector3.LEFT * 0.151),
		to_global(WHEEL_CENTER + Vector3.RIGHT * 0.151))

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

func _build_smoke() -> void:
	var vapor := SphereMesh.new()
	vapor.radius = 0.14
	vapor.height = 0.28
	vapor.radial_segments = 6
	vapor.rings = 4
	vapor.material = _surface(Color("#bec4d1"), 0.9)
	_smoke = CPUParticles3D.new()
	_smoke.mesh = vapor
	_smoke.position = Vector3(0, 0.24, 1.16)
	_smoke.amount = 27
	_smoke.lifetime = 0.41
	_smoke.direction = Vector3(0, 0.35, 1)
	_smoke.spread = 50.0
	_smoke.gravity = Vector3(0, 0.95, 0)
	_smoke.initial_velocity_min = 0.9
	_smoke.initial_velocity_max = 3.4
	_smoke.scale_amount_min = 0.43
	_smoke.scale_amount_max = 1.4
	_smoke.emitting = false
	add_child(_smoke)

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
