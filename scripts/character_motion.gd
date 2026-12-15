extends RefCounted
## Retargeted ground locomotion, jump poses and garment response for both -Z facing rigs.
const WALK: Animation = preload("res://assets/characters/walk_cycle.tres")
const RUN: Animation = preload("res://assets/characters/run_cycle.tres")
const Outfit = preload("res://scripts/outfit_clearance.gd")
const Combat = preload("res://scripts/character_combat_motion.gd")
const STAR_PEAK := Combat.STAR_PEAK
# The shared hand bones run from wrist to knuckles along +X, with the thumb at -Z.
const RIGHT_WEAPON_GRIP := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.073, -0.022, 0.003))
const UNARMED_TOOL_AXIS := Vector3(-0.12187, 0.20636, 0.97086)
const WEAPON_FOREARM_ROLL := 1.05
const WEAPON_WRIST_TURN := 1.50
const WEAPON_FINGER_CURL := [
	Vector3(0.42, 1.15, 0.84), Vector3(0.49, 1.18, 0.91),
	Vector3(0.51, 1.14, 0.78), Vector3(0.46, 1.14, 0.82),
]
enum GaitTrack { HIPS_OFFSET, HIPS_ANGLES, CHEST_ANGLES, HEAD_ANGLES, LEFT_ANKLE, LEFT_SOLE, LEFT_ARM, LEFT_FOREARM, RIGHT_ANKLE, RIGHT_SOLE, RIGHT_ARM, RIGHT_FOREARM }
enum Gesture { REST, RAISE_HAND, TURN_HERBS, RAKE_COALS }
const GESTURE_SECONDS := .42
var gesture := Gesture.REST
var _shown_gesture := Gesture.REST
var _gesture_pose: Dictionary[int, Quaternion] = {}
var _gesture_from: Dictionary[int, Quaternion] = {}
var _gesture_progress := 1.
var ground_blend := 0.0
var run_blend := 0.0
var leg_scale := 1.0
var idle_foot_offset := Vector2.ZERO
var skirt_panels: Array[SkirtPanel] = []
var pleated_skirt := false
var _split_jump_coat := false
var outfit := Outfit.new()
var combat := Combat.new()
var _dodge: Dodge
const HIT_SECONDS := .25
const HIT_RISE := .055
var _hit_age := HIT_SECONDS
var _hit_start := 0.
var _hit_peak := 0.
var panel_by_joint := {}
var rig: Skeleton3D
var _right_weapon: BoneAttachment3D
var _tool_axis := RIGHT_WEAPON_GRIP.basis.y
var _carry_wrist := Vector3.ZERO
var _carry_direction := Vector3.ZERO
var _carry_profile := ""
var _carry_change: CarryChange
var _stance_shift := Vector3.ZERO
# Normalized shoulder-to-wrist offset, upright axis. Both use rig space
# so shoulder width and arm lengths come from the currently fitted body.
const READY := {
	"sword": [Vector3(.35, -.52, -.52), Vector3(.56, .23, -.80)],
	"staff": [Vector3(.36, -.82, -.33), Vector3(.24, .97, .03)],
	"bow": [Vector3(.36, -.65, -.39), Vector3(.42, .81, .40)],
}
const RECOVERY := {"slash":.50,"rising_slash":.48,"finishing_slash":.20,
	"thrust":.12,"heavy":.19,"cast":.25,"bow_release":.24}
var _ready_blend := 0.0
var _bow_poise := 0.0
var _stance_blend := 0.0
var focus := 0.0
var pelvis: int
var spine: int
var chest: int
var head: int
var rest_hips: Vector3
var limbs: Array[Limb] = []
var phase := 0.0
const SWIM_SHOULDERS := 1.046 # Height in the fitted rig, before world scaling.
var swim_phase := 0.0
var _swim_blend := 0.0
var _swim_effort := 0.0
var elapsed := 0.0
var gait := 0.0
var turn := 0.0
var lean := 0.0
var airborne := 0.0
var air_time := 0.0
var apex := 0.0
var descent := 0.0
var lead_side := 1.0
var was_grounded := true
var _last_vertical_speed := 0.
var fall_speed := 0.0
var landing_age := 1.0
var impact := 0.0
var anticipation := 0.0
var low_stance := false
var _stance_depth := 0.0
var ground_normal := Vector3.UP
var contact_body: CharacterBody3D
var _foot_ray := PhysicsRayQueryParameters3D.new()
var _last_support_origin := Vector3.INF
var _world_steps := false
var _support_facing := Vector3.FORWARD
var _travel := Vector3.FORWARD
var _step_blend := 0.
const CLOSE_TIME := .15
var _moving_free := false
var _redirect := 0.
var _pivot_weight := 0.
var _closing := INF
var _closing_lead := 1.
var _closing_depth := 0.
var _cast_facing := Vector3.ZERO
var _cast_pivot := 0.
var _cast_stance := 1.

# Local knuckle rotations for the shared VRM hand layout, index through little finger.
const FINGER_NAMES := ["Index", "Middle", "Ring", "Little"]
const BASE_FLEX := [0.29, 0.34, 0.39, 0.44]
const PALM_SPREAD := [0.105, 0.045, -0.015, -0.085]
# Overlapping spheres follow the taper of the two VRM forearms from elbow to wrist.
const FOREARM_SAMPLES := [0.0, 0.18, 0.36, 0.56, 0.76, 0.92]
const WRIST_FOLLOW := 0.28
var forearm_radii := PackedFloat32Array([0.038, 0.039, 0.038, 0.033, 0.029, 0.026])
var forearm_gains := PackedFloat32Array()

class FabricSpring:
	var offset := Vector3.ZERO
	var velocity := Vector3.ZERO
	var target := Vector3.ZERO

	func advance(delta: float) -> void:
		# A critically damped step also settles cleanly after a long render frame.
		var frequency := 27.0 if target.length_squared() > 0.00000001 else 14.0
		var error := offset - target
		var impulse := velocity + frequency * error
		var damping := exp(-frequency * delta)
		offset = target + (error + impulse * delta) * damping
		velocity = (velocity - frequency * impulse * delta) * damping
		target = Vector3.ZERO

# Changing or stowing a carried item can interrupt a full reach. Blend the
# upper body into the new live pose without freezing a step or turning the hips.
class CarryChange:
	var rotations: Dictionary[int, Quaternion] = {}
	var shift: Vector3
	var phase := 0.

	func advance(delta: float, attack: float, dodge: float) -> float:
		# Finish before the next release, even if it starts on the swap tick.
		phase = maxf(phase + delta / .18, maxf(attack / .36, dodge / .29))
		return smoothstep(0., 1., phase)

# A directed step superimposed on live locomotion. Its clock follows the
# movement burst, with the last part spent catching the weight and rising.
class Dodge:
	var direction: Vector3
	var lead: float
	var duration: float
	var phase := 0.0
	var amount := 0.0
	var flight := 0.0
	var landing := 0.0
	var departure: Vector3
	var plant := Vector3.INF
	var previous: Dictionary[int, Transform3D] = {}

	func advance(delta: float) -> void:
		phase += delta / duration
		amount = smoothstep(0., .29, phase) * (1. - smoothstep(1.15, 1.9, phase))
		# The shoulders square up as the evasive movement ends. The
		# leading heel starts catching the remaining braking distance.
		landing = smoothstep(.76, 1., phase)
		flight = smoothstep(.26, .68, phase) * (1. - landing)

class Limb:
	var side: float
	var thigh: int
	var shin: int
	var foot: int
	var toe: int
	var arm: int
	var elbow: int
	var hand: int
	var cuff: int
	var cuff_spring := FabricSpring.new()
	var touch := Outfit.Touch.new()
	var press_hit := Vector2.ZERO
	var previous_wrist := Vector3.ZERO
	var wrist_sampled := false
	var finger_joints := PackedInt32Array()
	var thumb_joints := PackedInt32Array()
	var grip := 0.0
	var hand_probes := PackedInt32Array()
	var probe_radii := PackedFloat32Array()
	var contact_lift := 0.0
	var outward_shift := 0.0
	var elbow_shift := 0.0
	var arm_rest: Vector3
	var forearm_rest: Vector3
	var arm_length: float
	var forearm_length: float
	var gait_track: int
	var rest_ankle: Vector3
	var upper: Vector3
	var lower: Vector3
	var upper_length: float
	var lower_length: float
	var toe_length: float
	var planted := false
	var contact_world: Vector3
	var support_offset := 0.0
	var support_normal := Vector3.UP
	var stop_from: Vector3
	var stop_angles: Vector2

	func _init(skeleton: Skeleton3D, prefix: String, side_sign: float) -> void:
		side = side_sign
		var limb_name := "J_Bip_" + prefix + "_"
		thigh = skeleton.find_bone(limb_name + "UpperLeg")
		shin = skeleton.find_bone(limb_name + "LowerLeg")
		foot = skeleton.find_bone(limb_name + "Foot")
		toe = skeleton.find_bone(limb_name + "ToeBase")
		arm = skeleton.find_bone(limb_name + "UpperArm")
		elbow = skeleton.find_bone(limb_name + "LowerArm")
		hand = skeleton.find_bone(limb_name + "Hand")
		cuff = skeleton.find_bone("J_Sec_%s_TipSleeve" % prefix)
		hand_probes.append(hand)
		probe_radii.append(0.024)
		for probe in ["Middle1", "Index1", "Little1", "Middle3", "Middle3_end", "Thumb3", "Thumb3_end", "Little3_end", "Index3_end"]:
			var joint := skeleton.find_bone(limb_name + probe)
			if joint >= 0:
				hand_probes.append(joint)
				probe_radii.append(0.023 if probe.ends_with("1") else 0.012)
		var upper_arm := skeleton.get_bone_rest(elbow).origin
		var lower_arm := skeleton.get_bone_rest(hand).origin
		arm_length = upper_arm.length()
		forearm_length = lower_arm.length()
		arm_rest = upper_arm.normalized()
		forearm_rest = lower_arm.normalized()
		for digit in FINGER_NAMES:
			for joint in 3:
				finger_joints.append(skeleton.find_bone(limb_name + digit + str(joint + 1)))
		for joint in 3:
			thumb_joints.append(skeleton.find_bone(limb_name + "Thumb" + str(joint + 1)))
		gait_track = GaitTrack.LEFT_ANKLE if prefix == "L" else GaitTrack.RIGHT_ANKLE
		rest_ankle = skeleton.get_bone_global_rest(foot).origin
		upper = skeleton.get_bone_rest(shin).origin
		lower = skeleton.get_bone_rest(foot).origin
		upper_length = upper.length()
		lower_length = lower.length()
		toe_length = absf(skeleton.get_bone_rest(toe).origin.z)

class SkirtPanel:
	var bone: int
	var hem: int
	var parent: int
	var thigh: int
	var section: String
	var side: float
	var waist_offset: Vector3
	var angle := Vector2.ZERO
	var velocity := Vector2.ZERO
	var hem_angle := Vector2.ZERO
	var pressure := FabricSpring.new()

	func _init(skeleton: Skeleton3D, hips: int, limb: Limb, part: String) -> void:
		section = part
		side = limb.side
		thigh = limb.thigh
		var prefix := "J_Sec_%s_Skirt%s" % ["L" if side > 0.0 else "R", part]
		bone = skeleton.find_bone(prefix + "0")
		if bone < 0:
			bone = skeleton.find_bone(prefix)
		hem = skeleton.find_bone(prefix + "2")
		parent = skeleton.get_bone_parent(bone)
		waist_offset = skeleton.get_bone_global_rest(hips).affine_inverse() * skeleton.get_bone_global_rest(bone).origin

func bind_skeleton(skeleton: Skeleton3D, sources: Array[Dictionary], bind_key := "",
		wardrobe: Dictionary = {}, shape := Vector3.INF) -> void:
	rig = skeleton
	_split_jump_coat = false
	for source in sources:
		for role: String in source.get("roles", []):
			if role.begins_with("Rosewatch_Wear_Tops_"):
				_split_jump_coat = true
				break
		if _split_jump_coat: break
	# A refit can replace the entire skeleton while a pose stays selected.
	_shown_gesture = gesture
	_gesture_progress = 1.
	_gesture_pose.clear()
	_gesture_from.clear()
	_swim_blend = 0.
	_swim_effort = 0.
	_dodge = null
	_cast_facing = Vector3.ZERO
	_cast_pivot = 0.
	_hit_age = HIT_SECONDS
	_right_weapon = null
	_carry_profile = ""
	_carry_change = null
	_stance_shift = Vector3.ZERO
	_ready_blend = 0.0
	_bow_poise = 0.0
	_stance_blend = 0.0
	focus = 0.0
	combat.clear()
	_last_support_origin = Vector3.INF
	_step_blend = 0.
	_moving_free = false
	_closing = INF
	_travel = Vector3.FORWARD
	forearm_gains.clear()
	for t: float in FOREARM_SAMPLES:
		forearm_gains.append(1.0 / lerpf(1.0, WRIST_FOLLOW, t))
	pelvis = rig.find_bone("J_Bip_C_Hips")
	spine = rig.find_bone("J_Bip_C_Spine")
	chest = rig.find_bone("J_Bip_C_Chest")
	head = rig.find_bone("J_Bip_C_Head")
	rest_hips = rig.get_bone_rest(pelvis).origin
	limbs.assign([Limb.new(rig, "L", 1.0), Limb.new(rig, "R", -1.0)])
	outfit.fit(rig, sources, bind_key, wardrobe, shape)
	leg_scale = (limbs[0].upper_length + limbs[0].lower_length) / 0.90
	skirt_panels.clear()
	panel_by_joint.clear()
	for limb in limbs:
		for part in ["Front", "Side", "Back"]:
			var panel := SkirtPanel.new(rig, pelvis, limb, part)
			skirt_panels.append(panel)
			var pending := PackedInt32Array([panel.bone])
			while not pending.is_empty():
				var joint := pending[pending.size() - 1]
				pending.resize(pending.size() - 1)
				panel_by_joint[joint] = panel
				pending.append_array(rig.get_bone_children(joint))
	# Refit the new skeleton at the last sampled phase. A synthetic
	# grounded tick here would trigger a landing even while paused.
	advance(0., gait, was_grounded, _last_vertical_speed, 0.)

func play_hit_response(taken: int, guarded: bool) -> void:
	if taken <= 0: return
	var strength := clampf(.35 + taken * .026, .4, 1.) * (.48 if guarded else 1.)
	# A weaker impact in the same burst must not replace or delay the peak.
	if _hit_age < HIT_RISE and strength <= _hit_peak: return
	_hit_start = _hit_weight()
	_hit_peak = maxf(_hit_start, strength)
	_hit_age = 0.

func _hit_weight() -> float:
	var rise := lerpf(_hit_start, _hit_peak, smoothstep(0., HIT_RISE, _hit_age))
	return rise * (1. - smoothstep(HIT_RISE, HIT_SECONDS, _hit_age))

func play_dodge_pose(world_direction: Vector3, duration: float) -> void:
	if not is_instance_valid(rig) or not is_finite(duration) or duration <= 0.0:
		return
	var direction := rig.global_basis.orthonormalized().inverse() * world_direction
	direction.y = 0.
	if not direction.is_finite() or direction.is_zero_approx():
		return
	var chained := _dodge != null and _dodge.amount > 0.0
	_dodge = Dodge.new()
	if chained:
		# A second evade can start before the landing leg has straightened.
		for bone: int in [pelvis, spine, chest, head]:
			_dodge.previous[bone] = rig.get_bone_pose(bone)
		for limb in limbs:
			for bone: int in [limb.thigh, limb.shin, limb.foot, limb.arm, limb.elbow, limb.hand]:
				_dodge.previous[bone] = rig.get_bone_pose(bone)
	_dodge.direction = direction.normalized()
	# On diagonals lead with the outside foot, avoiding crossed knees.
	_dodge.lead = -signf(_dodge.direction.x if absf(_dodge.direction.x) > .25 else _dodge.direction.z)
	_dodge.duration = duration
	var rear := limbs[1 if _dodge.lead > 0. else 0]
	_dodge.departure = rig.to_global(rig.get_bone_global_pose(rear.foot).origin)

## Returning to the shared lobby switches cameras in one frame. Drop the
## transient fitting pose without simulating a fall or advancing the clock.
func finish_preview() -> void:
	gait = 0.
	turn = 0.
	lean = 0.
	ground_normal = Vector3.UP
	was_grounded = true
	airborne = 0.
	air_time = 0.
	apex = 0.
	descent = 0.
	fall_speed = 0.
	impact = 0.
	landing_age = 1.
	anticipation = 0.
	gesture = Gesture.REST
	_shown_gesture = Gesture.REST
	_gesture_progress = 1.
	_gesture_from.clear()
	_gesture_pose.clear()
	for limb in limbs:
		limb.grip = 0.
		limb.wrist_sampled = false
		limb.contact_lift = 0.
		limb.outward_shift = 0.
		limb.elbow_shift = 0.
	for panel in skirt_panels:
		panel.angle = Vector2.ZERO
		panel.velocity = Vector2.ZERO
		panel.hem_angle = Vector2.ZERO
	advance(0., 0., true, 0., 0.)

func advance(delta: float, speed: float, grounded: bool, vertical_speed: float, turn_rate: float, crouch := 0.0, floor_normal := Vector3.UP, swim_depth := -1.) -> void:
	elapsed += delta
	var afloat := swim_depth >= 0.
	if afloat or _swim_blend > 0.:
		var waterline := SWIM_SHOULDERS * rig.global_basis.get_scale().y
		var depth_weight := smoothstep(.45 * waterline, waterline, swim_depth)
		var sprint := 0.
		if _swim_blend == 0.: _swim_effort = 0.
		_swim_blend = move_toward(_swim_blend, depth_weight, delta * 3.7)
		if afloat:
			_swim_effort = move_toward(_swim_effort, smoothstep(.08, 2.85, speed), delta * 2.6)
			sprint = smoothstep(2.85, 4.65, speed)
			speed = 0.
			_dodge = null
			_last_support_origin = Vector3.INF
		swim_phase = fposmod(swim_phase + delta * lerpf(2.65, 4.45 + 1.25 * sprint, _swim_effort), TAU)
	if _dodge:
		_dodge.advance(delta)
		if _dodge.phase >= 1.9 or not grounded:
			_dodge = null
		else:
			# A single long step replaces the run cycle during the burst.
			speed *= smoothstep(1.34, 1.62, _dodge.phase)
	# The difference between actual and filtered speed anticipates accelerations and stops.
	lean = lerpf(lean, clampf((speed - gait) * 0.12, -0.13, 0.15), 1.0 - exp(-12.0 * delta))
	gait = lerpf(gait, speed, 1.0 - exp(-14.0 * delta))
	turn = lerpf(turn, clampf(turn_rate * 0.034, -0.18, 0.18), 1.0 - exp(-9.0 * delta))
	var local_ground := (rig.global_basis.orthonormalized().inverse() * floor_normal).normalized()
	ground_normal = ground_normal.lerp(local_ground, 1.0 - exp(-18.0 * delta)).normalized()
	_update_air(delta, grounded, vertical_speed)
	anticipation = move_toward(anticipation, crouch, 14.0 * delta)
	var weight := smoothstep(0.025, 1.45, gait)
	var idle_stance := idle_foot_offset * (1.0 - weight) * (1.0 - airborne)
	var visible_gear := _ready_visible()
	if not _carry_profile.is_empty() and not visible_gear and RECOVERY.has(combat.kind):
		combat.clear()
	var active := combat.advance(delta)
	var ready := visible_gear and (not active or RECOVERY.has(combat.kind))
	if not _cast_facing.is_zero_approx():
		if not ready or not active or _dodge or not grounded or afloat or combat.progress() >= .94:
			_cast_facing = Vector3.ZERO
			_cast_pivot = 0.
			_cast_stance = 1.
		elif delta > 0. and combat.progress() < Combat.CONTACT:
			# Targeting rotates the root before the locomotion turn-rate sample.
			# Measure that actual turn, and keep slow camera tracking grounded.
			var facing := -rig.global_basis.z.normalized()
			var yaw := facing.signed_angle_to(_cast_facing, Vector3.UP)
			if _cast_pivot != 0. or absf(yaw) > 7. * delta:
				_cast_pivot = clampf(_cast_pivot + yaw, -PI, PI)
			_cast_facing = facing
	var change := 1.
	if _carry_change:
		change = _carry_change.advance(delta, combat.progress() if active else 0., _dodge.phase if _dodge else 0.)
		if change >= 1.: _carry_change = null
	_stance_blend = move_toward(_stance_blend, 1.0 if visible_gear else 0.0, delta * 4.5)
	var brace := smoothstep(0., 1., _stance_blend) * (1. - weight) * (1. - airborne) * leg_scale
	idle_stance.x += .058 * brace
	var run := smoothstep(2.0, 5.85, gait)
	run_blend = run
	ground_blend = weight * (1.0 - airborne)
	if _dodge:
		ground_blend *= 1.0 - _dodge.amount
	var scale_y := rig.global_basis.get_scale().y
	var stride := lerpf(1.39, 3.20, run) * leg_scale
	var stance := lerpf(0.60, 0.31, run)
	_track_step(delta, speed, grounded, visible_gear)
	var steep := smoothstep(.10, .16, 1. - ground_normal.y) * _step_blend
	if _step_blend > 0.:
		# A shuffle covers less distance per plant than a forward stride.
		# Preserve phase so the sound and the supporting foot stay together.
		var across := absf(_travel.x)
		stride *= 1. - _step_blend * (.16 + .13 * across)
		var support := lerpf(.62, .38, across) * leg_scale / stride
		stance = lerpf(stance, minf(stance, support), _step_blend)
		if steep > 0.:
			# The body reports horizontal speed. Project a step along the
			# incline back onto the horizontal plane for both travel and phase.
			var grade := _travel.dot(ground_normal) / maxf(.5, ground_normal.y)
			stride *= lerpf(1., 1. / sqrt(1. + grade * grade), steep)
	if grounded:
		phase = fposmod(phase + speed * delta / (stride * scale_y), 1.0)
	var landing := impact * smoothstep(0.0, 0.065, landing_age) * (1.0 - smoothstep(0.065, 0.26, landing_age))
	_stance_depth = move_toward(_stance_depth, .35 * leg_scale if low_stance else 0.0, 2.7 * delta)
	var offset := _gait_sample(GaitTrack.HIPS_OFFSET) * leg_scale * ground_blend
	offset.x *= lerpf(0.82, 1.0, run)
	offset.y += 0.006 * leg_scale * ground_blend * (1.0 - run)
	offset.y -= _stance_depth + 0.105 * anticipation + 0.135 * landing + idle_stance.y * 0.24
	offset.y -= .051 * leg_scale * ground_blend * _step_blend
	if _closing < INF:
		# Leave enough knee flex for the planted leg until weight transfers.
		var dip := smoothstep(0., .06, _closing) * (1. - smoothstep(.16, .29, _closing))
		offset.y = minf(offset.y, -_closing_depth * dip)
	# Stagger the feet at rest. Shift weight through planted soles at contact.
	var effort := combat.weight if active and ready else 0.0
	_stance_shift = (Vector3(0., -.023, -.052) + combat.stance_shift()) * effort if effort > 0.0 else Vector3.ZERO
	if _carry_change:
		_stance_shift = _carry_change.shift.lerp(_stance_shift, change)
	offset += (Vector3.DOWN * .024 + _stance_shift) * brace
	if _cast_stance < 1. and not _cast_facing.is_zero_approx():
		# A first draw reaches the back toe before both knees have flexed
		# into the ready stance. Lower the hips over that contact early.
		var preload_step := smoothstep(0., .18, combat.progress()) * (1. - smoothstep(.2, .82, _stance_blend))
		offset.y -= .031 * leg_scale * preload_step * (1. - weight) * (1. - airborne)
	if _dodge:
		var shift := .075 - .085 * _dodge.landing
		var dip := .125 - .067 * _dodge.flight + .038 * _dodge.landing
		offset += (_dodge.direction * shift + Vector3.DOWN * dip) * _dodge.amount * leg_scale
	if is_instance_valid(contact_body):
		if not grounded or _last_support_origin.distance_squared_to(contact_body.global_position) > 2.25:
			for limb in limbs:
				limb.support_offset = 0.0
				limb.support_normal = Vector3.UP
				limb.planted = false
		_last_support_origin = contact_body.global_position
		var support := minf(0.0,minf(limbs[0].support_offset,limbs[1].support_offset))
		var lateral := steep * absf(_travel.x) * ground_blend
		# Stay over the planted leg instead of following the downhill foot
		# to the bottom of its swing and folding the uphill knee into the chest.
		var brace_depth := (.06 + .20 * (1. - ground_normal.y)) * leg_scale
		offset.y += lerpf(support, -brace_depth, lateral) * .88
		# The trailing leg needs a little more reach at uphill toe-off.
		var uphill := maxf(0., -ground_normal.dot(_travel))
		offset.y -= .12 * leg_scale * uphill * run * ground_blend * (1. - lateral)
	rig.set_bone_pose_position(pelvis, rest_hips + offset)
	var hip_angles := _gait_sample(GaitTrack.HIPS_ANGLES) * ground_blend
	var shoulders := _gait_sample(GaitTrack.CHEST_ANGLES) * ground_blend
	var gaze := _gait_sample(GaitTrack.HEAD_ANGLES) * ground_blend
	var forward_lean := lean + _stance_depth*.65 + 0.16 * run * ground_blend + 0.22 * anticipation + 0.23 * landing + 0.10 * airborne * apex
	var bank := turn * weight
	if _step_blend > 0.:
		# Open the pelvis towards the leading foot. The chest and gaze stay
		# with the attack while the feet travel across or away from it.
		var step := _step_blend * ground_blend
		hip_angles.y -= .18 * _travel.x * step
		bank -= .10 * _travel.x * step * (1. - effort)
		forward_lean -= (.16 * run + .066 * maxf(0., _travel.z)) * step * (1. - effort)
	if _dodge:
		var across := _dodge.direction.x * _dodge.amount
		hip_angles.y -= .18 * across
		shoulders.y += .26 * across + .12 * _dodge.lead * _dodge.amount
		shoulders.z -= across * (.33 - .41 * _dodge.landing)
		forward_lean = lerpf(forward_lean, .165 - .24 * _dodge.direction.z * (1. - _dodge.landing), _dodge.amount)
	if _hit_age < HIT_SECONDS:
		_hit_age += delta
		# A hit moves the upper body only. Never restart the combat clock
		# or disturb the hand and view direction during a ranged release.
		# Keep a small shoulder and head response even at full sword extension.
		var recoil := _hit_weight() * (1. - effort * (.8 if _carry_profile == "sword" else 1.))
		if active and combat.kind in ["cast", "bow_release"]:
			recoil *= smoothstep(.62, .92, combat.progress())
		forward_lean -= .16 * recoil
		shoulders += Vector3(.022, .10, -.085) * recoil
		gaze.x -= .14 * recoil
	rig.set_bone_pose_rotation(pelvis, Quaternion.from_euler(hip_angles))
	rig.set_bone_pose_rotation(spine, Quaternion.from_euler(Vector3(-forward_lean, 0, bank)))
	var breath := sin(elapsed * 1.65) * 0.012 * (1.0 - ground_blend)
	rig.set_bone_pose_rotation(chest, Quaternion.from_euler(shoulders - hip_angles + Vector3(breath, 0, 0)))
	var idle_gaze := sin(elapsed * 0.55) * 0.022 * (1.0 - ground_blend)
	rig.set_bone_pose_rotation(head, Quaternion.from_euler(gaze * 0.48 - shoulders + Vector3(0.60 * forward_lean, idle_gaze, -0.55 * bank)))
	if airborne > 0. and not ready and not active and _swim_blend == 0.:
		var lift := airborne * apex * (1. - descent)
		var pitch := (.058 + .055 * run) * lift
		var across := (.10 + .06 * run) * lift * lead_side
		rig.set_bone_pose_rotation(spine, rig.get_bone_pose_rotation(spine) * Quaternion(Vector3.RIGHT, -pitch))
		rig.set_bone_pose_rotation(chest, rig.get_bone_pose_rotation(chest) * Quaternion(Vector3.UP, across))
		rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head) * Quaternion.from_euler(Vector3(.60 * pitch, -.80 * across, 0.)))
	for limb in limbs:
		var cycle := fposmod(phase + (0.5 if limb.side < 0.0 else 0.0), 1.0)
		_pose_leg(limb, cycle, stride, stance, weight, run, grounded and not afloat, idle_stance, delta, brace)
		_pose_arm(limb, cycle, weight, run, anticipation, landing)
		_pose_hand(limb, cycle, weight, run, landing, delta)
	if not _carry_wrist.is_zero_approx() and _holds_right_weapon():
		var sway := Vector3(0.0, 0.045 * sin(phase * TAU) * weight, 0.0)
		_pose_combat_arm(limbs[1], _carry_wrist + sway, Basis.IDENTITY, 1.0 - run * 0.28, _carry_direction)
	# Ease the free hand ahead of the hip. Keep some arm swing while running
	# and release the pose smoothly when switching away from the bow.
	_bow_poise = move_toward(_bow_poise, 1. if ready and _carry_profile == "bow" else 0., delta * 8.)
	if _bow_poise > 0.:
		var poise := smoothstep(0., 1., _bow_poise) * (.32 + .16 * ground_blend)
		_pose_combat_arm(limbs[0], Vector3(-.08,-.59,-.53), Basis.IDENTITY, poise)
	if gesture != Gesture.REST or not _gesture_pose.is_empty():
		_pose_gesture(delta, active, ready)
	if _dodge and (not active or (ready and combat.kind == "cast")):
		# The cast blends from the counterbalancing arm until it reaches full weight.
		var balance := Vector3(-.48 + .08 * _dodge.direction.x, -.57 + .14 * _dodge.flight,
			-.28 - .26 * _dodge.direction.z - .12 * _dodge.landing)
		_pose_combat_arm(limbs[0], balance, Basis.IDENTITY, _dodge.amount, Vector3.ZERO, Vector3(-.45, -.76, .35))
	if ready and _ready_blend == 0.0:
		_pose_weapon_fingers(limbs[1])
	_ready_blend = move_toward(_ready_blend, 1.0, delta * 8.) if ready else 0.0
	focus = move_toward(focus, combat.weight if ready and active else 0., delta * 8.)
	if active:
		_pose_combat(ready)
	elif ready:
		_pose_ready(0.0, Basis.IDENTITY)
	if _carry_change:
		for bone in _carry_change.rotations:
			var before := _carry_change.rotations[bone]
			rig.set_bone_pose_rotation(bone, before.slerp(rig.get_bone_pose_rotation(bone), change))
	if _dodge and not _dodge.previous.is_empty():
		if _dodge.phase >= .29:
			_dodge.previous.clear()
		else:
			for bone in _dodge.previous:
				rig.set_bone_pose(bone, _dodge.previous[bone].interpolate_with(rig.get_bone_pose(bone), _dodge.amount))
	if _swim_blend > 0.:
		# An immediate strike on shore must still reach its full contact pose.
		if not afloat:
			_swim_blend = minf(_swim_blend, 1. - maxf(combat.weight, _dodge.amount if _dodge else 0.))
		_pose_swim(smoothstep(0., 1., _swim_blend))
	for panel in skirt_panels:
		_pose_skirt(panel, delta, run)
	var drawing := ready and _carry_profile == "bow" and combat.kind == "bow_release"
	if not outfit.triangles.is_empty():
		var hips := rig.get_bone_global_pose(pelvis)
		if drawing:
			# Contact probes cast across the garment from the outside. Follow the
			# turning ribcage so the sleeve across the chest cannot push the hand
			# back into the cheek while the pelvis still faces the running line.
			hips.basis *= Basis(Vector3.UP, combat.heading * .82 * combat.weight)
		var hip_inverse := hips.affine_inverse()
		outfit.update(rig, hip_inverse)
		var moved := _press_skirt(hip_inverse, delta)
		for limb in limbs:
			_clear_outfit(limb, hips, hip_inverse, delta, not moved)
			_clear_forearm(limb, hips, hip_inverse, delta)
		if drawing:
			_fit_bow_draw()
		if not outfit.cuff_faces.is_empty():
			_pose_cuffs(hip_inverse, delta)
	elif drawing:
		_fit_bow_draw()

func _capture_gesture_joints() -> void:
	_gesture_pose.clear()
	if _shown_gesture == Gesture.REST: return
	var right := limbs[1]
	_gesture_pose[right.arm] = rig.get_bone_pose_rotation(right.arm)
	_gesture_pose[right.elbow] = rig.get_bone_pose_rotation(right.elbow)
	if _shown_gesture == Gesture.TURN_HERBS:
		var left := limbs[0]
		_gesture_pose[left.arm] = rig.get_bone_pose_rotation(left.arm)
		_gesture_pose[left.elbow] = rig.get_bone_pose_rotation(left.elbow)
	elif _shown_gesture == Gesture.RAKE_COALS:
		_gesture_pose[right.hand] = rig.get_bone_pose_rotation(right.hand)
		_gesture_pose[chest] = rig.get_bone_pose_rotation(chest)

func _pose_gesture(delta: float, active: bool, ready: bool) -> void:
	# Trade tools have a grip but no carry pose of their own.
	var carrying := not _carry_wrist.is_zero_approx() and _holds_right_weapon()
	var occupied := active or ready or _dodge or _carry_change or _swim_blend > 0. or carrying
	var next := Gesture.REST if occupied else gesture
	if _shown_gesture != next:
		# Start with the last blend before garment clearance, so interruptions
		# never reapply the cloth offsets. New joints start at the live gait.
		_gesture_from = _gesture_pose.duplicate()
		_shown_gesture = next
		_capture_gesture_joints()
		_gesture_from.merge(_gesture_pose)
		_gesture_progress = 0.
	elif next == Gesture.REST and _gesture_from.is_empty():
		return
	var wave := .5 - .5 * cos(elapsed * 1.75)
	match _shown_gesture:
		Gesture.RAISE_HAND:
			_pose_combat_arm(limbs[1], Vector3(.49, .32 + .33 * wave, -.48), Basis.IDENTITY, .93)
		Gesture.TURN_HERBS:
			_pose_combat_arm(limbs[1], Vector3(.12 + .21 * wave, -.27 + .32 * wave, -.74), Basis.IDENTITY, .93)
			_pose_combat_arm(limbs[0], Vector3(-.26, -.37, -.61), Basis.IDENTITY, .84)
		Gesture.RAKE_COALS:
			_pose_combat_arm(limbs[1], Vector3(.17, -.39, -.46 - .30 * wave), Basis.IDENTITY, .96, Vector3(.08, -.59, -.81))
			rig.set_bone_pose_rotation(chest, Quaternion.from_euler(Vector3(-.11 * wave, .11 * wave, 0.)))
	# The target remains live, including a walking arm swing on release.
	_gesture_progress = minf(1., _gesture_progress + delta / GESTURE_SECONDS)
	if _shown_gesture == Gesture.REST:
		# Yield the upper body before an incoming action reaches full weight.
		_gesture_progress = maxf(_gesture_progress, maxf(combat.weight, _swim_blend))
		if ready: _gesture_progress = maxf(_gesture_progress, _ready_blend)
		if carrying or _carry_change: _gesture_progress = 1.
		if _dodge: _gesture_progress = maxf(_gesture_progress, _dodge.amount)
	if _gesture_progress >= 1.:
		if not _gesture_from.is_empty() or _gesture_pose.is_empty():
			_gesture_from.clear()
			_capture_gesture_joints()
			return
		for bone in _gesture_pose:
			_gesture_pose[bone] = rig.get_bone_pose_rotation(bone)
		return
	var gain := smoothstep(0., 1., _gesture_progress)
	for bone in _gesture_from:
		var target := rig.get_bone_pose_rotation(bone)
		_gesture_pose[bone] = _gesture_from[bone].slerp(target, gain)
		rig.set_bone_pose_rotation(bone, _gesture_pose[bone])

func _press_skirt(hip_inverse: Transform3D, delta: float) -> bool:
	# Measure both unconstrained hands against the same free-hanging skirt.
	# Cloth takes part of the pressure; the arm IK resolves the remaining overlap.
	for limb in limbs:
		var points := _hand_points(limb, hip_inverse)
		var outward := -limb.side
		var hit := outfit.contact_nearby(points, limb.probe_radii, outward, PackedFloat32Array(), limb.touch)
		limb.press_hit = hit
		var wrist_speed := 0.0
		if limb.wrist_sampled and delta > 0.0:
			wrist_speed = (points[0].z - limb.previous_wrist.z) / delta
		limb.previous_wrist = points[0]
		limb.wrist_sampled = true
		if limb.touch.face < 0:
			continue
		var weights := outfit.panel_weights(limb.touch, panel_by_joint)
		var contact := limb.touch.position
		var thigh := hip_inverse * rig.get_bone_global_pose(limb.thigh).origin
		var knee := hip_inverse * rig.get_bone_global_pose(limb.shin).origin
		var leg := Geometry3D.get_closest_point_to_segment(contact, thigh, knee)
		# Leave room for the leg inside the compressed fold.
		var room := maxf(0.0, (contact.x - leg.x) * outward - 0.078)
		var indent := minf(hit.x * 0.58, minf(0.040, room * 0.58))
		var drag := clampf(wrist_speed * 0.035, -0.026, 0.026) * smoothstep(0.0, 0.026, indent)
		for panel: SkirtPanel in weights:
			var lever := maxf(0.085, panel.waist_offset.y - contact.y)
			var bend := Vector3(-drag, 0.0, -outward * indent) / lever
			panel.pressure.target += bend.limit_length(0.24) * float(weights[panel])
	var moved := false
	for panel in skirt_panels:
		panel.pressure.target = panel.pressure.target.limit_length(0.24)
		panel.pressure.advance(delta)
		if panel.pressure.offset.length_squared() > 0.00000004:
			var base := rig.get_bone_pose_rotation(panel.bone)
			rig.set_bone_pose_rotation(panel.bone, base * Quaternion.from_euler(panel.pressure.offset))
			moved = true
	if moved:
		outfit.update(rig, hip_inverse)
	return moved

func _pose_cuffs(hip_inverse: Transform3D, delta: float) -> void:
	# Query the free cuff against the *final* curled fingers, after the arm IK.
	for limb in limbs:
		if limb.cuff >= 0:
			rig.set_bone_pose_position(limb.cuff, rig.get_bone_rest(limb.cuff).origin)
	outfit.update(rig, hip_inverse)
	var moved := false
	for limb in limbs:
		if limb.cuff < 0:
			continue
		var points := _hand_points(limb, hip_inverse)
		var push := outfit.cuff_push(points, limb.probe_radii, int(-limb.side))
		var parent := hip_inverse * rig.get_bone_global_pose(rig.get_bone_parent(limb.cuff))
		limb.cuff_spring.target = parent.basis.inverse() * (push * 2.0).limit_length(0.024)
		limb.cuff_spring.advance(delta)
		if limb.cuff_spring.offset.length_squared() > 0.00000001:
			rig.set_bone_pose_position(limb.cuff, rig.get_bone_rest(limb.cuff).origin + limb.cuff_spring.offset)
			moved = true
	if moved:
		# Final pose of the tick. Most frames have no further contact queries.
		outfit.update(rig, hip_inverse, true)

func _hand_points(limb: Limb, hip_inverse: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for bone in limb.hand_probes:
		points.append(hip_inverse * rig.get_bone_global_pose(bone).origin)
	return points

func _clear_outfit(limb: Limb, hips: Transform3D, hip_inverse: Transform3D, delta: float, reuse_press := false) -> void:
	var outward := -limb.side
	# Each arm still has its original hand pose when its own solve begins.
	# Only reuse the first pass when the intervening skirt solve did not move.
	var hit := limb.press_hit
	var points: PackedVector3Array
	var faces: PackedInt32Array
	if not reuse_press:
		points = _hand_points(limb, hip_inverse)
		faces = outfit.nearby(points, outward)
		hit = outfit.contact(points, limb.probe_radii, outward, faces)
	var release := 1.0 - exp(-16.0 * delta)
	var rise := minf(0.075, hit.x * (0.18 + 0.68 * hit.y))
	limb.contact_lift = maxf(rise, lerpf(limb.contact_lift, rise, release))
	var lift := limb.contact_lift
	var needed := hit.x
	if lift > 0.0005:
		# Preserve the original candidate set from before the lift.
		if reuse_press:
			points = _hand_points(limb, hip_inverse)
			faces = outfit.nearby(points, outward)
		for i in points.size():
			points[i].y += lift
		needed = outfit.contact(points, limb.probe_radii, outward, faces).x
	# Move clear immediately. Ease back into the original swing after the skirt passes.
	limb.outward_shift = maxf(needed, lerpf(limb.outward_shift, needed, release))
	var offset := hips.basis * Vector3(outward * limb.outward_shift, lift, 0)
	# A sub-millimetre lift may be enough to clear a deep edge contact.
	# Apply that lift without the additional pole bias on the elbow.
	if offset.length_squared() < 0.000001:
		if hit.x <= .001: return
		_shift_wrist(limb, offset)
	else:
		_shift_wrist(limb, offset, hips.basis.z)
	# A relaxed wrist can turn a fingertip back toward the hem. Clear the remaining gap at the shoulder.
	_clear_fingertips(limb, hips, hip_inverse)

func _shift_wrist(limb: Limb, offset: Vector3, relax_axis := Vector3.ZERO) -> void:
	var shoulder := rig.get_bone_global_pose(limb.arm)
	var elbow := rig.get_bone_global_pose(limb.elbow)
	var hand := rig.get_bone_global_pose(limb.hand)
	var upper := elbow.origin - shoulder.origin
	var forearm := hand.origin - elbow.origin
	var target := hand.origin + offset - shoulder.origin
	var axis := target.normalized()
	var reach := clampf(target.length(), absf(upper.length() - forearm.length()) + 0.0001, upper.length() + forearm.length() - 0.0001)
	var old_axis := (hand.origin - shoulder.origin).normalized()
	var back := relax_axis.slide(old_axis).normalized()
	# Fade the elbow bias as a gesturing hand clears the garment. A fixed
	# pole offset would snap the elbow when the last millimetre releases.
	var bias := .025
	if _gesture_pose.has(limb.arm) and combat.weight == 0.:
		bias *= smoothstep(.001, .02, offset.length())
	var bend := Quaternion(old_axis, axis) * (upper.slide(old_axis) + back * bias).normalized()
	var along := (upper.length_squared() - forearm.length_squared() + reach * reach) / (2.0 * reach)
	var new_upper := axis * along + bend * sqrt(maxf(0.0, upper.length_squared() - along * along))
	var upper_delta := Quaternion(upper.normalized(), new_upper.normalized())
	var new_forearm := axis * reach - new_upper
	var lower_delta := Quaternion((upper_delta * forearm).normalized(), new_forearm.normalized()) * upper_delta
	var shoulder_rotation := upper_delta * shoulder.basis.get_rotation_quaternion()
	var elbow_rotation := lower_delta * elbow.basis.get_rotation_quaternion()
	var parent_rotation := rig.get_bone_global_pose(rig.get_bone_parent(limb.arm)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(limb.arm, parent_rotation.inverse() * shoulder_rotation)
	rig.set_bone_pose_rotation(limb.elbow, shoulder_rotation.inverse() * elbow_rotation)
	var wrist := rig.get_bone_pose_rotation(limb.hand)
	var stabilized := elbow_rotation.inverse() * hand.basis.get_rotation_quaternion()
	var wrist_blend := 1.0 if relax_axis.is_zero_approx() else minf(0.70, 0.28 / maxf(wrist.angle_to(stabilized), 0.001))
	rig.set_bone_pose_rotation(limb.hand, wrist.slerp(stabilized, wrist_blend))

func _clear_fingertips(limb: Limb, hips: Transform3D, hip_inverse: Transform3D) -> void:
	# A small shoulder roll can bring another fingertip onto the neighbouring fold.
	for attempt in 3:
		var points := _hand_points(limb, hip_inverse)
		var remaining := outfit.contact_nearby(points, limb.probe_radii, -limb.side).x
		if remaining <= 0.001:
			return
		var shoulder := rig.get_bone_global_pose(limb.arm)
		var lever := (hip_inverse * shoulder.origin).y - points[0].y
		var roll := -limb.side * atan2(remaining + 0.002, maxf(0.15, lever))
		var axis := shoulder.basis.inverse() * hips.basis.z
		rig.set_bone_pose_rotation(limb.arm, rig.get_bone_pose_rotation(limb.arm) * Quaternion(axis.normalized(), roll))

func _clear_forearm(limb: Limb, hips: Transform3D, hip_inverse: Transform3D, delta: float) -> void:
	var elbow := rig.get_bone_global_pose(limb.elbow)
	var hand := rig.get_bone_global_pose(limb.hand)
	var start := hip_inverse * elbow.origin
	var end := hip_inverse * hand.origin
	var points := PackedVector3Array()
	for t: float in FOREARM_SAMPLES:
		points.append(start.lerp(end, t))
	var outward := -limb.side
	var needed := outfit.contact_nearby(points, forearm_radii, outward, forearm_gains).x
	limb.elbow_shift = maxf(needed, lerpf(limb.elbow_shift, needed, 1.0 - exp(-18.0 * delta)))
	if limb.elbow_shift < 0.0008:
		return
	var shoulder := rig.get_bone_global_pose(limb.arm)
	var lever := maxf(0.12, (hip_inverse * shoulder.origin).y - start.y)
	var roll := Quaternion(hips.basis.z.normalized(), outward * atan2(limb.elbow_shift, lever))
	var new_elbow := shoulder.origin + roll * (elbow.origin - shoulder.origin)
	# Let the elbow clear the fabric while the wrist continues its forward/backward swing.
	var target := hand.origin + hips.basis.x * outward * limb.elbow_shift * WRIST_FOLLOW
	var redirect := Quaternion((hand.origin - elbow.origin).normalized(), (target - new_elbow).normalized())
	var upper_rotation := roll * shoulder.basis.get_rotation_quaternion()
	var lower_rotation := redirect * elbow.basis.get_rotation_quaternion()
	var parent_rotation := rig.get_bone_global_pose(rig.get_bone_parent(limb.arm)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(limb.arm, parent_rotation.inverse() * upper_rotation)
	rig.set_bone_pose_rotation(limb.elbow, upper_rotation.inverse() * lower_rotation)
	rig.set_bone_pose_rotation(limb.hand, lower_rotation.inverse() * hand.basis.get_rotation_quaternion())
	_clear_fingertips(limb, hips, hip_inverse)
	# Finger clearance and the elbow arc can leave the cuff against the hem.
	# Query the final limb once on a free swing, leaving authored
	# poses and transitions alone. The press solver has finished with touch.
	if needed <= .008 or _dodge or _swim_blend > 0. or _shown_gesture != Gesture.REST:
		return
	if _carry_change or combat.weight > 0. or not _carry_profile.is_empty():
		return
	start = hip_inverse * rig.get_bone_global_pose(limb.elbow).origin
	end = hip_inverse * rig.get_bone_global_pose(limb.hand).origin
	for i in FOREARM_SAMPLES.size():
		points[i] = start.lerp(end, FOREARM_SAMPLES[i])
	var gap := outfit.contact_nearby(points, forearm_radii, outward, PackedFloat32Array(), limb.touch).x
	if gap <= .0008:
		return
	var height := maxf(.12, (hip_inverse * shoulder.origin).y - limb.touch.position.y)
	var adjust := minf(.033, atan2(gap + .0008, height))
	var axis := rig.get_bone_global_pose(limb.arm).basis.inverse() * hips.basis.z
	var correction := Quaternion(axis.normalized(), outward * adjust)
	rig.set_bone_pose_rotation(limb.arm, rig.get_bone_pose_rotation(limb.arm) * correction)

func _gait_sample(track: int) -> Vector3:
	if run_blend >= 1.0:
		return RUN.position_track_interpolate(track, phase)
	var walk := WALK.position_track_interpolate(track, phase)
	if run_blend <= 0.0:
		return walk
	return walk.lerp(RUN.position_track_interpolate(track, phase), run_blend)

func swim(delta: float, speed: float, depth: float) -> void:
	advance(delta, speed, true, 0., 0., 0., Vector3.UP, maxf(0., depth))

func _swim_rotation(bone: int, angles: Vector3, amount: float) -> void:
	var pose := rig.get_bone_pose_rotation(bone)
	rig.set_bone_pose_rotation(bone, pose.slerp(Quaternion.from_euler(angles), amount))

func _pose_swim(amount: float) -> void:
	# Tread upright, then stretch into a surface breaststroke. The shoulders
	# rise with the pull and the head looks forward during the glide.
	var effort := _swim_effort
	var sweep := sin(swim_phase)
	var pull := .5 - .5 * cos(swim_phase)
	var pitch := lerpf(.25, 1.23 - .16 * pull, effort)
	var rock := .047 * sweep * (1. - effort)
	_swim_rotation(pelvis, Vector3(-pitch, 0., rock), amount)
	_swim_rotation(spine, Vector3(.18 * pitch, 0., 0.), amount)
	_swim_rotation(chest, Vector3(.17 * pitch, 0., -.45 * rock), amount)
	_swim_rotation(head, Vector3(.65 * pitch + .045, 0., -.5 * rock), amount)
	# Anchor from both shoulders so shorter torsos keep the mouth above
	# the water. Never move the player root, its collision or its camera.
	var shoulders := 0.
	for limb in limbs: shoulders += rig.get_bone_global_pose(limb.arm).origin.y * .5
	var line := SWIM_SHOULDERS + lerpf(.018 * cos(swim_phase), .06 * pull, effort)
	var hips := rig.get_bone_pose_position(pelvis)
	hips.y += (line - shoulders) * amount
	rig.set_bone_pose_position(pelvis, hips)
	# The heel draw trails the arm pull, followed by a narrow kick and glide.
	var draw := .5 - .5 * cos(swim_phase - .66)
	for limb in limbs:
		var side := -limb.side
		var paddle := Vector3(side * (.53 + .20 * sweep), -.23 + .07 * sweep, -.40 - .15 * cos(swim_phase))
		var spread := .105 + .18 * pull + (.56 if sweep > 0. else .14) * sweep
		var stroke := Vector3(side * spread, -.055 - .27 * pull - .12 * sweep, -.96 + .78 * pull)
		var pole := Vector3(side * .84, -.31 + .15 * sweep, .28)
		_pose_combat_arm(limb, paddle.lerp(stroke, effort), Basis.IDENTITY, amount, Vector3.ZERO, pole)
		var kick := side * sweep
		var thigh := lerpf(.82 + .19 * kick, .055 + .76 * draw, effort)
		var splay := lerpf(.24 - .10 * kick, .045 + .31 * draw, effort)
		var knee := lerpf(1.67 + .15 * kick, .18 + 1.18 * draw, effort)
		_swim_rotation(limb.thigh, Vector3(thigh, 0., side * splay), amount)
		_swim_rotation(limb.shin, Vector3(-knee, 0., 0.), amount)
		_swim_rotation(limb.foot, Vector3(-.34 - .25 * effort, 0., 0.), amount)

func slide(delta: float, amount: float) -> void:
	advance(delta, 0.0, true, 0.0, 0.0)
	var hip := rig.get_bone_pose_position(pelvis)
	hip.y -= rest_hips.y * 0.60 * amount
	rig.set_bone_pose_position(pelvis, hip)
	_slide_rotation(pelvis, -0.48, amount)
	_slide_rotation(spine, 0.40, amount)
	_slide_rotation(chest, 0.18, amount)
	_slide_rotation(head, 0.24, amount)
	for limb in limbs:
		var leading := limb.side > 0.0
		_slide_rotation(limb.thigh, 1.49 if leading else 1.17, amount)
		_slide_rotation(limb.shin, -0.07 if leading else -1.66, amount)
		_slide_rotation(limb.foot, 0.12 if leading else 0.21, amount)
		var arm := rig.get_bone_pose_rotation(limb.arm)
		rig.set_bone_pose_rotation(limb.arm, Quaternion(Vector3.RIGHT, -0.59 * amount) * arm)

func _slide_rotation(bone: int, angle: float, amount: float) -> void:
	var standing := rig.get_bone_pose_rotation(bone)
	rig.set_bone_pose_rotation(bone, standing.slerp(Quaternion(Vector3.RIGHT, angle), amount))

func seat_driver(left_grip: Vector3, right_grip: Vector3, on_two_wheels := false) -> void:
	advance(0.0, 0.0, true, 0.0, 0.0)
	var hip := rig.get_bone_pose_position(pelvis)
	hip.y *= 0.63
	rig.set_bone_pose_position(pelvis, hip)
	rig.set_bone_pose_rotation(pelvis, Quaternion(Vector3.RIGHT, 0.05 if on_two_wheels else -0.22))
	rig.set_bone_pose_rotation(spine, Quaternion(Vector3.RIGHT, -0.81 if on_two_wheels else 0.38))
	if on_two_wheels:
		rig.set_bone_pose_rotation(head, Quaternion(Vector3.RIGHT, 0.60))
	for limb in limbs:
		rig.set_bone_pose_rotation(limb.thigh, Quaternion(Vector3.RIGHT, 1.29 if on_two_wheels else 1.51))
		rig.set_bone_pose_rotation(limb.shin, Quaternion(Vector3.RIGHT, -1.34 if on_two_wheels else -0.67))
		rig.set_bone_pose_rotation(limb.foot, Quaternion(Vector3.RIGHT, -0.10))
		var grip := rig.to_local(left_grip if limb == limbs[0] else right_grip)
		var shoulder := rig.get_bone_global_pose(limb.arm).origin
		var reach := (grip - shoulder) / (limb.arm_length + limb.forearm_length)
		_pose_combat_arm(limb, reach, Basis.IDENTITY, 1.0)

func follow_ground(body: CharacterBody3D) -> void:
	contact_body = body
	_foot_ray.exclude = [body.get_rid()]
	_foot_ray.collision_mask = body.collision_mask
	_last_support_origin = Vector3.INF

# Visitors move by interpolation, without a local collision body. Use their
# displayed displacement to drive the same stride, without floor queries.
func track_world_steps(enabled: bool) -> void:
	_world_steps = enabled
	_last_support_origin = Vector3.INF
	_travel = Vector3.FORWARD
	_step_blend = 0.
	for limb in limbs: limb.planted = false

func _update_air(delta: float, grounded: bool, vertical_speed: float) -> void:
	_last_vertical_speed = vertical_speed
	if not grounded:
		if was_grounded:
			# Keep whichever leg was already leading when the feet leave the ground.
			var swing_phase := phase + .10 * smoothstep(3.65, 5.85, gait)
			lead_side = 1.0 if cos(TAU * swing_phase) >= 0.0 else -1.0
			air_time = 0.0
			fall_speed = 0.0
		air_time += delta
		fall_speed = maxf(fall_speed, -vertical_speed)
		apex = smoothstep(0.04, 0.19, air_time) * (1.0 - smoothstep(1.5, 7.0, -vertical_speed))
		descent = smoothstep(0.0, 6.5, -vertical_speed)
	elif not was_grounded:
		# Rejoin a running stride at heel strike, not at a frozen swing frame.
		if delta > 0. and air_time > .14 and gait > 2. and fall_speed > 1. and _swim_blend == 0.:
			phase = 0. if lead_side > 0. else .5
		impact = smoothstep(1.0, 8.0, fall_speed)
		landing_age = 0.0
	airborne = move_toward(airborne, 0.0 if grounded else 1.0, (14.0 if grounded else 8.3) * delta)
	landing_age += delta
	was_grounded = grounded

func _close_step() -> void:
	# Capture the last solved pose before the pelvis is updated. Move the
	# lifted shoe first, keeping its partner planted until the transfer.
	_closing = 0.
	var priority := -INF
	for limb in limbs:
		var foot := rig.get_bone_global_pose(limb.foot)
		var angles := (Basis(Quaternion(Vector3.UP, limb.support_normal)).inverse() * foot.basis).get_euler()
		limb.stop_from = foot.origin
		limb.stop_from.y -= limb.support_offset
		limb.stop_angles = Vector2(angles.x, angles.y)
		var span := (foot.origin - limb.rest_ankle).slide(Vector3.UP).length()
		var lift := limb.stop_from.y - limb.rest_ankle.y + minf(0., limb.toe_length * sin(angles.x))
		var rank := span + 12. * maxf(0., lift)
		if rank > priority:
			priority = rank
			_closing_lead = limb.side
	var support := limbs[1 if _closing_lead > 0. else 0]
	var reach := (support.stop_from - support.rest_ankle).slide(Vector3.UP)
	_closing_depth = minf(.14 * leg_scale, reach.length_squared() * .65 / leg_scale)

func _track_step(delta:float, speed:float, grounded:bool, equipped:bool) -> void:
	# Facing can trail a change of direction or stay fixed during a strafe.
	# Sample actual horizontal displacement after collisions, in rig space.
	var local := is_instance_valid(contact_body)
	var previous := _last_support_origin
	var origin := Vector3.INF
	if local:
		origin = contact_body.global_position
	elif _world_steps:
		origin = rig.global_position
		_last_support_origin = origin
		if origin.distance_squared_to(previous) > 2.25:
			for limb in limbs: limb.planted = false
			previous = Vector3.INF
	var tracking := grounded and not _dodge and origin.is_finite() and previous.is_finite() and origin.distance_squared_to(previous) < 2.25
	var unarmed := tracking and not equipped and airborne == 0. and _stance_blend == 0.
	if not unarmed or speed > .001:
		_closing = INF
	elif _moving_free and gait > .08:
		_close_step()
	_closing += delta
	if _closing >= CLOSE_TIME * 2.: _closing = INF
	_moving_free = unarmed and speed > .001
	_redirect = 0.
	_pivot_weight = 0.
	if not tracking or gait < .025:
		_travel = Vector3.FORWARD
		_step_blend = 0.
		return
	var facing := -rig.global_basis.z.normalized()
	if _moving_free:
		var turn_speed := absf(facing.signed_angle_to(_support_facing, Vector3.UP)) / maxf(.001, delta)
		_redirect = smoothstep(1.5, 5., turn_speed)
		_pivot_weight = smoothstep(2., 9., turn_speed)
	if not _moving_free and facing.dot(_support_facing) < .70:
		# Retargeting can turn the whole rig instantly. Start fresh contacts
		# instead of dragging each foot towards the opposite side.
		for limb in limbs: limb.planted = false
	_support_facing = facing
	if speed <= .025: return
	var move := (origin - previous).slide(Vector3.UP)
	var direction := Vector3.FORWARD
	if not move.is_zero_approx():
		direction = (rig.global_basis.inverse() * move).slide(Vector3.UP).normalized()
	# A reversal passes through a shorter step, never a sideways spin.
	var ease := 1. - exp((-9. if _travel.dot(direction) < 0. else -18.) * delta)
	_travel = _travel.lerp(direction, ease)
	_step_blend = lerpf(_step_blend, smoothstep(.003, .29, 1. + direction.z), ease)
	if _step_blend < .001: _step_blend = 0.
	if _moving_free: _redirect = maxf(_redirect, _step_blend)

func _floor_sample(point:Vector3) -> Dictionary:
	var origin := rig.to_global(point)
	var base := contact_body.global_position.y
	_foot_ray.from = Vector3(origin.x,base+.38*leg_scale,origin.z)
	_foot_ray.to = Vector3(origin.x,base-.46*leg_scale,origin.z)
	if ground_normal.y < .90:
		# Cover the predicted height under the extended foot without
		# adding a second probe on uninterrupted slopes.
		var rise := -ground_normal.dot(point.slide(Vector3.UP)) * rig.global_basis.y.length() / maxf(.5, ground_normal.y)
		_foot_ray.from.y += maxf(0., rise)
		_foot_ray.to.y += minf(0., rise)
	return contact_body.get_world_3d().direct_space_state.intersect_ray(_foot_ray)

func _support_plane(limb: Limb, target: Vector3, heel: Vector3, toe: Vector3) -> Plane:
	var tilt := Quaternion(Vector3.UP,limb.support_normal)
	var front := target + tilt * toe
	var back := target + tilt * heel
	# The heel can cross a crease first when backing up. Sample the end
	# farthest from the body's floor contact before deciding to skip a ray.
	var heel_first := back.slide(Vector3.UP).length_squared() > front.slide(Vector3.UP).length_squared()
	var hit := _floor_sample(back if heel_first else front)
	if hit.is_empty() or hit.normal.y <= .45: return Plane(ground_normal,0.)
	var local := rig.global_transform.affine_inverse()
	var normal := (local.basis * Vector3(hit.normal)).normalized()
	var plane := Plane(normal,local * Vector3(hit.position))
	var spans_origin := normal.y < .995 and front.z * back.z <= 0.
	if normal.dot(ground_normal) >= .999 and normal.dot(limb.support_normal) >= .999995 and not spans_origin:
		return plane
	var other := _floor_sample(front if heel_first else back)
	if other.is_empty() or other.normal.y <= .45: return plane
	var toe_hit := other if heel_first else hit
	var heel_hit := hit if heel_first else other
	front = local * Vector3(toe_hit.position)
	back = local * Vector3(heel_hit.position)
	normal = (local.basis * Vector3(toe_hit.normal)).normalized()
	var rear_normal := (local.basis * Vector3(heel_hit.normal)).normalized()
	var across := normal + rear_normal
	for attempt in 2:
		var along := (front - back).slide(Vector3.UP)
		var distance := along.length()
		if distance <= .035 or absf(front.y - back.y) >= distance * .8: return plane
		var axis := along / distance
		var grade := (front.y - back.y) / distance
		var front_grade := -normal.dot(axis) / normal.y
		var back_grade := -rear_normal.dot(axis) / rear_normal.y
		plane = Plane((across.slide(axis) - axis * across.y * grade).normalized(),front)
		if absf(front_grade - back_grade) <= .001: break
		# Tilting the ankle shifts both contact points. Project the solved
		# sole onto the sampled tangents without another pair of rays.
		tilt = Quaternion(Vector3.UP,plane.normal)
		var tip := target + tilt * toe
		var rear := target + tilt * heel
		tip.y -= normal.dot(tip-front) / normal.y
		rear.y -= rear_normal.dot(rear-back) / rear_normal.y
		# A ridge supports the middle of the sole. Refit once there to
		# prevent the foot rocking between frames as the character stops.
		if attempt == 0 and back_grade > front_grade:
			front = tip
			back = rear
			continue
		var low := minf(heel.y,toe.y)
		# At a crest the chord cuts through the ridge. Lift the sole to
		# the intersection of both tangents, crediting any heel roll.
		if back_grade > grade and grade > front_grade:
			var edge := (grade - front_grade) / (back_grade - front_grade)
			var clearance := lerpf(heel.y,toe.y,edge) - low
			plane.d += maxf(0.,distance * (back_grade - grade) * edge * plane.normal.y - clearance)
		plane.d = maxf(plane.d, maxf(plane.normal.dot(tip) - toe.y,plane.normal.dot(rear) - heel.y) + low)
		break
	return plane

func _sole_rise(limb: Limb, target: Vector3, yaw: float, pitch: float, delta: float) -> float:
	var orientation := Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,pitch)
	var heel := orientation * Vector3(0.,-limb.rest_ankle.y,0.)
	var toe := orientation * Vector3(0.,-limb.rest_ankle.y,-limb.toe_length)
	var plane := _support_plane(limb,target,heel,toe)
	# The ankle stands a full sole depth above the tilted plane along its
	# normal. Smooth the pelvis correction, not the moving contact height.
	var depth := -minf(heel.y,toe.y)
	var rise := (plane.d - plane.normal.dot(target.slide(Vector3.UP)) + depth) / maxf(.5,plane.normal.y) - depth
	var support := clampf(rise, -.28 * leg_scale, .28 * leg_scale)
	limb.support_offset = lerpf(limb.support_offset,support,1.-exp(-24.*delta))
	limb.support_normal = plane.normal
	var limit := (.28 + .44 * smoothstep(.09, .25, 1. - plane.normal.y)) * leg_scale
	return clampf(rise, -limit, limit)

# Angle remaining at the supporting shoe, lift and progress into the stance.
# Each quarter-turn can use one step. Keep the feet staggered through the
# release, finishing the weight transfer as the casting arm folds back.
func _cast_step(side: float) -> Vector3:
	var leading := side * _cast_pivot < 0.
	var arc := absf(_cast_pivot)
	# The back foot can pivot further on its toes before the knees meet.
	var transfer := 2.16 if _cast_pivot < 0. else PI * .5
	var sweep := arc / transfer
	var clock := combat.progress() * 2.2
	# Give the small closing step several samples even on a 30 Hz rig.
	clock += .56 * smoothstep(.62, .93, combat.progress())
	var extra := maxf(0., sweep - 1.)
	var step := maxf(clock + extra * smoothstep(0., 1., clock), sweep)
	var t := clampf(step - (0. if leading else 1.), 0., 1.)
	var lag := minf(arc, transfer) * (1. - smoothstep(.03, .96, t))
	var settle := smoothstep(.08, .9, t)
	var lift := sin(PI * t) * maxf(1. - _cast_stance, smoothstep(.07, .52, arc))
	if leading and extra > 0.:
		# On a full reversal transfer support midway, then square up.
		var finish := clampf((step - 2.) / maxf(.52, extra), 0., 1.)
		lag += (arc - transfer) * (1. - smoothstep(.045, .955, finish))
		lift += sin(PI * finish) * smoothstep(0., .15, extra)
	return Vector3(signf(_cast_pivot) * lag, .065 * leg_scale * lift, settle)

func _pose_leg(limb: Limb, cycle: float, stride: float, stance: float, weight: float, run: float, grounded: bool,
		idle_stance: Vector2, delta: float, brace: float) -> void:
	var offset := _gait_sample(limb.gait_track) * leg_scale
	offset.z *= lerpf(0.84, 1.0, run)
	offset.y *= lerpf(0.84, 1.0, run)
	var foot_pitch := clampf(_gait_sample(limb.gait_track + 1).x, -1.12, 0.43) * weight
	var strike_z := -0.33 * leg_scale
	var plant_z := cycle * stride + strike_z
	var pitch_down := minf(0.0, foot_pitch)
	var toe_roll := limb.rest_ankle.y * sin(pitch_down) - limb.toe_length * (1.0 - cos(pitch_down))
	# The runner travels farther per stride than the capture. Match travel during
	# support, rolling the ankle forward around the stationary ball of the foot.
	if run > 0.0:
		var relative_phase := cycle - 1.0 if cycle > 0.65 else cycle
		var align := smoothstep(-0.15, -0.01, relative_phase) * (1.0 - smoothstep(stance, stance + 0.16, relative_phase))
		var support_phase := minf(relative_phase, stance) + 0.035 * (1.0 - exp(-maxf(0.0, relative_phase - stance) / 0.035))
		offset.z = lerpf(offset.z, strike_z + stride * support_phase + toe_roll, run * align)
	if _step_blend > 0.:
		# Support moves opposite to travel. During recovery the foot lifts
		# and comes back to its own side, without crossing the other ankle.
		var lift := clampf((cycle - stance) / (1. - stance), 0., 1.)
		var span := stride * stance
		var reach := span * (.5 + smoothstep(0., 1., lift)) - stride * minf(cycle, stance)
		var side := absf(_travel.x)
		var step := _travel * reach
		if _moving_free and cycle > stance:
			# Match the incoming sole's velocity to the ground before contact.
			var before := cycle - 1.
			var land := smoothstep(-.17, -.035, before)
			step = step.lerp(_travel * (.5 * span - stride * before), land)
		var spread := .5 - .16 * smoothstep(.10, .16, 1. - ground_normal.y)
		step.x -= limb.side * (.031 * leg_scale + spread * span * side)
		step.z -= limb.side * .062 * side * leg_scale
		var arc := sin(PI * lift) ** 2
		step.y = (.094 + .067 * run) * arc * leg_scale
		# Start separating the feet before the torso finishes its turn.
		var across := lerpf(offset.x, step.x, sqrt(_step_blend))
		offset = offset.lerp(step, _step_blend)
		offset.x = across
		plant_z = lerpf(plant_z, step.z, _step_blend)
		foot_pitch = lerpf(foot_pitch, -.29 * arc * weight, _step_blend)
	if _redirect > 0.:
		# Push off on the ball of the foot before swinging into a new direction.
		var roll := smoothstep(.45, .78, cycle / stance) * (1. - smoothstep(stance, stance + .15, cycle))
		foot_pitch = minf(foot_pitch, -.29 * roll * _redirect)
		# Lead with the heel as the ankle comes out of recovery.
		var strike := cycle - 1. if cycle > .75 else cycle
		# Leave space for the pelvis to rotate past the planted ankle.
		var widen := smoothstep(-.18, -.01, strike) * (1. - smoothstep(.08, stance, strike))
		offset.x -= limb.side * .095 * leg_scale * widen * _redirect * (1. - _step_blend)
		var heel := smoothstep(-.17, -.06, strike) * (1. - smoothstep(-.02, .05, strike))
		foot_pitch = lerpf(foot_pitch, .17, heel * _redirect)
	var target := limb.rest_ankle + offset * weight
	target.x -= limb.side * idle_stance.x
	target.z -= (0.94 + 0.06 * limb.side) * idle_stance.y + limb.side * .108 * brace
	var planted_before := limb.planted
	if grounded and cycle < stance and weight > 0.08:
		if not limb.planted:
			# Include the fraction of the step already taken since heel strike.
			# This puts both feet at the same strike distance at any physics rate.
			var anchor := target
			anchor.z = limb.rest_ankle.z + plant_z * weight
			limb.contact_world = rig.to_global(anchor)
		limb.planted = true
		var locked := rig.to_local(limb.contact_world)
		locked.z += toe_roll * run * weight * (1. - _step_blend)
		var pin := smoothstep(0.08, 0.70, weight) * (1.0 - smoothstep(stance * 0.63, stance, cycle))
		var correction := Vector2(locked.x - target.x, locked.z - target.z).limit_length((.13 + .11 * _redirect) * leg_scale)
		target.x += correction.x * pin
		target.z += correction.y * pin
		if _step_blend > 0. or _moving_free:
			target.x = -limb.side * maxf(-limb.side * target.x, .038 * leg_scale)
		if _redirect > 0.:
			# Pivot on the ball of the foot. Release a plant the turning pelvis
			# would otherwise drag across the other leg.
			var error := (target - locked).slide(Vector3.UP).length()
			var pivot := maxf(_pivot_weight, smoothstep(.012, .105, error) * _redirect)
			foot_pitch = minf(foot_pitch, -.24 * pivot)
	else:
		limb.planted = false
	if _dodge:
		var t := _dodge.phase
		var leading := limb.side == _dodge.lead
		var reach := lerpf(.06, .40, smoothstep(.15, .96, t)) if leading else lerpf(-.29, -.08, smoothstep(1.07, 1.57, t))
		var lift := .096 * smoothstep(.05, .39, t) * (1. - _dodge.landing)
		if not leading:
			lift = .135 * smoothstep(.18, .64, t) * (1. - smoothstep(1.12, 1.57, t))
		var step := limb.rest_ankle + (_dodge.direction * reach + Vector3(-limb.side * .064, lift, 0.)) * leg_scale
		target = target.lerp(step, _dodge.amount)
		if leading and t >= 1.09:
			# Pin the leading sole to the real landing, including shortened
			# movement against a wall. Slopes are resolved below as usual.
			if not _dodge.plant.is_finite(): _dodge.plant = rig.to_global(step)
			var slip := rig.to_local(_dodge.plant) - target
			var hold := 1. - smoothstep(1.42, 1.9, t)
			target += Vector3(slip.x, 0., slip.z).limit_length(.55 * leg_scale) * hold
			target.y = lerpf(target.y, limb.rest_ankle.y, hold)
			foot_pitch = lerpf(foot_pitch, 0., hold)
		elif not leading and t < .42:
			var slip := rig.to_local(_dodge.departure) - target
			target += Vector3(slip.x, 0., slip.z).limit_length(.16 * leg_scale) * (1. - smoothstep(.20, .42, t))
		foot_pitch = lerpf(foot_pitch, -2.4 * lift, _dodge.amount)
		if leading: foot_pitch += .14 * _dodge.landing * (1. - smoothstep(1., 1.15, t))
	var toe_yaw := .17 * limb.side * absf(_travel.x) * _step_blend * weight
	if _closing < INF:
		var progress := clampf(_closing / CLOSE_TIME - (0. if limb.side == _closing_lead else 1.), 0., 1.)
		var shift := smoothstep(.10, .90, progress)
		var rest := limb.rest_ankle - Vector3(limb.side * idle_foot_offset.x, 0., (.94 + .06 * limb.side) * idle_foot_offset.y)
		var distance := (rest - limb.stop_from).slide(Vector3.UP).length()
		target = limb.stop_from.lerp(rest, shift)
		target.y += sin(PI * progress) * minf(.085 * leg_scale, distance * .44)
		foot_pitch = limb.stop_angles.x * (1. - shift)
		toe_yaw = limb.stop_angles.y * (1. - shift)
		limb.planted = false
	if grounded and _split_jump_coat and cycle > stance and landing_age < .25 and impact > 0. and run > 0.:
		# Widen the first recovering shin while keeping the supporting foot fixed.
		var swing := smoothstep(.03, .10, landing_age) * (1. - smoothstep(.17, .25, landing_age))
		swing *= smoothstep(stance, stance + .16, cycle) * (1. - smoothstep(.83, .99, cycle))
		target.x -= limb.side * .044 * leg_scale * swing * run * impact
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(limb.thigh))
	var flight_thigh := Quaternion.IDENTITY
	var flight_shin := Quaternion.IDENTITY
	var flight_ankle := Quaternion.IDENTITY
	if airborne > 0.:
		var front := 0.5 + 0.5 * limb.side * lead_side
		# Tuck the leading knee and let the rear heel float higher.
		var back := 1. - front
		var float_time := smoothstep(.19, .51, air_time)
		var fold := apex * (1. - descent)
		var knee_lead := .878 + .022 * run - .08 * float_time
		var knee_trail := .22 - .15 * run + .08 * float_time
		var air_thigh := lerpf(.10 + .24 * front, lerpf(knee_lead, knee_trail, back), apex)
		var air_knee := lerpf(.45 + .16 * back, 1.19 + .28 * back + .06 * float_time, apex)
		air_thigh = lerpf(air_thigh, .20 + .20 * front, descent)
		air_knee = lerpf(air_knee, .26 + .23 * back, descent)
		var pitch := -lerpf(.29 + .17 * back, .03, descent) - (.19 * back - .05 * front) * fold
		flight_thigh = Quaternion(Vector3.FORWARD, limb.side * .048 * fold) * Quaternion(Vector3.RIGHT, air_thigh)
		flight_shin = Quaternion(Vector3.RIGHT, -air_knee)
		flight_ankle = Quaternion(Vector3.RIGHT, air_knee - air_thigh + pitch)
		if grounded:
			# The pelvis is already absorbing impact. Blend the descending
			# ankle into the next stride before the sole and knee solve.
			var hip := rig.get_bone_rest(limb.thigh).origin
			var ankle := hip + flight_thigh * (limb.upper + flight_shin * limb.lower)
			target = target.lerp(parent * ankle, airborne)
			target.y = maxf(target.y, limb.rest_ankle.y)
			foot_pitch = lerpf(foot_pitch, pitch, airborne)
	var toe_off := clampf(-foot_pitch / 0.92, 0.0, 1.0)
	var toe_clearance := -limb.toe_length * sin(foot_pitch) - limb.rest_ankle.y * (1.0 - cos(foot_pitch))
	target.y = maxf(target.y, limb.rest_ankle.y + toe_clearance)
	if (_cast_pivot != 0. or _cast_stance < 1.) and not _cast_facing.is_zero_approx():
		# Step into a sharp retarget, then bring the other foot around. The
		# forward shoe pivots on its heel, the rear shoe on the ball of the foot.
		var step := _cast_step(limb.side)
		# After drawing, each shoe takes its own step from the unarmed
		# stance. The global ready blend must not drag the supporting shoe.
		var plant := (1. - weight) * (1. - airborne)
		var spread := lerpf(_cast_stance, 1., step.z)
		var stagger := Vector3(-.058, 0., -.108) * limb.side
		target += stagger * (spread * plant * leg_scale - brace)
		var pivot := Vector3.FORWARD * limb.toe_length if limb.side < 0. else Vector3.ZERO
		var yaw := -.35 * minf(0., step.x) if limb.side < 0. else 0.
		var point := (target + pivot).rotated(Vector3.UP, step.x) - pivot.rotated(Vector3.UP, yaw)
		# When starting with parallel shoes the loaded heel may cross the
		# centreline briefly. Carry the lifted shoe around it, not through it.
		if limb.side < 0.:
			point.x = maxf(point.x, .004 * leg_scale)
		# Bring the heel underneath the hip as it passes the other leg.
		if limb.side > 0. and _cast_pivot > 0.:
			var tuck := minf(1., step.y / (.065 * leg_scale))
			point.x *= 1. - .46 * tuck * tuck
			point.z *= 1. - .46 * tuck * tuck
		elif limb.side < 0.:
			var clearance := maxf(1. - _cast_stance, smoothstep(1.7, 2.6, -_cast_pivot))
			point.x += step.y * .44 * clearance * smoothstep(.012, .038, step.y)
		point.y += step.y
		target = target.lerp(point, plant)
		toe_yaw += yaw * plant
	var slope := ground_normal
	if is_instance_valid(contact_body) and grounded:
		target.y += _sole_rise(limb,target,toe_yaw,foot_pitch,delta)
		slope = limb.support_normal
	else:
		target.y -= (slope.x*target.x+slope.z*target.z)/maxf(.5,slope.y)
	var span := parent.affine_inverse() * target - rig.get_bone_rest(limb.thigh).origin
	var reach := clampf(span.length(), 0.08, (limb.upper_length + limb.lower_length) * 0.998)
	if slope.y < .90 and grounded and is_instance_valid(contact_body) and span.length_squared() > reach * reach + .000001:
		# If the downhill foot is out of reach, bring it closer along the
		# supporting plane. Shortening the hip-to-ankle line lifts the sole.
		var normal := (parent.basis.inverse() * slope).normalized()
		var depth := clampf(span.dot(normal), -reach, reach)
		span = normal * depth + span.slide(normal).normalized() * sqrt(maxf(0., reach * reach - depth * depth))
		if limb.planted and not planted_before:
			# Pin the reachable ankle, excluding the later roll over the toe.
			var contact := parent * (span + rig.get_bone_rest(limb.thigh).origin)
			contact.z -= toe_roll * run * weight * (1. - _step_blend)
			limb.contact_world = rig.to_global(contact)
	var axis := span.normalized()
	var knee_plane := Vector3.FORWARD.rotated(Vector3.UP, toe_yaw).slide(axis).normalized()
	var along := (limb.upper_length ** 2 - limb.lower_length ** 2 + reach ** 2) / (2.0 * reach)
	var upper := axis * along + knee_plane * sqrt(maxf(0.0, limb.upper_length ** 2 - along ** 2))
	var thigh_q := Quaternion(limb.upper.normalized(), upper.normalized())
	var lower := (axis * reach - upper).normalized()
	var shin_q := Quaternion(limb.lower.normalized(), thigh_q.inverse() * lower)
	var sole := Quaternion(Vector3.UP, slope) * Quaternion(Vector3.UP, toe_yaw) * Quaternion(Vector3.RIGHT, foot_pitch)
	var ankle_q := (parent.basis.get_rotation_quaternion() * thigh_q * shin_q).inverse() * sole
	if not grounded and airborne > 0.:
		thigh_q = thigh_q.slerp(flight_thigh, airborne)
		shin_q = shin_q.slerp(flight_shin, airborne)
		ankle_q = ankle_q.slerp(flight_ankle, airborne)
	rig.set_bone_pose_rotation(limb.thigh, thigh_q)
	rig.set_bone_pose_rotation(limb.shin, shin_q)
	rig.set_bone_pose_rotation(limb.foot, ankle_q)
	rig.set_bone_pose_rotation(limb.toe, Quaternion(Vector3.RIGHT, weight * toe_off * 0.27 * (1.0 - airborne)))

func carry_firearm(model: Node3D, view_forward: Vector3, sprint: bool) -> void:
	if not _holds_right_weapon() or not is_instance_valid(model) or model.get_parent() != _right_weapon:
		return
	var left := limbs[0]
	var right := limbs[1]
	var left_shoulder := rig.get_bone_global_pose(left.arm).origin
	var right_shoulder := rig.get_bone_global_pose(right.arm).origin
	# Use the body's facing for yaw. Only elevation follows the orbit camera.
	var elevation := clampf(view_forward.normalized().y - (0.29 if sprint else 0.06), -0.46, 0.18)
	var weapon_orientation := Basis.looking_at(Vector3(0.0, elevation, -1.0))
	var weapon_basis := weapon_orientation.scaled_local(Vector3.ONE / rig.global_basis.y.length())
	var trigger_marker := model.get_node_or_null("TriggerGrip") as Marker3D
	var trigger := trigger_marker.position if trigger_marker else Vector3.ZERO
	var support: Vector3 = model.get("support")
	var compact := support.z > -0.12
	var trigger_hand := weapon_orientation * _firearm_hand_basis(Vector3(-0.31, 0.02, -1.0), Vector3.RIGHT)
	var support_hand := weapon_orientation * _firearm_hand_basis(Vector3(-0.72, -0.30, 0.62), Vector3(0.16, -0.97, -0.16))
	var trigger_contact := RIGHT_WEAPON_GRIP.origin
	var support_contact := Vector3(-0.059, -0.019, 0.0)
	var grip_center := left_shoulder.lerp(right_shoulder, 0.82)
	grip_center += Vector3(0.0, -0.18 if sprint else -0.13, -0.27 if compact else -0.17)
	var firearm_pose := Transform3D(weapon_basis, grip_center - weapon_basis * trigger)
	# Let the gun move closer to the body when a short arm has to reach a long foregrip.
	var support_span := firearm_pose * support - support_hand * support_contact - left_shoulder
	var support_reach := (left.arm_length + left.forearm_length) * 0.95
	firearm_pose.origin += support_span.limit_length(support_reach) - support_span
	pose_grip_arm(right, right_shoulder, firearm_pose * trigger - trigger_hand * trigger_contact, trigger_hand)
	var hand_pose := rig.get_bone_global_pose(right.hand)
	firearm_pose.origin = hand_pose * trigger_contact - weapon_basis * trigger
	pose_grip_arm(left, left_shoulder, firearm_pose * support - support_hand * support_contact, support_hand)
	# Bring the attachment up to date before placing its weapon, including on equip.
	_right_weapon.transform = hand_pose
	model.transform = hand_pose.affine_inverse() * firearm_pose
	left.grip = 0.85
	_pose_relaxed_fingers(left)
	_pose_weapon_fingers(right)

func _firearm_hand_basis(x_axis: Vector3, back_of_hand: Vector3) -> Basis:
	var x := x_axis.normalized()
	var y := back_of_hand.slide(x).normalized()
	return Basis(x, y, x.cross(y))

func pose_grip_arm(limb: Limb, shoulder: Vector3, wrist: Vector3, hand_basis: Basis) -> void:
	var span := wrist - shoulder
	var axis := span.normalized()
	var reach := clampf(span.length(), absf(limb.arm_length - limb.forearm_length) + 0.005,
		limb.arm_length + limb.forearm_length - 0.005)
	var pole := Vector3(-limb.side * 0.65, -1.0, 0.12).slide(axis).normalized()
	var along := (limb.arm_length ** 2 + reach ** 2 - limb.forearm_length ** 2) / (2.0 * reach)
	var upper := axis * along + pole * sqrt(maxf(0.0, limb.arm_length ** 2 - along ** 2))
	var lower := axis * reach - upper
	var hand_rotation := hand_basis.get_rotation_quaternion()
	# Share palm orientation with the forearm to avoid twisting skin at the wrist.
	var forearm_rotation := Quaternion(hand_rotation * limb.forearm_rest, lower.normalized()) * hand_rotation
	var upper_rotation := Quaternion(forearm_rotation * limb.arm_rest, upper.normalized()) * forearm_rotation
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(limb.arm)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(limb.arm, parent.inverse() * upper_rotation)
	rig.set_bone_pose_rotation(limb.elbow, upper_rotation.inverse() * forearm_rotation)
	rig.set_bone_pose_rotation(limb.hand, forearm_rotation.inverse() * hand_rotation)

func pose_rider(stride: float, mount: Transform3D) -> void:
	# Aim the boots at the stirrups and the wrists at the reins after idle pose evaluation.
	rig.set_bone_pose_position(pelvis, rest_hips + Vector3(0,-.042,0))
	rig.set_bone_pose_rotation(spine, Quaternion(Vector3.RIGHT,-.05-.12*stride))
	for limb in limbs:
		var foot := rig.to_local(mount * Vector3(limb.side*.435,1.025,.041))
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(limb.thigh))
		var span := parent.affine_inverse() * foot - rig.get_bone_rest(limb.thigh).origin
		var reach := clampf(span.length(),.08,(limb.upper_length+limb.lower_length)*.998)
		var axis := span.normalized()
		var knee_plane := Vector3(-limb.side*.34,0,-1).slide(axis).normalized()
		var along := (limb.upper_length**2-limb.lower_length**2+reach**2)/(2.0*reach)
		var upper := axis*along+knee_plane*sqrt(maxf(0.0,limb.upper_length**2-along**2))
		var thigh := Quaternion(limb.upper.normalized(),upper.normalized())
		var shin := Quaternion(limb.lower.normalized(),thigh.inverse()*(axis*reach-upper).normalized())
		rig.set_bone_pose_rotation(limb.thigh,thigh)
		rig.set_bone_pose_rotation(limb.shin,shin)
		rig.set_bone_pose_rotation(limb.foot,(parent.basis.get_rotation_quaternion()*thigh*shin).inverse())
		var rein := rig.to_local(mount * Vector3(limb.side*.270,2.018,.243))
		var wrist := (rein-rig.get_bone_global_pose(limb.arm).origin)/(limb.arm_length+limb.forearm_length)
		_pose_combat_arm(limb,wrist,Basis.IDENTITY,1.0)


func _pose_arm(limb: Limb, cycle: float, weight: float, run: float, crouch: float, landing: float) -> void:
	var swing := -cos(cycle * TAU - 0.22) * weight * lerpf(0.27, 0.73, run)
	var ground_arm := swing + 0.045 * (1.0 - weight) - 0.62 * crouch + 0.32 * landing
	var angle := ground_arm
	var open := 1.49 - landing * .09
	var bend := 0.32 + weight * (0.12 + 0.10 * sin(cycle * TAU)) + run * 0.55
	if airborne > 0.:
		# The hand opposite the raised knee leads, relaxing towards the next plant.
		var forward := .5 - .5 * limb.side * lead_side
		var drive := lerpf(.82, 1., run)
		var float_time := smoothstep(.19, .51, air_time)
		var swing_peak := lerpf(-.88 + .09 * float_time, .74 - .12 * float_time, forward) * drive
		var swing_air := lerpf(-.48, .36, forward) * drive
		var air_arm := lerpf(lerpf(swing_air, swing_peak, apex), -.14 + .22 * forward, descent)
		open -= airborne * (.17 + .12 * descent + .07 * (1. - forward))
		angle = lerpf(angle, air_arm, airborne)
		var elbow_lift := lerpf(.41 + .12 * run, 1.27 + .16 * run, forward)
		var bend_air := lerpf(.41 + .19 * forward, elbow_lift, apex)
		bend = lerpf(bend, lerpf(bend_air, .34 + .17 * forward, descent), airborne)
	var drop := Quaternion(Vector3.FORWARD, -limb.side * open)
	rig.set_bone_pose_rotation(limb.arm, Quaternion(Vector3.RIGHT, angle) * drop)
	rig.set_bone_pose_rotation(limb.elbow, Quaternion(Vector3.UP, -limb.side * bend))
	if ground_blend > 0.001:
		var shoulder_space := rig.get_bone_global_pose(rig.get_bone_parent(limb.arm)).basis.inverse()
		var upper := (shoulder_space * _gait_sample(limb.gait_track + 2)).normalized()
		var lower := (shoulder_space * _gait_sample(limb.gait_track + 3)).normalized()
		# Preserve the captured forward swing while bringing the elbow closer to the ribs.
		upper.x *= lerpf(0.54, 0.57, run)
		lower.x *= lerpf(0.90, 0.58, run)
		lower = lower.normalized()
		upper = upper.normalized()
		var neutral := Quaternion(Vector3.FORWARD, -limb.side * PI * 0.5)
		var arm_pose := Quaternion((neutral * limb.arm_rest).normalized(), upper) * neutral
		rig.set_bone_pose_rotation(limb.arm, rig.get_bone_pose_rotation(limb.arm).slerp(arm_pose, ground_blend))
		var elbow_pose := Quaternion(limb.forearm_rest, arm_pose.inverse() * lower)
		rig.set_bone_pose_rotation(limb.elbow, rig.get_bone_pose_rotation(limb.elbow).slerp(elbow_pose, ground_blend))
	# Turn the palm gently toward the thigh by rolling the forearm around its own long axis.
	var lower_basis := rig.get_bone_global_pose(limb.elbow).basis
	var axis := (lower_basis * limb.forearm_rest).normalized()
	var palm := (lower_basis * Vector3.DOWN).slide(axis)
	var inward := (rig.get_bone_global_pose(pelvis).basis.x * limb.side).slide(axis)
	if palm.length_squared() > 0.02 and inward.length_squared() > 0.02:
		var twist := clampf(palm.signed_angle_to(inward, axis), -0.65, 0.65) * 0.72
		var roll := Quaternion(limb.forearm_rest, twist)
		rig.set_bone_pose_rotation(limb.elbow, rig.get_bone_pose_rotation(limb.elbow) * roll)

func _pose_hand(limb: Limb, cycle: float, weight: float, run: float, landing: float, delta: float) -> void:
	var swing := sin(TAU * cycle - 0.62) * weight * (1.0 - airborne)
	var air_grip := .20 + (.28 + .18 * run - .13 * limb.side * lead_side) * apex
	var effort := lerpf(0.20 * weight + 0.58 * run + 0.17 * swing, air_grip, airborne) + 0.16 * landing
	limb.grip = lerpf(limb.grip, effort, 1.0 - exp(-11.0 * delta))
	var wrist := Vector3(-0.065, -0.035 + swing * 0.075, 0.065 + swing * 0.05)
	rig.set_bone_pose_rotation(limb.hand, Quaternion.from_euler(wrist * limb.side))
	if limb.side > 0.0 or not _holds_right_weapon() or (not _carry_profile.is_empty() and not _right_weapon.visible):
		_pose_relaxed_fingers(limb)

func set_right_weapon(holder: BoneAttachment3D, local_axis := Vector3.UP, carry_wrist := Vector3.ZERO,
		carry_direction := Vector3.ZERO, carry_profile := "") -> void:
	if holder and not READY.has(carry_profile):
		_carry_change = null
	if _carry_profile != carry_profile and not _carry_profile.is_empty():
		if _ready_blend > 0. and (not holder or READY.has(carry_profile)):
			var interrupted := combat.weight > 0. or (_carry_change and _carry_change.rotations.has(chest))
			_carry_change = CarryChange.new()
			_carry_change.shift = _stance_shift
			# At rest only the holding arm changes. Leave the free hand's
			# contact with the outfit and its running swing uninterrupted.
			var bones := [limbs[1].arm, limbs[1].elbow, limbs[1].hand]
			if interrupted:
				bones.append_array([spine, chest, head, limbs[0].arm, limbs[0].elbow, limbs[0].hand])
			for bone: int in bones:
				_carry_change.rotations[bone] = rig.get_bone_pose_rotation(bone)
		_ready_blend = 1.0 if holder and _carry_change else 0.0
		if RECOVERY.has(combat.kind):
			combat.clear()
	_right_weapon = holder
	_tool_axis = RIGHT_WEAPON_GRIP.basis * local_axis
	_carry_wrist = carry_wrist
	_carry_direction = carry_direction
	_carry_profile = carry_profile if holder and READY.has(carry_profile) else ""
	if limbs.is_empty():
		return
	var hand := limbs[1]
	if _holds_right_weapon():
		_pose_weapon_fingers(hand)
	else:
		_pose_relaxed_fingers(hand)

func _holds_right_weapon() -> bool:
	return is_instance_valid(_right_weapon) and not _right_weapon.is_queued_for_deletion()

func _pose_weapon_fingers(limb: Limb) -> void:
	for digit in WEAPON_FINGER_CURL.size():
		var curl: Vector3 = WEAPON_FINGER_CURL[digit]
		var joint := digit * 3
		rig.set_bone_pose_rotation(limb.finger_joints[joint], Quaternion(Vector3.BACK, -curl.x))
		rig.set_bone_pose_rotation(limb.finger_joints[joint + 1], Quaternion(Vector3.BACK, -curl.y))
		rig.set_bone_pose_rotation(limb.finger_joints[joint + 2], Quaternion(Vector3.BACK, -curl.z))
	# The thumb braces the hilt on the palm side of the index finger.
	rig.set_bone_pose_rotation(limb.thumb_joints[0], Quaternion.from_euler(Vector3(-0.21, -0.62, -0.27)))
	rig.set_bone_pose_rotation(limb.thumb_joints[1], Quaternion.from_euler(Vector3(-0.09, -0.11, -0.24)))
	rig.set_bone_pose_rotation(limb.thumb_joints[2], Quaternion(Vector3.BACK, -0.26))

func _pose_relaxed_fingers(limb: Limb) -> void:
	for digit in FINGER_NAMES.size():
		var flex: float = BASE_FLEX[digit] + limb.grip * 0.29
		var base := Quaternion(Vector3.UP, limb.side * PALM_SPREAD[digit])
		var first := digit * 3
		rig.set_bone_pose_rotation(limb.finger_joints[first], base * Quaternion(Vector3.BACK, limb.side * flex))
		rig.set_bone_pose_rotation(limb.finger_joints[first + 1], Quaternion(Vector3.BACK, limb.side * (flex * 1.38 + 0.06)))
		rig.set_bone_pose_rotation(limb.finger_joints[first + 2], Quaternion(Vector3.BACK, limb.side * flex * 0.75))
	# Opposition comes mostly from the thumb base; the tip stays soft alongside the index.
	var thumb_base := Vector3(-0.19, limb.side * (0.65 + 0.08 * limb.grip), limb.side * 0.20)
	rig.set_bone_pose_rotation(limb.thumb_joints[0], Quaternion.from_euler(thumb_base))
	rig.set_bone_pose_rotation(limb.thumb_joints[1], Quaternion.from_euler(Vector3(-0.07, limb.side * 0.10, limb.side * (0.16 + 0.16 * limb.grip))))
	rig.set_bone_pose_rotation(limb.thumb_joints[2], Quaternion(Vector3.BACK, limb.side * (0.19 + 0.13 * limb.grip)))

func _ready_visible() -> bool:
	return not _carry_profile.is_empty() and _holds_right_weapon() and _right_weapon.visible

func play_combat_pose(kind: String, remaining: float, heading: float) -> void:
	if kind in ["rising_slash","finishing_slash"] and (_carry_profile != "sword" or not _ready_visible()):
		return
	combat.play(kind, remaining, heading, RECOVERY.get(kind, 0.0) if _ready_visible() else 0.0)
	_cast_facing = Vector3.ZERO
	_cast_pivot = 0.
	_cast_stance = 1.
	if RECOVERY.has(kind) and _ready_visible() and not _dodge and gait < .08:
		_cast_facing = -rig.global_basis.z.normalized()
		_cast_stance = smoothstep(0., 1., _stance_blend)

func raise_stars() -> void:
	if _carry_profile == "staff" and _ready_visible():
		combat.raise_stars()

func aim_ranged(direction: Vector3) -> void:
	# Facing comes from the actor and the authored yaw. Keep the vertical
	# component of the release-to-target vector, even for a point on a slope.
	if not direction.is_finite() or direction.is_zero_approx() or not _ready_visible():
		return
	if combat.kind in ["bow_release", "cast"]:
		combat.pitch = clampf(atan2(direction.y, Vector2(direction.x, direction.z).length()), -.40, .40)

func _pose_ready(blend: float, facing: Basis) -> void:
	var pose: Array = READY[_carry_profile]
	var wrist: Vector3 = pose[0]
	var tool: Vector3 = pose[1]
	var step := sin(phase * TAU) * ground_blend
	var breath := sin(elapsed * 1.65) * (1.0 - ground_blend)
	var relaxed := _carry_profile != "sword"
	var sway := .60 if relaxed else 1.0
	wrist += Vector3(.07 * run_blend, .015 * breath + .052 * step * sway, -.078 * step * sway)
	tool += Vector3(.14 * turn, .048 * step * sway, -.018 * breath)
	if blend > 0.0:
		wrist = wrist.lerp(facing * combat.sample("right"), blend)
		tool = tool.slerp(facing * combat.sample("tool"), blend)
	var pole := Vector3(.25, -.83, .36) if relaxed else Vector3.ZERO
	if blend > 0. and combat.kind == "cast":
		# Let the elbow follow the rising grip so the wrist can stay aligned.
		var lift := combat.star_lift() * blend * lerpf(.46, 1., smoothstep(-.72, .14, wrist.y))
		pole = pole.lerp(Vector3(.73, .12, .24), lift)
	_pose_combat_arm(limbs[1], wrist, Basis.IDENTITY, maxf(smoothstep(0., 1., _ready_blend), blend), tool, pole)

func _pose_combat(ready: bool) -> void:
	var blend := combat.weight * (1.0 - airborne * 0.24)
	var torso := combat.sample("torso")
	torso.y += combat.heading * 0.82
	rig.set_bone_pose_rotation(spine, rig.get_bone_pose_rotation(spine) * Quaternion.from_euler(torso * blend * 0.30))
	rig.set_bone_pose_rotation(chest, rig.get_bone_pose_rotation(chest) * Quaternion.from_euler(torso * blend * 0.70))
	if ready:
		# Let the shoulders turn through the strike without taking the eyes off the target.
		var stabilize := Vector3(-torso.x * .62, -torso.y * .72 + combat.heading * .78, -torso.z * .6)
		rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head) * Quaternion.from_euler(stabilize * blend))
	var facing := Basis(Vector3.UP, combat.heading * 0.82)
	var pole := Vector3(-.43, -.74, .30) if ready and _carry_profile != "sword" else Vector3.ZERO
	var free_wrist := combat.sample("left")
	if ready and combat.kind == "bow_release":
		# The free elbow opens to the side, leaving space for a folded sleeve.
		pole = Vector3(-.64, -.55, .20)
		free_wrist.z -= .05 * run_blend
	_pose_combat_arm(limbs[0], free_wrist, facing, blend, Vector3.ZERO, pole)
	if ready:
		_pose_ready(blend, facing)
		if combat.kind == "cast":
			var stars := combat.star_lift()
			var aim := facing * Vector3.FORWARD.lerp(Vector3(-.52,.34,-.78), stars)
			_pose_cast_hand(limbs[0], blend, aim, lerpf(-free_wrist.z, free_wrist.length(), stars))
		if combat.kind in ["bow_release", "cast"]:
			_aim_upper_body(facing, blend)
	else:
		_pose_combat_arm(limbs[1], combat.sample("right"), facing, blend, facing * combat.sample("tool"))

func _aim_upper_body(facing: Basis, blend: float) -> void:
	# Rotate the solved upper body as one unit so the nock, fingers and
	# calibrated bow grip stay together. Legs keep following the live gait.
	var pitch := combat.elevation()
	if not is_zero_approx(pitch):
		for bone: int in [spine, chest]:
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis
			var axis := parent.inverse() * facing.x
			var tilt := Quaternion(axis.normalized(), pitch * blend * (.32 if bone == spine else .68))
			rig.set_bone_pose_rotation(bone, tilt * rig.get_bone_pose_rotation(bone))
	# Keep some natural head movement while countering the sway of a turn.
	var neck := rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
	var gaze := (neck.inverse() * facing * Basis(Vector3.RIGHT, pitch)).get_rotation_quaternion()
	rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head).slerp(gaze, .78 * blend))

func _fit_bow_draw() -> void:
	# Meet the resting string after the sleeves have cleared the body.
	# As the fingers pull away, the string follows the authored release.
	var t := combat.progress()
	var attach := smoothstep(.155, .245, t) * (1. - smoothstep(.245, .47, t))
	if attach <= 0.:
		return
	var grip := rig.get_bone_global_pose(limbs[1].hand) * RIGHT_WEAPON_GRIP
	var up := grip.basis.y
	var back := Vector3.BACK.rotated(Vector3.UP, combat.heading * .82).slide(up).normalized()
	var rest := grip.origin + (up * .087 + back * .133) * leg_scale
	var finger := rig.get_bone_global_pose(limbs[0].finger_joints[1]).origin
	_shift_wrist(limbs[0], (rest - finger) * attach)

func _pose_cast_hand(limb: Limb, blend: float, aim: Vector3, reach: float) -> void:
	# Follow the blended reach rather than restarting the hand on a recast.
	var open := smoothstep(.52, .88, reach)
	# The index leads the gesture. Leave a softer curl in the outer fingers.
	for digit in FINGER_NAMES.size():
		var extend := smoothstep(.52 + .064 * digit, .83 + .02 * digit, reach)
		var flex := lerpf(.30 + .04 * digit, .024 + .05 * digit, extend)
		# The rest fingers fan out. Ease their inward rotation on release.
		var spread := Quaternion(Vector3.UP, PALM_SPREAD[digit] * lerpf(1.32, .82, extend))
		var curl := Vector3(flex, flex * 1.26, flex * .76)
		for joint in 3:
			var finger := limb.finger_joints[digit * 3 + joint]
			var angle := Quaternion(Vector3.BACK, curl[joint])
			if joint == 0: angle = spread * angle
			rig.set_bone_pose_rotation(finger, rig.get_bone_pose_rotation(finger).slerp(angle, blend))
	var thumb := limb.thumb_joints[0]
	var fan := Quaternion.from_euler(Vector3(-.19, .39, .12))
	rig.set_bone_pose_rotation(thumb, rig.get_bone_pose_rotation(thumb).slerp(fan, open * blend))
	# Aim the actual index in forearm space before applying the body pitch.
	var pose := Quaternion(Vector3.BACK, -.10)
	if open > 0.:
		var knuckle := rig.get_bone_pose(limb.finger_joints[0])
		var middle := knuckle * rig.get_bone_pose(limb.finger_joints[1])
		var tip := middle * rig.get_bone_pose(limb.finger_joints[2]).origin
		var local := rig.get_bone_global_pose(limb.elbow).basis.inverse() * aim
		var guide := Quaternion((tip - knuckle.origin).normalized(), local.normalized())
		var limit := minf(1., .49 / maxf(guide.get_angle(), .001))
		pose = pose.slerp(Quaternion.IDENTITY.slerp(guide, limit), open)
	var wrist := rig.get_bone_pose_rotation(limb.hand)
	rig.set_bone_pose_rotation(limb.hand, wrist.slerp(pose, blend))

func _pose_combat_arm(limb: Limb, wrist: Vector3, facing: Basis, blend: float, tool := Vector3.ZERO, pole := Vector3.ZERO) -> void:
	# Solve a shoulder-to-wrist triangle with the elbow out from the ribs.
	var axis := facing * wrist.normalized()
	var reach := clampf(wrist.length(), 0.20, 0.984) * (limb.arm_length + limb.forearm_length)
	if pole.is_zero_approx(): pole = Vector3(-limb.side * 0.72, -0.58, 0.17)
	var bend := (facing * pole).slide(axis)
	if bend.length_squared() < 0.02:
		bend = (facing * Vector3.BACK).slide(axis)
	var along := (limb.arm_length * limb.arm_length + reach * reach - limb.forearm_length * limb.forearm_length) / (2.0 * reach)
	var away := sqrt(maxf(0.0, limb.arm_length * limb.arm_length - along * along))
	var upper := axis * along + bend.normalized() * away
	var lower := axis * reach - upper
	var shoulder := rig.get_bone_global_pose(limb.arm).basis.get_rotation_quaternion()
	var elbow := rig.get_bone_global_pose(limb.elbow).basis.get_rotation_quaternion()
	var shoulder_shift := Quaternion(shoulder * limb.arm_rest, upper.normalized())
	var aimed_shoulder := shoulder_shift * shoulder
	var linked_elbow := shoulder_shift * elbow
	var forearm_axis := lower.normalized()
	var aimed_elbow := Quaternion(linked_elbow * limb.forearm_rest, forearm_axis) * linked_elbow
	var pointing_tool := not tool.is_zero_approx()
	var hand := rig.get_bone_pose_rotation(limb.hand)
	var aimed_hand := aimed_elbow * hand
	var holding_weapon := pointing_tool and _holds_right_weapon()
	if pointing_tool:
		var grip_axis := _tool_axis if holding_weapon else UNARMED_TOOL_AXIS
		var aim_tool := Quaternion((aimed_hand * grip_axis).normalized(), tool.normalized())
		aimed_hand = aim_tool * aimed_hand
		if holding_weapon:
			# Share axial twist with the forearm while keeping the same wrist target.
			var twist := Vector3(aim_tool.x, aim_tool.y, aim_tool.z).dot(forearm_axis)
			var roll := clampf(2.0 * atan2(twist, aim_tool.w), -WEAPON_FOREARM_ROLL, WEAPON_FOREARM_ROLL)
			aimed_elbow = Quaternion(forearm_axis, roll) * aimed_elbow
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(limb.arm)).basis.get_rotation_quaternion()
	var arm_local := parent.inverse() * aimed_shoulder
	var elbow_local := aimed_shoulder.inverse() * aimed_elbow
	rig.set_bone_pose_rotation(limb.arm, rig.get_bone_pose_rotation(limb.arm).slerp(arm_local, blend))
	rig.set_bone_pose_rotation(limb.elbow, rig.get_bone_pose_rotation(limb.elbow).slerp(elbow_local, blend))
	if pointing_tool:
		var wrist_pose := aimed_elbow.inverse() * aimed_hand
		var wrist_weight := blend * 0.94
		if holding_weapon:
			wrist_weight = minf(wrist_weight, WEAPON_WRIST_TURN / maxf(0.001, hand.angle_to(wrist_pose)))
		rig.set_bone_pose_rotation(limb.hand, hand.slerp(wrist_pose, wrist_weight))

func _pose_skirt(panel: SkirtPanel, delta: float, run: float) -> void:
	var hips := rig.get_bone_global_pose(pelvis)
	var parent := rig.get_bone_global_pose(panel.parent)
	var parent_in_hips := hips.affine_inverse() * parent
	# Most skirt roots inherit a thigh. Anchor the waistband and solve the drape in pelvis space.
	var anchor := parent_in_hips.affine_inverse() * panel.waist_offset
	var thigh_pitch := rig.get_bone_pose_rotation(panel.thigh).get_euler().x
	var clearance := 0.0
	if panel.section == "Front":
		clearance = smoothstep(0.16, 0.84, thigh_pitch)
		var high_stride := 0.0
		if panel.hem >= 0 and run > 0.0:
			# The long hem shares weights between the two front panels. Let the
			# advancing knee carry the centre seam instead of folding it inward.
			var opposite := limbs[1 if panel.side > 0.0 else 0]
			var other_pitch := rig.get_bone_pose_rotation(opposite.thigh).get_euler().x
			high_stride = run * smoothstep(.65, 1.02, maxf(thigh_pitch, other_pitch))
			clearance = maxf(clearance, 1.10 * high_stride)
		anchor += parent_in_hips.basis.inverse() * Vector3.FORWARD * (0.033 * clearance + .046 * high_stride)
	elif panel.section == "Side":
		anchor += parent_in_hips.basis.inverse() * Vector3.LEFT * (panel.side * 0.014 * smoothstep(0.20, 0.85, absf(thigh_pitch)))
	var fitted := rig.get_bone_rest(panel.bone).origin.lerp(anchor, 0.84)
	if pleated_skirt and panel.section != "Front" and run > 0. and thigh_pitch < -.22:
		# A spring alone trails the leg on the backswing. Give only that
		# half of the pleats a little room without lifting the waistband.
		var stride := smoothstep(.22, .605, -thigh_pitch) * smoothstep(0., .48, run)
		var room := Vector3.BACK * .044 if panel.section == "Back" else Vector3.LEFT * (.008 * panel.side)
		fitted += parent_in_hips.basis.inverse() * (room * stride)
	rig.set_bone_pose_position(panel.bone, fitted)
	var sweep := -0.032 * minf(gait, 3.0) - 0.10 * run
	if panel.section == "Front":
		sweep = maxf(sweep, clampf(thigh_pitch * 0.52 - 0.04, -0.08, 0.49))
	elif panel.section == "Back":
		sweep += clampf(thigh_pitch * 0.35, -0.22, 0.04)
	var breeze := sin(elapsed * 2.7 + panel.side) * 0.013 + sin(elapsed * 1.39) * 0.012
	var target := Vector2(sweep + breeze, turn * -0.47 + breeze + panel.side * airborne * 0.035)
	# Exact critically damped spring for a constant target over one frame.
	var frequency := 12.5
	var error := panel.angle - target
	var impulse := panel.velocity + frequency * error
	var damping := exp(-frequency * delta)
	panel.angle = target + (error + impulse * delta) * damping
	panel.velocity = (panel.velocity - frequency * impulse * delta) * damping
	# The front panel yields directly to the advancing thigh, then falls back on its spring.
	var pitch := maxf(panel.angle.x, clearance * 0.46) if panel.section == "Front" else panel.angle.x
	var drape := Quaternion.from_euler(Vector3(pitch, 0, panel.angle.y))
	rig.set_bone_pose_rotation(panel.bone, parent_in_hips.basis.get_rotation_quaternion().inverse() * drape)
	if panel.hem >= 0:
		panel.hem_angle = panel.hem_angle.lerp(panel.angle, 1.0 - exp(-7.5 * delta))
		var trail := (panel.hem_angle - panel.angle) * 0.9
		rig.set_bone_pose_rotation(panel.hem, Quaternion.from_euler(Vector3(trail.x + breeze, 0, trail.y)))
	# Carry the front hem past the raised thigh until the landing compresses.
	if panel.section == "Back" or (airborne <= 0. and landing_age >= .245):
		return
	var cushion := smoothstep(.25, .65, impact) * (1. - smoothstep(.105, .245, landing_age))
	var drive := maxf(airborne, cushion) * smoothstep(.27, .83, thigh_pitch)
	if drive <= 0.: return
	var high := smoothstep(.88, 1.17, thigh_pitch)
	var shift := Vector3(-.021 * panel.side, 0., -.016 - .017 * high)
	var lift := .19 + .09 * high
	if panel.section == "Front":
		if _split_jump_coat:
			shift = Vector3.LEFT * (.091 * panel.side)
			lift = -.16
		elif panel.hem >= 0:
			shift = Vector3(-.004 * panel.side, 0., -.020 - .016 * high)
			lift = .20 + .10 * high
		else:
			shift = Vector3(-.004 * panel.side, .030 + .066 * high, -.061 - .032 * high)
			lift = .30 + .13 * high
	var pos := rig.get_bone_pose_position(panel.bone)
	var rot := rig.get_bone_pose_rotation(panel.bone)
	rig.set_bone_pose_position(panel.bone, pos + parent_in_hips.basis.inverse() * shift * drive)
	rig.set_bone_pose_rotation(panel.bone, rot * Quaternion(Vector3.RIGHT, drive * lift))
