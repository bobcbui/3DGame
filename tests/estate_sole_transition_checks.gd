extends "res://tests/estate_sole_checks.gd"
## A slanted valley and its reverse. The character brakes on the seam,
## so a heel can get to the other side before the player's floor normal changes.
const GRADES:=[Vector3(.21,-.37,.41),Vector3(.21,.41,-.37)]
const AXES:=[Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK,
	Vector3(1.,0.,1.),Vector3(-1.,0.,-1.),Vector3(-1.,0.,1.),Vector3(1.,0.,-1.)]

func surface(point:Vector3,slopes:Vector3) -> Vector3:
	point.y=height(point,slopes)
	return point

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var faces:=PackedVector3Array()
	for i in GRADES.size():
		var base:=Vector3.RIGHT*22.*i
		for half:int in [-1,0]:
			var row:=Vector3.BACK*10.*half
			var a:=surface(row+Vector3.LEFT*10.,GRADES[i])+base
			var b:=surface(row+Vector3.RIGHT*10.,GRADES[i])+base
			var c:=surface(row+Vector3(-10.,0.,10.),GRADES[i])+base
			var d:=surface(row+Vector3(10.,0.,10.),GRADES[i])+base
			faces.append_array(PackedVector3Array([a,b,c,b,d,c]))
	var terrain:=ConcavePolygonShape3D.new()
	terrain.set_faces(faces)
	var shape:=CollisionShape3D.new()
	shape.shape=terrain
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var body:=CharacterBody3D.new()
	root.add_child(body)
	await physics_frame
	await physics_frame
	for gender in ["female","male"]:
		var actor:=Avatar.spawn_in_world(body,Avatar.Profile.defaults(gender),0.,1,Hybrid.new())
		var grip:=BoneAttachment3D.new()
		grip.bone_name="J_Bip_R_Hand"
		actor.skeleton.add_child(grip)
		actor.motion.set_right_weapon(grip,Vector3.UP,Vector3.ZERO,Vector3.ZERO,"sword")
		for i in GRADES.size():
			for speed in [3.65,6.2,12.8]:
				var error:=Vector4.ZERO
				for axis in AXES:
					error=error.max(brake(actor,i,speed,axis.normalized()))
				print("SOLE_BRAKE ",gender," ",i," ",speed," sink, hover, settled, jitter ",error)
				assert(error.x<.001 and error.y<.015 and error.z<.010 and error.w<.0003)
		actor.free()
	body.free()
	floor_body.free()
	print("ESTATE_SOLE_TRANSITION_OK")
	quit()

func brake(actor:Avatar,i:int,speed:float,axis:Vector3) -> Vector4:
	var rig:=actor.skeleton
	var motion:Motion=actor.motion
	var slopes:Vector3=GRADES[i]
	var base:=Vector3.RIGHT*22.*i
	var heading:=rig.global_basis.orthonormalized()*axis
	var dash:=speed>12.
	var count:=17 if dash else 52
	var point:Vector3=-heading*speed*count*STEP
	var velocity:=0.
	var error:=Vector4.ZERO
	var previous:=[Vector3.ZERO,Vector3.ZERO]
	var lead:=0 if axis.x<0. or (axis.x==0. and axis.z<0.) else 1
	motion.phase=0.
	for frame in range(-28,count+40):
		if frame==0 and dash: actor.play_dodge_pose(heading,.27)
		velocity=move_toward(velocity,speed if frame>=0 and frame<count else 0.,88.*STEP)
		point+=heading*velocity*STEP
		var grade:=slopes.y if point.z<0. else slopes.z
		motion.contact_body.position=base+surface(point,slopes)
		var before:=motion.contact_body.global_transform
		actor.animate(STEP,velocity,true,0.,0.,0.,Vector3(-slopes.x,1.,-grade).normalized())
		assert(motion.contact_body.global_transform==before)
		if frame<0: continue
		for j in 2:
			var limb:=motion.limbs[j]
			var gap:=gaps(rig,limb,base,slopes)
			var signed:=gap[gap.min_axis_index()]
			error.x=maxf(error.x,-signed)
			var cycle:=fposmod(motion.phase+.5*j,1.)
			var loaded:=frame>=15 and frame<count and limb.planted and cycle>.045 and cycle<(.18 if speed<5. else .135)
			if dash: loaded=j==lead and frame>=17 and frame<=22
			if loaded: error.y=maxf(error.y,signed)
			if frame>=count+20: error.z=maxf(error.z,absf(signed))
			if frame>=count+32: error.w=maxf(error.w,previous[j].distance_to(gap))
			previous[j]=gap
	return error
