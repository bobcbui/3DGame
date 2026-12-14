extends SceneTree
## Exercise the world avatar on a level floor with the same move-then-animate
## order as exploration. No session, camera, particle systems or GPU needed.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1. / 60.

func _initialize() -> void:
	create_timer(15.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var body:=CharacterBody3D.new()
	root.add_child(body)
	for gender in ["female","male"]:
		var actor:=Avatar.spawn_in_world(body,Avatar.Profile.defaults(gender),.61,1,Hybrid.new())
		var grip:=BoneAttachment3D.new()
		grip.bone_name="J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
		print("FOOTWORK ",gender)
		assert(actor.motion.contact_body==body)
		for speed in [3.65,6.2]:
			for direction:Vector3 in [Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,
					Vector3(1.,0.,1.),Vector3(1.,0.,-1.),Vector3(.36,0.,-.93)]:
				assert(probe(actor,direction.normalized(),speed))
		assert(probe(actor,Vector3.RIGHT,3.65,true))
		assert(probe(actor,Vector3.BACK,6.2,true))
		assert(probe(actor,Vector3.RIGHT,3.65,true,PI))
		assert(probe(actor,Vector3.BACK,6.2,true,PI))
		for angle in [PI,-.5*PI,.5*PI]:
			assert(probe(actor,Vector3.FORWARD,6.2,true,angle))
		assert(check_transition(actor,grip))
		actor.free()
	body.free()
	print("ESTATE_FOOTWORK_OK")
	quit()

func probe(actor:Avatar, direction:Vector3, speed:float, turning:=false, snap:=0.) -> bool:
	var rig:=actor.skeleton
	var gait:Motion=actor.motion
	var body:=gait.contact_body
	actor.rotation.y=.61
	for i in 28: actor.animate(STEP,0.)
	var velocity:=rig.global_basis.orthonormalized()*direction*speed
	var previous:=[Vector3.INF,Vector3.INF]
	var last_local:=[Vector3.INF,Vector3.INF]
	var skate:=0.
	var samples:=0
	var clearance:=INF
	var jump:=0.
	var plants:=0
	for frame in 108:
		var old:=actor.rotation.y
		# A strike retargets immediately, then holds facing for .34 seconds.
		if frame==28: actor.rotation.y+=snap
		if turning and frame>=49:
			actor.rotation.y=lerp_angle(old,atan2(velocity.x,velocity.z),1.-exp(-13.*STEP))
		if frame==28: actor.play_combat_pose("slash")
		body.position+=velocity*STEP
		var before:=body.global_transform
		actor.animate(STEP,speed,true,0.,angle_difference(old,actor.rotation.y)/STEP)
		assert(body.global_transform.is_equal_approx(before))
		for i in 2:
			var limb:=gait.limbs[i]
			var foot:=rig.get_bone_global_pose(limb.foot).origin
			var point:=rig.to_global(foot)
			var phase:=fposmod(gait.phase+i*.5,1.)
			if frame>=24:
				jump=maxf(jump,last_local[i].distance_to(foot))
				# Compare only the loaded part of the step, before toe-off.
				if phase>.045 and phase<(.18 if speed<5. else .135) and previous[i].is_finite():
					skate+=(point-previous[i]).slide(Vector3.UP).length()
					samples+=1
				if limb.planted and not previous[i].is_finite(): plants+=1
			last_local[i]=foot
			previous[i]=point if limb.planted else Vector3.INF
		if frame>=24:
			clearance=minf(clearance,last_local[1].x-last_local[0].x)
	assert(plants>=3 and samples>=8)
	var slip:=skate/(samples*STEP)
	print("  ",direction," turn=",turning," snap=",snap," %.2f slip=%.3f step=%.3f gap=%.3f"%[
		speed,slip,jump,clearance])
	assert(clearance>.052 and jump<(.20 if turning else .12))
	if turning:
		assert(slip<(2.7 if snap!=0. else 1.4))
	else:
		assert(slip<(.045 if direction.z>-.8 else .45))
	return true

func check_transition(actor:Avatar,grip:BoneAttachment3D) -> bool:
	var rig:=actor.skeleton
	var gait:Motion=actor.motion
	var body:=gait.contact_body
	var velocity:=Vector3.ZERO
	var facing:=rig.global_basis.orthonormalized()
	for gear in ["bow","staff"]:
		gait.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,gear)
		var sign_x:=1. if gear=="bow" else -1.
		var target:=Vector3.FORWARD.rotated(Vector3.RIGHT, .35*sign_x)
		for frame in 57:
			velocity=velocity.move_toward(facing.x*sign_x*3.65,19.*STEP)
			body.position+=velocity*STEP
			if frame==37:
				actor.play_combat_pose("bow_release" if gear=="bow" else "cast")
				gait.aim_ranged(facing*target)
			if frame==41: gait.play_hit_response(20,false)
			actor.animate(STEP,velocity.length())
			var left:=rig.get_bone_global_pose(gait.limbs[0].foot)
			var right:=rig.get_bone_global_pose(gait.limbs[1].foot)
			assert(right.origin.x-left.origin.x>.05)
			if frame==(45 if gear=="bow" else 44):
				var gaze:=-rig.get_bone_global_pose(gait.head).basis.z
				assert(rad_to_deg(gaze.angle_to(target))<6.)
				assert(gait._travel.x*sign_x>.92)
	actor.play_dodge_pose(facing.x,.27)
	actor.animate(STEP,3.65)
	assert(gait._dodge and gait._step_blend==0.)
	return true
