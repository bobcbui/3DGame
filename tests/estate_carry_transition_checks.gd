extends SceneTree
## Interrupt an equipped pose on a real skeleton. No maps or player saves.
const Avatar:=preload("res://scripts/rigged_avatar.gd")
const Motion:=preload("res://scripts/character_motion.gd")
const DT:=1./60.
const CASES:=[
	["sword","staff","",0], ["staff","bow","",0], ["bow","sword","",0],
	["sword","staff","slash",10], ["sword","staff","slash",22],
	["sword","staff","finishing_slash",17], ["staff","bow","cast",9],
	["bow","sword","bow_release",9], ["bow","","bow_release",9],
	["sword","","",0], ["staff","","",0], ["bow","","",0],
]

func _initialize() -> void:
	create_timer(35.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var stage:=Node3D.new()
	root.add_child(stage)
	for gender in ["female","male"]:
		for fitted in [false,true]:
			var profile:=Avatar.Profile.defaults(gender)
			if fitted:
				profile.merge({"body_build":85.,"hip_size":78.,"body_height":62.,
					"wardrobe":{"top":"cream_knit","pants":"denim"}},true)
			var actor:=Avatar.spawn_in_world(stage,profile)
			assert(probe(actor))
			actor.free()
	stage.free()
	print("ESTATE_CARRY_TRANSITION_OK")
	quit()

func probe(actor:Avatar) -> bool:
	var motion:Motion=actor.motion
	var rig:=actor.skeleton
	var hand:=motion.limbs[1].hand
	var left:=motion.limbs[0].hand
	var grip:=BoneAttachment3D.new()
	grip.bone_name="J_Bip_R_Hand"
	rig.add_child(grip)
	var first:=Vector3.ZERO
	var peak:=Vector3.ZERO
	for speed:float in [0.,6.]:
		for row in CASES:
			motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,row[0])
			for frame in 33: actor.animate(DT,speed)
			if row[2]!="":
				actor.play_combat_pose(row[2])
				if row[2]=="bow_release": motion.aim_ranged(Vector3(0.,.3,-1.))
				for frame in row[3]: actor.animate(DT,speed)
			var before:=rig.get_bone_global_pose(hand)
			var free:=rig.get_bone_global_pose(left).origin
			motion.set_right_weapon(null if row[1]=="" else grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,row[1])
			assert(motion.combat.kind.is_empty())
			for frame in 20:
				actor.animate(DT,speed)
				var now:=rig.get_bone_global_pose(hand)
				var other:=rig.get_bone_global_pose(left).origin
				var turn:=before.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())
				var step:=Vector3(before.origin.distance_to(now.origin),free.distance_to(other),rad_to_deg(turn))
				if frame==0: first=first.max(step)
				peak=peak.max(step)
				before=now
				free=other
	print("CARRY ",actor.settings.gender," first ",first," peak ",peak)
	assert(first.x<.05 and first.y<.07 and first.z<8.)
	assert(peak.x<.14 and peak.y<.14 and peak.z<29.)
	# An immediate new input must still reach its authored contact on time.
	motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"bow")
	for frame in 45: actor.animate(DT,0.)
	actor.play_combat_pose("bow_release")
	actor.animate(.15,0.)
	motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
	actor.play_combat_pose("slash")
	actor.animate(.14,0.)
	var palm:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
	assert(is_equal_approx(motion.combat.progress(),.5) and palm.basis.y.z<-.955)
	assert(absf((palm*(Vector3.UP*1.09)).x)<.10)
	return true
