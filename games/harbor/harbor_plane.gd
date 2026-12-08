extends CharacterBody3D

const Map := preload("res://games/harbor/harbor_map.gd")
const FX := preload("res://games/harbor/harbor_vehicle_fx.gd")
const BODY_LAYER := 1 << 6
const CRUISE_SPEED := 30.0
const TAKEOFF_SPEED := 16.5
const ROOT_HEIGHT := .78
const PILOT_SEAT := Vector3(0.0, 1.10, -0.60)

signal took_off
signal landed
signal recovered(condition: float)
signal integrity_changed(value: float)

var speed := 0.0
var airborne := false
var vertical_speed := 0.0
var condition := 100.0
var bank := 0.0
var flight_pitch := 0.0
var visual: Node3D
var propeller: Node3D
var _smoke: CPUParticles3D
var last_safe_position := Vector3(146.0, ROOT_HEIGHT, -68.0)
var last_safe_heading := 0.0

func build() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = BODY_LAYER
	collision_mask = 1 | (1 << 4) | (1 << 3) | (1 << 5) | BODY_LAYER
	var fuselage_shape := CapsuleShape3D.new()
	fuselage_shape.radius = .61
	fuselage_shape.height = 9.0
	var fuselage_hit := CollisionShape3D.new()
	fuselage_hit.position.y = .02
	fuselage_hit.rotation.x = PI * .5
	fuselage_hit.shape = fuselage_shape
	add_child(fuselage_hit)
	var wing_shape := BoxShape3D.new()
	wing_shape.size = Vector3(10.35, .28, 1.42)
	var wing_hit := CollisionShape3D.new()
	wing_hit.position.y = 1.10
	wing_hit.shape = wing_shape
	add_child(wing_hit)
	visual = (load("res://games/harbor/assets/models/tidewing.glb") as PackedScene).instantiate() as Node3D
	visual.name = "TidewingVisual"
	# The Blender model's propeller is at local +Y; turn the visual so its nose
	# follows Godot's standard -Z vehicle-forward axis.
	visual.rotation.y = PI
	add_child(visual)
	_smoke = FX.attach_smoke(self, Vector3(0.0, 0.68, 2.1), 0.12)
	propeller = visual.find_child("Propeller", true, false) as Node3D
	global_position.y = Map.ground(Map.xz(global_position)) + ROOT_HEIGHT
	last_safe_position = global_position
	last_safe_heading = rotation.y

func fly(delta: float, throttle: float, steering: float, lift: bool, descend: bool) -> void:
	var performance := lerpf(.55, 1.0, condition / 100.0)
	if throttle > .01 and condition > 0.0:
		speed = move_toward(speed, CRUISE_SPEED * performance, 5.1 * performance * delta)
	elif throttle > .01:
		speed = move_toward(speed, 0.0, 2.8 * delta)
	elif throttle < -.01:
		speed = move_toward(speed, 0.0, 8.0 * absf(throttle) * delta)
	else:
		speed = move_toward(speed, 0.0, (5.8 if descend and not airborne else .34) * delta)
	if not airborne:
		var ground_point := Map.xz(global_position)
		var turn_rate := clampf(speed / 8.0, 0.0, 1.0) * .42
		rotate_y(steering * turn_rate * delta)
		if lift and condition > 0.0 and speed >= TAKEOFF_SPEED and Map.on_airfield_runway(ground_point, 1.5):
			airborne = true
			vertical_speed = 2.2
			last_safe_position = Vector3(global_position.x, Map.ground(ground_point) + ROOT_HEIGHT, global_position.z)
			last_safe_heading = rotation.y
			took_off.emit()
	else:
		var authority := clampf(speed / 12.0, .25, 1.0)
		rotate_y(steering * .55 * authority * delta)
		bank = lerpf(bank, -steering * .38 * authority, minf(delta * 3.8, 1.0))
		flight_pitch = lerpf(flight_pitch, .13 if lift else (-.10 if descend else 0.0), minf(delta * 2.8, 1.0))
		var cruise_sink := -.85 if throttle <= .01 else 0.0
		vertical_speed = move_toward(vertical_speed, cruise_sink, .70 * delta)
		if lift and condition > 0.0:
			vertical_speed = move_toward(vertical_speed, 4.8, 3.3 * delta)
		elif descend:
			vertical_speed = move_toward(vertical_speed, -5.5, 5.8 * delta)
	velocity = -global_basis.z * speed + Vector3.UP * (vertical_speed if airborne else 0.0)
	move_and_slide()
	if not airborne:
		var after_ground := Map.ground(Map.xz(global_position))
		global_position.y = after_ground + ROOT_HEIGHT
		if Map.on_airfield_runway(Map.xz(global_position), 1.0) and speed < 1.5:
			last_safe_position = global_position
			last_safe_heading = rotation.y
	elif get_slide_collision_count() > 0:
		_recover_from_crash()
	else:
		_check_airborne_contact()
	_update_visual(delta)
	_update_smoke()

func _check_airborne_contact() -> void:
	var point := Map.xz(global_position)
	var ground := Map.ground(point)
	if global_position.y <= Map.WATER_LEVEL + ROOT_HEIGHT + .14:
		_recover_from_crash()
	elif global_position.y <= ground + ROOT_HEIGHT:
		if Map.on_airfield_runway(point, 1.2) and speed < 19.5 and absf(vertical_speed) < 2.7:
			airborne = false
			vertical_speed = 0.0
			flight_pitch = 0.0
			bank = 0.0
			speed = minf(speed, 14.0)
			global_position.y = ground + ROOT_HEIGHT
			last_safe_position = global_position
			last_safe_heading = rotation.y
			landed.emit()
		else:
			_recover_from_crash()

func _recover_from_crash() -> void:
	var previous_condition := condition
	condition = maxf(0.0, condition - 38.0)
	if condition != previous_condition:
		integrity_changed.emit(condition)
	airborne = false
	vertical_speed = 0.0
	flight_pitch = 0.0
	bank = 0.0
	speed = 0.0
	global_position = last_safe_position
	rotation.y = last_safe_heading
	velocity = Vector3.ZERO
	_update_visual(1.0)
	_update_smoke()
	recovered.emit(condition)

func _update_visual(delta: float) -> void:
	if not is_instance_valid(visual):
		return
	visual.rotation.x = lerpf(visual.rotation.x, flight_pitch, minf(delta * 8.0, 1.0))
	visual.rotation.z = lerpf(visual.rotation.z, bank, minf(delta * 8.0, 1.0))
	if is_instance_valid(propeller):
		propeller.rotate_z(delta * (2.0 + speed * .78) if speed > .5 else delta * .7)

func apply_remote(frame: Array) -> void:
	if frame.size() < 8:
		return
	airborne = bool(frame[3])
	flight_pitch = float(frame[4])
	bank = float(frame[5])
	vertical_speed = float(frame[6])
	condition = float(frame[7])
	_update_visual(.08)

func can_exit() -> bool:
	return not airborne and speed <= 1.8 and Map.on_airfield_runway(Map.xz(global_position), 2.0)

func can_board() -> bool:
	return not airborne and absf(speed) <= 1.5 and Map.on_airfield_runway(Map.xz(global_position), 6.0)

func repair() -> void:
	condition = 100.0
	integrity_changed.emit(condition)
	_update_smoke()

func _update_smoke() -> void:
	if is_instance_valid(_smoke):
		_smoke.emitting = condition <= 30.0 and absf(speed) > 8.0

func exit_position() -> Vector3:
	var side := global_basis.x * 6.1
	var candidate := global_position + side
	var point := Map.xz(candidate)
	return Vector3(point.x, Map.ground(point) + .09, point.y)

func altitude() -> float:
	return maxf(0.0, global_position.y - Map.ground(Map.xz(global_position)) - ROOT_HEIGHT)
