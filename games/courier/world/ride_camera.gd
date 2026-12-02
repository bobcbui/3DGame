extends Camera3D

const MOUSE_YAW := 0.0042
const MOUSE_PITCH := 0.003
const BOOM_LENGTH := 5.7

var heading := 0.0
var pitch := 0.30
var _anchor := Vector3.ZERO
var _length := BOOM_LENGTH

func reset(rider: CharacterBody3D) -> void:
	heading = rider.rotation.y
	pitch = 0.30
	fov = 64.0
	_anchor = _rider_anchor(rider)
	_length = BOOM_LENGTH
	follow(rider, 1.0)

func move_view(relative: Vector2) -> void:
	turn(-relative.x * MOUSE_YAW)
	pitch = clampf(pitch + relative.y * MOUSE_PITCH, 0.12, 0.85)

func turn(radians: float) -> void:
	heading = wrapf(heading + radians, -PI, PI)

func follow(rider: CharacterBody3D, delta: float) -> void:
	var blend := 1.0 - exp(-18.0 * delta)
	_anchor = _anchor.lerp(_rider_anchor(rider), blend)
	var forward := Vector3(sin(heading), 0.0, cos(heading))
	var boom_direction := Vector3.UP * sin(pitch) - forward * cos(pitch)
	var desired := _anchor + boom_direction * BOOM_LENGTH
	var query := PhysicsRayQueryParameters3D.create(_anchor, desired, 1, [rider.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var clearance := BOOM_LENGTH
	if not hit.is_empty():
		clearance = maxf(0.22, _anchor.distance_to(hit.position) - 0.26)
	_length = minf(clearance, lerpf(_length, clearance, blend))
	look_at_from_position(_anchor + boom_direction * _length, _anchor + forward * 1.45)

func _rider_anchor(rider: CharacterBody3D) -> Vector3:
	return rider.global_position + Vector3.UP * 1.55
