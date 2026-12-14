extends SceneTree
## Check an armed heavy from rest, after each cut and midway through recovery.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1.0 / 60.0
const CONTACT := .16

func _initialize() -> void:
	create_timer(30., true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for gender: String in ["female", "male"]:
		var actor := Avatar.spawn_in_world(stage, Avatar.Profile.defaults(gender), 0., 1, Hybrid.new())
		var grip := BoneAttachment3D.new()
		grip.bone_name = "J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "sword")
		for before: String in ["", "slash", "rising_slash", "finishing_slash", "heavy", "thrust"]:
			assert(check_heavy(actor, before))
		assert(check_heavy(actor, "slash", .62))
		assert(check_heavy(actor, "finishing_slash", .40))
		actor.free()
	stage.free()
	print("ESTATE_HEAVY_MOTION_OK")
	quit()

func check_heavy(actor: Avatar, before: String, elapsed := .27) -> bool:
	var m: Motion = actor.motion
	var rig := actor.skeleton
	var right := m.limbs[1]
	for frame in 52:
		actor.animate(STEP, 0.)
	var rest := rig.get_bone_global_pose(m.pelvis).origin
	var feet: Array[Vector3] = []
	for limb in m.limbs:
		feet.append(rig.get_bone_global_pose(limb.foot).origin)
	if not before.is_empty():
		actor.play_combat_pose(before)
		actor.animate(elapsed, 0.)
	var last := rig.get_bone_global_pose(right.hand) * Motion.RIGHT_WEAPON_GRIP
	var peak := Vector4.ZERO
	var raised := 0.
	var brace := Vector3.ZERO
	var t := 0.
	actor.play_combat_pose("heavy")
	assert(is_equal_approx(m.combat.remaining, .51))
	while t < .53:
		# Split the frame containing contact so the measured pose matches the hit.
		var dt := minf(STEP, CONTACT - t) if t < CONTACT else STEP
		t += dt
		actor.animate(dt, 0.)
		var palm := rig.get_bone_global_pose(right.hand) * Motion.RIGHT_WEAPON_GRIP
		var tip := palm * (Vector3.UP * 1.09)
		var shift := rig.get_bone_global_pose(m.pelvis).origin - rest
		var turn := last.basis.get_rotation_quaternion().angle_to(palm.basis.get_rotation_quaternion())
		var gaze := rig.get_bone_global_pose(m.head).basis.z.angle_to(Vector3.BACK)
		peak = peak.max(Vector4(last.origin.distance_to(palm.origin), rad_to_deg(turn), rad_to_deg(gaze), -shift.y))
		last = palm
		if t < .09:
			raised = maxf(raised, tip.y)
			brace = shift
		if is_equal_approx(t, CONTACT):
			assert(is_equal_approx(m.combat.progress(), .5))
			assert(absf(tip.x) < .06 and tip.z < -1.5 and palm.basis.y.z < -.955)
			assert(shift.z < brace.z - .045 and shift.y < brace.y - .025)
		for i in 2:
			assert(rig.get_bone_global_pose(m.limbs[i].foot).origin.distance_to(feet[i]) < .002)
	var start := "rest" if before.is_empty() else "%s %.2fs" % [before, elapsed]
	print("HEAVY ", actor.settings.gender, " after ", start, " grip/turn/gaze/dip ", peak)
	assert(raised > (2.27 if before.is_empty() else 1.93))
	assert(peak.x < .18 and peak.y < 31. and peak.z < 12.)
	assert(peak.w > .084 and peak.w < .115)
	assert(m.combat.kind.is_empty() and rig.get_bone_global_pose(m.pelvis).origin.distance_to(rest) < .002)
	return true
