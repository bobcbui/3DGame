extends RefCounted
## Retargeted ground locomotion, jump poses and garment response for both -Z facing rigs.
const WALK: Animation = preload("res://assets/characters/walk_cycle.tres")
const RUN: Animation = preload("res://assets/characters/run_cycle.tres")
const Outfit = preload("res://scripts/outfit_clearance.gd")
const Combat = preload("res://scripts/character_combat_motion.gd")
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
var panel_by_joint := {}
var rig: Skeleton3D
var _right_weapon: BoneAttachment3D
var _tool_axis := RIGHT_WEAPON_GRIP.basis.y
var _carry_wrist := Vector3.ZERO
var _carry_direction := Vector3.ZERO
var pelvis: int
var spine: int
var chest: int
var head: int
var rest_hips: Vector3
var limbs: Array[Limb] = []
var phase := 0.0
var swim_phase := 0.0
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
	_right_weapon = null
	combat.clear()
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

func advance(delta: float, speed: float, grounded: bool, vertical_speed: float, turn_rate: float, crouch := 0.0, floor_normal := Vector3.UP) -> void:
	elapsed += delta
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
	var run := smoothstep(2.0, 5.85, gait)
	run_blend = run
	ground_blend = weight * (1.0 - airborne)
	var scale_y := rig.global_basis.get_scale().y
	var stride := lerpf(1.39, 3.20, run) * leg_scale
	var stance := lerpf(0.60, 0.31, run)
	if grounded:
		phase = fposmod(phase + speed * delta / (stride * scale_y), 1.0)
	var landing := impact * smoothstep(0.0, 0.065, landing_age) * (1.0 - smoothstep(0.065, 0.26, landing_age))
	_stance_depth = move_toward(_stance_depth, .35 * leg_scale if low_stance else 0.0, 2.7 * delta)
	var offset := _gait_sample(GaitTrack.HIPS_OFFSET) * leg_scale * ground_blend
	offset.x *= lerpf(0.82, 1.0, run)
	offset.y += 0.006 * leg_scale * ground_blend * (1.0 - run)
	offset.y -= _stance_depth + 0.105 * anticipation + 0.135 * landing + idle_stance.y * 0.24
	if is_instance_valid(contact_body):
		if not grounded or _last_support_origin.distance_squared_to(contact_body.global_position) > 2.25:
			for limb in limbs:
				limb.support_offset = 0.0
				limb.support_normal = Vector3.UP
				limb.planted = false
		_last_support_origin = contact_body.global_position
		offset.y += minf(0.0,minf(limbs[0].support_offset,limbs[1].support_offset)) * .88
	rig.set_bone_pose_position(pelvis, rest_hips + offset)
	var hip_angles := _gait_sample(GaitTrack.HIPS_ANGLES) * ground_blend
	var shoulders := _gait_sample(GaitTrack.CHEST_ANGLES) * ground_blend
	var gaze := _gait_sample(GaitTrack.HEAD_ANGLES) * ground_blend
	var forward_lean := lean + _stance_depth*.65 + 0.16 * run * ground_blend + 0.22 * anticipation + 0.23 * landing + 0.10 * airborne * apex
	rig.set_bone_pose_rotation(pelvis, Quaternion.from_euler(hip_angles))
	rig.set_bone_pose_rotation(spine, Quaternion.from_euler(Vector3(-forward_lean, 0, turn * weight)))
	var breath := sin(elapsed * 1.65) * 0.012 * (1.0 - ground_blend)
	rig.set_bone_pose_rotation(chest, Quaternion.from_euler(shoulders - hip_angles + Vector3(breath, 0, 0)))
	var idle_gaze := sin(elapsed * 0.55) * 0.022 * (1.0 - ground_blend)
	rig.set_bone_pose_rotation(head, Quaternion.from_euler(gaze * 0.48 - shoulders + Vector3(0.60 * forward_lean, idle_gaze, -0.55 * turn * weight)))
	if airborne > 0. and not _holds_right_weapon():
		var lift := airborne * apex * (1. - descent)
		var pitch := (.058 + .055 * run) * lift
		var across := (.10 + .06 * run) * lift * lead_side
		rig.set_bone_pose_rotation(spine, rig.get_bone_pose_rotation(spine) * Quaternion(Vector3.RIGHT, -pitch))
		rig.set_bone_pose_rotation(chest, rig.get_bone_pose_rotation(chest) * Quaternion(Vector3.UP, across))
		rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head) * Quaternion.from_euler(Vector3(.60 * pitch, -.80 * across, 0.)))
	for limb in limbs:
		var cycle := fposmod(phase + (0.5 if limb.side < 0.0 else 0.0), 1.0)
		_pose_leg(limb, cycle, stride, stance, weight, run, grounded, idle_stance, delta)
		_pose_arm(limb, cycle, weight, run, anticipation, landing)
		_pose_hand(limb, cycle, weight, run, landing, delta)
	if not _carry_wrist.is_zero_approx() and _holds_right_weapon():
		var sway := Vector3(0.0, 0.045 * sin(phase * TAU) * weight, 0.0)
		_pose_combat_arm(limbs[1], _carry_wrist + sway, Basis.IDENTITY, 1.0 - run * 0.28, _carry_direction)
	var active := combat.advance(delta)
	if gesture != Gesture.REST or not _gesture_pose.is_empty():
		_pose_gesture(delta, active)
	if active:
		_pose_combat()
	for panel in skirt_panels:
		_pose_skirt(panel, delta, run)
	if not outfit.triangles.is_empty():
		var hips := rig.get_bone_global_pose(pelvis)
		var hip_inverse := hips.affine_inverse()
		outfit.update(rig, hip_inverse)
		_press_skirt(hip_inverse, delta)
		for limb in limbs:
			_clear_outfit(limb, hips, hip_inverse, delta)
			_clear_forearm(limb, hips, hip_inverse, delta)
		if not outfit.cuff_faces.is_empty():
			_pose_cuffs(hip_inverse, delta)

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

func _pose_gesture(delta: float, active: bool) -> void:
	# Trade tools have a grip but no carry pose of their own.
	var carrying := not _carry_wrist.is_zero_approx() and _holds_right_weapon()
	var occupied := active or carrying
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
		_gesture_progress = 1. if carrying else maxf(_gesture_progress, combat.weight)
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

func _press_skirt(hip_inverse: Transform3D, delta: float) -> void:
	# Measure both unconstrained hands against the same free-hanging skirt.
	# Cloth takes part of the pressure; the arm IK resolves the remaining overlap.
	for limb in limbs:
		var points := _hand_points(limb, hip_inverse)
		var outward := -limb.side
		var hit := outfit.contact_nearby(points, limb.probe_radii, outward, PackedFloat32Array(), limb.touch)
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
		outfit.update(rig, hip_inverse)

func _hand_points(limb: Limb, hip_inverse: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for bone in limb.hand_probes:
		points.append(hip_inverse * rig.get_bone_global_pose(bone).origin)
	return points

func _clear_outfit(limb: Limb, hips: Transform3D, hip_inverse: Transform3D, delta: float) -> void:
	var shoulder := rig.get_bone_global_pose(limb.arm)
	var elbow := rig.get_bone_global_pose(limb.elbow)
	var hand := rig.get_bone_global_pose(limb.hand)
	var outward := -limb.side
	var points := _hand_points(limb, hip_inverse)
	var faces := outfit.nearby(points, outward)
	var hit := outfit.contact(points, limb.probe_radii, outward, faces)
	var release := 1.0 - exp(-16.0 * delta)
	var rise := minf(0.075, hit.x * (0.18 + 0.68 * hit.y))
	limb.contact_lift = maxf(rise, lerpf(limb.contact_lift, rise, release))
	var lift := limb.contact_lift
	var needed := hit.x
	if lift > 0.0005:
		for i in points.size():
			points[i].y += lift
		needed = outfit.contact(points, limb.probe_radii, outward, faces).x
	# Move clear immediately. Ease back into the original swing after the skirt passes.
	limb.outward_shift = maxf(needed, lerpf(limb.outward_shift, needed, release))
	var offset := hips.basis * Vector3(outward * limb.outward_shift, lift, 0)
	# Preserve tiny lifts that released a much larger edge contact.
	var small := offset.length_squared() < .000001
	if small and hit.x <= .001: return
	var upper := elbow.origin - shoulder.origin
	var forearm := hand.origin - elbow.origin
	var target := hand.origin + offset - shoulder.origin
	var axis := target.normalized()
	var reach := clampf(target.length(), absf(upper.length() - forearm.length()) + 0.0001, upper.length() + forearm.length() - 0.0001)
	var old_axis := (hand.origin - shoulder.origin).normalized()
	var back := hips.basis.z.slide(old_axis).normalized()
	# Fade the elbow bias as a gesturing hand clears the garment. A fixed
	# pole offset would snap the elbow when the last millimetre releases.
	var bias := 0. if small else .025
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
	var wrist_blend := minf(0.70, 0.28 / maxf(wrist.angle_to(stabilized), 0.001))
	rig.set_bone_pose_rotation(limb.hand, wrist.slerp(stabilized, wrist_blend))
	# A relaxed wrist can turn a fingertip back toward the hem. Clear the remaining gap at the shoulder.
	_clear_fingertips(limb, hips, hip_inverse)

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
	if needed <= .008 or _shown_gesture != Gesture.REST:
		return
	if combat.weight > 0. or _holds_right_weapon():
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
	_last_support_origin = Vector3.INF
	advance(delta, 0.0, true, 0.0, 0.0)
	var effort := smoothstep(0.0, 2.8, speed)
	var float_weight := smoothstep(0.65, 1.37, depth)
	swim_phase = fposmod(swim_phase + delta * lerpf(3.1, 8.2, effort), TAU)
	var pitch := -lerpf(0.27, 1.06, effort) * float_weight
	var roll := 0.10 * sin(swim_phase) * effort * float_weight
	rig.set_bone_pose_rotation(pelvis, Quaternion.from_euler(Vector3(pitch, 0, roll)))
	rig.set_bone_pose_rotation(spine, Quaternion(Vector3.RIGHT, -pitch * 0.19))
	rig.set_bone_pose_rotation(chest, Quaternion(Vector3.RIGHT, -pitch * 0.14))
	rig.set_bone_pose_rotation(head, Quaternion(Vector3.RIGHT, -pitch * 0.55))
	for limb in limbs:
		var stroke := swim_phase + (PI if limb.side < 0.0 else 0.0)
		var thrust := 0.5 + 0.5 * cos(stroke)
		var reach := lerpf(-0.32, 0.94, thrust) * effort
		var upper := Vector3(-limb.side * lerpf(0.35, 0.64, 1.0 - thrust), reach, -0.43 + sin(stroke) * 0.32 * effort)
		var arm_rotation := Quaternion(limb.arm_rest, upper.normalized())
		rig.set_bone_pose_rotation(limb.arm, arm_rotation)
		rig.set_bone_pose_rotation(limb.elbow, Quaternion(Vector3.UP, -limb.side * lerpf(0.43, 0.91, 1.0 - thrust)))
		var kick := cos(stroke - 0.33) * lerpf(0.11, 0.29, effort) * float_weight
		rig.set_bone_pose_rotation(limb.thigh, Quaternion(Vector3.RIGHT, kick))
		rig.set_bone_pose_rotation(limb.shin, Quaternion(Vector3.RIGHT, -0.30 * float_weight - maxf(0.0, kick) * 0.74))
		rig.set_bone_pose_rotation(limb.foot, Quaternion(Vector3.RIGHT, 0.31 * float_weight))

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
		if delta > 0. and air_time > .14 and gait > 2. and fall_speed > 1.:
			phase = 0. if lead_side > 0. else .5
		impact = smoothstep(1.0, 8.0, fall_speed)
		landing_age = 0.0
	airborne = move_toward(airborne, 0.0 if grounded else 1.0, (14.0 if grounded else 8.3) * delta)
	landing_age += delta
	was_grounded = grounded

func _pose_leg(limb: Limb, cycle: float, stride: float, stance: float, weight: float, run: float, grounded: bool,
		idle_stance: Vector2, delta: float) -> void:
	var offset := _gait_sample(limb.gait_track) * leg_scale
	offset.z *= lerpf(0.84, 1.0, run)
	offset.y *= lerpf(0.84, 1.0, run)
	var foot_pitch := clampf(_gait_sample(limb.gait_track + 1).x, -1.12, 0.43) * weight
	var strike_z := -0.33 * leg_scale
	var pitch_down := minf(0.0, foot_pitch)
	var toe_roll := limb.rest_ankle.y * sin(pitch_down) - limb.toe_length * (1.0 - cos(pitch_down))
	# The runner travels farther per stride than the capture. Match travel during
	# support, rolling the ankle forward around the stationary ball of the foot.
	if run > 0.0:
		var relative_phase := cycle - 1.0 if cycle > 0.65 else cycle
		var align := smoothstep(-0.15, -0.01, relative_phase) * (1.0 - smoothstep(stance, stance + 0.16, relative_phase))
		var support_phase := minf(relative_phase, stance) + 0.035 * (1.0 - exp(-maxf(0.0, relative_phase - stance) / 0.035))
		offset.z = lerpf(offset.z, strike_z + stride * support_phase + toe_roll, run * align)
	var target := limb.rest_ankle + offset * weight
	target.x -= limb.side * idle_stance.x
	target.z -= (0.94 + 0.06 * limb.side) * idle_stance.y
	if grounded and cycle < stance and weight > 0.08:
		if not limb.planted:
			# Include the fraction of the step already taken since heel strike.
			# This puts both feet at the same strike distance at any physics rate.
			var anchor := target
			anchor.z = limb.rest_ankle.z + (cycle * stride + strike_z) * weight
			limb.contact_world = rig.to_global(anchor)
		limb.planted = true
		var locked := rig.to_local(limb.contact_world)
		locked.z += toe_roll * run * weight
		var pin := smoothstep(0.08, 0.70, weight) * (1.0 - smoothstep(stance * 0.63, stance, cycle))
		var correction := Vector2(locked.x - target.x, locked.z - target.z).limit_length(0.13 * leg_scale)
		target.x += correction.x * pin
		target.z += correction.y * pin
	else:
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
	var slope := ground_normal
	var rise := -(slope.x*target.x+slope.z*target.z)/maxf(.5,slope.y)
	if is_instance_valid(contact_body) and grounded:
		var origin := rig.to_global(target)
		var base := contact_body.global_position.y
		_foot_ray.from = Vector3(origin.x,base+.38*leg_scale,origin.z)
		_foot_ray.to = Vector3(origin.x,base-.46*leg_scale,origin.z)
		var hit := contact_body.get_world_3d().direct_space_state.intersect_ray(_foot_ray)
		if not hit.is_empty() and hit.normal.y > .45:
			rise = clampf((hit.position.y-base)/rig.global_basis.get_scale().y,-.28*leg_scale,.28*leg_scale)
			slope = (rig.global_basis.orthonormalized().inverse()*Vector3(hit.normal)).normalized()
		var blend := 1.0-exp(-24.0*delta)
		limb.support_offset = lerpf(limb.support_offset,rise,blend)
		limb.support_normal = limb.support_normal.lerp(slope,blend).normalized()
		slope = limb.support_normal
	target.y += rise
	var span := parent.affine_inverse() * target - rig.get_bone_rest(limb.thigh).origin
	var reach := clampf(span.length(), 0.08, (limb.upper_length + limb.lower_length) * 0.998)
	var axis := span.normalized()
	var knee_plane := Vector3.FORWARD.slide(axis).normalized()
	var along := (limb.upper_length ** 2 - limb.lower_length ** 2 + reach ** 2) / (2.0 * reach)
	var upper := axis * along + knee_plane * sqrt(maxf(0.0, limb.upper_length ** 2 - along ** 2))
	var thigh_q := Quaternion(limb.upper.normalized(), upper.normalized())
	var lower := (axis * reach - upper).normalized()
	var shin_q := Quaternion(limb.lower.normalized(), thigh_q.inverse() * lower)
	var sole := Quaternion(Vector3.UP, slope) * Quaternion(Vector3.RIGHT, foot_pitch)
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
	if limb.side > 0.0 or not _holds_right_weapon():
		_pose_relaxed_fingers(limb)

func set_right_weapon(holder: BoneAttachment3D, local_axis := Vector3.UP, carry_wrist := Vector3.ZERO,
		carry_direction := Vector3.ZERO) -> void:
	_right_weapon = holder
	_tool_axis = RIGHT_WEAPON_GRIP.basis * local_axis
	_carry_wrist = carry_wrist
	_carry_direction = carry_direction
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

func _pose_combat() -> void:
	var blend := combat.weight * (1.0 - airborne * 0.24)
	var torso := combat.sample("torso")
	torso.y += combat.heading * 0.82
	rig.set_bone_pose_rotation(spine, rig.get_bone_pose_rotation(spine) * Quaternion.from_euler(torso * blend * 0.30))
	rig.set_bone_pose_rotation(chest, rig.get_bone_pose_rotation(chest) * Quaternion.from_euler(torso * blend * 0.70))
	var facing := Basis(Vector3.UP, combat.heading * 0.82)
	_pose_combat_arm(limbs[0], combat.sample("left"), facing, blend)
	_pose_combat_arm(limbs[1], combat.sample("right"), facing, blend, facing * combat.sample("tool"))

func _pose_combat_arm(limb: Limb, wrist: Vector3, facing: Basis, blend: float, tool := Vector3.ZERO) -> void:
	# Solve a shoulder-to-wrist triangle with the elbow out from the ribs.
	var axis := facing * wrist.normalized()
	var reach := clampf(wrist.length(), 0.20, 0.984) * (limb.arm_length + limb.forearm_length)
	var bend := (facing * Vector3(-limb.side * 0.72, -0.58, 0.17)).slide(axis)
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
		anchor += parent_in_hips.basis.inverse() * Vector3.FORWARD * (0.033 * clearance)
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
