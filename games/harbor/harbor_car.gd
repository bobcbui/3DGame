extends CharacterBody3D

const Paint := preload("res://scripts/vehicle_paint.gd")
const BODY_LAYER := 1 << 3
const Harbor := preload("res://games/harbor/harbor_world.gd")
const TOP_SPEED := 19.5
const REVERSE_SPEED := 5.2
const WINDOW_COLOR := Color("#314b54")
const DRIVER := Vector3(-.34, .52, .07)
const PASSENGER := Vector3(.34, .52, .07)

var speed := 0.0
var front_wheels: Array[Node3D] = []
var rollers: Array[Node3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var _stop_lamp: StandardMaterial3D
var _tail_lamp: StandardMaterial3D
var _windows: Array[StandardMaterial3D] = []
var _cabin_occupied := false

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

	var scene: PackedScene = load("res://games/harbor/assets/models/car.scn")
	var visual := Paint.mount(self, scene, tint, 0.24)
	var shell_mesh := visual.get_node("Geometry") as MeshInstance3D
	for surface in shell_mesh.mesh.get_surface_count():
		var source := shell_mesh.get_active_material(surface) as StandardMaterial3D
		if source and source.resource_name == "CabinGlass":
			var pane := source.duplicate() as StandardMaterial3D
			shell_mesh.set_surface_override_material(surface, pane)
			_windows.append(pane)
	front_wheels.assign(visual.find_children("Steer*", "Node3D", true, false))
	rollers.assign(visual.find_children("Roll*", "Node3D", true, false))
	brake_lamps.assign(visual.find_children("Brake*", "MeshInstance3D", true, false))
	_tail_lamp = brake_lamps[0].material_override
	_stop_lamp = _material(Color("#ff6b45"), 0.32)
	_stop_lamp.emission_enabled = true
	_stop_lamp.emission = Color("#ed3d29")
	_stop_lamp.emission_energy_multiplier = 0.48

func show_occupants(occupied: bool) -> void:
	if occupied == _cabin_occupied:
		return
	_cabin_occupied = occupied
	for pane in _windows:
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if occupied else BaseMaterial3D.TRANSPARENCY_DISABLED
		pane.albedo_color = Color(.50, .70, .75, .24) if occupied else WINDOW_COLOR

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
	if is_on_floor():
		var normal := get_floor_normal()
		velocity = forward.slide(normal).normalized() * speed - normal * .68
	else:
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

func _material(tint: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	return surface
