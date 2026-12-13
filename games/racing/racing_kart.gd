extends Node3D

const Paint := preload("res://scripts/vehicle_paint.gd")
const DriverPose := preload("res://engine/character/driver_pose.gd")
const DRIVER_ROOT := Vector3(0, .35, 0)
const SEAT := Vector3(0, .715, .23)
const WHEEL_CENTER := Vector3(0, 0.99, -0.34)
# The baked torus lies in XZ before its -1.25 rad tilt (tests/blender/kart_source.gd).
const WHEEL_RADIUS := (.127 + .176) * .5
const WHEEL_TILT := PI * .5 - 1.25
const STEERING_ARC := .47

var wheels: Array[Node3D] = []
var front: Array[Node3D] = []
var jets: Array[MeshInstance3D] = []
var steering := 0.0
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
	var weight := minf(1.0, delta * 13.0) if delta > 0. else 1.
	steering = lerpf(steering, clampf(steer, -1., 1.), weight)
	for wheel in front:
		wheel.rotation.y = -steering * .39
	for jet in jets:
		jet.visible = boosting
		if boosting:
			jet.scale.y = 0.92 + sin(float(Time.get_ticks_msec()) * 0.024) * 0.22
	_smoke.emitting = drifting

func place_driver(driver: MorphAvatar, animation_delta := 0.) -> void:
	# Rival drivers are kart children. Players and guests have separate roots.
	var local := driver.get_parent_node_3d().global_transform.affine_inverse() * global_transform
	driver.position = local * DRIVER_ROOT
	driver.rotation = (local.basis * Basis(Vector3.UP, PI)).get_euler()
	# Only the race needs a clock here. The estate already advances its avatars.
	if animation_delta > 0.: driver.animate(animation_delta)
	var axes := Basis(Vector3.RIGHT, WHEEL_TILT) * Basis(Vector3.BACK, -steering * STEERING_ARC)
	DriverPose.apply(driver, global_transform, SEAT, Transform3D(axes, WHEEL_CENTER), WHEEL_RADIUS, steering)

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
