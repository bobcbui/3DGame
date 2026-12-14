extends SceneTree
## Run the actual pursuit and bite controllers on flat and banked ground.
## Track both the centres of the pads and the lowest vertices of the toes.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const DT:=1./60.
const PAD:=Vector3(0,-.768,.075)
var passed:=0

func _initialize() -> void:
	create_timer(35,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func pursuit(kind:int,up:Vector3) -> void:
	var wolf:=Beast.new()
	wolf.setup(Vector3.ZERO,kind)
	wolf.in_vault=true
	root.add_child(wolf)
	var shape:=wolf.get_child(0) as CollisionShape3D
	var collision:=shape.transform
	var soles:Dictionary[Node3D,PackedVector3Array]={}
	for key in ["LFront","RFront","LHind","RHind"]:
		var leg:=wolf.visual.get_node(key) as Node3D
		var mesh:Mesh=leg.get_node("Geometry").mesh
		var points:=PackedVector3Array()
		for surface in mesh.get_surface_count():
			var verts:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in verts:
				if p.y<-.60: points.append(p)
		assert(not points.is_empty())
		soles[leg]=points
	var last:Dictionary[Node3D,Vector3]={}
	var contacts:=[0,0,0,0]
	var drift:=[0.,0.,0.,0.]
	var lowest:=INF
	var highest:=-INF
	var worst:=0.
	var hit:=-1
	var lift:=0.
	for i in 291:
		var section:=0 if i<80 else (1 if i<190 else (2 if i<=240 else 3))
		var yaw:=maxi(0,i-80)*.042
		if i>=190: yaw=4.62+sin((i-190)*.16)*.49
		var hero:=wolf.position+Vector3.BACK.rotated(Vector3.UP,yaw)*(20. if i<190 else 1.6)
		var damage:=wolf.step(DT,hero)
		assert(shape.transform==collision and wolf.visual.transform.is_finite())
		if damage>0:
			assert(hit<0 and wolf.visual.position.z>.18)
			hit=i
		var floor_y:=INF
		for leg in soles:
			var pose:=leg.global_transform
			var p:=pose*PAD
			if last.has(leg) and p.dot(up)<.025 and last[leg].dot(up)<.025:
				contacts[section]+=1
				drift[section]+=p.distance_to(last[leg])
				worst=maxf(worst,p.distance_to(last[leg]))
			last[leg]=p
			for v in soles[leg]: floor_y=minf(floor_y,up.dot(pose*v))
			lift=maxf(lift,p.dot(up))
		lowest=minf(lowest,floor_y)
		highest=maxf(highest,floor_y)
		await physics_frame
	for i in 4:
		assert(contacts[i]>45)
		drift[i]/=contacts[i]
		assert(drift[i]<.003)
	assert(worst<.025 and lowest>-.003 and highest<.018 and lift>.09)
	assert(hit==190+ceili(wolf.windup_duration()/DT))
	# A discontinuous guest update clears old foot anchors. Even a stale
	# non-zero speed must not keep cycling the legs after arrival.
	wolf.sample_echo(Vector3(430.,0.,-560.),1.3,4.1,.18)
	wolf.follow_echo(DT)
	for leg in soles: last[leg]=leg.global_transform*PAD
	for i in 30:
		wolf.follow_echo(DT)
		for leg in soles: assert((leg.global_transform*PAD).distance_to(last[leg])<.001)
	print("WOLF_STRIDE kind=",kind," up=",up," mean=",drift," worst=",worst,
		" ground=",Vector2(lowest,highest)," bite=",hit)
	wolf.free()
	passed+=1

func run() -> void:
	for up:Vector3 in [Vector3.UP,Vector3(.12,1,-.24).normalized()]:
		var floor_body:=StaticBody3D.new()
		var shape:=CollisionShape3D.new()
		shape.shape=WorldBoundaryShape3D.new()
		shape.shape.plane=Plane(up,0.)
		floor_body.add_child(shape)
		root.add_child(floor_body)
		await physics_frame
		for kind in [1,5]: await pursuit(kind,up)
		floor_body.free()
	assert(passed==4)
	print("ESTATE_WOLF_STRIDE_OK")
	quit()
