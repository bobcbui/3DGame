extends SceneTree
## Render every cultivation catalog entry in a fixed light and record the real mesh budget.
const Catalog := preload("res://scripts/model_catalog.gd")
var catalog := Catalog.new()
var stage := Node3D.new()
var vp := SubViewport.new()
var camera := Camera3D.new()
var report: Array[Dictionary] = []
const TILE := Vector2i(256,224)
const COLS := 8
const ROWS := 4

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	vp.size = TILE
	vp.msaa_3d = Viewport.MSAA_2X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	vp.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9c8c5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("e5eaf2")
	env.environment.ambient_light_energy = .63
	stage.add_child(env)
	for i in 2:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38,-30,0) if i == 0 else Vector3(-25,155,0)
		sun.light_color = Color("fff0df") if i == 0 else Color("cce3ff")
		sun.light_energy = .83 if i == 0 else .30
		stage.add_child(sun)
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	var ids := catalog.entries.keys()
	ids.sort()
	var sheet := Image.create_empty(TILE.x*COLS,TILE.y*ROWS,false,Image.FORMAT_RGB8)
	for id: String in ids:
		if not (id.begins_with("res://games/cultivation/") or id.begins_with("model://cultivation/")): continue
		var model := catalog.instantiate_model(id,{},stage)
		if not is_instance_valid(model):
			push_error("Invalid catalog model "+id)
			quit(1)
			return
		var nodes := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D: nodes.push_front(model)
		var bounds := AABB()
		var tris := 0
		var surfaces := 0
		var vertices := 0
		var morphs := 0
		var levels := 0
		for node: MeshInstance3D in nodes:
			var mesh := node.mesh as ArrayMesh
			if not mesh: continue
			var box: AABB = node.global_transform * mesh.get_aabb()
			bounds = box if surfaces == 0 else bounds.merge(box)
			morphs += mesh.get_blend_shape_count()
			for surface: Dictionary in mesh.get("_surfaces"):
				var count := int(surface["vertex_count"])
				vertices += count
				tris += int(surface.get("index_count",count))/3
				levels += int(surface.get("lods",[]).size())/2
				surfaces += 1
		if tris <= 0 or not bounds.is_finite():
			push_error("Empty catalog model "+id)
			quit(1)
			return
		var centre := bounds.get_center()
		var direction := Vector3(.57,.30,1).normalized()
		if "_range." in id or "_walks." in id or "bracken" in id: direction=Vector3(.52,.9,1).normalized()
		var span := maxf(.035,bounds.size.length())
		camera.global_position = centre + direction*span*2.2
		camera.look_at(centre)
		var projected := camera.global_transform.affine_inverse()*bounds
		camera.size = maxf(projected.size.y, projected.size.x*TILE.y/TILE.x)*1.12
		camera.near = maxf(.002,span*.01)
		camera.far = maxf(8.0,span*5.0)
		vp.mesh_lod_threshold = .01
		for frame in 2: await RenderingServer.frame_post_draw
		var index := report.size()
		var tile := index%(ROWS*COLS)
		var photo := vp.get_texture().get_image()
		photo.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(photo,Rect2i(Vector2i.ZERO,TILE),Vector2i(tile%COLS,tile/COLS)*TILE)
		report.append({"id":id,"name":catalog.entries[id].title,"triangles":tris,"vertices":vertices,
				"surfaces":surfaces,"morphs":morphs,"lods":levels,"extent":[bounds.size.x,bounds.size.y,bounds.size.z]})
		model.free()
		if tile == ROWS*COLS-1:
			assert(sheet.save_png(folder.path_join("sheet-%02d.png"%(index/(ROWS*COLS)))) == OK)
			sheet.fill(Color("b9c8c5"))
	if report.size()%(ROWS*COLS):
		assert(sheet.save_png(folder.path_join("sheet-%02d.png"%((report.size()-1)/(ROWS*COLS)))) == OK)
	var file := FileAccess.open(folder.path_join("models.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("CULTIVATION_MODEL_REVIEW ",report.size())
	quit()
