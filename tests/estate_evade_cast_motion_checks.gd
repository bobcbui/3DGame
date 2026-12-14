extends SceneTree
## Replay an immediate cast out of a sidestep and a stationary retarget
## after braking. The combat controller turns the root before locomotion.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1. / 60.
const RELEASE := .14

func _initialize() -> void:
	create_timer(30., true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var body := CharacterBody3D.new()
	root.add_child(body)
	for gender in ["female", "male"]:
		for fitted: bool in [false, true]:
			var profile := Avatar.Profile.defaults(gender)
			if fitted:
				profile.merge({"body_height":62., "body_build":85.,
					"wardrobe":{"top":"cream_knit", "pants":"denim"}}, true)
			var actor := Avatar.spawn_in_world(body, profile, .7, 1, Hybrid.new())
			var grip := BoneAttachment3D.new()
			grip.bone_name = "J_Bip_R_Hand"
			actor.skeleton.add_child(grip)
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
			for angle: float in [-PI * .5, PI * .5]:
				assert(probe(actor, angle, 18))
			for angle: float in [-PI * .5, PI * .5, -3.12, 3.12, 3.14, 2.3, 0.]:
				assert(probe(actor, angle, 48))
			actor.free()
	body.free()
	print("ESTATE_EVADE_CAST_MOTION_OK")
	quit()

# The forward foot turns about its heel and the rear foot about its toes.
func contact(rig: Skeleton3D, limb: Motion.Limb) -> Vector3:
	var sole := Vector3(0., -limb.rest_ankle.y, -limb.toe_length if limb.side < 0. else 0.)
	return rig.to_global(rig.get_bone_global_pose(limb.foot) * sole)

func probe(actor: Avatar, angle: float, cast_frame: int) -> bool:
	var m: Motion = actor.motion
	var body := m.contact_body
	var rig := actor.skeleton
	var left := m.limbs[0]
	var right := m.limbs[1]
	actor.rotation.y = .7
	for i in 45: actor.animate(STEP, 0.)
	var heading := rig.global_basis.orthonormalized().x * (1. if angle > 0. else -1.)
	var speed := 0.
	var turn_to := actor.rotation.y + angle
	var turning := minf(.12, .055 + absf(angle) * .024)
	var previous := rig.get_bone_global_pose(left.hand)
	var front := contact(rig, left)
	var back := contact(rig, right)
	var lift := Vector2.ZERO
	var slip := Vector2.ZERO
	var arm := Vector2.ZERO
	var early := cast_frame == 18
	actor.play_dodge_pose(heading, .27)
	for frame in range(1, cast_frame + 32):
		# Releasing A/D on tick seven still gives seventeen directed ticks.
		speed = move_toward(speed, 12.8 if frame <= 17 else 0., 88. * STEP)
		if frame == cast_frame:
			actor.play_combat_pose("cast")
			m.aim_ranged(Vector3.FORWARD.rotated(Vector3.RIGHT, .27))
		if frame >= cast_frame and turning > 0.:
			actor.rotation.y = lerp_angle(actor.rotation.y, turn_to, minf(1., STEP / turning))
			turning = maxf(0., turning - STEP)
		body.position += heading * speed * STEP
		var root_before := actor.global_transform
		var delta := STEP
		if frame - cast_frame == 8:
			actor.animate(RELEASE - 8. * STEP, speed)
			delta -= RELEASE - 8. * STEP
			assert(is_equal_approx(m.combat.progress(), Motion.Combat.CONTACT))
			assert(absf(angle_difference(actor.rotation.y, turn_to)) < .001)
			var tip := rig.get_bone_global_pose(left.finger_joints[2]).origin
			var knuckle := rig.get_bone_global_pose(left.finger_joints[0]).origin
			assert((tip - knuckle).angle_to(Vector3.FORWARD.rotated(Vector3.RIGHT, .27)) < .11)
		actor.animate(delta, speed)
		assert(actor.global_transform.is_equal_approx(root_before))
		var hand := rig.get_bone_global_pose(left.hand)
		var heel := contact(rig, left)
		var toe := contact(rig, right)
		if frame >= cast_frame:
			var twist := previous.basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion())
			arm = arm.max(Vector2(previous.origin.distance_to(hand.origin), rad_to_deg(twist)))
			if not early:
				lift = lift.max(Vector2(heel.y, toe.y))
				if maxf(heel.y, front.y) < .014: slip.x += (heel - front).slide(Vector3.UP).length()
				if maxf(toe.y, back.y) < .014: slip.y += (toe - back).slide(Vector3.UP).length()
				assert(minf(heel.y, toe.y) < .007 and minf(heel.y, toe.y) > -.001)
				assert(rig.get_bone_global_pose(right.foot).origin.x - rig.get_bone_global_pose(left.foot).origin.x > .065)
		front = heel
		back = toe
		previous = hand
	print("EVADE_CAST ", actor.settings.gender, " frame=", cast_frame, " yaw=", angle,
		" wrist/turn ", arm, " lift ", lift, " slide ", slip)
	assert(not m._dodge and m.combat.kind.is_empty() and absf(front.y) + absf(back.y) < .001)
	if early:
		assert(arm.x < .16 and arm.y < 38.)
	elif angle == 0.:
		assert(lift.length() < .001 and slip.length() < .001)
	else:
		assert(minf(lift.x, lift.y) > .052 and maxf(lift.x, lift.y) < .095)
		assert(slip.length() < (.004 if absf(angle) < 1.6 else .02))
	return true
