extends SceneTree
## Check every frame with a visible arrow, including the approach to the string.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const STEP := 1. / 60.

func _initialize() -> void:
	create_timer(30., true, false, true).timeout.connect(func(): quit(1))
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
			var actor := Avatar.spawn_in_world(body, profile, .61, 1, Hybrid.new())
			assert(check_draw(actor))
			actor.free()
	body.free()
	print("ESTATE_BOW_DRAW_OK")
	quit()

func check_draw(actor: Avatar) -> bool:
	var rig := actor.skeleton
	var m: Motion = actor.motion
	var grip := BoneAttachment3D.new()
	grip.bone_name = "J_Bip_R_Hand"
	rig.add_child(grip)
	var prop := Armory.model("bow", actor)
	grip.add_child(prop)
	prop.transform = Motion.RIGHT_WEAPON_GRIP
	m.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "bow")
	var bow := prop.get_child(0) as Armory.Hand.Bow
	var facing := rig.global_basis.orthonormalized()
	var peak := Vector4.ZERO
	for velocity: Vector3 in [Vector3.ZERO, Vector3.LEFT * 3.65, Vector3.RIGHT * 6.2, Vector3.FORWARD * 6.2]:
		for pitch: float in [0., .32, -.32]:
			var target := Vector3.FORWARD.rotated(Vector3.RIGHT, pitch)
			for i in 39:
				m.contact_body.position += facing * velocity * STEP
				actor.animate(STEP, velocity.length())
			actor.play_combat_pose("bow_release")
			m.aim_ranged(facing * target)
			var previous := rig.get_bone_global_pose(m.limbs[0].hand).origin
			var draw := 0.
			for frame in range(1, 12):
				m.contact_body.position += facing * velocity * STEP
				actor.animate(STEP, velocity.length())
				bow.sync_pose()
				assert(bow.arrow.visible == (frame >= 5 and frame <= 9))
				var wrist := rig.get_bone_global_pose(m.limbs[0].hand).origin
				peak.w = maxf(peak.w, previous.distance_to(wrist))
				previous = wrist
				if not bow.arrow.visible:
					continue
				var held := rig.get_bone_global_pose(m.limbs[1].hand) * prop.transform * bow.transform
				var arrow := held * bow.arrow.transform
				var tail := arrow * (Vector3.DOWN * .222)
				var finger := rig.get_bone_global_pose(m.limbs[0].finger_joints[1]).origin
				var gap := finger.distance_to(tail)
				var depth := (tail - held.origin).dot(-target)
				assert(depth > draw)
				draw = depth
				peak.x = maxf(peak.x, gap)
				if frame == 5:
					peak.y = maxf(peak.y, gap)
				peak.z = maxf(peak.z, rad_to_deg(arrow.basis.y.angle_to(target)))
	print("BOW ", actor.settings.gender, " gap/start/aim/step ", peak)
	assert(peak.x < .05 and peak.y < .01 and peak.z < 5. and peak.w < .18)
	return true
