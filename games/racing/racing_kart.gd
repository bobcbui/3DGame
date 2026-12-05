extends Node3D

const Paint := preload("res://scripts/vehicle_paint.gd")
const WHEEL_CENTER := Vector3(0, 0.99, -0.34)

var wheels: Array[Node3D] = []
var front: Array[Node3D] = []
var jets: Array[MeshInstance3D] = []
var _smoke: CPUParticles3D

func build(tint: Color) -> void:
	var scene: PackedScene = load("res://games/racing/assets/models/kart.scn")
	var chassis := Paint.mount(self, scene, tint, 0.29)
	wheels.assign(chassis.find_children("Roll*", "Node3D", true, false))
	front.assign(chassis.find_children("Steer*", "Node3D", true, false))
	jets.assign(chassis.find_children("Jet*", "MeshInstance3D", true, false))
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

func _surface(tint: Color, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	if emission > 0.0:
		surface.emission_enabled = true
		surface.emission = tint
		surface.emission_energy_multiplier = emission
	return surface
