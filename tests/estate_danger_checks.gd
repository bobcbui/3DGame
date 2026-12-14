extends SceneTree
## Measure the melee cue on known backgrounds without loading an entire world.
const Danger := preload("res://games/princess/assets/estate_danger.gdshader")
const SIZE := 512
const PATH := "res://build/estate-danger/"

func _initialize() -> void:
	review.call_deferred()

func review() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("This check requires a renderer.")
		quit(1)
		return
	assert(DirAccess.make_dir_recursive_absolute(PATH)==OK)
	var view:=SubViewport.new()
	view.size=Vector2i(SIZE,SIZE)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	view.add_child(world)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=10.
	camera.position.y=9.
	camera.rotation.x=-PI*.5
	camera.current=true
	view.add_child(camera)
	var rings:Array[MeshInstance3D]=[]
	for x:float in [0.,-1.,1.]:
		var surface:=MeshInstance3D.new()
		var plane:=PlaneMesh.new()
		plane.size=Vector2.ONE*6.10
		surface.mesh=plane
		var paint:=ShaderMaterial.new()
		paint.shader=Danger
		surface.material_override=paint
		surface.position=Vector3(x,.16,absf(x)*.16)
		surface.rotation.y=atan2(-x,2.65-.16*absf(x))
		view.add_child(surface)
		rings.append(surface)
	for light in ["day","night"]:
		world.environment.background_color=Color("69a136") if light=="day" else Color("12223b")
		rings[1].hide()
		rings[2].hide()
		for stage in 3:
			rings[0].material_override.set_shader_parameter("progress",[.04,.50,.988][stage])
			for i in 2: await RenderingServer.frame_post_draw
			var img:=view.get_texture().get_image()
			var bg:=img.get_pixel(0,0)
			# A radius of 3.05 m projects to 156.16 px. Neither the clock
			# nor its interior haze may spill beyond the actual impact.
			assert(img.get_pixel(256,413)==bg)
			assert(img.get_pixel(256,411).r>bg.r+.38)
			if stage==0: assert(img.get_pixel(256,411).g<img.get_pixel(256,101).g)
			if stage==2: assert(img.get_pixel(256,411).g>bg.g+.14)
			assert(img.save_png(PATH+light+"-"+str(stage)+".png")==OK)
		for i in rings.size():
			rings[i].show()
			rings[i].material_override.set_shader_parameter("progress",[.34,.49,.57][i])
		for i in 2: await RenderingServer.frame_post_draw
		var img:=view.get_texture().get_image()
		assert(absf(img.get_pixel(256,256).r-img.get_pixel(0,0).r)<.16)
		assert(img.save_png(PATH+light+"-pack.png")==OK)
	view.free()
	print("ESTATE_DANGER_OK")
	quit()
