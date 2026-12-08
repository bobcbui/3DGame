extends CharacterBody3D

const Paint := preload("res://scripts/vehicle_paint.gd")
const BODY_LAYER := 1 << 3
const Harbor := preload("res://games/harbor/harbor_world.gd")
const FX := preload("res://games/harbor/harbor_vehicle_fx.gd")
const CLASS_ORDER := ["compact", "sedan", "sports", "suv", "pickup", "delivery_van"]
const LEGACY_CLASS_IDS := {"city":"sedan", "sport":"sports", "touring":"suv"}
const CLASSES := {
	"compact": {"title":"紧凑型", "top_speed":15.5, "reverse_speed":5.2, "acceleration":8.8, "braking":22.0, "reverse_acceleration":14.0, "turn_fast":2.12, "turn_slow":.90},
	"sedan": {"title":"轿车", "top_speed":19.5, "reverse_speed":5.2, "acceleration":8.1, "braking":23.0, "reverse_acceleration":15.0, "turn_fast":2.05, "turn_slow":.83},
	"sports": {"title":"运动轿跑", "top_speed":44.0, "reverse_speed":8.5, "acceleration":13.5, "braking":25.0, "reverse_acceleration":17.0, "turn_fast":2.25, "turn_slow":.62},
	"suv": {"title":"SUV", "top_speed":17.2, "reverse_speed":6.0, "acceleration":7.6, "braking":20.0, "reverse_acceleration":13.0, "turn_fast":1.82, "turn_slow":.92},
	"pickup": {"title":"皮卡", "top_speed":16.0, "reverse_speed":5.6, "acceleration":6.8, "braking":18.5, "reverse_acceleration":12.0, "turn_fast":1.72, "turn_slow":.95},
	"delivery_van": {"title":"厢式货车", "top_speed":14.5, "reverse_speed":5.0, "acceleration":6.2, "braking":18.0, "reverse_acceleration":11.0, "turn_fast":1.65, "turn_slow":1.02},
}
const WINDOW_COLOR := Color("#314b54")
const DRIVER := Vector3(-.34, .52, .07)
const PASSENGER := Vector3(.34, .52, .07)

signal integrity_changed(value: float)

var speed := 0.0
var condition := 100.0
var class_id := "sedan"
var front_wheels: Array[Node3D] = []
var rollers: Array[Node3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var _stop_lamp: StandardMaterial3D
var _tail_lamp: StandardMaterial3D
var _windows: Array[StandardMaterial3D] = []
var _headlights: Array[SpotLight3D] = []
var _smoke: CPUParticles3D
var _cabin_occupied := false
var _damage_cooldown := 0.0

func build(tint: Color) -> void:
	add_to_group("harbor_headlight_vehicles")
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
	if not String(name).begins_with("HarborTraffic"):
		enable_damage_fx()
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
	for side in [-1.0, 1.0]:
		var headlight := SpotLight3D.new()
		headlight.name = "Headlight_%s" % ("L" if side < 0.0 else "R")
		headlight.light_color = Color("#dff8ff")
		headlight.light_energy = 0.0
		headlight.spot_range = 44.0
		headlight.spot_angle = 30.0
		headlight.shadow_enabled = false
		headlight.position = Vector3(side * .59, .91, -1.94)
		headlight.rotation_degrees.x = -4.5
		headlight.hide()
		add_child(headlight)
		_headlights.append(headlight)

func enable_damage_fx() -> void:
	if not is_instance_valid(_smoke):
		_smoke = FX.attach_smoke(self, Vector3(0.0, 0.64, 1.72), 0.14)

func set_environment_night(night_factor: float, distance_to_focus: float) -> void:
	var intensity := clampf(night_factor, 0.0, 1.0) * 1.65 * (1.0 - smoothstep(65.0, 95.0, distance_to_focus))
	for headlight in _headlights:
		headlight.light_energy = intensity
		headlight.visible = intensity > .01

func show_occupants(occupied: bool) -> void:
	if occupied == _cabin_occupied:
		return
	_cabin_occupied = occupied
	for pane in _windows:
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if occupied else BaseMaterial3D.TRANSPARENCY_DISABLED
		pane.albedo_color = Color(.50, .70, .75, .24) if occupied else WINDOW_COLOR

func set_class(id: String) -> void:
	var migrated := String(LEGACY_CLASS_IDS.get(id, id))
	if CLASSES.has(migrated):
		class_id = migrated

func cycle_class() -> String:
	var index := CLASS_ORDER.find(class_id)
	class_id = CLASS_ORDER[(index + 1) % CLASS_ORDER.size()]
	return String(CLASSES[class_id].title)

func class_title() -> String:
	return String(CLASSES.get(class_id, CLASSES.sedan).title)

func drive(delta: float, pedal: float, steering: float, brake: bool) -> void:
	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	var profile: Dictionary = CLASSES.get(class_id, CLASSES.sedan)
	var top_speed: float = profile.top_speed
	var reverse_speed: float = profile.reverse_speed
	var previous := speed
	var performance := lerpf(.48, 1.0, condition / 100.0)
	if brake:
		speed = move_toward(speed, 0.0, float(profile.braking) * delta)
	elif is_zero_approx(pedal):
		speed = move_toward(speed, 0.0, 3.7 * delta)
	else:
		var reverse_input := not is_zero_approx(speed) and signf(pedal) != signf(speed)
		var stalled := condition <= 0.0 and pedal > 0.0
		var desired := 0.0 if reverse_input or stalled else (top_speed * performance if pedal > 0.0 else -reverse_speed * performance)
		var acceleration := float(profile.acceleration) * performance
		if reverse_input:
			acceleration = maxf(acceleration, 15.0)
		elif pedal < 0.0:
			acceleration = float(profile.reverse_acceleration) * performance
		speed = move_toward(speed, desired, acceleration * delta)
	var turn := lerpf(float(profile.turn_fast), float(profile.turn_slow), clampf(absf(speed) / top_speed, 0.0, 1.0)) * minf(absf(speed) / 2.4, 1.0)
	rotate_y(steering * signf(speed) * turn * delta)
	var forward := -global_basis.z
	if is_on_floor():
		var normal := get_floor_normal()
		velocity = forward.slide(normal).normalized() * speed - normal * .68
	else:
		velocity = forward * speed + Vector3.DOWN * 3.0
	move_and_slide()
	var impact_speed := absf(speed)
	var projected := maxf(0.0, get_real_velocity().dot(forward) * signf(speed))
	if projected < absf(speed) * 0.63:
		speed = projected * signf(speed)
	if _damage_cooldown <= 0.0 and impact_speed > 6.0:
		for collision_index in get_slide_collision_count():
			if get_slide_collision(collision_index).get_normal().y < .70:
				apply_damage(clampf((impact_speed - projected) * 2.6, 7.0, 32.0))
				_damage_cooldown = 1.0
				break
	for wheel in front_wheels:
		wheel.rotation.y = lerpf(wheel.rotation.y, steering * 0.45, minf(delta * 10.0, 1.0))
	for roller in rollers:
		roller.rotate_x(-speed * delta / 0.33)
	var stopping := brake or absf(previous) > absf(speed) + delta * 6.0
	for lamp in brake_lamps:
		lamp.material_override = _stop_lamp if stopping else _tail_lamp
	_update_smoke()

func apply_damage(amount: float) -> void:
	var previous := condition
	condition = maxf(0.0, condition - maxf(0.0, amount))
	if condition != previous:
		integrity_changed.emit(condition)
	_update_smoke()

func repair() -> void:
	condition = 100.0
	integrity_changed.emit(condition)
	_update_smoke()

func restart_after_recovery() -> void:
	if condition > 0.0:
		return
	condition = 20.0
	integrity_changed.emit(condition)
	_update_smoke()

func _update_smoke() -> void:
	if is_instance_valid(_smoke):
		_smoke.emitting = condition <= 30.0 and absf(speed) > 2.8

func _material(tint: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	return surface
