extends RefCounted
## Wind-up, contact and follow-through targets in the shared rig's -Z facing space.

const DURATIONS := {"slash": 0.28, "rising_slash": .30, "finishing_slash": .36,
	"heavy": 0.32, "thrust": 0.28, "cast": 0.28, "guard": 0.32,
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
	"rising_slash": {
		"right": [Vector3(-.41,-.55,-.59), Vector3(-.015,-.12,-.94), Vector3(.60,.39,-.35)],
		"left": [Vector3(-.62,-.38,-.18), Vector3(-.56,-.25,-.37), Vector3(-.34,-.40,-.39)],
		"tool": [Vector3(-.68,-.55,-.49), Vector3(-.05,-.07,-.99), Vector3(.74,.68,-.09)],
		"torso": [Vector3(-.16,.33,.085), Vector3(-.11,.015,-.015), Vector3(.055,-.32,-.095)],
	},
	"finishing_slash": {
		"right": [Vector3(.38,.56,-.29), Vector3(-.025,-.06,-.96), Vector3(-.32,-.5,-.59)],
		"left": [Vector3(-.28,-.23,-.44), Vector3(-.45,-.28,-.39), Vector3(-.64,-.45,-.15)],
		"tool": [Vector3(.36,.92,.17), Vector3(.0,-.06,-.99), Vector3(-.39,-.73,-.56)],
		"torso": [Vector3(.10,-.24,-.065), Vector3(-.20,.08,.055), Vector3(-.27,.275,.09)],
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
# From an armed stance the hand starts in front of the hip. Drawing it
# behind the ribs would pass through the elbow's pole before the strike.
# Account for the wrist limit so the actual blade crosses the centre at contact.
const SWORD_SLASH := {
	"right": [Vector3(.68,.12,-.21), Vector3(.025,-.105,-.955), Vector3(-.41,-.55,-.59)],
	"left": POSES.slash.left,
	"tool": [Vector3(.88,.47,.14), Vector3(.01,-.15,-.99), Vector3(-.68,-.55,-.49)],
	"torso": POSES.slash.torso,
}
const SWORD_HEAVY := {
	# Lift in front of the shoulder so the forearm can turn without
	# snapping the wrist back as the hilt passes the collarbone.
	"right": [Vector3(.49,.34,-.45), Vector3(-.005,-.065,-.96), Vector3(-.35,-.60,-.61)],
	"left": POSES.heavy.left,
	"tool": [Vector3(.50,.85,-.03), Vector3(.0,-.06,-.99), Vector3(-.58,-.43,-.68)],
	"torso": POSES.heavy.torso,
}
const SWORD_THRUST := {
	"right": [Vector3(.43,-.36,-.23), POSES.thrust.right[1], POSES.thrust.right[2]],
	"left": POSES.thrust.left, "tool": POSES.thrust.tool, "torso": POSES.thrust.torso,
}
# Keep the staff clear of the hip and the casting palm below the sightline.
const STAFF_CAST := {
	"right": [Vector3(.38,-.57,-.43), Vector3(.40,-.34,-.59), Vector3(.37,-.44,-.53)],
	"left": [Vector3(.01,-.24,-.51), Vector3(-.042,.02,-.90), Vector3(-.20,.01,-.73)],
	"tool": [Vector3(.33,.93,-.14), Vector3(.47,.82,-.33), Vector3(.39,.89,-.24)],
	"torso": [Vector3(.02,.08,.025), Vector3(-.06,-.13,-.04), Vector3(-.04,-.07,-.03)],
}
# A radial cast lifts the lantern, holds it briefly, then lowers the elbow.
# It shares the regular cast clock and can hand off to the next attack.
const STAR_PEAK := .20
const STAFF_STARS := {
	"right": [Vector3(.31,-.52,-.45), Vector3(.36,.43,-.73), Vector3(.45,-.19,-.54)],
	"left": [Vector3(.00,-.33,-.50), Vector3(-.55,.02,-.70), Vector3(-.37,-.17,-.57)],
	"tool": [Vector3(.27,.93,-.22), Vector3(.08,.96,-.27), Vector3(.31,.90,-.28)],
	"torso": [Vector3(.02,.09,-.02), Vector3(.04,.15,.065), Vector3(-.035,.02,.01)],
}
const BOW_RELEASE := {
	# Bring the bow upright and meet the string before pulling back.
	"right": [Vector3(.065,-.12,-.772), Vector3(-.09,.06,-.94), Vector3(.02,.01,-.87)],
	"left": [Vector3(.25,.012,-.51), Vector3(.145,.13,-.464), Vector3(-.095,.085,-.36)],
	"tool": [Vector3(.194,.98,-.037), Vector3(.02,.99,-.05), Vector3(.04,.99,.03)],
	"torso": [Vector3(-.015,.11,.01), Vector3(-.025,.22,.025), Vector3(-.01,.15,.015)],
}
const CARRIED_POSES := {"cast": STAFF_CAST, "bow_release": BOW_RELEASE,
	"slash": SWORD_SLASH, "heavy": SWORD_HEAVY, "thrust": SWORD_THRUST}
# Bring the guard closer when the next lift would span the whole body.
const SHORT_GUARD := {
	# Carry a high lantern forward into a bolt instead of dropping all the
	# way back to the hip and lifting it a second time.
	"cast": {"right":Vector3(.38,-.08,-.64), "tool":Vector3(.26,.94,-.22),
		"left":Vector3(-.22,.00,-.77), "torso":Vector3(.01,.035,.02)},
	"rising_slash": {"right":Vector3(-.24,-.57,-.67), "tool":Vector3(-.65,-.49,-.67),
		"left":Vector3(-.43,-.57,-.16), "torso":Vector3(-.10,.22,.05)},
	"finishing_slash": {"right":Vector3(.40,.28,-.49), "tool":Vector3(.43,.88,-.20),
		"left":Vector3(-.28,-.42,-.37), "torso":Vector3(.07,-.19,-.05)},
	"heavy": {"right":Vector3(.19,.14,-.68), "tool":Vector3(.08,.70,-.71),
		"left":Vector3(-.43,-.32,-.35), "torso":Vector3(.03,-.07,-.03)},
}
const LONG_WINDUP := ["cast", "bow_release", "rising_slash", "finishing_slash"]
const SWORD_BEAT := .55
const BEAT_WEIGHT := .90
const WINDUP := 0.20
const CONTACT := 0.50
const FOLLOW := 0.76

var kind := ""
var remaining := 0.0
var heading := 0.0
var pitch := 0.0
var weight := 0.0
var _duration := 0.0
var _recovery := 0.0
var _pose: Dictionary = {}
var _from := 0
var _blend := 0.0
var _carry_tangent := 0.0
var _previous := {}
var _previous_weight := 0.0
var _transition := 1.0
var _short_guard := 0.0
var _stars := false

func play(next: String, time_left: float, aim: float, recovery := 0.0) -> void:
	if not POSES.has(next) or not is_finite(time_left) or time_left == 0.0:
		clear()
		return
	# A second skill may start during the first one's follow-through.
	# Capture the IK targets and stance shift, leaving the gait live.
	if recovery > 0.0 and _recovery > 0.0 and weight > 0.0 and time_left < 0.0:
		var outgoing := {"shift": stance_shift(), "pitch": elevation(), "stars": star_lift()}
		for track: String in _pose:
			outgoing[track] = sample(track)
		_previous = outgoing
		_previous_weight = weight
		_transition = 0.0
	else:
		_previous.clear()
		weight = 0.0
	kind = next
	_stars = false
	pitch = 0.0
	_duration = float(DURATIONS[next])
	_recovery = recovery if time_left < 0.0 else 0.0
	_pose = CARRIED_POSES.get(next, POSES[next]) if _recovery > 0.0 else POSES[next]
	if next == "cast":
		_short_guard = 0. if _previous.is_empty() else _previous.stars * weight
	elif next == "heavy":
		# After a low finish across the body, lift closer to the centre.
		_short_guard = 0. if _previous.is_empty() else weight * smoothstep(.04, .28, -_previous.right.x)
	else:
		_short_guard = 1. - smoothstep(0., BEAT_WEIGHT, weight) if _recovery > 0. and SHORT_GUARD.has(next) else 0.
	remaining = _duration + _recovery if time_left < 0.0 else minf(time_left, _duration)
	heading = clampf(aim, -MAX_HEADING, MAX_HEADING) if is_finite(aim) else 0.0

func raise_stars() -> void:
	if kind != "cast" or _recovery <= 0. or progress() > .001:
		return
	_stars = true
	_pose = STAFF_STARS
	_short_guard = 0.
	pitch = .15

func star_lift() -> float:
	var lift := 1. if _stars else 0.
	return lift if _previous.is_empty() else lerpf(_previous.stars, lift, _transition)

func clear() -> void:
	kind = ""
	_stars = false
	remaining = 0.0
	heading = 0.0
	pitch = 0.0
	weight = 0.0
	_pose = {}
	_previous.clear()

func progress() -> float:
	return 1.0 - (remaining - _recovery) / _duration if _duration > 0. else 0.

func elevation() -> float:
	return pitch if _previous.is_empty() else lerpf(_previous.pitch, pitch, _transition)

func stance_shift() -> Vector3:
	# Finish on the front foot. Keep the weight there if another skill
	# interrupts recovery, then blend out with the rest of the previous pose.
	var shift := Vector3.ZERO
	if _stars:
		var rise := smoothstep(.26, STAR_PEAK / _duration, progress())
		shift = Vector3(.008, -.018, .056).lerp(Vector3(.023, .016, .038), rise)
	elif kind == "finishing_slash":
		var sink := smoothstep(.27, .57, progress())
		shift = Vector3(0., .009, .032).lerp(Vector3(-.022, -.065, -.046), sink)
	elif kind == "heavy" and _recovery > 0.:
		# Brace over the rear leg, then load the front leg through contact.
		var sink := smoothstep(.20, .59, progress())
		var brace := Vector3(.014, -.003, .055).lerp(Vector3(0., -.028, .016), _short_guard)
		shift = brace.lerp(Vector3(-.028, -.080, -.057), sink)
	if _previous.is_empty():
		return shift
	var before: Vector3 = _previous.shift
	return before.lerp(shift, _transition)

func advance(delta: float) -> bool:
	if kind.is_empty():
		return false
	remaining -= maxf(0.0, delta)
	if remaining <= 0.000001:
		clear()
		return false
	# Keep contact on the authored frame even when a held pose has a longer release.
	var phase := progress()
	var windup := .23 if _recovery > 0.0 else WINDUP
	var follow := .84 if _recovery > 0.0 else FOLLOW
	var contact := CONTACT
	if _recovery > 0.0 and kind in LONG_WINDUP:
		windup = .28
	if _stars:
		contact = STAR_PEAK / _duration
		follow = .36 / _duration
	weight = smoothstep(0.0, windup, phase)
	# Spread the longer path out over the windup, still easing at both ends.
	if _short_guard > 0. and phase < windup:
		weight += .40 * _short_guard * (weight - smoothstep(0., 1., weight))
	var release := .29 / _duration if _stars else follow
	if _recovery > 0.0 and kind in ["slash", "rising_slash"]:
		# Ease the hand back slightly until the next beat. If a new stroke
		# starts, it inherits this pose instead of crossing the body twice.
		release = SWORD_BEAT / _duration
		weight *= lerpf(1., BEAT_WEIGHT, smoothstep(follow, release, phase))
	weight *= 1.0 - smoothstep(release, 1.0 + _recovery / _duration, phase)
	if not _previous.is_empty():
		if phase >= windup:
			_previous.clear()
		else:
			var incoming := weight
			weight += (1.0 - incoming) * _previous_weight
			_transition = incoming / weight
	_from = 0 if phase < contact else 1
	var start := windup if _from == 0 else (.24 / _duration if _stars else contact)
	var span := (contact if _from == 0 else follow) - start
	var t := clampf((phase - start) / span, 0., 1.)
	_blend = smoothstep(0., 1., t)
	# Cubic Hermite tangent passes through contact at continuous velocity.
	_carry_tangent = 0. if _stars else t * (1. - t) * (-t if _from == 0 else 1. - t) * span / (follow - windup)
	return weight > 0.0

func sample(track: String) -> Vector3:
	var keys: Array = _pose[track]
	var begin: Vector3 = keys[_from]
	if _recovery <= 0.:
		return begin.lerp(keys[_from + 1], _blend)
	# Adjust the entry only. Keep the authored tangent through impact.
	if _short_guard > 0. and _from == 0:
		begin = begin.lerp(SHORT_GUARD[kind][track], _short_guard)
	var p := begin.slerp(keys[_from + 1], _blend) if track == "tool" else begin.lerp(keys[_from + 1], _blend)
	p += (keys[2] - keys[0]) * _carry_tangent
	if _previous.is_empty():
		return p
	var before: Vector3 = _previous[track]
	return before.slerp(p, _transition) if track == "tool" else before.lerp(p, _transition)
