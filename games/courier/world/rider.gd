extends CharacterBody3D
## Delivery scooter. Front is local +Z and speed is signed while reversing.

const Characters := preload("res://engine/character/character_factory.gd")
var characters := Characters.new()
var detailed_character := false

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
	var cargo: PackedScene = load("res://games/courier/assets/models/cargo.scn")
	_vehicle.add_child(cargo.instantiate())
	avatar = characters.spawn(_courier, appearance, 0.0, 1, detailed_character, true)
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
	var scene: PackedScene = load("res://games/courier/assets/models/bike%d.scn" % index)
	_bike_body = scene.instantiate() as Node3D
	_vehicle.add_child(_bike_body)
	_wheels.assign(_bike_body.find_children("Wheel*", "Node3D", true, false))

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
