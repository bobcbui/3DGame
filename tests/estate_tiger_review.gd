extends "res://tools/render_estate_fauna.gd"
## Renderer check using the live actor, bestiary camera and estate light rig.
## Pass -- <label> [portrait] to write a single-cell candidate atlas to build/.
const Lighting := preload("res://games/princess/estate_lighting.gd")
const TEMP := "res://build/white-crag/"
const ATLAS := "res://games/princess/assets/fauna/portraits.webp"

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Tiger review requires a graphics driver")
		quit(1)
		return
	var args:=OS.get_cmdline_user_args()
	var prefix:String=args[0].validate_filename()+"-" if args else ""
	assert(DirAccess.make_dir_recursive_absolute(TEMP)==OK)
	build_stage()
	var tiger:=Monster.new()
	tiger.setup(Vector3.ZERO, Monster.TIGER, 18)
	scene.add_child(tiger)
	tiger.in_vault=true
	tiger.phase=.58
	tiger.pose_tiger(.85)
	frame(tiger,Monster.TIGER)
	for i in 3: await RenderingServer.frame_post_draw
	var shot:=board.get_texture().get_image()
	assert(shot.save_png(TEMP+prefix+"bestiary.png")==OK)
	if "portrait" in args: await _portrait(shot)
	var tris:=0
	var surfaces:=0
	for part:MeshInstance3D in tiger.visual.find_children("*","MeshInstance3D",true,false):
		var count:=0
		for j in part.mesh.get_surface_count():
			var ar:=part.mesh.surface_get_arrays(j)
			count+=(ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX] else ar[Mesh.ARRAY_VERTEX].size())/3
		tris+=count
		surfaces+=part.mesh.get_surface_count()
		print(part.get_parent().name, "/",part.name," triangles ",count)
	print("TIGER_GEOMETRY ",tris," triangles ",surfaces," surfaces")
	assert(tris>0 and tris<=33326 and surfaces<=26)
	assert(is_instance_valid(tiger.tiger_tail) and is_instance_valid(tiger.tiger_head) and tiger.tiger_legs.size()==4)
	assert(is_equal_approx(tiger.visual.scale.x,1.46))
	for pose in [Monster.TigerMove.WARN,Monster.TigerMove.POUNCE,Monster.TigerMove.EXPOSED,Monster.TigerMove.STALK]:
		tiger.tiger_move=pose
		tiger.tiger_time=.23
		tiger.pose_tiger(0.)
		for limb in tiger.tiger_legs: assert(limb.global_transform.is_finite())
	fill.hide()
	rim.hide()
	ground.hide()
	var lighting:=Lighting.new()
	scene.add_child(lighting)
	var env:Environment=scene.get_child(0).environment
	lighting.setup(env,key,[])
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	board.size=Vector2i(820,510)
	for angle in ["face","profile","field","side","moon","night","pounce"]:
		lighting.apply(23. if angle in ["night","moon"] else 12.,Vector3.ZERO)
		var pos:=Vector3(.2,2.45,4.7)
		var focus:=Vector3(0,2.27,1.87)
		camera.fov=36.
		match angle:
			"profile":
				pos=Vector3(-2.2,2.56,4.16)
			"field","night":
				pos=Vector3(-4.4,2.85,7.25)
				focus=Vector3(0,1.40,.53)
				camera.fov=42.
			"side":
				pos=Vector3(7.7,2.75,2.05)
				focus=Vector3(0,1.39,-.08)
			"pounce":
				tiger.tiger_move=Monster.TigerMove.POUNCE
				tiger.tiger_time=Monster.POUNCE_SECONDS*.5
				tiger.pose_tiger(0.)
				pos=Vector3(-5.2,2.56,5.63)
				focus=Vector3(0,2.23,.21)
				camera.fov=42.
		camera.position=pos
		camera.look_at(focus)
		for i in 3: await RenderingServer.frame_post_draw
		assert(board.get_texture().get_image().save_png(TEMP+prefix+angle+".png")==OK)
	print("ESTATE_TIGER_REVIEW_OK")
	quit()

func _portrait(shot:Image) -> void:
	var cell:=Fauna.portrait_rect(Monster.TIGER)
	var page:=SubViewport.new()
	page.size=cell.size
	page.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var tile:=TextureRect.new()
	tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tile.texture=ImageTexture.create_from_image(shot)
	tile.size=cell.size
	tile.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	page.add_child(tile)
	for i in 2: await RenderingServer.frame_post_draw
	var preview:=page.get_texture().get_image()
	var before:=Image.new()
	var read_error:=before.load_webp_from_buffer(FileAccess.get_file_as_bytes(ATLAS))
	assert(read_error==OK)
	assert(before.get_size()==Fauna.atlas_size())
	preview.convert(before.get_format())
	var atlas:=before.duplicate() as Image
	atlas.blit_rect(preview, Rect2i(Vector2i.ZERO,cell.size),cell.position)
	var write_error:=atlas.save_webp(TEMP+"portraits.webp",false,.93)
	assert(write_error==OK)
	var after:=Image.new()
	read_error=after.load_webp_from_buffer(FileAccess.get_file_as_bytes(TEMP+"portraits.webp"))
	assert(read_error==OK)
	assert(after.get_size()==before.get_size())
	var changed:=[]
	for i in Fauna.SPECIES.size():
		var rect:=Fauna.portrait_rect(i)
		if after.get_region(rect).get_data()!=before.get_region(rect).get_data(): changed.append(i)
	assert(changed.is_empty() or changed==[Monster.TIGER])
	after.blit_rect(before,cell,cell.position)
	assert(after.get_data()==before.get_data())
	print("TIGER_ATLAS_CHANGED ",changed)
	page.free()
