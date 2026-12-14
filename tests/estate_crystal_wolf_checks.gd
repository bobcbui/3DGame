extends SceneTree

const Beast:=preload("res://games/princess/princess_wildling.gd")
const STEP:=1./60.
const PAD:=Vector3(0,-.768,.075)

func _initialize() -> void:
	create_timer(20,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func spawn(kind:int) -> Beast:
	var animal:=Beast.new()
	animal.setup(Vector3.ZERO,kind)
	animal.in_vault=true
	root.add_child(animal)
	return animal

func run() -> void:
	var plain:=spawn(1)
	assert(not plain.visual.has_meta("wolf_pose"))
	assert(not plain.visual.has_node("WolfMask/FrostMark"))
	var original:=plain.visual.get_node("WolfMask/Geometry") as MeshInstance3D
	var original_coat:=original.get_active_material(0)
	var original_eye:=original.get_active_material(1)
	var actor:=spawn(5)
	var model:=actor.visual
	var face:=model.get_node("WolfMask/Geometry") as MeshInstance3D
	assert(face.mesh!=original.mesh and face.mesh.get_surface_count()==2)
	assert(face.transform==original.transform)
	assert((face.get_aabb().size-original.get_aabb().size).length()<.002)
	var head_triangles:=0
	for i in face.mesh.get_surface_count():
		head_triangles+=face.mesh.surface_get_array_index_len(i)/3
		var surface:=face.get_active_material(i) as ShaderMaterial
		assert(surface and surface.shader==Beast.Rig.WOLF_COAT)
		var illuminated:bool=surface.get_shader_parameter("eyes")==true
		assert(illuminated==(face.mesh.surface_get_material(i).resource_name=="Eye"))
	assert(head_triangles>0 and head_triangles<=13344)
	assert(original.get_active_material(0)==original_coat and original.get_active_material(1)==original_eye)
	assert(model.get_node("Geometry").mesh==plain.visual.get_node("Geometry").mesh)
	assert(model.get_node("Geometry").get_active_material(0)!=plain.visual.get_node("Geometry").get_active_material(0))
	plain.free()
	var crest:=model.get_node("WolfMask/FrostMark") as MeshInstance3D
	var mantle:=model.find_child("Mantle",true,false) as MeshInstance3D
	assert(crest and mantle and mantle.mesh.get_surface_count()==2)
	var triangles:=0
	for part:MeshInstance3D in [mantle,crest]:
		for i in part.mesh.get_surface_count():
			var arrays:=part.mesh.surface_get_arrays(i)
			assert(arrays[Mesh.ARRAY_COLOR] and arrays[Mesh.ARRAY_TEX_UV])
			triangles+=arrays[Mesh.ARRAY_INDEX].size()/3
			var mat:=part.get_active_material(i) as ShaderMaterial
			assert(mat)
			if part.mesh.surface_get_material(i).resource_name=="Runes":
				assert(mat.shader==Beast.Rig.WOLF_CRYSTAL and mat==crest.get_active_material(0))
	assert(triangles<2800)
	var shape:=actor.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
	assert(shape and is_equal_approx(shape.shape.radius,.34*1.25))
	var collision:=shape.transform
	var left:=model.get_node("LFront") as Node3D
	var right:=model.get_node("RFront") as Node3D
	var crest_local:=crest.transform
	var worst_slip:=0.
	for speed:float in [1.,4.7]:
		var planted:=0
		var previous:Vector3
		for i in 180:
			Beast.Rig.pose_wolf(model,STEP,0.,speed)
			var a:=left.global_transform*PAD
			var b:=right.global_transform*PAD
			assert(absf(minf(a.y,b.y))<.025,"Neither paw is planted")
			if i>30 and a.y<.017 and previous.y<.017:
				planted+=1
				worst_slip=maxf(worst_slip,absf(a.z-previous.z+speed*STEP))
			previous=a
		assert(planted>38)
	assert(worst_slip<.003)
	# Run the real attack and its remote pose against the same flat floor.
	var floor_body:=StaticBody3D.new()
	var floor_collider:=CollisionShape3D.new()
	floor_collider.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(floor_collider)
	root.add_child(floor_body)
	var echo:=spawn(5)
	assert(echo.visual.get_node("WolfMask/Geometry").mesh==face.mesh)
	echo.echo_position=Vector3.ZERO
	echo.collision_layer=0
	await physics_frame
	await physics_frame
	var recoil:=0.
	var strike:=0.
	var hits:=0
	for i in 53:
		var hit:=actor.step(STEP,Vector3.BACK*2.)
		if i==0: echo.warmup=actor.warmup+STEP
		echo.follow_echo(STEP)
		assert(is_equal_approx(echo.visual.position.z,model.position.z))
		recoil=minf(recoil,model.position.z)
		if hit>0:
			hits+=1
			strike=model.position.z
		assert(shape.transform==collision and crest.transform==crest_local)
		await physics_frame
	assert(hits==1 and recoil<-.1 and strike>.23 and is_zero_approx(model.position.z))
	print("CRYSTAL_WOLF_OK head_triangles=",head_triangles," mantle_triangles=",triangles," worst_slip_m=",worst_slip,
		" coil_m=",recoil," strike_m=",strike)
	actor.free()
	echo.free()
	floor_body.free()
	quit()
