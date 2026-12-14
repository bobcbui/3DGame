extends SceneTree
## Measure the existing model's rack and sole vertices on a small flat floor.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const DT:=1./60.
const LEGS:=["LeftFront","RightHind","RightFront","LeftHind"]

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func spawn() -> Beast:
	var stag:=Beast.new()
	stag.setup(Vector3.ZERO,4,8)
	stag.in_vault=true
	root.add_child(stag)
	return stag

func vertices(part:MeshInstance3D) -> PackedVector3Array:
	var points:=PackedVector3Array()
	for surface in part.mesh.get_surface_count():
		points.append_array(part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
	return points

func check_paint(stag:Beast,echo:Beast) -> void:
	# The field actor and its echo share paint, the original road model does not.
	var road:Node3D=Beast.SPECIES[4][1].instantiate()
	var source:MeshInstance3D=road.get_node("Geometry")
	var coat:ShaderMaterial=stag.visual.get_node("Geometry").get_active_material(0)
	assert(coat.get_shader_parameter("sky_fill")==true)
	assert(coat==echo.visual.get_node("Geometry").get_active_material(0))
	assert(coat.shader==source.get_active_material(0).shader)
	assert(source.get_active_material(0).get_shader_parameter("sky_fill")!=true)
	var crest:=stag.visual.find_child("crest_stag",true,false) as MeshInstance3D
	for i in crest.mesh.get_surface_count():
		var leaf:=crest.get_active_material(i) as ShaderMaterial
		assert(leaf.get_shader_parameter("finish")==Beast.Rig.Finish.CROWN)
	road.free()

func check_gait() -> void:
	var runner:=spawn()
	var head:=runner.visual.get_node("Head") as Node3D
	var previous:Array[Vector3]=[]
	var contacts:=0
	var skid:=0.
	var peak:=0.
	for frame in 72:
		var speed:=runner.walk_speed if frame<60 else 0.
		if frame==60: runner.warmup=runner.windup_duration()
		var before:=head.global_transform*Vector3(0.,.75,-.28)
		runner.sample_echo(runner.position+Vector3.BACK*speed*DT,0.,speed,DT)
		runner.follow_echo(DT)
		if frame==60: assert(before.distance_to(head.global_transform*Vector3(0.,.75,-.28))<.04)
		var planted:=0
		for i in LEGS.size():
			var leg:=runner.visual.get_node(LEGS[i]) as Node3D
			var sole:=leg.global_transform*Beast.Rig.StagPose.SOLE
			if sole.y<.015: planted+=1
			peak=maxf(peak,sole.y)
			if frame==0: previous.append(sole)
			elif frame>10 and frame<60 and previous[i].y<.014 and sole.y<.014:
				contacts+=1
				skid=maxf(skid,absf(sole.z-previous[i].z))
			previous[i]=sole
		assert(planted>=2)
	assert(contacts>70 and skid<.001 and peak>.11)
	print("STAG_RUN contacts=",contacts," max_skid=",skid," lift=",peak)
	runner.free()

func run() -> void:
	check_gait()
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	var stag:=spawn()
	var reference:=spawn()
	reference._stag_pose=null
	var echo:=spawn()
	check_paint(stag,echo)
	var head:=stag.visual.get_node("Head") as Node3D
	var crest:=head.find_child("crest_stag",true,false) as MeshInstance3D
	var tip:=Vector3.ZERO
	for v in vertices(crest):
		if v.y>tip.y: tip=v
	var nose:=Vector3.ZERO
	for v in vertices(head.get_node("Geometry")):
		if v.z>nose.z: nose=v
	var feet:Dictionary[MeshInstance3D,PackedVector3Array]={}
	for limb in LEGS:
		var foot:=stag.visual.get_node(limb+"/Geometry") as MeshInstance3D
		feet[foot]=vertices(foot)
	var rest:=crest.global_transform*tip
	var muzzle:=head.global_transform*nose
	var low:=INF
	var high:=-INF
	var peak:=-INF
	var peak_frame:=-1
	var impact:=-1
	for frame in 64:
		var hero:=Vector3.BACK*stag.stand_off
		var damage:=stag.step(DT,hero)
		assert(reference.step(DT,hero)==damage)
		assert(stag.transform==reference.transform and stag.velocity==reference.velocity)
		assert(stag.warmup==reference.warmup and stag.recovery==reference.recovery)
		assert(stag.telegraph.visible==reference.telegraph.visible)
		assert(stag.telegraph.global_transform==reference.telegraph.global_transform)
		if frame==0:
			echo.warmup=stag.warmup
			echo.sample_echo(stag.position,0.,0.,.1)
		echo.follow_echo(0. if frame==0 else DT)
		assert(echo.visual.position.is_equal_approx(stag.visual.position))
		assert(echo.visual.rotation.is_equal_approx(stag.visual.rotation))
		assert(echo.telegraph.visible==stag.telegraph.visible)
		var now:=crest.global_transform*tip
		if frame==0:
			assert(stag.telegraph.visible and now.distance_to(rest)<.01)
		if frame==21:
			assert((head.global_transform*nose).y<muzzle.y-.5)
		if damage:
			assert(impact<0 and not stag.telegraph.visible)
			assert(now.z-rest.z>1. and now.y<rest.y-.25)
			impact=frame
		if now.z>peak:
			peak=now.z
			peak_frame=frame
		for foot in feet:
			var leg_floor:=INF
			var pose:=foot.global_transform
			for point in feet[foot]: leg_floor=minf(leg_floor,(pose*point).y)
			low=minf(leg_floor,low)
			high=maxf(leg_floor,high)
		if frame in [5,17,28]:
			var before:=head.transform
			stag.react_to_hit(Vector3.DOWN,1.3)
			stag._process(.04)
			assert(not head.transform.is_equal_approx(before))
			stag._process(.5)
			assert(head.transform.is_equal_approx(before))
		await physics_frame
	assert(impact==ceili(stag.windup_duration()/DT) and peak_frame==impact)
	assert(low>-.001 and high<.02)
	assert(stag.visual.position.is_zero_approx() and stag.visual.rotation.is_zero_approx())
	assert(absf(head.rotation.x)<.04)
	for limb in LEGS:
		var joint:=stag.visual.get_node(limb) as Node3D
		assert(joint.basis.is_equal_approx(Basis.IDENTITY))
	# An echo that jumps across the map must not finish a stale attack.
	echo.warmup=.1
	echo.follow_echo(DT)
	echo.warmup=0.
	echo.sample_echo(Vector3(35,0,15),0.,0.,.1)
	echo.follow_echo(DT)
	assert(echo.visual.position.is_zero_approx() and echo.visual.rotation.is_zero_approx())
	print("ESTATE_STAG_POSE_OK impact=",impact," peak=",peak_frame," sole=",low,"..",high)
	stag.free()
	reference.free()
	echo.free()
	quit()
