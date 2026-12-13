extends RefCounted
## Drive the real skeleton at the same cadence as a playable character.
## The studio has no CharacterBody3D, so only the root arc is sampled here.
const Motion := preload("res://engine/character/locomotion.gd")
enum Pose { IDLE, RAISE, TURN, SLOPE, WALK, RUN, JUMP }
const NAMES := ["静立", "抬手", "转身", "迈步上坡", "行走", "奔跑", "跳跃"]
const TURN_TIME := 3.2
const TURN_PERIOD := 4.3
const JUMP_PERIOD := 2.25
const TAKEOFF := .68
const PEAK_RISE := Motion.TAKEOFF_SPEED * Motion.FLIGHT_SECONDS * .25 / Motion.WORLD_SCALE

static func turn_at(clock: float) -> float:
	return smoothstep(0., TURN_TIME, fmod(clock, TURN_PERIOD)) * TAU

static func advance(actor: MorphAvatar, pose: int, delta: float, clock: float, normal: Vector3) -> void:
	match pose:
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
			var flying := t >= 0. and t < Motion.FLIGHT_SECONDS
			var windup := clampf(1. + t / Motion.JUMP_WINDUP, 0., 1.) if t < 0. else 0.
			var speed := Motion.TAKEOFF_SPEED - Motion.GRAVITY * t if flying else 0.
			var rise := (Motion.TAKEOFF_SPEED - .5 * Motion.GRAVITY * t) * t if flying else 0.
			actor.position.y = rise / Motion.WORLD_SCALE
			actor.animate(delta, 0., not flying, speed, 0., windup)
		_:
			actor.animate(delta)
