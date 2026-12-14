extends SceneTree
## Real fitted skeletons, with the player origin held at the swimming draft.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1. / 60.

func _initialize() -> void:
	create_timer(40.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var stage:=Node3D.new()
	root.add_child(stage)
	for gender in ["female","male"]:
		for fitted in [false,true]:
			var data:=Avatar.Profile.defaults(gender)
			if fitted:
				data.merge({"body_height":20. if gender=="female" else 85.,"body_build":80.,
					"wardrobe":{"top":"cream_knit","pants":"denim"}},true)
			var actor:=Avatar.spawn_in_world(stage,data,.7,1,Hybrid.new())
			assert(check_swim(actor))
			actor.free()
	stage.free()
	print("CHARACTER_SWIM_OK")
	quit()

func check_swim(actor:Avatar) -> bool:
	var rig:=actor.skeleton
	var motion:Motion=actor.motion
	var right:=motion.limbs[1]
	var grip:=BoneAttachment3D.new()
	grip.bone_name="J_Bip_R_Hand"
	rig.add_child(grip)
	motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"bow")
	grip.hide()
	for frame in 32: actor.animate(STEP,2.)
	var root_pose:=actor.global_transform
	var draft:=1.34*Avatar.Profile.height_factor(actor.settings)
	var mouth:=rig.get_bone_global_rest(motion.head).affine_inverse()*Vector3(0.,actor.mouth_y,-.092)
	var bones:=[motion.pelvis,motion.chest,motion.head,right.arm,right.elbow,right.hand,right.thigh,right.shin,right.foot]
	var last:Array[Transform3D]=[]
	for bone in bones: last.append(rig.get_bone_global_pose(bone))
	var low:=INF
	var peak:=0.
	var step:=0.
	var cadence:=0.
	for speed:float in [0.,2.85,4.65,0.,-1.]:
		var path:=AABB()
		var turns:=0.
		for frame in (36 if speed<0. else 180):
			var previous:=motion.swim_phase
			if speed<0.: actor.animate(STEP,2.)
			else: actor.animate_swim(STEP,speed,3.)
			assert(actor.global_transform.is_equal_approx(root_pose))
			for i in bones.size():
				var pose:=rig.get_bone_global_pose(bones[i])
				var angle:=pose.basis.get_rotation_quaternion().angle_to(last[i].basis.get_rotation_quaternion())
				peak=maxf(peak,rad_to_deg(angle))
				if bones[i]==right.hand: step=maxf(step,pose.origin.distance_to(last[i].origin))
				last[i]=pose
			if frame<32 or speed<0.: continue
			assert(not right.planted and not motion.limbs[0].planted)
			var head:=rig.get_bone_global_pose(motion.head)
			assert(head.basis.z.angle_to(Vector3.BACK)<.14)
			low=minf(low,rig.to_global(head*mouth).y-draft)
			var hand:=rig.get_bone_global_pose(right.hand).origin
			path=AABB(hand,Vector3.ZERO) if frame==32 else path.expand(hand)
			turns+=angle_difference(previous,motion.swim_phase)
			for limb in motion.limbs:
				assert(rig.to_global(rig.get_bone_global_pose(limb.toe).origin).y>-.04)
		if speed<0.: break
		if speed==0.: assert(path.size.x>.10 and path.size.z>.08)
		else:
			assert(path.size.x>.25 and path.size.z>.30 and turns>cadence)
			cadence=turns
	print("SWIM ",actor.settings.gender," height ",actor.settings.body_height," mouth %.3f angle %.2f hand %.3f"%[low,peak,step])
	assert(low>.08 and low<.20 and peak<24. and step<.10 and motion._swim_blend==0.)
	# Going directly from the water to a shot must preserve the release pose.
	for i in 30: actor.animate_swim(STEP,2.85,3.)
	grip.show()
	actor.play_combat_pose("bow_release")
	actor.animate(.16,0.)
	assert(motion._swim_blend==0. and is_equal_approx(motion.combat.progress(),.5))
	return true
