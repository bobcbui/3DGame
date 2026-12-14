extends SceneTree
## Sample the index and the wrist on the equipped rigs, including a recast
## that starts during recovery and turns to the opposite elevation.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const STEP := 1. / 60.
const RELEASE := .14

func _initialize() -> void:
	create_timer(35., true, false, true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var body := CharacterBody3D.new()
	root.add_child(body)
	for gender: String in ["female", "male"]:
		for fitted: bool in [false, true]:
			var profile := Avatar.Profile.defaults(gender)
			if fitted:
				profile.merge({"body_height":62., "body_build":85.,
					"wardrobe":{"top":"cream_knit", "pants":"denim"}}, true)
			var actor := Avatar.spawn_in_world(body, profile, 0., 1, Hybrid.new())
			var grip := BoneAttachment3D.new()
			grip.bone_name = "J_Bip_R_Hand"
			actor.skeleton.add_child(grip)
			var staff := Armory.model("staff", actor)
			grip.add_child(staff)
			staff.transform = Motion.RIGHT_WEAPON_GRIP
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
			var worst := Vector4.ZERO
			for speed: Vector3 in [Vector3.ZERO, Vector3.LEFT * 3.65, Vector3.RIGHT * 3.65, Vector3.FORWARD * 6.2]:
				worst = worst.max(sequence(actor, speed))
			print("STAFF ", gender, " fitted=", fitted, " finger/wrist/step/bend ", worst)
			assert(worst.x < 6. and worst.y < 15. and worst.z < .18 and worst.w < 32.)
			var args:=OS.get_cmdline_user_args()
			if not args.is_empty() and "review" in args and not fitted:
				await review(actor,gender,args[0])
			actor.free()
	body.free()
	print("ESTATE_STAFF_MOTION_OK")
	quit()

# Optional side view on the actual equipped mesh. Pass -- <folder> review.
func review(actor:Avatar,gender:String,folder:String) -> void:
	var rig:=actor.skeleton
	var camera:=Camera3D.new()
	camera.fov=25.
	var stage:=Environment.new()
	stage.background_mode=Environment.BG_COLOR
	stage.background_color=Color("4d6079")
	stage.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	stage.ambient_light_color=Color("c7d8ee")
	stage.ambient_light_energy=.72
	camera.environment=stage
	root.add_child(camera)
	var sun:=DirectionalLight3D.new()
	root.add_child(sun)
	var basis:=rig.global_basis.orthonormalized()
	var at:=rig.to_global(rig.get_bone_global_pose(actor.motion.head).origin)+basis*Vector3(-.1,-.11,-.20)
	camera.look_at_from_position(at+basis*Vector3(-1.7,.10,-1.11),at)
	sun.look_at_from_position(at+basis*Vector3(-1.,2.,-1.9),at)
	for i in 30: actor.animate(STEP,0.)
	actor.play_combat_pose("cast")
	actor.motion.aim_ranged(basis*Vector3.FORWARD)
	for i in range(1,15):
		actor.animate(STEP,0.)
		if i in [5,8,14]:
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(folder.path_join(gender+"-"+str(i)+".jpg"),.97)==OK)
	camera.free()
	sun.free()

func sequence(actor: Avatar, speed: Vector3) -> Vector4:
	var rig := actor.skeleton
	var m: Motion = actor.motion
	var left := m.limbs[0]
	var worst := Vector4.ZERO
	var velocity := rig.global_basis.orthonormalized() * speed
	for i in 44:
		m.contact_body.position += velocity * STEP
		actor.animate(STEP, speed.length())
	for shot in 2:
		var target := Vector3.FORWARD.rotated(Vector3.RIGHT, -.35 if shot else .35)
		var previous := rig.get_bone_global_pose(left.hand)
		var turn := -12. if shot else 9.
		actor.play_combat_pose("cast")
		m.aim_ranged(rig.global_basis.orthonormalized() * target)
		if shot:
			actor.animate(0., speed.length())
			assert(previous.origin.distance_to(rig.get_bone_global_pose(left.hand).origin) < .002)
		var t := 0.
		var end := .53 if shot else .27
		var gathered := 0.
		while t < end:
			var dt := minf(STEP, (RELEASE if t < RELEASE else end) - t)
			t += dt
			var rate := turn if t < .11 else 0.
			actor.rotation.y += rate * dt
			m.contact_body.position += velocity * dt
			actor.animate(dt, speed.length(), true, 0., rate)
			var wrist := rig.get_bone_global_pose(left.hand)
			var tip := rig.get_bone_global_pose(left.finger_joints[2]).origin
			var curl := rig.get_bone_pose_rotation(left.finger_joints[1]).angle_to(Quaternion.IDENTITY)
			worst.z = maxf(worst.z, previous.origin.distance_to(wrist.origin))
			worst.w = maxf(worst.w, rad_to_deg(rig.get_bone_pose_rotation(left.hand).angle_to(Quaternion.IDENTITY)))
			previous = wrist
			var face := rig.get_bone_global_pose(m.head) * Vector3(0., .076, -.012)
			for i in left.hand_probes.size():
				assert(rig.get_bone_global_pose(left.hand_probes[i]).origin.distance_to(face) > .114 + left.probe_radii[i])
			if t < .09:
				gathered = curl
			if is_equal_approx(t, RELEASE):
				assert(is_equal_approx(m.combat.progress(), Motion.Combat.CONTACT))
				var knuckle := rig.get_bone_global_pose(left.finger_joints[0]).origin
				worst.x = maxf(worst.x, rad_to_deg((tip - knuckle).angle_to(target)))
				worst.y = maxf(worst.y, rad_to_deg((tip - wrist.origin).angle_to(target)))
				assert(gathered - curl > .23 and curl < .06)
				assert(rig.get_bone_pose_rotation(left.finger_joints[10]).angle_to(Quaternion.IDENTITY) > curl + .12)
			if t > .24:
				assert(curl > .08)
	assert(m.combat.kind.is_empty())
	return worst
