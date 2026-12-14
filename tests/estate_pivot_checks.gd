extends "res://tests/estate_evade_cast_motion_checks.gd"
## Rotate the actual roots through both first-draw and already armed casts.
## Use the local controller's turn clock, including the short blade windup.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Grip:=preload("res://games/princess/estate_weapon_grip.gd")
const MAIN:={"sword":"slash","bow":"bow_release","staff":"cast"}
var failures:=0
var count:=0

func run() -> void:
	var body:=CharacterBody3D.new()
	root.add_child(body)
	for gender:String in ["female","male"]:
		var profile:=Avatar.Profile.defaults(gender)
		if gender=="male":
			profile.merge({"body_height":62.,"body_build":85.,"wardrobe":{"top":"cream_knit","pants":"denim"}},true)
		var actor:=Avatar.spawn_in_world(body,profile,.7,1,Hybrid.new())
		for gear:String in MAIN:
			var grip:=Grip.new()
			grip.equip(actor,gear,false,"original")
			for draw:bool in [false,true]:
				var worst:=Vector4.ZERO
				var lowest:=INF
				for dt:float in [STEP,1./30.,1./120.]:
					for angle:float in [-PI*.5,PI*.5,-3.12,3.12,-1.,1.,-2.4,2.4]:
						var result:=measure(actor,grip,MAIN[gear],angle,draw,dt)
						worst=worst.max(result)
						lowest=minf(lowest,result.w)
				print("PIVOT ",gender," ",gear," draw=",draw," slide_m=",worst.x," air=",worst.y," fastest_mps=",worst.z," lower_lift=",lowest)
			grip.set_stowed(true)
			grip.free()
		actor.free()
	body.free()
	print("ESTATE_PIVOT ",count," failures=",failures)
	if failures==0: print("ESTATE_PIVOT_OK")
	quit(int(failures>0))

func measure(actor:Avatar,grip:Grip,kind:String,angle:float,draw:bool,dt:float) -> Vector4:
	var rig:=actor.skeleton
	var m:Motion=actor.motion
	var controller:=Combat.new()
	var session:={"character":actor}
	grip.set_stowed(draw)
	actor.rotation.y=.7
	for i in 18: actor.animate(.04,0.)
	var last:=[contact(rig,m.limbs[0]),contact(rig,m.limbs[1])]
	var peak:=Vector2.ZERO
	var slide:=Vector2.ZERO
	var air:=0.
	var jump:=0.
	var separation:=INF
	controller._turn_left=Combat.turn_duration(angle)
	controller._turn_to=actor.rotation.y+angle
	if draw: grip.set_stowed(false)
	actor.play_combat_pose(kind)
	var end:=float(Motion.Combat.DURATIONS[kind])
	var released:=false
	for frame in ceili((end+.08)/dt):
		controller.update_facing(session,dt)
		var before:=actor.global_transform
		actor.animate(dt,0.)
		assert(before==actor.global_transform)
		if not released and m.combat.progress()>=Motion.Combat.CONTACT:
			assert(absf(angle_difference(actor.rotation.y,controller._turn_to))<.001)
			released=true
		var support:=INF
		for i in 2:
			var p:=contact(rig,m.limbs[i])
			assert(p.is_finite() and p.y>-.001)
			peak[i]=maxf(peak[i],p.y)
			support=minf(support,p.y)
			jump=maxf(jump,p.distance_to(last[i]))
			if maxf(p.y,last[i].y)<.014:
				slide[i]+=(p-last[i]).slide(Vector3.UP).length()
			last[i]=p
		air=maxf(air,support)
		var spacing:=rig.get_bone_global_pose(m.limbs[1].foot).origin.x-rig.get_bone_global_pose(m.limbs[0].foot).origin.x
		separation=minf(separation,spacing)
	var lift:=minf(peak.x,peak.y)
	if not released or air>.007 or separation<.065 or lift<.052 or slide.length()>.020 or maxf(last[0].y,last[1].y)>.002:
		failures+=1
		print("IMBALANCE ",kind," ",draw," ",angle," rate=",roundi(1./dt)," lift=",peak," slide=",slide," separation=",separation," air=",air)
	count+=1
	return Vector4(slide.length(),air,jump/dt,lift)
