extends RefCounted
## Wind-up, contact and follow-through targets in the shared rig's -Z facing space.

const DURATIONS := {"slash": 0.28, "heavy": 0.32, "thrust": 0.28, "cast": 0.28, "guard": 0.32,
	"punch": 0.37, "flinch": 0.30, "lantern": 0.42, "finch": 0.34, "bow_release": 0.32, "door_push": 0.68}
const POSES := {
	"door_push": {
		"left": [Vector3(-.29,-.16,-.24), Vector3(-.18,.14,-.93), Vector3(-.27,-.09,-.55)],
		"right": [Vector3(.34,-.45,-.17), Vector3(.32,-.39,-.25), Vector3(.36,-.44,-.19)],
		"tool": [Vector3(.20,.94,.18), Vector3(.17,.93,-.24), Vector3(.20,.97,.11)],
		"torso": [Vector3(.015,-.04,0), Vector3(.12,.14,.04), Vector3(.02,.05,0)],
	},
	"bow_release": {
		"right": [Vector3(.19,.16,-.88), Vector3(.17,.17,-.95), Vector3(.23,.11,-.83)],
		"left": [Vector3(.33,.16,-.49), Vector3(.18,.26,-.18), Vector3(-.12,.24,.02)],
		"tool": [Vector3(.11,.99,-.05), Vector3(.12,.99,-.04), Vector3(.17,.98,-.08)],
		"torso": [Vector3(-.02,-.23,.02), Vector3(-.03,-.28,.03), Vector3(-.01,-.19,.02)],
	},
	"lantern": {
		"right": [Vector3(0.36, -0.19, -0.28), Vector3(0.46, 0.22, -0.65), Vector3(0.43, 0.05, -0.41)],
		"left": [Vector3(-0.37, -0.28, -0.36), Vector3(-0.19, 0.06, -0.64), Vector3(-0.42, -0.10, -0.48)],
		"tool": [Vector3(0.31, 0.95, 0.12), Vector3(0.25, 0.92, -0.29), Vector3(0.35, 0.92, -0.10)],
		"torso": [Vector3(0.04, -0.14, 0.04), Vector3(-0.10, 0.16, -0.06), Vector3(-0.03, 0.09, -0.04)],
	},
	"finch": {
		"right": [Vector3(0.32, -0.28, -0.43), Vector3(0.23, 0.04, -0.83), Vector3(0.30, 0.15, -0.66)],
		"left": [Vector3(-0.40, -0.38, -0.22), Vector3(-0.47, -0.15, -0.40), Vector3(-0.37, -0.26, -0.31)],
		"tool": [Vector3(0.26, 0.30, -0.92), Vector3(0.01, 0.02, -0.99), Vector3(0.12, 0.28, -0.94)],
		"torso": [Vector3(0.03, -0.14, 0.00), Vector3(-0.07, 0.19, -0.05), Vector3(0.03, 0.14, -0.02)],
	},
	"punch": {
		"right": [Vector3(0.54, -0.08, 0.12), Vector3(0.15, 0.06, -0.98), Vector3(0.24, -0.18, -0.66)],
		"left": [Vector3(-0.37, -0.11, -0.59), Vector3(-0.33, -0.17, -0.58), Vector3(-0.41, -0.30, -0.49)],
		"tool": [Vector3(0.35, 0.03, -0.88), Vector3(0.11, 0.03, -0.99), Vector3(0.12, -0.10, -0.96)],
		"torso": [Vector3(-0.01, -0.25, 0.01), Vector3(-0.17, 0.30, -0.05), Vector3(-0.08, 0.10, 0.02)],
	},
	"flinch": {
		"right": [Vector3(0.61, -0.12, -0.30), Vector3(0.73, 0.12, 0.29), Vector3(0.54, -0.48, -0.18)],
		"left": [Vector3(-0.59, -0.12, -0.32), Vector3(-0.68, 0.14, 0.25), Vector3(-0.49, -0.47, -0.18)],
		"tool": [Vector3(0.40, 0.01, -0.80), Vector3(0.21, 0.53, -0.70), Vector3(0.10, -0.24, -0.90)],
		"torso": [Vector3(0.03, 0.04, 0), Vector3(0.35, -0.09, 0.12), Vector3(0.07, 0.02, 0.04)],
	},
	"slash": {
		"right": [Vector3(0.60, 0.31, 0.31), Vector3(0.31, 0.02, -0.85), Vector3(-0.52, -0.29, -0.63)],
		"left": [Vector3(-0.45, -0.43, -0.24), Vector3(-0.58, -0.24, -0.42), Vector3(-0.65, -0.41, -0.22)],
		"tool": [Vector3(0.46, 0.48, 0.73), Vector3(0.67, 0.16, -0.72), Vector3(-0.82, -0.12, -0.56)],
		"torso": [Vector3(-0.04, -0.38, -0.06), Vector3(-0.13, 0.16, 0.05), Vector3(-0.10, 0.40, 0.11)],
	},
	"heavy": {
		"right": [Vector3(0.47, 0.72, 0.30), Vector3(0.25, 0.18, -0.88), Vector3(-0.35, -0.60, -0.61)],
		"left": [Vector3(-0.36, -0.10, -0.37), Vector3(-0.48, -0.16, -0.55), Vector3(-0.63, -0.49, -0.16)],
		"tool": [Vector3(0.31, 0.79, 0.52), Vector3(0.30, 0.42, -0.85), Vector3(-0.58, -0.43, -0.68)],
		"torso": [Vector3(0.13, -0.29, -0.12), Vector3(-0.25, 0.12, 0.08), Vector3(-0.34, 0.31, 0.16)],
	},
	"thrust": {
		"right": [Vector3(0.35, -0.30, 0.18), Vector3(0.16, -0.10, -0.98), Vector3(0.28, -0.17, -0.76)],
		"left": [Vector3(-0.16, -0.37, -0.55), Vector3(-0.18, -0.23, -0.72), Vector3(-0.32, -0.28, -0.51)],
		"tool": [Vector3(0.18, 0.10, -0.97), Vector3(0.00, 0.03, -1.00), Vector3(0.11, 0.09, -0.99)],
		"torso": [Vector3(0.03, -0.24, -0.04), Vector3(-0.20, 0.10, -0.04), Vector3(-0.11, 0.07, -0.02)],
	},
	"cast": {
		"right": [Vector3(0.40, -0.24, -0.26), Vector3(0.57, -0.28, -0.39), Vector3(0.54, -0.43, -0.28)],
		"left": [Vector3(0.10, -0.07, -0.52), Vector3(-0.27, 0.24, -0.85), Vector3(-0.45, 0.17, -0.69)],
		"tool": [Vector3(0.32, 0.62, -0.71), Vector3(0.73, -0.30, -0.60), Vector3(0.60, -0.36, -0.68)],
		"torso": [Vector3(0.04, 0.18, 0.08), Vector3(-0.10, -0.12, -0.09), Vector3(-0.06, -0.07, -0.03)],
	},
	"guard": {
		"right": [Vector3(0.38, -0.30, -0.37), Vector3(-0.16, 0.16, -0.57), Vector3(-0.11, 0.10, -0.53)],
		"left": [Vector3(-0.35, -0.30, -0.38), Vector3(0.16, 0.04, -0.63), Vector3(0.10, -0.07, -0.57)],
		"tool": [Vector3(0.64, 0.57, -0.52), Vector3(-0.47, 0.86, -0.20), Vector3(-0.36, 0.92, -0.15)],
		"torso": [Vector3(0.03, -0.09, -0.04), Vector3(-0.12, -0.17, -0.01), Vector3(-0.09, -0.10, 0.00)],
	},
}

const MAX_HEADING := deg_to_rad(55.0)
const WINDUP := 0.20
const CONTACT := 0.50
const FOLLOW := 0.76

var kind := ""
var remaining := 0.0
var heading := 0.0
var weight := 0.0
var _duration := 0.0
var _pose: Dictionary = {}
var _from := 0
var _blend := 0.0

func play(next: String, time_left: float, aim: float) -> void:
	if not POSES.has(next) or not is_finite(time_left) or time_left == 0.0:
		clear()
		return
	kind = next
	_pose = POSES[next]
	_duration = float(DURATIONS[next])
	remaining = _duration if time_left < 0.0 else minf(time_left, _duration)
	heading = clampf(aim, -MAX_HEADING, MAX_HEADING) if is_finite(aim) else 0.0

func clear() -> void:
	kind = ""
	remaining = 0.0
	heading = 0.0
	weight = 0.0
	_pose = {}

func advance(delta: float) -> bool:
	if kind.is_empty():
		return false
	remaining -= maxf(0.0, delta)
	if remaining <= 0.000001:
		clear()
		return false
	var phase := 1.0 - remaining / _duration
	weight = smoothstep(0.0, WINDUP, phase) * (1.0 - smoothstep(FOLLOW, 1.0, phase))
	_from = 0 if phase < CONTACT else 1
	_blend = smoothstep(WINDUP, CONTACT, phase) if _from == 0 else smoothstep(CONTACT, FOLLOW, phase)
	return weight > 0.0

func sample(track: String) -> Vector3:
	var keys: Array = _pose[track]
	var begin: Vector3 = keys[_from]
	return begin.lerp(keys[_from + 1], _blend)
