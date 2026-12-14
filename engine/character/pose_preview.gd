extends RefCounted
## Drive the real skeleton at the same cadence as a playable character.
## The studio has no CharacterBody3D, so only the root arc is sampled here.
const Motion := preload("res://engine/character/locomotion.gd")
enum Pose { IDLE, RAISE, TURN, SLOPE, WALK, RUN, JUMP, STRIDE }
const NAMES := ["静立", "抬手", "转身", "迈步上坡", "行走", "奔跑", "跳跃", "走跑停"]
const STRIDE_PERIOD := 6.0
const TURN_TIME := 3.2
const TURN_PERIOD := 4.3
const JUMP_PERIOD := 2.25
const TAKEOFF := .68
static var _physics_hz := 0
static var _jump := PackedVector2Array()
static var _peak := 0.

# Cache one held jump in metres and m/s. Sampling at the render rate
# would change the arc when the user slows or pauses the animation.
static func _prepare_jump() -> void:
	if _physics_hz == Engine.physics_ticks_per_second: return
	_physics_hz = Engine.physics_ticks_per_second
	var dt := 1. / _physics_hz
	var speed := Motion.TAKEOFF_SPEED
	var height := 0.
	_peak = 0.
	_jump.clear()
	_jump.append(Vector2(0., speed))
	for tick in _physics_hz * 2:
		height += speed * dt
		_peak = maxf(height, _peak)
		_jump.append(Vector2(maxf(0., height), speed))
		if height <= 0.: break
		speed = Motion.jump_velocity(speed, true, dt)

static func peak_rise() -> float:
	_prepare_jump()
	return _peak / Motion.WORLD_SCALE

static func jump_at(seconds: float) -> Vector2:
	_prepare_jump()
	var t := seconds * _physics_hz
	if t < 0. or t >= _jump.size() - 1: return Vector2.ZERO
	var i := floori(t)
	return _jump[i].lerp(_jump[i + 1], t - i)

static func turn_at(clock: float) -> float:
	return smoothstep(0., TURN_TIME, fmod(clock, TURN_PERIOD)) * TAU

static func advance(actor: MorphAvatar, pose: int, delta: float, clock: float, normal: Vector3) -> void:
	match pose:
		Pose.STRIDE:
			# A full stop lets cloth and hair settle before the next cycle.
			var t := fmod(clock, STRIDE_PERIOD)
			var speed := Motion.WALK_SPEED * smoothstep(.25, .85, t)
			speed = lerpf(speed, Motion.RUN_SPEED, smoothstep(1.85, 2.65, t))
			speed *= 1. - smoothstep(4., 4.65, t)
			actor.animate(delta, speed)
		Pose.WALK:
			actor.animate(delta, Motion.WALK_SPEED)
		Pose.RUN:
			actor.animate(delta, Motion.RUN_SPEED)
		Pose.SLOPE:
			actor.animate(delta, 2., true, 0., 0., 0., normal)
		Pose.TURN:
			var phase := clampf(fmod(clock, TURN_PERIOD) / TURN_TIME, 0., 1.)
			var stepping := sin(PI * phase)
			actor.animate(delta, 1.12 * stepping, true, 0., 1.3 * stepping)
		Pose.JUMP:
			var t := fmod(clock, JUMP_PERIOD) - TAKEOFF
			var arc := jump_at(t)
			var windup := clampf(1. + t / Motion.JUMP_WINDUP, 0., 1.) if t < 0. else 0.
			actor.position.y = arc.x / Motion.WORLD_SCALE
			actor.animate(delta, 0., arc == Vector2.ZERO, arc.y, 0., windup)
		_:
			actor.animate(delta)
