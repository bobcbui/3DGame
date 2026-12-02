extends CharacterBody3D
## Delivery scooter. Front is local +Z and speed is signed while reversing.

const Rig := preload("res://scripts/rigged_avatar.gd")

var appearance: Dictionary
var avatar: MorphAvatar
var active := false
var throttle := 0.0
var steer_heading := 0.0
var boosting := false
var speed := 0.0

const WHEEL_RADIUS := 0.30
const CRUISE := 11.0
const EXPRESS := 16.0
const REVERSE := 3.0
const BIKE_NAMES := ["城市踏板", "复古弯梁", "轻型街车"]

var bike_index := 0

var _swatches := {}
var _vehicle := Node3D.new()
var _bike_body: Node3D
var _courier := Node3D.new()
var _wheels: Array[Node3D] = []
var _lean := 0.0
var _roll_speed := 0.0


func _ready() -> void:
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(48.0)
	var contact := CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.radius = 0.35
	hull.height = 1.75
	contact.shape = hull
	contact.rotation.x = PI / 2.0
	contact.position.y = 0.35
	add_child(contact)
	_vehicle.name = "Scooter"
	add_child(_vehicle)
	_courier.name = "Courier"
	_vehicle.add_child(_courier)
	set_bike(bike_index)
	_build_cargo()
	avatar = Rig.spawn_in_world(_courier, appearance)
	avatar.position = Vector3(0, 0.43, -0.075)
	avatar.scale *= 0.90
	avatar.motion.seat_driver(_vehicle.to_global(Vector3(0.299, 1.20, 0.54)),
		_vehicle.to_global(Vector3(-0.299, 1.20, 0.54)), true)


func set_bike(index: int) -> void:
	if index < 0 or index >= BIKE_NAMES.size():
		return
	if index == bike_index and _bike_body != null:
		return
	bike_index = index
	if not _vehicle.is_inside_tree():
		return
	_wheels.clear()
	if _bike_body != null:
		_bike_body.free()
	_bike_body = Node3D.new()
	_bike_body.name = ["CityScooter", "ClassicCub", "StreetBike"][index]
	_vehicle.add_child(_bike_body)
	match index:
		0: _build_scooter()
		1: _build_motorcycle(true)
		2: _build_motorcycle(false)


func stop_driving() -> void:
	active = false
	throttle = 0.0
	boosting = false
	_roll_speed = 0.0
	speed = 0.0
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	var turn := 0.0
	var wheel_speed := 0.0
	if active:
		var goal := throttle * (EXPRESS if boosting else CRUISE)
		var acceleration := 12.0
		if throttle < 0.0:
			goal = 0.0 if _roll_speed > 0.0 else -REVERSE
			acceleration = 21.0 if _roll_speed > 0.0 else 7.0
		elif is_zero_approx(throttle):
			acceleration = 6.0
		_roll_speed = move_toward(_roll_speed, goal, acceleration * delta)
		var turn_speed := lerpf(5.4, 2.9, clampf(absf(_roll_speed) / EXPRESS, 0.0, 1.0))
		turn = clampf(angle_difference(rotation.y, steer_heading), -0.7, 0.7)
		rotation.y = rotate_toward(rotation.y, steer_heading, turn_speed * delta)
		var forward := Vector3(sin(rotation.y),0.0,cos(rotation.y))
		velocity.x = forward.x * _roll_speed
		velocity.z = forward.z * _roll_speed
		velocity.y = -0.65 if is_on_floor() else maxf(velocity.y - 22.0 * delta, -32.0)
		move_and_slide()
		var moved := get_real_velocity()
		speed = Vector2(moved.x, moved.z).length()
		wheel_speed = moved.dot(forward)
		if get_slide_collision_count() > 0 and speed < absf(_roll_speed) * 0.5:
			_roll_speed = wheel_speed
	_lean = lerpf(_lean, -turn * minf(speed / CRUISE, 1.0) * 0.38, 1.0 - exp(-8.0 * delta))
	_vehicle.rotation.z = _lean
	for wheel in _wheels:
		wheel.rotation.x += wheel_speed / wheel.position.y * delta


func _mat(hex_color: String, metal := false) -> StandardMaterial3D:
	var key := hex_color + str(metal)
	if not _swatches.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(hex_color)
		material.metallic = 0.42 if metal else 0.0
		material.roughness = 0.42 if metal else 0.79
		_swatches[key] = material
	return _swatches[key]


func _mesh(parent: Node3D, shape: Mesh, position_local: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.position = position_local
	parent.add_child(part)
	return part


func _block(parent: Node3D, where: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent, shape, where, material)


func _blob(parent: Node3D, where: Vector3, radii: Vector3, material: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	shape.radius = 1.0
	shape.height = 2.0
	var part := _mesh(parent, shape, where, material)
	part.scale = radii
	return part


func _rod(parent: Node3D, a: Vector3, b: Vector3, base: float, end: float, material: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 12
	shape.rings = 1
	shape.bottom_radius = base
	shape.top_radius = end
	shape.height = a.distance_to(b)
	var part := _mesh(parent, shape, (a + b) * 0.5, material)
	part.quaternion = Quaternion(Vector3.UP, a.direction_to(b))
	return part


# Horizontal sections of a molded body. Each row gives height, X radius, Z radius and Z offset.
func _shell(parent: Node3D, where: Vector3, rows: Array, sides: int, material: Material, boxy := false) -> MeshInstance3D:
	var rings: Array[PackedVector3Array] = []
	for row: Vector4 in rows:
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var x := sin(angle)
			var z := cos(angle)
			if boxy:
				# A superellipse gives luggage and coachwork gently rounded corners.
				x = signf(x) * pow(absf(x), 0.42)
				z = signf(z) * pow(absf(z), 0.42)
			ring.append(Vector3(x * row.y, row.x, z * row.z + row.w))
		rings.append(ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rings.size() - 1):
		for i in sides:
			var next := (i + 1) % sides
			for point in [rings[j][i], rings[j + 1][i], rings[j + 1][next], rings[j][i], rings[j + 1][next], rings[j][next]]:
				surface.add_vertex(point)
	for i in sides:
		var next := (i + 1) % sides
		var bottom: Vector4 = rows.front()
		var top: Vector4 = rows.back()
		for point in [Vector3(0, bottom.x, bottom.w), rings[0][i], rings[0][next], Vector3(0, top.x, top.w), rings[-1][next], rings[-1][i]]:
			surface.add_vertex(point)
	surface.generate_normals()
	return _mesh(parent, surface.commit(), where, material)


func _wheel(z: float, radius := WHEEL_RADIUS, spoke_count := 5) -> void:
	var wheel := Node3D.new()
	wheel.position = Vector3(0, radius, z)
	wheel.scale = Vector3.ONE * (radius / WHEEL_RADIUS)
	_bike_body.add_child(wheel)
	_wheels.append(wheel)
	var tire := TorusMesh.new()
	tire.outer_radius = WHEEL_RADIUS
	tire.inner_radius = 0.163
	tire.rings = 32
	tire.ring_segments = 10
	_mesh(wheel, tire, Vector3.ZERO, _mat("#253037")).rotation.z = PI / 2.0
	var alloy := _mat("#bfcdc4", true)
	_rod(wheel, Vector3(-0.08,0,0), Vector3(0.08,0,0), 0.073, 0.073, alloy)
	for side: float in [-1.0, 1.0]:
		var rim := TorusMesh.new()
		rim.outer_radius = 0.211
		rim.inner_radius = 0.17
		rim.rings = 24
		rim.ring_segments = 8
		_mesh(wheel, rim, Vector3(side * 0.039,0,0), alloy).rotation.z = PI / 2.0
		for i in spoke_count:
			var ang := TAU * i / spoke_count
			var end := Vector3(side * 0.042, sin(ang) * 0.182, cos(ang) * 0.182)
			var width := 0.011 if spoke_count > 6 else 0.025
			_rod(wheel, Vector3(side * 0.066,0,0), end, width, width * 0.65, alloy)


func _build_scooter() -> void:
	var green := _mat("#578e83")
	var deep := _mat("#34575b")
	var ivory := _mat("#f4e7c9")
	var dark := _mat("#303a40")
	var metal := _mat("#b6c8bc", true)
	var amber := _mat("#f5b459")
	_wheel(-0.72)
	_wheel(0.74)
	# Rear monocoque, footboard and curved leg shield.
	_shell(_bike_body, Vector3(0,0,-0.49), [Vector4(0.39,0.16,0.39,0),Vector4(0.47,0.245,0.49,-0.03),Vector4(0.64,0.268,0.51,-0.03),Vector4(0.78,0.226,0.41,0.02),Vector4(0.82,0.19,0.35,0.03)], 24, green, true)
	_shell(_bike_body, Vector3(0,0,0.16), [Vector4(0.32,0.17,0.36,0),Vector4(0.37,0.215,0.46,0),Vector4(0.435,0.215,0.45,0)], 20, deep, true)
	_shell(_bike_body, Vector3(0,0,0.17), [Vector4(0.432,0.211,0.436,0),Vector4(0.451,0.207,0.432,0)], 20, dark, true)
	_shell(_bike_body, Vector3(0,0,0.51), [Vector4(0.38,0.188,0.12,-0.06),Vector4(0.50,0.218,0.123,0.035),Vector4(0.71,0.22,0.105,0.087),Vector4(0.94,0.19,0.091,0.14),Vector4(1.07,0.12,0.066,0.15)], 24, ivory, true)
	_shell(_bike_body, Vector3(0,0,0.54), [Vector4(0.54,0.118,0.078,0.098),Vector4(0.77,0.118,0.067,0.135),Vector4(1.04,0.076,0.052,0.16)], 16, green, true)
	# Seat piping and slightly raised pillion.
	_shell(_bike_body, Vector3(0,0,-0.38), [Vector4(0.814,0.19,0.38,0),Vector4(0.835,0.208,0.406,0)], 24, ivory, true)
	_shell(_bike_body, Vector3(0,0,-0.38), [Vector4(0.835,0.209,0.409,0),Vector4(0.892,0.208,0.402,0),Vector4(0.929,0.17,0.36,-0.01)], 24, dark, true)
	for side: float in [-1.0, 1.0]:
		_rod(_bike_body, Vector3(side*0.10,0.31,0.74), Vector3(side*0.10,0.70,0.64), 0.036,0.029, metal)
		_rod(_bike_body, Vector3(side*0.13,0.32,-0.72), Vector3(side*0.17,0.53,-0.35), 0.044,0.046, deep)
		_rod(_bike_body, Vector3(side*0.25,0.59,-0.73), Vector3(side*0.256,0.623,-0.35), 0.013,0.013, ivory)
		_blob(_bike_body, Vector3(side*0.18,0.69,-0.94), Vector3(0.043,0.055,0.045), amber)
		_rod(_bike_body, Vector3(side*0.07,1.12,0.65), Vector3(side*0.28,1.20,0.55), 0.027,0.022, metal)
		_rod(_bike_body, Vector3(side*0.24,1.20,0.55), Vector3(side*0.35,1.20,0.53), 0.031,0.031, dark)
		_rod(_bike_body, Vector3(side*0.218,1.18,0.58), Vector3(side*0.30,1.40,0.65), 0.010,0.009, metal)
		_blob(_bike_body, Vector3(side*0.32,1.415,0.65), Vector3(0.066,0.044,0.025), deep)
		_blob(_bike_body, Vector3(side*0.32,1.416,0.634), Vector3(0.056,0.035,0.013), metal)
	_blob(_bike_body, Vector3(0,0.71,-0.977), Vector3(0.111,0.043,0.026), _mat("#cb5143"))
	_blob(_bike_body, Vector3(0,0.568,0.76), Vector3(0.135,0.066,0.27), green)
	_rod(_bike_body, Vector3(0,0.85,0.65), Vector3(0,1.14,0.65), 0.043,0.048, deep)
	_blob(_bike_body, Vector3(0,1.145,0.673), Vector3(0.156,0.10,0.112), green)
	_blob(_bike_body, Vector3(0,1.15,0.747), Vector3(0.119,0.078,0.044), metal)
	_blob(_bike_body, Vector3(0,1.15,0.773), Vector3(0.101,0.064,0.031), _mat("#fff0b3"))
	_block(_bike_body, Vector3(0,0.873,0.741), Vector3(0.076,0.026,0.009), ivory)


func _build_motorcycle(classic: bool) -> void:
	var body := _bike_body
	var paint := _mat("#b54835") if classic else _mat("#396a9f")
	var frame := _mat("#f3e0b4") if classic else _mat("#da663a")
	var saddle := _mat("#754e37") if classic else _mat("#2d3640")
	var black := _mat("#283438")
	var chrome := _mat("#bbc4bf", true)
	var iron := _mat("#626d71", true)
	var lamp := _mat("#ffe7ad")
	var radius := 0.32 if classic else 0.34
	var front_z := 0.78 if classic else 0.84
	var rear_z := -0.73
	var spokes := 12 if classic else 4
	_wheel(rear_z, radius, spokes)
	_wheel(front_z, radius, spokes)
	var seat_width := 0.158 if classic else 0.185
	_shell(body, Vector3(0,0,-0.46), [Vector4(0.78,seat_width,0.398,0),
		Vector4(0.815,seat_width + 0.018,0.423,0), Vector4(0.893,seat_width,0.398,0),
		Vector4(0.91,seat_width - 0.02,0.36,0)], 20, saddle, true)
	# Both frames meet the same handle grips, boot pegs and rear cargo mount.
	for side: float in [-1.0, 1.0]:
		_rod(body, Vector3(side * 0.105,radius,front_z), Vector3(side * 0.105,0.94,0.60), 0.036,0.029, chrome)
		_rod(body, Vector3(side * 0.106,radius,front_z), Vector3(side * 0.106,0.60,front_z - 0.10), 0.045,0.043, iron if classic else black)
		_rod(body, Vector3(side * 0.13,radius,rear_z), Vector3(side * 0.15,0.44,-0.03), 0.046,0.042, iron)
		_rod(body, Vector3(side * 0.14,radius,-0.68), Vector3(side * 0.155,0.76,-0.54), 0.022,0.025, chrome)
		_rod(body, Vector3(side * 0.14,0.48,-0.63), Vector3(side * 0.155,0.74,-0.55), 0.039,0.040, black)
		_rod(body, Vector3(side * 0.10,0.99,0.60), Vector3(side * 0.30,1.20,0.53), 0.023,0.022, chrome)
		_rod(body, Vector3(side * 0.245,1.20,0.535), Vector3(side * 0.36,1.20,0.515), 0.03,0.03, black)
		_rod(body, Vector3(side * 0.25,1.18,0.565), Vector3(side * 0.335,1.37,0.62), 0.011,0.01, chrome)
		_blob(body, Vector3(side * 0.345,1.389,0.62), Vector3(0.060,0.044,0.026), black)
		_blob(body, Vector3(side * 0.345,1.389,0.598), Vector3(0.051,0.037,0.012), chrome)
		_blob(body, Vector3(side * 0.16,1.025,0.68), Vector3(0.028,0.027,0.043), _mat("#e7a349"))
		_rod(body, Vector3(0,0.45,0.16),Vector3(side * 0.24,0.45,0.16),0.024,0.024,black)
		_rod(body, Vector3(side * 0.12,0.76,-0.18),Vector3(side * 0.12,0.44,0),0.034,0.035,frame)
		_rod(body, Vector3(side * 0.12,0.44,0),Vector3(side * 0.12,0.65,-0.55),0.029,0.031,frame)
	_blob(body, Vector3(0,0.395,-0.06), Vector3(0.155,0.138,0.146), iron)
	_blob(body, Vector3(0,0.52,0.065), Vector3(0.141,0.122,0.101), black)
	for fin in 4:
		_block(body, Vector3(0,0.46 + 0.031 * fin,0.065),Vector3(0.288,0.013,0.19),iron)
	# A curved set of chrome pipes sits proud of the rear wheel.
	_rod(body, Vector3(0.127,0.52,0.12),Vector3(0.216,0.306,0.18),0.033,0.038,chrome)
	_rod(body, Vector3(0.216,0.306,0.18),Vector3(0.226,0.346,-0.43),0.038,0.047,chrome)
	_rod(body, Vector3(0.226,0.346,-0.43),Vector3(0.228,0.405,-0.91),0.060,0.072,chrome if classic else black)
	_rod(body, Vector3(0.228,0.405,-0.91),Vector3(0.228,0.409,-0.926),0.047,0.047,black)
	_blob(body, Vector3(0,0.62,-0.90),Vector3(0.13,0.06,0.22),paint)
	_block(body, Vector3(0,0.733,-0.877),Vector3(0.18,0.052,0.05),_mat("#c24a38"))
	if classic:
		# Pressed-steel underbone frame and a long rounded front mudguard.
		_shell(body, Vector3(0,0,-0.45),[Vector4(0.54,0.10,0.20,0.07),
			Vector4(0.65,0.142,0.39,0),Vector4(0.781,0.156,0.392,0)],22,paint,true)
		var spine := _blob(body,Vector3(0,0.715,0.31),Vector3(0.137,0.143,0.449),frame)
		spine.rotation.x = -0.56
		var neck := _blob(body,Vector3(0,0.925,0.57),Vector3(0.109,0.12,0.22),paint)
		neck.rotation.x = -0.65
		_blob(body,Vector3(0,0.628,front_z),Vector3(0.106,0.050,0.310),paint)
		_blob(body,Vector3(0,1.077,0.671),Vector3(0.129,0.124,0.112),chrome)
		_blob(body,Vector3(0,1.077,0.755),Vector3(0.102,0.098,0.049),lamp)
		for side: float in [-1.0,1.0]:
			_blob(body,Vector3(side * 0.146,0.694,-0.45),Vector3(0.019,0.051,0.148),frame)
			_rod(body, Vector3(side * 0.128,0.72,-0.60), Vector3(side * 0.15,0.77,-0.81),0.013,0.013,chrome)
	else:
		# Exposed trellis, faceted high tank and angular tail form the street bike silhouette.
		_shell(body,Vector3(0,0,0.17),[Vector4(0.67,0.115,0.293,0.015),
			Vector4(0.80,0.176,0.301,0.016),Vector4(0.955,0.192,0.248,0.033),
			Vector4(1.033,0.12,0.138,0.053)],8,paint,true)
		_shell(body,Vector3(0,0,-0.55),[Vector4(0.61,0.065,0.09,0.14),
			Vector4(0.73,0.141,0.26,0.02),Vector4(0.805,0.178,0.36,0)],8,paint,true)
		for side: float in [-1.0,1.0]:
			var head_tube := Vector3(side * 0.12,0.89,0.49)
			var crank := Vector3(side * 0.16,0.44,0.015)
			var rear := Vector3(side * 0.165,0.77,-0.28)
			_rod(body,head_tube,crank,0.035,0.036,frame)
			_rod(body,head_tube,rear,0.028,0.034,frame)
			_rod(body,crank,rear,0.029,0.032,frame)
		_blob(body,Vector3(0,0.661,front_z - 0.01),Vector3(0.13,0.043,0.194),paint)
		_shell(body,Vector3(0,0,0.70),[Vector4(0.93,0.055,0.080,0.035),
			Vector4(1.04,0.141,0.077,0.013),Vector4(1.13,0.115,0.073,-0.012)],6,black,true)
		_block(body,Vector3(0,1.041,0.787),Vector3(0.205,0.036,0.021),lamp)
		var visor := _block(body,Vector3(0,1.142,0.684),Vector3(0.207,0.13,0.021),_mat("#657079"))
		visor.rotation.x = -0.33


func _build_cargo() -> void:
	var cargo := Node3D.new()
	cargo.position = Vector3(0,0,-0.98)
	_vehicle.add_child(cargo)
	var navy := _mat("#344c51")
	var honey := _mat("#dc9a42")
	var lid := _mat("#ffc66a")
	var cream := _mat("#fff1cc")
	for s: float in [-1.0, 1.0]:
		_rod(cargo, Vector3(s*0.15,0.66,0.24), Vector3(s*0.22,0.915,-0.23), 0.022,0.022, navy)
	_block(cargo, Vector3(0,0.914,0), Vector3(0.62,0.043,0.54), navy)
	_shell(cargo, Vector3.ZERO, [Vector4(0.925,0.286,0.237,0),Vector4(0.96,0.321,0.269,0),Vector4(1.352,0.326,0.275,0)], 24, honey, true)
	_shell(cargo, Vector3.ZERO, [Vector4(1.328,0.328,0.278,0),Vector4(1.366,0.331,0.282,0)], 24, navy, true)
	_shell(cargo, Vector3.ZERO, [Vector4(1.365,0.337,0.285,0),Vector4(1.405,0.33,0.278,0),Vector4(1.429,0.304,0.259,0)], 24, lid, true)
	var brand := _block(cargo, Vector3(0,1.15,-0.276), Vector3(0.41,0.147,0.01), navy)
	_lettering(brand, "EXPRESS", Vector3(0,0,-0.0065), PI, 0.00115, cream.albedo_color)
	for s: float in [-1.0, 1.0]:
		_block(cargo, Vector3(s*0.237,1.149,-0.273), Vector3(0.021,0.296,0.013), lid)
		_block(cargo, Vector3(s*0.322,1.107,0.0), Vector3(0.014,0.030,0.36), cream)
		for index in 3:
			var dash := _block(cargo, Vector3(s*0.329,1.215,-0.09 + index*0.083), Vector3(0.014,0.083,0.028), navy)
			dash.rotation.x = -0.55
		_block(cargo, Vector3(s*0.215,1.333,-0.286), Vector3(0.041,0.073,0.017), navy)


func _lettering(parent: Node3D, caption: String, pos: Vector3, yaw: float, pixel: float, ink: Color) -> void:
	var text := Label3D.new()
	text.text = caption
	text.font_size = 52
	text.pixel_size = pixel
	text.outline_size = 0
	text.modulate = ink
	text.position = pos
	text.rotation.y = yaw
	parent.add_child(text)
