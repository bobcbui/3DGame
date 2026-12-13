extends RefCounted
## Metres and seconds shared by exploration and the fitting room.
const WORLD_SCALE := .55
const WALK_SPEED := 1.65
const RUN_SPEED := 6.75
const JUMP_WINDUP := .065
const TAKEOFF_SPEED := 7.1
const RISE_GRAVITY := 23.
const RELEASE_GRAVITY := 48.
const FALL_GRAVITY := 30.

static func jump_velocity(speed: float, held: bool, delta: float) -> float:
	var gravity := FALL_GRAVITY
	if speed > 0.:
		gravity = RISE_GRAVITY if held else RELEASE_GRAVITY
	return speed - gravity * delta
