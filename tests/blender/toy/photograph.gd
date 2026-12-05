extends SceneTree
## Render the covers from the original Blender playsets at the lobby's actual aspect ratios.
const BACKDROPS := {"cultivation":"b9e3e0","shooter":"bcdde8","harbor":"f4d4ae","runner":"efccce",
	"racing":"bddfda","defense":"c9cde4","courier":"f5d8ac","room":"b6e4ec"}

func _initialize() -> void:
	call_deferred("shoot")

func shoot() -> void:
	var stage := OS.get_cmdline_user_args()[0]
	for title: String in BACKDROPS:
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		if doc.append_from_file(stage.path_join("cover--"+title+".glb"),state)!=OK: quit(1); return
		var model := doc.generate_scene(state)
		for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				(part.mesh.surface_get_material(i) as StandardMaterial3D).vertex_color_use_as_albedo=true
		var viewport := SubViewport.new()
		viewport.size=Vector2i(1440,900) if title=="room" else Vector2i(1120,616)
		viewport.own_world_3d=true
		viewport.msaa_3d=Viewport.MSAA_4X
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		viewport.add_child(model)
		var env := Environment.new()
		env.background_mode=Environment.BG_COLOR
		env.background_color=Color(BACKDROPS[title])
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("fff5ed")
		env.ambient_light_energy=.62
		var world_light := WorldEnvironment.new()
		world_light.environment=env
		viewport.add_child(world_light)
		var key := DirectionalLight3D.new()
		key.rotation_degrees=Vector3(-53,-31,0)
		key.light_energy=.93
		key.light_color=Color("fff0da")
		key.shadow_enabled=true
		key.directional_shadow_max_distance=42
		viewport.add_child(key)
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees=Vector3(-23,142,0)
		fill.light_energy=.32
		fill.light_color=Color("dcf3ff")
		viewport.add_child(fill)
		var floor_node := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size=Vector2(160,160)
		floor_node.mesh=plane
		floor_node.position.y=-.88
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color(BACKDROPS[title])
		floor_node.material_override=mat
		viewport.add_child(floor_node)
		var cam := Camera3D.new()
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.size=8.12 if title=="room" else 6.08
		cam.position=Vector3(.1,4.85,13) if title=="room" else Vector3(6.3,5.9,11.1)
		viewport.add_child(cam)
		cam.look_at(Vector3(0,2.46,-1.0) if title=="room" else Vector3(0,.74,0))
		cam.current=true
		for frame in 4: await RenderingServer.frame_post_draw
		var output := viewport.get_texture().get_image()
		output.convert(Image.FORMAT_RGB8)
		if output.save_webp("res://assets/toy/"+title+".webp",true,.93)!=OK: quit(1); return
		viewport.queue_free()
		await process_frame
	print("TOY_COVER_PHOTOS ",BACKDROPS.size())
	quit()
