extends SceneTree
## Exercise the isolated character with the same acceleration and braking
## as a ground evade. Position updates below stand in for the player body.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1.0 / 60.0

func _initialize() -> void:
	create_timer(40.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var stage:=Node3D.new()
	root.add_child(stage)
	for gender in ["female","male"]:
		var actor:=Avatar.spawn_in_world(stage,Avatar.Profile.defaults(gender),.67,1,Hybrid.new())
		var grip:=BoneAttachment3D.new()
		grip.bone_name="J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"staff")
		for direction: Vector3 in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
			probe(actor,direction,false)
			probe(actor,direction,false,16)
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				probe(actor,Vector3(x,0.,z).normalized(),false)
		probe(actor,Vector3.RIGHT,true)
		actor.play_dodge_pose(Vector3.ZERO,.27)
		assert(not actor.motion._dodge)
		actor.play_dodge_pose(Vector3.LEFT,.27)
		for frame in 17: actor.animate(STEP,0.)
		var landing:=actor.skeleton.get_bone_pose(actor.motion.pelvis)
		actor.play_dodge_pose(Vector3.RIGHT,.27)
		actor.animate(0.,0.)
		assert(actor.skeleton.get_bone_pose(actor.motion.pelvis).is_equal_approx(landing))
		actor.play_combat_pose("cast")
		actor.animate(STEP,0.)
		assert(actor.motion.combat.kind=="cast")
		actor.animate(STEP,0.,false,2.)
		assert(not actor.motion._dodge and actor.motion.combat.kind=="cast")
		actor.free()
		assert(check_hit(stage,gender))
	stage.free()
	print("ESTATE_DODGE_OK")
	quit()

func probe(actor:Avatar, direction:Vector3, blocked:bool, ticks:=17) -> void:
	var rig:=actor.skeleton
	var motion:Motion=actor.motion
	for i in 60: actor.animate(STEP,0.)
	var heading:=rig.global_basis.orthonormalized()*direction
	var lead:=0 if direction==Vector3.FORWARD or direction.x<0. else 1
	var toe:=motion.limbs[lead].foot
	var rear:=motion.limbs[1-lead].foot
	var fingers:=motion.limbs[1].finger_joints
	var grip:=rig.get_bone_pose_rotation(fingers[0])
	var hips:=rig.get_bone_global_pose(motion.pelvis).origin
	var launch:=rig.to_global(rig.get_bone_global_pose(rear).origin)
	var plant:=Vector3.ZERO
	var start_slip:=0.
	var stop_slip:=0.
	var dip:=0.
	var speed:=0.
	# The session moves before decrementing the .27 s evasion clock. At
	# 60 Hz this gives 17 directed ticks. Also retain the shorter brake case.
	actor.play_dodge_pose(heading,.27)
	for frame in range(1, 41):
		speed=move_toward(speed,12.8 if frame<=ticks else 0.,88.*STEP)
		if blocked and frame>=8: speed=0.
		actor.position+=heading*speed*STEP
		var root_before:=actor.global_transform
		actor.animate(STEP,speed)
		assert(actor.global_transform.is_equal_approx(root_before))
		assert(rig.get_bone_pose_rotation(fingers[0]).is_equal_approx(grip))
		var front:=rig.get_bone_global_pose(toe).origin
		var back:=rig.get_bone_global_pose(rear).origin
		dip=maxf(dip,hips.y-rig.get_bone_global_pose(motion.pelvis).origin.y)
		if frame<=3:
			start_slip=maxf(start_slip,(rig.to_global(back)-launch).slide(Vector3.UP).length())
		if frame==11:
			assert((front-back).dot(direction)>.4)
			assert(front.y>motion.limbs[lead].rest_ankle.y+.035)
			if direction.x!=0.: assert((front.x-back.x)*signf(direction.x)>.34)
		if frame==17:
			assert(motion._dodge.landing==1.)
			assert(front.y-motion.limbs[lead].rest_ankle.y<.018)
		if frame==19: plant=rig.to_global(front)
		if frame in [20,21,22,23]:stop_slip=maxf(stop_slip,plant.distance_to(rig.to_global(front)))
	print("DODGE ",actor.settings.gender," ",direction," ticks=",ticks," wall=",blocked," dip %.3f push %.4f land %.4f"%[dip,start_slip,stop_slip])
	assert(not motion._dodge and rig.get_bone_global_pose(motion.pelvis).origin.distance_to(hips)<.005)
	assert(dip>.11 and dip<.21 and start_slip<.04 and stop_slip<.035)

func check_hit(stage:Node3D,gender:String) -> bool:
	var actor:=Avatar.spawn_in_world(stage,Avatar.Profile.defaults(gender),.67,1,Hybrid.new())
	var control:=Avatar.spawn_in_world(stage,Avatar.Profile.defaults(gender),.67,1,Hybrid.new())
	var motion:Motion=actor.motion
	var rig:=actor.skeleton
	var chest:=motion.chest
	var peak:=0.
	var guarded:=0.
	for amount in [0,24,8]:
		motion.play_hit_response(amount,amount==8)
		for tick in 18:
			actor.animate(STEP,0.)
			control.animate(STEP,0.)
			var angle:=rig.get_bone_global_pose(chest).basis.get_rotation_quaternion().angle_to(
				control.skeleton.get_bone_global_pose(chest).basis.get_rotation_quaternion())
			if amount==24: peak=maxf(peak,angle)
			if amount==8: guarded=maxf(guarded,angle)
			if amount==0 or tick==17: assert(angle<.002)
			for limb in motion.limbs:
				assert(rig.get_bone_global_pose(limb.foot).is_equal_approx(control.skeleton.get_bone_global_pose(limb.foot)))
			if tick==2 and amount==24:
				var prior:=rig.get_bone_global_pose(chest)
				motion.play_hit_response(16,false)
				actor.animate(0.,0.)
				assert(rig.get_bone_global_pose(chest).is_equal_approx(prior))
	print("HURT ",gender," torso %.2f guarded %.2f"%[rad_to_deg(peak),rad_to_deg(guarded)])
	assert(peak>.14 and peak<.25 and guarded>.035 and guarded<peak*.5)
	# Enemy iteration order must not decide the strength of a simultaneous hit.
	motion.play_hit_response(30,false)
	motion.play_hit_response(6,false)
	control.motion.play_hit_response(6,false)
	control.motion.play_hit_response(30,false)
	for frame in 18:
		actor.animate(STEP,0.)
		control.animate(STEP,0.)
		assert(rig.get_bone_global_pose(chest).is_equal_approx(control.skeleton.get_bone_global_pose(chest)))
		if frame==2: assert(motion._hit_weight()>.95)
	for gear in ["bow","staff"]:
		for avatar in [actor,control]:
			var grip:=BoneAttachment3D.new()
			grip.bone_name="J_Bip_R_Hand"
			avatar.skeleton.add_child(grip)
			avatar.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,gear)
			for i in 36: avatar.animate(STEP,6.)
			avatar.play_combat_pose("bow_release" if gear=="bow" else "cast")
			avatar.motion.aim_ranged(Vector3(.8,.35,.6))
		for frame in 35:
			if frame==5: motion.play_hit_response(22,false)
			actor.animate(STEP,6.)
			control.animate(STEP,6.)
			if frame<10:
				assert(motion.combat.kind==control.motion.combat.kind)
				for bone in [motion.head,motion.limbs[0].hand,motion.limbs[1].hand]:
					assert(rig.get_bone_global_pose(bone).is_equal_approx(control.skeleton.get_bone_global_pose(bone)))
	# Coincide the strongest part of the reaction with the sword's hit frame.
	for avatar in [actor,control]:
		var grip:=BoneAttachment3D.new()
		grip.bone_name="J_Bip_R_Hand"
		avatar.skeleton.add_child(grip)
		avatar.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
		for frame in 40: avatar.animate(STEP,0.)
		avatar.play_combat_pose("slash")
		avatar.animate(.14-Motion.HIT_RISE,0.)
	motion.play_hit_response(30,false)
	actor.animate(Motion.HIT_RISE,0.)
	control.animate(Motion.HIT_RISE,0.)
	var recoil:=rig.get_bone_global_pose(chest).basis.get_rotation_quaternion().angle_to(
		control.skeleton.get_bone_global_pose(chest).basis.get_rotation_quaternion())
	var hand:=motion.limbs[1].hand
	var swing:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
	var reference:=control.skeleton.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
	var tip:=Vector3.UP*1.09
	var error:=(swing*tip).distance_to(reference*tip)
	print("SWORD_HIT ",gender," chest %.2f grip %.4f tip %.4f"%[rad_to_deg(recoil),swing.origin.distance_to(reference.origin),error])
	assert(motion.combat.kind=="slash" and is_equal_approx(motion.combat.progress(),.5))
	assert(recoil>.015 and recoil<.06 and swing.origin.distance_to(reference.origin)<.02)
	assert(error<.04 and swing.basis.y.z<-.955)
	actor.free()
	control.free()
	return true
