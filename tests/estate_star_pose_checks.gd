extends SceneTree
## Original fitted lantern and both skeletons. Run with -- <folder> review
## for optional close-ups of the gather, the high point and the return.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const STEP := 1. / 60.

func _initialize() -> void:
	create_timer(40., true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var body := CharacterBody3D.new()
	root.add_child(body)
	for gender: String in ["female", "male"]:
		for fitted: bool in [false, true]:
			var profile := Avatar.Profile.defaults(gender)
			if fitted:
				profile.merge({"body_height":62., "body_build":85.,
					"wardrobe":{"top":"cream_knit", "pants":"denim"}}, true)
			var actor := Avatar.spawn_in_world(body, profile, .56, 1, Hybrid.new())
			var grip := BoneAttachment3D.new()
			grip.bone_name = "J_Bip_R_Hand"
			actor.skeleton.add_child(grip)
			var staff := Armory.model("staff", actor)
			grip.add_child(staff)
			staff.transform = Motion.RIGHT_WEAPON_GRIP
			var top := (staff.get_child(0) as Node3D).transform * (Vector3.UP * 1.436)
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
			var worst := Vector4.ZERO
			for action: String in ["idle", "chain", "strafe", "evade"]:
				worst = worst.max(probe(actor, top, action))
			print("STARS ", gender, " fitted=", fitted, " tip/wrist/palm/turn ", worst)
			if not fitted and "review" in args:
				await review(actor, args[0])
			actor.free()
	body.free()
	print("ESTATE_STAR_POSE_OK")
	quit()

func probe(actor: Avatar, top: Vector3, action: String) -> Vector4:
	var rig := actor.skeleton
	var motion: Motion = actor.motion
	var body := motion.contact_body
	var left := motion.limbs[0]
	var hand := motion.limbs[1].hand
	var chain := action == "chain"
	var basis := rig.global_basis.orthonormalized()
	var velocity := basis * (Vector3.FORWARD * 6.2 if chain else Vector3.ZERO)
	if action == "strafe": velocity = basis.x * 3.65
	for i in 48:
		body.position += velocity * STEP
		actor.animate(STEP, velocity.length())
	if chain:
		actor.play_combat_pose("cast")
		motion.aim_ranged(Vector3.FORWARD.rotated(Vector3.RIGHT, -.35))
		for i in 17:
			body.position += velocity * STEP
			actor.animate(STEP, velocity.length())
	var wrist := rig.get_bone_global_pose(hand)
	var palm := rig.get_bone_global_pose(left.hand)
	var tool := wrist * Motion.RIGHT_WEAPON_GRIP
	var initial := tool * top
	var heel := rig.get_bone_global_pose(left.foot).origin
	var high := Vector3.ZERO
	var worst := Vector4.ZERO
	actor.play_combat_pose("cast")
	motion.raise_stars()
	assert(motion.combat.kind == "cast")
	for i in range(1, 52):
		if action == "strafe" and i == 8: motion.play_hit_response(28, false)
		if action == "evade":
			if i == 15: actor.play_dodge_pose(-basis.x, .27)
			velocity = velocity.move_toward(-basis.x * 12.8 if i >= 15 and i < 32 else Vector3.ZERO, 88. * STEP)
		if chain and i == 18:
			# The next ordinary E inherits the hold and keeps its own release.
			actor.play_combat_pose("cast")
			motion.aim_ranged(Vector3.FORWARD.rotated(Vector3.RIGHT, -.35))
			actor.animate(0., velocity.length())
			assert(wrist.origin.distance_to(rig.get_bone_global_pose(hand).origin) < .003)
			assert(palm.origin.distance_to(rig.get_bone_global_pose(left.hand).origin) < .003)
		body.position += velocity * STEP
		var turn := 11. if action == "strafe" and i <= 7 else 0.
		actor.rotation.y += turn * STEP
		var root_before := actor.global_transform
		var delta := STEP
		if chain and i == 26:
			actor.animate(.14 - 8. * STEP, velocity.length())
			delta -= .14 - 8. * STEP
			assert(is_equal_approx(motion.combat.progress(), Motion.Combat.CONTACT))
			assert(motion.combat.star_lift() == 0.)
			var digit := rig.get_bone_global_pose(left.finger_joints[2]).origin
			var knuckle := rig.get_bone_global_pose(left.finger_joints[0]).origin
			assert((digit - knuckle).angle_to(Vector3.FORWARD.rotated(Vector3.RIGHT, -.35)) < .11)
		actor.animate(delta, velocity.length(), true, 0., turn)
		assert(actor.global_transform.is_equal_approx(root_before))
		var next := rig.get_bone_global_pose(hand)
		var free := rig.get_bone_global_pose(left.hand)
		var grip := next * Motion.RIGHT_WEAPON_GRIP
		var tip := grip * top
		var face := rig.get_bone_global_pose(motion.head) * Vector3(0., .075, -.06)
		var closest := Geometry3D.get_closest_point_to_segment(face, grip.origin - grip.basis.y * .22, tip)
		assert(closest.distance_to(face) > .23 and free.origin.distance_to(face) > .15)
		var twist := next.basis.get_rotation_quaternion().angle_to(wrist.basis.get_rotation_quaternion())
		worst = worst.max(Vector4(tip.distance_to(tool * top), next.origin.distance_to(wrist.origin),
			free.origin.distance_to(palm.origin), rad_to_deg(twist)))
		if i == roundi(Motion.STAR_PEAK / STEP):
			high = tip
			assert(grip.basis.y.y > .965 and tip.y > actor.eye_y + .72)
			assert(free.origin.x < -.25 and rig.get_bone_pose_rotation(left.finger_joints[1]).get_angle() < .07)
			if action == "idle":
				assert(tip.y - initial.y > .54 and -rig.get_bone_global_pose(motion.head).basis.z.y > .11)
				assert(rig.get_bone_pose_rotation(hand).get_angle() < 1.)
		if action == "idle":
			assert(heel.distance_to(rig.get_bone_global_pose(left.foot).origin) < .001)
			if i in [13,14]: assert(high.distance_to(tip) < .003)
			if i == 32: assert(tip.distance_to(initial) < .025)
		wrist = next
		palm = free
		tool = grip
	assert(motion.combat.kind.is_empty() and not motion._dodge)
	assert(worst.x < .24 and worst.y < .16 and worst.z < .17 and worst.w < 36.)
	return worst

func review(actor: Avatar, folder: String) -> void:
	var rig := actor.skeleton
	var camera := Camera3D.new()
	camera.fov = 35.
	var stage := Environment.new()
	stage.background_mode = Environment.BG_COLOR
	stage.background_color = Color("4d6079")
	stage.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	stage.ambient_light_color = Color("c7d8ee")
	stage.ambient_light_energy = .72
	camera.environment = stage
	root.add_child(camera)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	var basis := rig.global_basis.orthonormalized()
	var at := rig.to_global(rig.get_bone_global_pose(actor.motion.head).origin) + basis * Vector3(.02,.23,-.21)
	camera.look_at_from_position(at + basis * Vector3(-.61,.24,-3.89), at)
	sun.look_at_from_position(at + basis * Vector3(-1.,2.,-1.9), at)
	for i in 40: actor.animate(STEP, 0.)
	actor.play_combat_pose("cast")
	actor.motion.raise_stars()
	for i in range(1, 33):
		actor.animate(STEP, 0.)
		if i in [5, 12, 21]:
			await RenderingServer.frame_post_draw
			var file := folder.path_join("%s-%d.jpg" % [actor.settings.gender, i])
			assert(root.get_texture().get_image().save_jpg(file, .97) == OK)
	camera.free()
	sun.free()
