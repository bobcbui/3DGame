extends "res://tests/estate_wolf_terrain_checks.gd"

## Exercise the same collision triangles as the wolf tests, using the actual
## split hoof vertices rather than a single centre joint.
func sole_points(stag:Beast) -> Dictionary[Node3D,PackedVector3Array]:
	var soles:Dictionary[Node3D,PackedVector3Array]={}
	for key in ["LeftFront","RightHind","RightFront","LeftHind"]:
		var leg:=stag.visual.get_node(key) as Node3D
		var mesh:Mesh=leg.get_node("Geometry").mesh
		var points:=PackedVector3Array()
		for s in mesh.get_surface_count():
			var vertices:PackedVector3Array=mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for p in vertices:
				if p.y<-.61: points.append(p)
		soles[leg]=points
	return soles

func floor_error(soles:Dictionary[Node3D,PackedVector3Array]) -> Vector3:
	var first:=INF
	var second:=INF
	var highest:=-INF
	for leg in soles:
		var foot:=INF
		var pose:=leg.global_transform
		for p in soles[leg]:
			var v:=pose*p
			foot=minf(foot,v.y-height(v.x,v.z))
		if foot<first:
			second=first
			first=foot
		else: second=minf(second,foot)
		highest=maxf(highest,foot)
	return Vector3(first,second,highest)

func check_slope(travel:float,stop:float) -> void:
	var b:=wolf(4,travel)
	var control:=wolf(4,travel)
	control._stag_pose=null
	var soles:=sole_points(b)
	var low:=INF
	var high:=-INF
	var second:=-INF
	var still:=-INF
	var max_pitch:=0.
	var last:=Vector3.UP
	var first:=-1
	var hit:=-1
	var queries:=0
	var frames:=0
	for i in 370:
		var hero:=b.position+Vector3.BACK*(8.*travel)
		if (b.position.z-FIELD_Z)*travel>=stop and first<0: first=i
		if first>=0: hero=b.position+Vector3.BACK.rotated(Vector3.UP,.72*sin((i-first)*.16))*b.stand_off*travel
		var damage:=b.step(DT,hero)
		var original:=control.step(DT,hero)
		assert(damage==original and b.transform==control.transform and b.warmup==control.warmup)
		if damage>0:
			assert(hit<0)
			hit=i
		assert(b.is_on_floor() and b._stag_pose._ground)
		queries+=b._stag_pose._ground.queries
		frames+=1
		var error:=floor_error(soles)
		var up:=b.visual.global_basis.y.normalized()
		if i>0: max_pitch=maxf(max_pitch,rad_to_deg(up.angle_to(last)))
		last=up
		low=minf(low,error.x)
		high=maxf(high,error.x)
		second=maxf(second,error.y)
		if first>=0 and i>=first+9: still=maxf(still,error.z)
		await physics_frame
		if first>=0 and i>=first+48: break
	print("STAG_TERRAIN direction=",travel," stop=",stop," ground=",Vector2(low,high),
		" second=",second," still=",still," degrees/frame=",max_pitch," rays/frame=",float(queries)/frames)
	assert(first>0 and hit-first==ceili(b.windup_duration()/DT))
	assert(low>-.006 and high<.02 and second<.035 and still<.023)
	assert(max_pitch<5. and queries>0 and float(queries)/frames<2.4)
	b.free()
	control.free()

func check_detail() -> void:
	var observer:=CharacterBody3D.new()
	observer.collision_layer=0
	root.add_child(observer)
	var counts:=[]
	for distance:float in [8.,13.,16.,22.]:
		var b:=wolf(4,1.)
		b.place_in_field(0,observer)
		var queries:=0
		for i in 90:
			observer.position=b.position+Vector3.RIGHT*distance
			b.step(DT,b.position+Vector3.BACK*8.)
			if b._stag_pose._ground: queries+=b._stag_pose._ground.queries
			await physics_frame
		counts.append(queries)
		b.free()
	observer.free()
	print("STAG_TERRAIN range rays/90 frames=",counts)
	assert(counts[0]>counts[1] and counts[1]>counts[2] and counts[2]>0 and counts[3]==0)

func check_echo() -> void:
	var b:=wolf(4,1.)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var soles:=sole_points(b)
	var low:=INF
	var high:=-INF
	var second:=-INF
	var still:=-INF
	var hits:=0
	var stopped:=0
	for i in 295:
		if i%9==0:
			var z:=FIELD_Z-9.+minf(15.,i*DT*b.walk_speed)
			var at:=Vector3(0.,height(0.,z),z)
			b.sample_echo(at,0.,b.walk_speed if i<216 else 0.,.15)
		camera.position=b.position+Vector3(2.,2.,-3.)
		b.follow_echo(DT)
		var error:=floor_error(soles)
		var sample:=b._stag_pose._ground
		assert(sample)
		hits+=sample.queries
		low=minf(low,error.x)
		high=maxf(high,error.x)
		second=maxf(second,error.y)
		if i>240:
			still=maxf(still,error.z)
			stopped+=sample.queries
		await physics_frame
	print("STAG_REPLAY ground=",Vector2(low,high)," second=",second," still=",still," rays/frame=",hits/295.," stopped=",stopped)
	assert(low>-.006 and high<.02 and second<.035 and still<.023)
	assert(stopped==0 and hits>0 and hits<295*2)
	# A map jump releases every previous landing, including the smoothed tilt.
	b._echo_normal=Vector3(.24,.95,.08).normalized()
	b.sample_echo(b.position+Vector3.RIGHT*40.,0.,0.,.15)
	b.follow_echo(DT)
	assert(not b._stag_pose._ground and b.visual.position.is_zero_approx())
	assert(b.visual.rotation.is_zero_approx())
	camera.free()
	b.free()

func check_empty() -> void:
	var b:=wolf(4,1.)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var drift:=0.
	var rays:=0
	for i in 50:
		var at:=Vector3(0.,1.-.035*i,FIELD_Z)
		camera.position=at+Vector3.DOWN*2.
		b.sample_echo(at,0.,0.,DT)
		b.follow_echo(DT)
		if b._stag_pose._ground: rays+=b._stag_pose._ground.queries
		drift=maxf(drift,b.visual.position.length())
		await physics_frame
	assert(drift<.001 and rays<=4)
	print("STAG_EMPTY height drift=",drift," rays=",rays)
	camera.free()
	b.free()

func run() -> void:
	await check_empty()
	terrain()
	await physics_frame
	for travel in [1.,-1.]:
		await check_slope(travel,7.9)
		await check_slope(travel,-4.06)
		await check_slope(travel,.02)
	await check_detail()
	await check_echo()
	print("ESTATE_STAG_TERRAIN_OK")
	quit()
