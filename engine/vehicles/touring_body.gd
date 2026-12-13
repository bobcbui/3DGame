extends CharacterBody3D
## A touring car can follow an avatar or be driven by a game's own controller.
## The caller supplies the model. Only the controller sets up collision and FX.

const Paint := preload("res://scripts/vehicle_paint.gd")
const WINDOW_COLOR := Color("#314b54")

var front_wheels: Array[Node3D] = []
var rollers: Array[Node3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var _windows: Array[StandardMaterial3D] = []
var _cabin_occupied := false

func _init() -> void:
	collision_layer = 0
	collision_mask = 0

func mount_body(scene: PackedScene, tint: Color) -> void:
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

func step_wheels(delta: float, signed_speed: float, steering_angle: float) -> void:
	for wheel in front_wheels:
		wheel.rotation.y = lerpf(wheel.rotation.y, steering_angle, minf(delta * 10.0, 1.0))
	for roller in rollers:
		roller.rotate_x(-signed_speed * delta / 0.33)

func show_occupants(occupied: bool) -> void:
	if occupied == _cabin_occupied:
		return
	_cabin_occupied = occupied
	for pane in _windows:
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if occupied else BaseMaterial3D.TRANSPARENCY_DISABLED
		pane.albedo_color = Color(.50, .70, .75, .24) if occupied else WINDOW_COLOR
