extends SceneTree
## Real retargeted avatars, isolated from level loading and user profiles.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const ACTIONS := {"slash":"sword", "rising_slash":"sword", "finishing_slash":"sword",
	"thrust":"sword", "heavy":"sword", "cast":"staff", "bow_release":"bow"}
const STEP := 1.0 / 60.0

func _initialize() -> void:
	create_timer(60.0,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func expression(actor:Avatar) -> Vector4:
	var face:=actor.expression_face
	return Vector4(face.get_blend_shape_value(0),face.get_blend_shape_value(1),
		face.get_blend_shape_value(2),face.get_blend_shape_value(3))

func run() -> void:
	var stage:=Node3D.new()
	root.add_child(stage)
	for gender: String in ["female","male"]:
		for fitted: bool in [false,true]:
			var profile:=Avatar.Profile.defaults(gender)
			if fitted:
				profile.merge({"body_build":85., "hip_size":78., "body_height":62.,
					"eyelid_open":72., "brow_arch":61., "wardrobe":{"top":"cream_knit","pants":"denim"}},true)
			var actor:=Avatar.spawn_in_world(stage,profile,0.,1,Hybrid.new())
			actor._next_blink = INF
			var control:=Avatar.spawn_in_world(stage,profile)
			if fitted: assert(actor.wardrobe_nodes.has("top") and actor.wardrobe_nodes.has("pants"))
			var rig:=actor.skeleton
			for source: Dictionary in actor.sources:
				for i in source.roles.size():
					if source.roles[i] == "Rosewatch_Wear_Tops_Wool_CLOTH":
						var paint: ShaderMaterial = source.materials[i]
						for layer: ShaderMaterial in [paint,paint.next_pass]:
							assert(is_equal_approx(layer.get_shader_parameter("shoulder_room"), .024))
			var hand:=rig.find_bone("J_Bip_R_Hand")
			var head:=rig.find_bone("J_Bip_C_Head")
			var grip:=BoneAttachment3D.new()
			grip.bone_name="J_Bip_R_Hand"
			rig.add_child(grip)
			var base:=expression(actor)
			var idle_axes:={}
			var max_angle:=0.
			var max_step:=0.
			var max_head:=0.
			var max_return:=0.
			for kind: String in ACTIONS:
				var id: String = ACTIONS[kind]
				actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,id)
				for speed:float in [0.,3.4,6.]:
					for frame in 40:
						actor.animate(STEP,speed)
						control.animate(STEP,speed)
					var idle:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
					if speed==0.: idle_axes[id]=idle.basis.y
					var feet: Array[Vector3] = []
					for limb in actor.motion.limbs:
						feet.append(rig.get_bone_global_pose(limb.foot).origin)
					if speed == 0.:
						assert(absf(feet[0].z - feet[1].z) > .14)
					var prev:=idle
					var excursion:=0.
					var arc:=0.
					var wrist_turn:=0.
					var tip_step:=0.
					var max_elbow_offset:=0.
					var prev_tip:=idle.origin+idle.basis.y*.56
					var head_room:=INF
					var left_step:=0.
					var left_bone:int=actor.motion.limbs[0].hand
					var prior_left:=rig.get_bone_global_pose(left_bone).origin
					if speed==0.:
						if id=="staff":
							assert(idle.origin.y<1.055 and idle.basis.y.y>.95)
						elif id=="bow":
							assert(idle.origin.y<1.16 and idle.basis.y.y>.72 and idle.basis.y.y<.90)
					actor.play_combat_pose(kind)
					var contact:float=Motion.Combat.DURATIONS[kind]*Motion.Combat.CONTACT
					var frames:=50 if kind in ["slash","rising_slash"] else 40
					for frame in frames:
						actor.animate(STEP,speed)
						control.animate(STEP,speed)
						var palm:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
						assert(palm.is_finite() and absf(palm.basis.determinant()-1.)<.001)
						var step:=palm.origin.distance_to(prev.origin)
						arc=maxf(arc,rad_to_deg(idle.basis.y.angle_to(palm.basis.y)))
						wrist_turn=maxf(wrist_turn,rad_to_deg(rig.get_bone_pose_rotation(hand).get_angle()))
						var tip:=palm.origin+palm.basis.y*.56
						tip_step=maxf(tip_step,tip.distance_to(prev_tip))
						prev_tip=tip
						var left:=rig.get_bone_global_pose(left_bone).origin
						left_step=maxf(left_step,left.distance_to(prior_left))
						prior_left=left
						head_room=minf(head_room,left.distance_to(rig.get_bone_global_pose(head).origin))
						max_elbow_offset=maxf(max_elbow_offset,rig.get_bone_global_pose(actor.motion.limbs[1].elbow).origin.x)
						max_step=maxf(max_step,step)
						excursion=maxf(excursion,palm.origin.distance_to(idle.origin))
						max_angle=maxf(max_angle,rad_to_deg(prev.basis.y.angle_to(palm.basis.y)))
						var eye:=rig.get_bone_global_pose(head)
						max_head=maxf(max_head,rad_to_deg(eye.basis.z.angle_to(Vector3.BACK)))
						if (frame+1)*STEP>contact*1.8: max_return=maxf(max_return,step)
						if frame+1==roundi(contact/STEP):
							assert(actor.motion.combat.weight>.99)
							assert(expression(actor).x>base.x and expression(actor).w>base.w)
						if speed == 0.:
							for index in 2:
								var foot:int=actor.motion.limbs[index].foot
								assert(rig.get_bone_global_pose(foot).origin.distance_to(feet[index]) < .002)
						else:
							for bone:int in [actor.motion.pelvis,actor.motion.limbs[0].foot,actor.motion.limbs[1].foot]:
								assert(rig.get_bone_global_pose(bone).is_equal_approx(control.skeleton.get_bone_global_pose(bone)))
						prev=palm
					assert(actor.motion.combat.kind.is_empty() and expression(actor).is_equal_approx(base))
					if id!="sword":
						# Limit the hand and tip travel per 60 Hz frame across all fitted bodies.
						var max_arc:=28. if id=="staff" else 42.
						var max_tip_step:=.105 if id=="staff" else .18
						assert(arc<max_arc and tip_step<max_tip_step and wrist_turn<60.,
							"%s %s %.1f arc %.1f wrist %.1f tip %.3f"%[gender,id,speed,arc,wrist_turn,tip_step])
						assert(max_elbow_offset<.265 and left_step<.18 and head_room>.08,
							"%s %s %.1f elbow %.3f left %.3f room %.3f"%[gender,id,speed,max_elbow_offset,left_step,head_room])
					assert(excursion>.09,"%s %s %.1f excursion %.3f"%[gender,kind,speed,excursion])
					assert(is_equal_approx(actor.motion.phase,control.motion.phase))
			print("AVATAR_MOTION ",gender," fitted=",fitted," peak angle %.2f step %.3f recovery %.3f head %.2f"%[max_angle,max_step,max_return,max_head])
			assert(max_head<17. and max_angle<55. and max_step<.27 and max_return<.11)
			assert(idle_axes.sword.angle_to(idle_axes.staff)>.6 and idle_axes.staff.angle_to(idle_axes.bow)>.23)
			assert(check_transitions(actor,grip,hand,base))
			assert(check_sword_contacts(actor,grip,hand))
			assert(check_airborne(actor,control,grip))
			assert(check_sword_combo(actor,grip,hand))
			assert(check_late_combo(actor,hand))
			assert(check_ranged(actor,grip))
			assert(check_bow_clearance(actor,grip))
			if gender=="female" and not fitted:
				assert(check_skirt_stride(actor))
			actor.free()
			control.free()
	stage.free()
	print("ESTATE_AVATAR_MOTION_OK")
	quit()

func check_ranged(actor:Avatar, grip:BoneAttachment3D) -> bool:
	var motion:Motion=actor.motion
	var rig:=actor.skeleton
	var free:=motion.limbs[0]
	var hand:=motion.limbs[1].hand
	var worst_gaze:=0.
	var worst_nock:=0.
	var worst_aim:=0.
	var worst_palm:=0.
	var closest:=INF
	var max_step:=0.
	var max_roll:=0.
	for gear in ["staff","bow"]:
		motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,gear)
		var prop:=Armory.model(gear,actor)
		grip.add_child(prop)
		prop.transform=Motion.RIGHT_WEAPON_GRIP
		var bow:=prop.get_child(0) as Armory.Hand.Bow if gear=="bow" else null
		for speed:float in [0.,6.2]:
			for frame in 36: actor.animate(STEP,speed)
			for yaw:float in [0.,.82,-.82]:
				for pitch:float in [-.35,.35]:
					var target:=Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw*.82)
					actor.play_combat_pose("bow_release" if bow else "cast",-1.,yaw)
					motion.aim_ranged(rig.global_basis.orthonormalized()*target)
					var prior:=rig.get_bone_global_pose(hand)
					for frame in 35:
						actor.animate(STEP,speed,true,0.,signf(yaw)*3.5)
						var active:=rig.get_bone_global_pose(hand)
						max_step=maxf(max_step,prior.origin.distance_to(active.origin))
						max_roll=maxf(max_roll,rad_to_deg(prior.basis.get_rotation_quaternion().angle_to(active.basis.get_rotation_quaternion())))
						prior=active
						var head:=rig.get_bone_global_pose(motion.head)
						var face:=head*Vector3(0.,.076,-.012)
						for i in free.hand_probes.size():
							var point:=rig.get_bone_global_pose(free.hand_probes[i]).origin
							closest=minf(closest,point.distance_to(face)-free.probe_radii[i]-.114)
						# Sample while the arrow is still nocked, just before release.
						if frame!=(8 if bow else 7): continue
						var gaze:=rad_to_deg((-head.basis.z).angle_to(target))
						worst_gaze=maxf(worst_gaze,gaze)
						if bow:
							bow.sync_pose()
							assert(bow.arrow.visible)
							var arrow:=rig.get_bone_global_pose(hand)*prop.transform*bow.transform*bow.arrow.transform
							var finger:=rig.get_bone_global_pose(free.finger_joints[1])
							worst_aim=maxf(worst_aim,rad_to_deg(arrow.basis.y.angle_to(target)))
							worst_nock=maxf(worst_nock,finger.origin.distance_to(arrow*(Vector3.DOWN*.222)))
						else:
							var arm:=rig.get_bone_global_pose(free.hand).origin-rig.get_bone_global_pose(free.arm).origin
							worst_palm=maxf(worst_palm,rad_to_deg(arm.angle_to(target)))
		# A follow-up can arrive while the original action is still returning.
		actor.play_combat_pose("bow_release" if bow else "cast")
		motion.aim_ranged(Vector3.UP)
		actor.animate(.27,0.)
		var outgoing:=rig.get_bone_global_pose(hand)
		assert(is_equal_approx(motion.combat.elevation(),.40))
		actor.play_combat_pose("bow_release" if bow else "cast")
		motion.aim_ranged(Vector3.DOWN)
		actor.animate(0.,0.)
		assert(outgoing.is_equal_approx(rig.get_bone_global_pose(hand)))
		actor.animate(.16,0.)
		assert(is_equal_approx(motion.combat.elevation(),-.40))
		actor.animate(.45,0.)
		assert(is_zero_approx(motion.combat.elevation()))
		prop.free()
	print("RANGED ",actor.settings.gender," gaze %.2f palm %.2f arrow %.2f gap %.3f free %.4f step %.3f angle %.2f"%[worst_gaze,worst_palm,worst_aim,worst_nock,closest,max_step,max_roll])
	assert(worst_gaze<6. and worst_palm<9. and worst_aim<4.)
	assert(worst_nock<.025 and closest>0. and max_step<.18 and max_roll<32.)
	return true

func check_skirt_stride(actor: Avatar) -> bool:
	var profile:=actor.settings.duplicate(true)
	profile.wardrobe={"top":"cream_knit"}
	actor.build(profile)
	var motion:Motion=actor.motion
	var cloth:=motion.outfit
	var rig:=actor.skeleton
	var nearest:=INF
	var lifted:={}
	for frame in 135:
		if frame==96: actor.play_combat_pose("bow_release")
		actor.animate(STEP,0. if frame<45 else 6.)
		var local:=rig.get_bone_global_pose(motion.pelvis).affine_inverse()
		if frame==44:
			# A planted stance must keep the original waistband anchor.
			for panel in motion.skirt_panels:
				if panel.section!="Front": continue
				var parent:=local*rig.get_bone_global_pose(panel.parent)
				var pitch:=rig.get_bone_pose_rotation(panel.thigh).get_euler().x
				var waist:=panel.waist_offset+Vector3.FORWARD*.033*smoothstep(.16,.84,pitch)
				var expected:=rig.get_bone_rest(panel.bone).origin.lerp(parent.affine_inverse()*waist,.84)
				assert(rig.get_bone_pose_position(panel.bone).is_equal_approx(expected))
		for limb in motion.limbs:
			var hip_pitch:=rig.get_bone_pose_rotation(limb.thigh).get_euler().x
			if hip_pitch<.9: continue
			# Measure the skinned cloth itself, including triangles weighted to
			# both front panels. Checking the hem bones misses the centre seam.
			var knee:=local*rig.get_bone_global_pose(limb.shin).origin
			var span:=Vector3.ONE*.06
			var faces:=cloth.nearby(PackedVector3Array([knee-span,knee+span]),-limb.side)
			var points:=cloth.native_mesh if cloth.native_enabled else cloth.posed
			for face in faces:
				var a:=points[cloth.triangles[face*3]]
				var b:=points[cloth.triangles[face*3+1]]
				var c:=points[cloth.triangles[face*3+2]]
				var normal:=(b-a).cross(c-a).normalized()
				if normal.is_zero_approx(): continue
				var point:=Motion.Outfit._closest_on_triangle(knee,a,b,c,normal)
				nearest=minf(nearest,knee.distance_to(point))
				lifted[limb.shin]=true
	print("AVATAR_KNEE_TO_SKIRT %.4f"%nearest)
	assert(lifted.size()==2 and nearest>.055)
	return true

func check_bow_clearance(actor:Avatar, grip:BoneAttachment3D) -> bool:
	var profile:=actor.settings.duplicate(true)
	var rig:=actor.skeleton
	var limb=actor.motion.limbs[0]
	var closest:=INF
	actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"bow")
	for look: Dictionary in Avatar.Wardrobe.LOOKS.values():
		profile.wardrobe={"top":look.top}
		actor.build(profile)
		var top:MeshInstance3D=actor.wardrobe_nodes.top
		var cloth:ShaderMaterial=top.material_override
		if actor.current_style==0:
			assert(actor.wardrobe_nodes.has("original") and cloth.get_shader_parameter("over_skirt"))
		var speed:=0. if look.top=="cream_knit" else 3.4 if look.top=="mint_jacket" else 6.
		for frame in 30: actor.animate(STEP,speed)
		for heading:float in [0.,-.88,.88]:
			actor.play_combat_pose("bow_release",-1.,heading)
			for frame in 35:
				actor.animate(STEP,speed)
				# Test the hand and finger probes against a lower-face proxy.
				# The wrist alone stays outside even when fingers enter the cheek.
				var face:=rig.get_bone_global_pose(actor.motion.head)*Vector3(0.,.076,-.012)
				for i in limb.hand_probes.size():
					var point:=rig.get_bone_global_pose(limb.hand_probes[i]).origin
					closest=minf(closest,point.distance_to(face)-limb.probe_radii[i]-.114)
		profile.wardrobe.pants=look.pants
		actor.build(profile)
		assert(top==actor.wardrobe_nodes.top)
		if actor.current_style==0:
			assert(not actor.wardrobe_nodes.has("original") and not cloth.get_shader_parameter("over_skirt"))
	print("AVATAR_FREE_HAND ",actor.settings.gender," clearance %.4f"%closest)
	assert(closest>0.)
	return true

func check_sword_contacts(actor:Avatar,grip:BoneAttachment3D,hand:int) -> bool:
	# Sample exactly at the gameplay hit times, including between two 60 Hz frames.
	# The rendered sword reaches 1.09 along local +Y from the hand attachment.
	var rig:=actor.skeleton
	var hips:int=actor.motion.pelvis
	actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
	for frame in 40: actor.animate(STEP,0.)
	var height:=rig.get_bone_global_pose(hips).origin.y
	var contacts:={"slash":.14, "rising_slash":.15, "finishing_slash":.18, "heavy":.16, "thrust":.14}
	for kind:String in contacts:
		var hit:float=contacts[kind]
		actor.play_combat_pose(kind)
		actor.animate(hit*.56,0.)
		var start:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP*(Vector3.UP*1.09)
		actor.animate(hit*.44,0.)
		var palm:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
		var tip:=palm*(Vector3.UP*1.09)
		assert(is_equal_approx(actor.motion.combat.progress(),.5))
		var tolerance:=.20 if kind=="thrust" else .10
		assert(absf(tip.x)<tolerance and tip.z< -1.45 and tip.y>1.16 and tip.y<1.56 and palm.basis.y.z< -.955,
			"%s %s tip %s axis %s"%[actor.settings.gender, kind, tip, palm.basis.y])
		actor.animate(hit*.68,0.)
		var finish:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP*(Vector3.UP*1.09)
		match kind:
			"slash":
				assert(start.x>.7 and start.y>2. and finish.x< -.7 and finish.y<1.)
			"rising_slash":
				assert(start.x< -.7 and start.y<1. and finish.x>.7 and finish.y>2.)
			"finishing_slash":
				assert(start.y>2.35 and finish.x< -.3 and finish.y<.9)
				assert(height-rig.get_bone_global_pose(hips).origin.y>.07)
		actor.animate(.55 if kind in ["slash","rising_slash"] else .32,0.)
		assert(actor.motion.combat.kind.is_empty())
	return true

func check_sword_combo(actor:Avatar,grip:BoneAttachment3D,hand:int) -> bool:
	var rig:=actor.skeleton
	actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
	var hand_peak:=Vector2.ZERO
	var tip_peak:=Vector2.ZERO
	var tip_offset:=Vector3.UP*1.09
	for speed:float in [0.,3.4,6.]:
		for frame in 40: actor.animate(STEP,speed)
		var last:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
		for stroke in 3:
			var kind:String=["slash","rising_slash","finishing_slash"][stroke]
			actor.play_combat_pose(kind)
			assert(is_equal_approx(actor.motion.combat.remaining,.78 if stroke<2 else .56))
			if stroke>0:
				actor.animate(0.,speed)
				assert(last.is_equal_approx(rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP))
			# At 60 Hz each new stroke begins after 33 ticks. Compare only
			# the transition up to the next windup, excluding the cut itself.
			for frame in 33:
				actor.animate(STEP,speed)
				var palm:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
				if stroke>0 and frame<(5 if stroke==1 else 6):
					var i:=stroke-1
					hand_peak[i]=maxf(hand_peak[i],palm.origin.distance_to(last.origin))
					tip_peak[i]=maxf(tip_peak[i],(palm*tip_offset).distance_to(last*tip_offset))
				last=palm
			var end:=last*tip_offset
			if stroke==0: assert(end.x< -.55 and end.y<1.1,"%s %.1f low %s"%[actor.settings.gender,speed,end])
			if stroke==1: assert(end.x>.55 and end.y>2.,"%s %.1f high %s"%[actor.settings.gender,speed,end])
		actor.animate(STEP,speed)
		assert(actor.motion.combat.kind.is_empty())
	print("AVATAR_CHAIN ",actor.settings.gender," hand ",hand_peak," tip ",tip_peak)
	assert(hand_peak.x<.04 and hand_peak.y<.07 and tip_peak.x<.11 and tip_peak.y<.22)
	return true

func check_late_combo(actor:Avatar,hand:int) -> bool:
	# The combo lasts 1.05 s. Check re-entry both during recovery and after
	# the previous cut has returned all the way to the standing guard.
	var rig:=actor.skeleton
	var limbs:Array=actor.motion.limbs
	var tip:=Vector3.UP*1.09
	var peak:Array[Vector4]=[Vector4.ZERO,Vector4.ZERO]
	for frame in 40: actor.animate(STEP,0.)
	var feet:=[rig.get_bone_global_pose(limbs[0].foot).origin,rig.get_bone_global_pose(limbs[1].foot).origin]
	for beat in [40,44,48,60]:
		for stroke in 3:
			var last:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
			var free:=rig.get_bone_global_pose(limbs[0].hand).origin
			actor.play_combat_pose(["slash","rising_slash","finishing_slash"][stroke])
			for frame in beat:
				actor.animate(STEP,0.)
				for i in 2:
					assert(rig.get_bone_global_pose(limbs[i].foot).origin.distance_to(feet[i])<.002)
				if stroke==0 or frame>=(5 if stroke==1 else 6): continue
				var palm:=rig.get_bone_global_pose(hand)*Motion.RIGHT_WEAPON_GRIP
				var left:=rig.get_bone_global_pose(limbs[0].hand).origin
				var angle:=last.basis.get_rotation_quaternion().angle_to(palm.basis.get_rotation_quaternion())
				var change:=Vector4(last.origin.distance_to(palm.origin),(last*tip).distance_to(palm*tip),
					free.distance_to(left),rad_to_deg(angle))
				peak[stroke-1]=peak[stroke-1].max(change)
				last=palm
				free=left
	print("AVATAR_LATE_CHAIN ",actor.settings.gender," grip/tip/free/wrist ",peak)
	for p:Vector4 in peak:
		assert(p.x<.10 and p.y<.50 and p.z<.07 and p.w<24.)
	return true

func check_transitions(actor:Avatar,grip:BoneAttachment3D,hand:int,base:Vector4) -> bool:
	actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
	for frame in 25: actor.animate(STEP,0.)
	for kind in ["heavy","finishing_slash"]:
		actor.play_combat_pose(kind)
		for frame in 17: actor.animate(STEP,0.)
		var outgoing:=actor.skeleton.get_bone_global_pose(hand)
		var hips:=actor.skeleton.get_bone_global_pose(actor.motion.pelvis)
		actor.play_combat_pose("thrust")
		actor.animate(0.,0.)
		assert(actor.skeleton.get_bone_global_pose(hand).is_equal_approx(outgoing))
		assert(actor.skeleton.get_bone_global_pose(actor.motion.pelvis).is_equal_approx(hips))
	actor._next_blink=actor._blink_clock
	actor.animate(.09,0.)
	assert(is_equal_approx(expression(actor).x,1.))
	grip.hide()
	actor.animate(.25,0.)
	assert(actor.motion.combat.kind.is_empty() and expression(actor).is_equal_approx(base))
	grip.show()
	actor.motion.set_right_weapon(grip)
	for action in ["rising_slash","finishing_slash"]:
		actor.play_combat_pose(action)
		assert(actor.motion.combat.kind.is_empty())
	actor.play_combat_pose("thrust")
	assert(is_equal_approx(actor.motion.combat.remaining,.28))
	actor.animate(.28,0.)
	assert(actor.motion.combat.kind.is_empty() and expression(actor).is_equal_approx(base))
	return true

func check_airborne(actor: Avatar, control: Avatar, grip: BoneAttachment3D) -> bool:
	actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "bow")
	for frame in 60:
		actor.animate(STEP, 0.)
		control.animate(STEP, 0.)
	actor.play_combat_pose("bow_release")
	for frame in 50:
		var grounded := frame >= 36
		var velocity := 3. - 10. * frame * STEP
		actor.animate(STEP, 0., grounded, velocity)
		control.animate(STEP, 0., grounded, velocity)
		if actor.motion.airborne == 1.0:
			for bone:int in [actor.motion.pelvis, actor.motion.limbs[0].foot, actor.motion.limbs[1].foot]:
				assert(actor.skeleton.get_bone_global_pose(bone).is_equal_approx(control.skeleton.get_bone_global_pose(bone)))
		if frame == 10:
			actor.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
			assert(actor.motion.combat.kind.is_empty())
	return true
