extends SceneTree
## Cross the same four-metre terrain triangles in both directions. A single
## plane cannot span the crest, the V-shaped low point and the side slope.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const DT:=1./60.
const FIELD_Z:=-650.
const HEIGHTS:=[0.,0.,1.04,-.16,-.4,.48,0.]
var passed:=0

func _initialize() -> void:
	create_timer(45,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func height(x:float,z:float) -> float:
	var s:=(z-FIELD_Z)*.25+3.
	var i:=clampi(floori(s),0,5)
	return x*.065+lerpf(HEIGHTS[i],HEIGHTS[i+1],s-i)

func terrain() -> void:
	var faces:=PackedVector3Array()
	for i in 6:
		for q:Vector2 in [Vector2(-1,0),Vector2(1,0),Vector2(-1,1),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
			var z:=FIELD_Z+4.*(i+q.y-3.)
			var x:=q.x*18.
			faces.append(Vector3(x,height(x,z),z))
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=ConcavePolygonShape3D.new()
	shape.shape.backface_collision=true
	shape.shape.set_faces(faces)
	floor_body.add_child(shape)
	root.add_child(floor_body)

func wolf(kind:int,travel:float) -> Beast:
	var b:=Beast.new()
	var z:=FIELD_Z-9.*travel
	b.setup(Vector3(0,height(0,z),z),kind)
	if travel<0.: b.rotation.y=PI
	root.add_child(b)
	return b

func run_course(kind:int,travel:float,stop:float) -> void:
	var b:=wolf(kind,travel)
	var control:=wolf(kind,travel)
	control._wolf_pose=null
	var soles:Dictionary[Node3D,PackedVector3Array]={}
	for key in ["LFront","RFront","LHind","RHind"]:
		var leg:=b.visual.get_node(key) as Node3D
		var mesh:Mesh=leg.get_node("Geometry").mesh
		var pads:=PackedVector3Array()
		for s in mesh.get_surface_count():
			var vertices:PackedVector3Array=mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for p in vertices:
				if p.y<-.61: pads.append(p)
		soles[leg]=pads
	var low:=INF
	var high:=-INF
	var second:=-INF
	var max_pitch:=0.
	var last:=Vector3.UP
	var first:=-1
	var hit:=-1
	var queries:=0
	var frames:=0
	for i in 370:
		var hero:=b.position+Vector3.BACK*(8.*travel)
		if (b.position.z-FIELD_Z)*travel>=stop and first<0: first=i
		if first>=0: hero=b.position+Vector3.BACK.rotated(Vector3.UP,.72*sin((i-first)*.16))*1.3*travel
		var damage:=b.step(DT,hero)
		var original:=control.step(DT,hero)
		assert(damage==original and b.transform==control.transform and b.warmup==control.warmup)
		if damage>0:
			assert(hit<0)
			hit=i
		assert(b.is_on_floor() and b._wolf_pose._ground)
		queries+=b._wolf_pose._ground.queries
		frames+=1
		var foot_a:=INF
		var foot_b:=INF
		for leg in soles:
			var foot:=INF
			var pose:=leg.global_transform
			for p in soles[leg]:
				var v:=pose*p
				foot=minf(foot,v.y-height(v.x,v.z))
			if foot<foot_a:
				foot_b=foot_a
				foot_a=foot
			else: foot_b=minf(foot_b,foot)
		var up:=b.visual.global_basis.y.normalized()
		if i>0: max_pitch=maxf(max_pitch,rad_to_deg(up.angle_to(last)))
		last=up
		low=minf(low,foot_a)
		high=maxf(high,foot_a)
		second=maxf(second,foot_b)
		await physics_frame
		if first>=0 and i>=first+48: break
	print("WOLF_TERRAIN ",kind," direction=",travel," stop=",stop," ground=",Vector2(low,high),
		" second=",second," degrees/frame=",max_pitch," rays/frame=",float(queries)/frames)
	assert(first>0 and hit-first==ceili(b.windup_duration()/DT))
	assert(low>-.012 and high<.02 and second<.035 and max_pitch<5.)
	assert(queries>0 and float(queries)/frames<2.25)
	b.free()
	control.free()
	passed+=1

func check_range() -> void:
	var observer:=CharacterBody3D.new()
	observer.collision_layer=0
	root.add_child(observer)
	var counts:=[]
	for distance:float in [8.,13.,16.,22.]:
		var b:=wolf(5,1.)
		b.place_in_field(0,observer)
		var queries:=0
		for i in 90:
			# The remote target stays close even when the local viewer is far.
			observer.position=b.position+Vector3.RIGHT*distance
			b.step(DT,b.position+Vector3.BACK*8.)
			if b._wolf_pose._ground: queries+=b._wolf_pose._ground.queries
			await physics_frame
		counts.append(queries)
		b.free()
	observer.free()
	assert(counts[0]>counts[1] and counts[1]>counts[2] and counts[2]>0 and counts[3]==0)
	print("WOLF_TERRAIN range rays/90 frames=",counts)
	passed+=1

func run() -> void:
	terrain()
	await physics_frame
	for kind in [1,5]:
		await run_course(kind,1.,7.9)
		await run_course(kind,-1.,7.9)
		await run_course(kind,1.,-4.06)
	await check_range()
	assert(passed==7)
	print("ESTATE_WOLF_TERRAIN_OK")
	quit()
