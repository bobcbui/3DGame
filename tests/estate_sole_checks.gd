extends SceneTree
## Measure the existing runtime sole landmarks in world metres against the
## same piecewise planes used for the physics shapes.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const STEP := 1. / 60.
const GRADE := .46
class CountedMotion extends Motion:
	var rays := 0
	func _floor_sample(point:Vector3) -> Dictionary:
		rays += 1
		return super._floor_sample(point)

const FLOORS := {
	"flat":Vector3.ZERO, "up":Vector3(0.,GRADE,GRADE), "down":Vector3(0.,-GRADE,-GRADE),
	"side":Vector3(GRADE,0.,0.), "ramp":Vector3(0.,0.,GRADE), "crest":Vector3(0.,GRADE,0.),
	"drop":Vector3(0.,0.,-GRADE), "valley":Vector3(0.,-GRADE,0.)
}

func _initialize() -> void:
	create_timer(15.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var floor_body:=StaticBody3D.new()
	root.add_child(floor_body)
	for i in FLOORS.size():
		var slopes:Vector3=FLOORS.values()[i]
		for side in [-1.,1.]:
			var grade:float=slopes.y if side<0. else slopes.z
			var basis:=Basis(Vector3.RIGHT,-atan(grade))*Basis(Vector3.BACK,atan(slopes.x))
			var box:=BoxShape3D.new()
			box.size=Vector3(6.,.25,7.)
			var shape:=CollisionShape3D.new()
			shape.shape=box
			shape.transform=Transform3D(basis,Vector3.RIGHT*i*8.+basis*Vector3(0.,-.125,side*3.5))
			floor_body.add_child(shape)
	var body:=CharacterBody3D.new()
	root.add_child(body)
	await physics_frame
	await physics_frame
	for gender in ["female","male"]:
		var instance:=Hybrid.new()
		instance.motion=CountedMotion.new()
		var actor:=Avatar.spawn_in_world(body,Avatar.Profile.defaults(gender),0.,1,instance)
		var grip:=BoneAttachment3D.new()
		grip.bone_name="J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
		print("SOLES ",gender)
		var flat:=0.
		for i in FLOORS.size():
			assert(probe(actor,i)<.006)
			var running:=probe(actor,i,6.2,.28)
			if i==0:
				# At the end of support the runner is already rolling off
				# the toe. Compare that authored lift at the same phase.
				flat=running
				assert(flat>.02 and flat<.06)
			assert(running<flat+.006)
		for i in range(4,FLOORS.size()):
			assert(probe(actor,i,3.65,.17)<.006)
			assert(sweep(actor,i))
		actor.free()
	body.free()
	floor_body.free()
	print("ESTATE_SOLES_OK")
	quit()

func height(point:Vector3,slopes:Vector3) -> float:
	return slopes.x*point.x+point.z*(slopes.y if point.z<0. else slopes.z)

func gaps(rig:Skeleton3D,limb:Motion.Limb,base:Vector3,slopes:Vector3) -> Vector3:
	var foot:=rig.get_bone_global_pose(limb.foot)
	var heel:=rig.to_global(foot*Vector3(0.,-limb.rest_ankle.y,0.))-base
	var toe:=rig.to_global(foot*Vector3(0.,-limb.rest_ankle.y,-limb.toe_length))-base
	var mid:=(heel+toe)*.5
	return Vector3(heel.y-height(heel,slopes),toe.y-height(toe,slopes),mid.y-height(mid,slopes))

func probe(actor:Avatar,i:int,speed:=3.65,start:=0.) -> float:
	var rig:=actor.skeleton
	var motion:CountedMotion=actor.motion
	var base:=Vector3.RIGHT*i*8.
	var slopes:Vector3=FLOORS.values()[i]
	var stand:=Vector3.ZERO
	var issues:=0.
	var samples:=0
	var hover:=0.
	var penetration:=0.
	motion.rays=0
	var frames:=floori(7.25/(speed*STEP))
	for frame in range(-36,frames):
		var z:float=-.156 if frame<0 else -3.3+speed*frame*STEP
		var grade:=slopes.y if z<0. else slopes.z
		var normal:=Vector3(-slopes.x,1.,-grade).normalized()
		motion.contact_body.position=base+Vector3(0.,z*grade,z)
		if frame==0: motion.phase=start
		actor.animate(STEP,speed if frame>=0 else 0.,true,0.,0.,0.,normal)
		if frame!=-1 and frame<22: continue
		for j in 2:
			var limb:=motion.limbs[j]
			var gap:=gaps(rig,limb,base,slopes)
			if frame==-1:
				stand=stand.max(gap.abs())
				continue
			var error:=gap[gap.min_axis_index()]
			penetration=maxf(penetration,-error)
			var phase:=fposmod(motion.phase+.5*j,1.)
			if not limb.planted or phase<.09 or phase>.26: continue
			samples+=1
			issues+=absf(error)
			hover=maxf(hover,error)
	assert(samples>=8)
	print(FLOORS.keys()[i]," stand ",stand," speed %.2f sink %.4f hover %.4f mean %.4f rays=%d"%[
		speed,penetration,hover,issues/samples,motion.rays])
	if i==0: assert(motion.rays==2*(frames+36))
	assert(stand[stand.max_axis_index()]<(.018 if i>=4 else .001))
	assert(penetration<.002)
	return hover

func sweep(actor:Avatar,i:int) -> bool:
	var rig:=actor.skeleton
	var motion:CountedMotion=actor.motion
	var base:=Vector3.RIGHT*i*8.
	var slopes:Vector3=FLOORS.values()[i]
	var worst:=Vector3.ZERO
	var sink:=0.
	var last:=[Vector3.ZERO,Vector3.ZERO]
	var jitter:=0.
	for n in 38:
		var z:float=-.4+.02*n
		var grade:=slopes.y if z<0. else slopes.z
		motion.contact_body.position=base+Vector3(0.,z*grade,z)
		var settle:=42 if n==0 else 14
		for k in settle:
			actor.animate(STEP,0.,true,0.,0.,0.,Vector3(-slopes.x,1.,-grade).normalized())
			if k<settle-2: continue
			for j in 2:
				var gap:=gaps(rig,motion.limbs[j],base,slopes)
				if k==settle-1:
					jitter=maxf(jitter,last[j].distance_to(gap))
					worst=worst.max(gap.abs())
					sink=maxf(sink,-gap[gap.min_axis_index()])
				last[j]=gap
	print(FLOORS.keys()[i]," sweep heel,toe,mid ",worst," sink=",sink," jitter=",jitter)
	return worst[worst.max_axis_index()]<.018 and sink<.001 and jitter<.0002
