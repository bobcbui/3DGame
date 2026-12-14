extends SceneTree
## Lightweight comparison with the same actor materials and outdoor light as the playable estate.
const Characters := preload("res://engine/character/character_factory.gd")
const Lighting := preload("res://games/princess/estate_lighting.gd")
const OUTPUT := "res://build/estate-portrait/"

func _initialize() -> void:
	review.call_deferred()

func review() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Portrait review requires a renderer")
		quit(1)
		return
	var args:=OS.get_cmdline_user_args()
	var prefix:String=args[0].validate_filename()+"-" if args else ""
	assert(DirAccess.make_dir_recursive_absolute(OUTPUT)==OK)
	var view:=SubViewport.new()
	view.size=Vector2i(720,420)
	view.msaa_3d=Viewport.MSAA_2X
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world:=Node3D.new()
	view.add_child(world)
	var sky:=WorldEnvironment.new()
	sky.environment=Environment.new()
	world.add_child(sky)
	var sun:=DirectionalLight3D.new()
	world.add_child(sun)
	var lighting:=Lighting.new()
	world.add_child(lighting)
	lighting.setup(sky.environment,sun,[])
	var orbit:=Node3D.new()
	world.add_child(orbit)
	var camera:=Camera3D.new()
	orbit.add_child(camera)
	camera.current=true
	camera.fov=31.
	var factory:=Characters.new()
	var actors:Array[Node3D]=[]
	for gender in ["female","male"]:
		var actor:=factory.spawn(orbit,Characters.Profile.defaults(gender))
		assert(actor.get("sculpted") and actor.outdoor_fabric)
		actor.position.x=-.20 if actors.is_empty() else .20
		actor.position.y=1.8-actor.eye_y*actor.model.scale.y*actor.scale.y
		for frame in 8: actor.animate(1./60.)
		actors.append(actor)
	for shot in [["day",12.,0.],["sunset",16.7,.22],["backlit",12.,0.],["night",23.,-.18],
			["rear",16.7,PI],["field",12.,.24],["field-night",23.,.24]]:
		var field:bool=shot[0].begins_with("field")
		orbit.rotation.y=PI if shot[0]=="backlit" else 0.
		camera.position=Vector3(0.,1.565,2.1) if shot[0]=="rear" else Vector3(0.,1.78,.93)
		if field:
			camera.position=Vector3(0.,1.05,4.4)
			camera.fov=45.
		for actor in actors:
			actor.rotation.y=shot[2]
			if field: actor.position.x=signf(actor.position.x)*.72
		lighting.apply(shot[1],camera.global_position)
		for frame in 4: await RenderingServer.frame_post_draw
		var img:=view.get_texture().get_image()
		assert(img and img.get_size()==view.size)
		assert(img.save_png(OUTPUT+prefix+shot[0]+".png")==OK)
	view.free()
	print("ESTATE_PORTRAIT_REVIEW_OK")
	quit()
