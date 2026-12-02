extends RefCounted
## Guardian windups and planar zones shared by solo and authoritative rooms.

const STEP_METERS := 0.018
const INITIAL_WAIT := 0.55
const AFTERGLOW := 0.28
const RECOVERY := 1.38
const INTERRUPT_WAIT := 2.0
const INTERRUPT_RECOVERY := 0.25
const BASIC_ANGLE := 1.14
const BASIC_RECOVERY := 1.75

const SOURCE_BEHAVIORS := {
	"wolf": "frost", "crane": "thunder", "stag": "grove", "serpent": "tide",
	"jackal": "sand", "owl": "bell", "manta": "mirror", "tortoise": "kiln",
	"weaver": "loom", "blackpine": "pine_fire",
}

const BASICS := {
	"frost": {"time": 0.74, "damage": 11, "reach": 86.0 * STEP_METERS, "width": 0.0, "speed": 101.0 * STEP_METERS},
	"thunder": {"time": 0.74, "damage": 13, "reach": 155.0 * STEP_METERS, "width": 16.0 * STEP_METERS, "speed": 93.0 * STEP_METERS},
	"grove": {"time": 0.74, "damage": 15, "reach": 102.0 * STEP_METERS, "width": 0.0, "speed": 104.0 * STEP_METERS},
	"tide": {"time": 0.77, "damage": 16, "reach": 108.0 * STEP_METERS, "width": 0.0, "speed": 98.0 * STEP_METERS},
	"sand": {"time": 0.76, "damage": 12, "reach": 83.0 * STEP_METERS, "width": 0.0, "speed": 101.0 * STEP_METERS},
	"bell": {"time": 0.76, "damage": 13, "reach": 126.0 * STEP_METERS, "width": 0.0, "speed": 96.0 * STEP_METERS},
	"mirror": {"time": 0.76, "damage": 14, "reach": 99.0 * STEP_METERS, "width": 0.0, "speed": 101.0 * STEP_METERS},
	"kiln": {"time": 0.76, "damage": 15, "reach": 89.0 * STEP_METERS, "width": 0.0, "speed": 83.0 * STEP_METERS},
	"loom": {"time": 0.76, "damage": 16, "reach": 102.0 * STEP_METERS, "width": 0.0, "speed": 96.0 * STEP_METERS},
	"pine_fire": {"time": 0.83, "damage": 12, "reach": 84.0 * STEP_METERS, "width": 0.0, "speed": 87.0 * STEP_METERS},
	"stone_guard": {"time": 0.88, "damage": 29, "reach": 2.05, "width": 0.0, "speed": 2.22},
}

const PHASES := {
	"thunder": [
		{"name": "引电封位", "time": 0.94, "damage": 18, "trigger": 360.0 * STEP_METERS, "interval": 3.8},
		{"name": "并羽鸣雷", "time": 0.86, "damage": 22, "trigger": 390.0 * STEP_METERS, "interval": 3.0},
	],
	"grove": [
		{"name": "根庭生环", "time": 1.10, "damage": 21, "trigger": 184.0 * STEP_METERS, "interval": 3.7},
		{"name": "重藤断径", "time": 0.98, "damage": 24, "trigger": 245.0 * STEP_METERS, "interval": 3.0},
	],
	"tide": [
		{"name": "潮脉三汊", "time": 1.05, "damage": 22, "trigger": 304.0 * STEP_METERS, "interval": 4.0},
		{"name": "五脉回潮", "time": 0.96, "damage": 26, "trigger": 322.0 * STEP_METERS, "interval": 3.1},
	],
	"sand": [
		{"name": "日影贯针", "time": 1.22, "damage": 19, "trigger": 335.0 * STEP_METERS, "interval": 4.3},
		{"name": "逆晷六针", "time": 1.08, "damage": 22, "trigger": 335.0 * STEP_METERS, "interval": 3.6},
	],
	"bell": [
		{"name": "双钟禁步", "time": 1.22, "damage": 20, "trigger": 335.0 * STEP_METERS, "interval": 4.3},
		{"name": "钟心同鸣", "time": 1.08, "damage": 23, "trigger": 335.0 * STEP_METERS, "interval": 3.6},
	],
	"mirror": [
		{"name": "双镜生隙", "time": 1.22, "damage": 21, "trigger": 335.0 * STEP_METERS, "interval": 4.3},
		{"name": "裂影横波", "time": 1.08, "damage": 24, "trigger": 335.0 * STEP_METERS, "interval": 3.6},
	],
	"kiln": [
		{"name": "开窑引焰", "time": 1.22, "damage": 22, "trigger": 335.0 * STEP_METERS, "interval": 4.3},
		{"name": "背炉回喷", "time": 1.08, "damage": 25, "trigger": 335.0 * STEP_METERS, "interval": 3.6},
	],
	"loom": [
		{"name": "织盘围格", "time": 1.22, "damage": 23, "trigger": 335.0 * STEP_METERS, "interval": 4.3},
		{"name": "星子封心", "time": 1.08, "damage": 26, "trigger": 335.0 * STEP_METERS, "interval": 3.6},
	],
	"pine_fire": [
		{"name": "落纸燃印", "time": 1.02, "damage": 18, "trigger": 300.0 * STEP_METERS, "interval": 3.65},
		{"name": "沿符续火", "time": 0.90, "damage": 22, "trigger": 330.0 * STEP_METERS, "interval": 3.1},
	],
	"stone_guard": [
		{"name": "砺石震", "time": 0.88, "damage": 29, "trigger": 3.8, "interval": 3.8},
		{"name": "裂岩阵", "time": 0.78, "damage": 31, "trigger": 4.05, "interval": 3.35},
	],
}

static func supports(behavior: String) -> bool:
	return PHASES.has(_behavior(behavior))

static func basic(behavior: String) -> Dictionary:
	return BASICS.get(_behavior(behavior), {}).duplicate()

static func spec(behavior: String, phase: int) -> Dictionary:
	behavior = _behavior(behavior)
	if phase not in [1, 2] or not PHASES.has(behavior):
		return {}
	return PHASES[behavior][phase - 1].duplicate()

static func zones(behavior: String, phase: int, origin: Vector3, aim: Vector2, focus: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if phase not in [1, 2] or not origin.is_finite() or not focus.is_finite():
		return result
	var second := phase == 2
	var axis := aim.normalized() if aim.is_finite() and not aim.is_zero_approx() else Vector2.RIGHT
	var side := axis.orthogonal()
	var locked := Vector3(focus.x, origin.y, focus.z)
	match _behavior(behavior):
		"thunder":
			var radius := 48.0 if second else 51.0
			result.append(_disk(locked, radius))
			if second:
				var flank := _along(side, 116.0)
				result.append(_disk(locked + flank, radius))
				result.append(_disk(locked - flank, radius))
		"grove":
			if second:
				result.append(_disk(origin, 148.0, 62.0))
				result.append(_disk(origin, 250.0, 204.0))
			else:
				result.append(_disk(origin, 186.0, 67.0))
		"tide":
			var length := 340.0 if second else 320.0
			var width := 18.0 if second else 17.0
			for lane in range(-phase, phase + 1):
				result.append(_lane(origin, axis.rotated(lane * 0.42), length, width))
		"sand":
			var count := 3 if second else 2
			for index in count:
				var spoke := axis.rotated(PI * index / count)
				result.append(_lane(locked - _along(spoke, 176.0), spoke, 352.0, 14.0))
		"bell":
			for flank: float in [-1.0, 1.0]:
				var start := locked - _along(axis, 145.0) + _along(side, flank * 60.0)
				result.append(_lane(start, axis, 292.0, 28.0))
			if second:
				result.append(_disk(locked, 37.0))
		"mirror":
			var reflected := origin * 2.0 - locked
			result.append(_disk(locked, 60.0))
			result.append(_disk(reflected, 60.0))
			if second:
				result.append(_lane(reflected, axis, reflected.distance_to(locked) / STEP_METERS, 17.0))
		"kiln":
			result.append(_disk(origin, 72.0))
			result.append(_lane(origin, axis, 305.0, 37.0))
			if second:
				result.append(_lane(origin, -axis, 230.0, 48.0))
		"loom":
			for heading: Vector2 in [axis, side]:
				for flank: float in [-1.0, 1.0]:
					var start := locked - _along(heading, 155.0) + _along(heading.orthogonal(), flank * 72.0)
					result.append(_lane(start, heading, 310.0, 14.0))
			if second:
				result.append(_disk(locked, 37.0))
		"pine_fire":
			result.append(_disk(locked, 49.0))
			if second:
				result.append(_lane(origin, axis, 300.0, 15.0))
		"stone_guard":
			result.append(_radial(origin, 2.55))
			if second:
				result.append(_radial(origin, 4.18, 3.65))
	return result

static func _behavior(behavior: String) -> String:
	return SOURCE_BEHAVIORS.get(behavior, behavior)

static func _along(axis: Vector2, steps: float) -> Vector3:
	return Vector3(axis.x, 0.0, axis.y) * (steps * STEP_METERS)

static func _disk(origin: Vector3, outer_steps: float, inner_steps := 0.0) -> Dictionary:
	return _radial(origin, outer_steps * STEP_METERS, inner_steps * STEP_METERS)

static func _radial(origin: Vector3, radius: float, inner := 0.0) -> Dictionary:
	return {"shape": "disk", "origin": origin, "radius": radius, "inner": inner, "angle": 0.0, "arc": PI}

static func _lane(start: Vector3, axis: Vector2, length_steps: float, half_width_steps: float) -> Dictionary:
	var half_length := length_steps * 0.5
	return {"shape": "strip", "origin": start + _along(axis, half_length),
		"angle": atan2(axis.x, axis.y), "extent": half_length * STEP_METERS, "width": half_width_steps * STEP_METERS}
