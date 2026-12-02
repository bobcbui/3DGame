extends CharacterBody3D

const BODY_LAYER := 1 << 3
const Harbor := preload("res://games/harbor/harbor_world.gd")
const TOP_SPEED := 19.5
const REVERSE_SPEED := 5.2

var speed := 0.0
var front_wheels: Array[Node3D] = []
var rollers: Array[Node3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var _stop_lamp: StandardMaterial3D
var _tail_lamp: StandardMaterial3D

func build(tint: Color) -> void:
	collision_layer = BODY_LAYER
	collision_mask = 1 | Harbor.DRIVING_LIMIT | BODY_LAYER
	floor_snap_length = 0.30
	floor_stop_on_slope = true
	var shell := BoxShape3D.new()
	shell.size = Vector3(1.76, 1.37, 4.14)
	var collision := CollisionShape3D.new()
	collision.position.y = 0.77
	collision.shape = shell
	add_child(collision)

	var paint := _material(tint, 0.30)
	paint.metallic = 0.33
	var edge := _material(tint.darkened(0.24), 0.36)
	var glass := _material(Color("#314b54"), 0.23)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rubber := _material(Color("#1b2226"), 0.83)
	var bright := _material(Color("#afb3a7"), 0.31)
	var white := _material(Color("#fff3c8"), 0.35)
	_tail_lamp = _material(Color("#ac443d"), 0.39)
	_stop_lamp = _material(Color("#ff6b45"), 0.32)
	_stop_lamp.emission_enabled = true
	_stop_lamp.emission = Color("#ed3d29")
	_stop_lamp.emission_energy_multiplier = 0.48

	_box(self, Vector3(0, 0.41, 0), Vector3(1.65, 0.25, 4.03), rubber)
	_box(self, Vector3(0, 0.69, 0), Vector3(1.76, 0.42, 3.93), paint)
	_box(self, Vector3(0, 0.87, -1.30), Vector3(1.64, 0.17, 1.28), paint)
	_box(self, Vector3(0, 0.85, 1.51), Vector3(1.66, 0.16, 0.91), paint)
	_box(self, Vector3(0, 1.48, 0.08), Vector3(1.31, 0.11, 1.40), paint)
	var low := [Vector3(-0.78, 0.89, -0.80), Vector3(0.78, 0.89, -0.80),
		Vector3(0.78, 0.89, 1.13), Vector3(-0.78, 0.89, 1.13)]
	var high := [Vector3(-0.635, 1.48, -0.57), Vector3(0.635, 1.48, -0.57),
		Vector3(0.635, 1.48, 0.68), Vector3(-0.635, 1.48, 0.68)]
	for i in 4:
		var next := (i + 1) % 4
		_quad(low[i], low[next], high[next], high[i], glass)
		var pillar := _box(self, (low[i] + high[i]) * 0.5, Vector3(0.095, (high[i] - low[i]).length(), 0.095), edge)
		pillar.quaternion = Quaternion(Vector3.UP, (high[i] - low[i]).normalized())
	for side in [-1.0, 1.0]:
		var x: float = side
		_box(self, Vector3(x * 0.72, 1.20, 0.18), Vector3(0.07, 0.53, 0.09), edge)
		_box(self, Vector3(x * 0.88, 0.80, 0.35), Vector3(0.035, 0.055, 0.21), bright)
		_box(self, Vector3(x * 0.89, 1.04, -0.49), Vector3(0.23, 0.12, 0.23), paint)
		_box(self, Vector3(x * 0.61, 0.74, -1.965), Vector3(0.41, 0.15, 0.085), white)
		brake_lamps.append(_box(self, Vector3(x * 0.61, 0.73, 1.98), Vector3(0.42, 0.14, 0.092), _tail_lamp))
		for axle in [-1.28, 1.22]:
			_wheel(Vector3(x * 0.80, 0.333, axle), x, axle < 0, rubber, bright)
	_box(self, Vector3(0, 0.57, -1.998), Vector3(0.86, 0.14, 0.08), rubber)
	_box(self, Vector3(0, 0.44, -2.02), Vector3(1.66, 0.090, 0.11), bright)
	_box(self, Vector3(0, 0.44, 2.00), Vector3(1.68, 0.105, 0.10), rubber)
	_box(self, Vector3(0, 0.61, 2.058), Vector3(0.39, 0.15, 0.025), white)

func drive(delta: float, pedal: float, steering: float, brake: bool) -> void:
	var previous := speed
	if brake:
		speed = move_toward(speed, 0.0, 23.0 * delta)
	elif is_zero_approx(pedal):
		speed = move_toward(speed, 0.0, 3.7 * delta)
	else:
		var reverse_input := not is_zero_approx(speed) and signf(pedal) != signf(speed)
		var desired := 0.0 if reverse_input else (TOP_SPEED if pedal > 0.0 else -REVERSE_SPEED)
		speed = move_toward(speed, desired, (15.0 if reverse_input else 8.1) * delta)
	var turn := lerpf(2.05, 0.83, absf(speed) / TOP_SPEED) * minf(absf(speed) / 2.4, 1.0)
	rotate_y(steering * signf(speed) * turn * delta)
	var forward := -global_basis.z
	velocity = forward * speed + Vector3.DOWN * 3.0
	move_and_slide()
	var projected := maxf(0.0, get_real_velocity().dot(forward) * signf(speed))
	if projected < absf(speed) * 0.63:
		speed = projected * signf(speed)
	for wheel in front_wheels:
		wheel.rotation.y = lerpf(wheel.rotation.y, steering * 0.45, minf(delta * 10.0, 1.0))
	for roller in rollers:
		roller.rotate_x(-speed * delta / 0.33)
	var stopping := brake or absf(previous) > absf(speed) + delta * 6.0
	for lamp in brake_lamps:
		lamp.material_override = _stop_lamp if stopping else _tail_lamp

func _wheel(at: Vector3, side: float, turns: bool, rubber: Material, metal: Material) -> void:
	var hub := Node3D.new()
	hub.position = at
	add_child(hub)
	if turns:
		front_wheels.append(hub)
	var roll := Node3D.new()
	hub.add_child(roll)
	rollers.append(roll)
	_disc(roll, Vector3.ZERO, 0.33, 0.24, rubber)
	_disc(roll, Vector3(side * 0.132, 0, 0), 0.234, 0.035, metal)
	_disc(roll, Vector3(side * 0.151, 0, 0), 0.076, 0.021, rubber)
	for spoke in 5:
		var angle := float(spoke) * TAU / 5.0
		var cap := _box(roll, Vector3(side * 0.154, cos(angle) * 0.133, sin(angle) * 0.133),
			Vector3(0.018, 0.12, 0.033), rubber)
		cap.rotation.x = angle

func _disc(parent: Node3D, point: Vector3, radius: float, length: float, surface: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	var face := MeshInstance3D.new()
	face.mesh = mesh
	face.material_override = surface
	face.position = point
	face.rotation.z = PI * 0.5
	parent.add_child(face)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, surface: Material) -> void:
	var panel := SurfaceTool.new()
	panel.begin(Mesh.PRIMITIVE_TRIANGLES)
	panel.set_material(surface)
	for vertex: Vector3 in [a, b, c, a, c, d]:
		panel.add_vertex(vertex)
	panel.generate_normals()
	var glass := MeshInstance3D.new()
	glass.mesh = panel.commit()
	add_child(glass)

func _box(parent: Node3D, point: Vector3, dimension: Vector3, surface: Material) -> MeshInstance3D:
	var cube := BoxMesh.new()
	cube.size = dimension
	var part := MeshInstance3D.new()
	part.mesh = cube
	part.material_override = surface
	part.position = point
	parent.add_child(part)
	return part

func _material(tint: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	return surface
