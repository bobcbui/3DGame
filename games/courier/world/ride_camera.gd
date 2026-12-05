extends Camera3D

const MOUSE_YAW := 0.0042
const MOUSE_PITCH := 0.003
const BOOM_LENGTH := 5.7
const CANOPY_LAYER := 1 << 5

var _probe := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.19
	_probe.shape = sphere
	_probe.collision_mask = 1 | CANOPY_LAYER

var heading := 0.0
var pitch := 0.30
var _anchor := Vector3.ZERO
var _length := BOOM_LENGTH

func reset(rider: CharacterBody3D) -> void:
	_probe.exclude = [rider.get_rid()]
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
	_probe.transform.origin = _anchor
	_probe.motion = boom_direction * BOOM_LENGTH
	var travel := get_world_3d().direct_space_state.cast_motion(_probe)
	var clearance := BOOM_LENGTH
	if travel[0] < 1.0:
		clearance = maxf(0.22, BOOM_LENGTH * travel[0] - 0.06)
	_length = minf(clearance, lerpf(_length, clearance, blend))
	look_at_from_position(_anchor + boom_direction * _length, _anchor + forward * 1.45)

func _rider_anchor(rider: CharacterBody3D) -> Vector3:
	return rider.global_position + Vector3.UP * 1.55
