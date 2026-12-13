extends SceneTree

const Game:=preload("res://games/princess/princess_session.gd")
const World:=Game.Estate
var game:Game
var fixture:="user://field-camera-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(75).timeout.connect(func(): quit(1))
	run.call_deferred()

func goto(p: Vector2) -> void:
	game._walk_to(game.estate.ground(p)+Vector3.UP*.075)
	game._update_location()

func start(region: int) -> void:
	goto(World.Geo.CAMPS[region])
	game._interact()
	assert(game.activities.hunt_active and game.activities.hunt_region==region)

func run() -> void:
	assert(DisplayServer.get_name()!="headless")
	assert(Game.Profile.write(Game.Profile.defaults(),fixture)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 18: await physics_frame
	start(0)
	await photograph("drink",World.Geo.DRINK+Vector2(-6,3))
	game.outings.photos.toggle()
	game.activities.reset_activities(game,false)
	start(1)
	await photograph("bask",World.Trails.BASK_BANK)
	await photograph("greet",World.Trails.WOLF_GROVE)
	game.outings.photos.toggle()
	var saved: Dictionary=game.inventory.preference("wildlife_album",{})
	assert(saved.size()==3)
	goto(game.outings.photos.FRAME_SITE+Vector2(0,1.3))
	game._interact()
	assert(game._page=="album")
	game.outings.photos.hang(saved.drink)
	var args:=OS.get_cmdline_user_args()
	if args.size()>1:
		var evidence:=FileAccess.open(args[1],FileAccess.WRITE)
		assert(evidence)
		evidence.store_string(JSON.stringify(saved.drink))
		evidence.close()
	var print_on_wall:=game.outings.photos.frame_surface
	assert(print_on_wall.visible and print_on_wall.material_override.albedo_texture.get_size()==Vector2(512,288))
	var bag:=Game.Inventory.new(fixture)
	assert(bag.preference("study_photo",{}).jpeg==saved.drink.jpeg)
	game.free()
	for path in [fixture,bag.path,fixture.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_PHOTOGRAPHY_OK real deer, snake, pair of wolves, 3 rendered JPEGs, named and dated album, study frame and reload")
	quit()

func photograph(subject: String,center: Vector2) -> void:
	var camera:=game.outings.photos
	var found:=false
	for offset:Vector2 in [Vector2(0,10.5),Vector2(-9,8),Vector2(11,1),Vector2(2,-12),Vector2(-12,0)]:
		goto(center+offset)
		if not camera.viewing: camera.toggle()
		var direction:Vector3=game.estate.ground(center)+Vector3.UP*.55-game.camera.global_position
		game.yaw=atan2(-direction.x,-direction.z)
		game.pitch=-atan2(direction.y,Vector2(direction.x,direction.z).length())
		game._update_camera(1)
		for i in 210:
			await physics_frame
			if i>6 and camera.subject()==subject: break
		if camera.subject()==subject:
			found=true
			break
	if not found:
		for animal in game._wildlings:
			print("FIELD CAMERA ",animal.kind," ",animal.observation," ",animal.position," partner ",animal.partner," visible ",camera.in_frame(animal))
	assert(found,"照片构图没有捕捉到指定行为 "+subject)
	var bearing:=game.yaw
	game.yaw+=PI
	game._update_camera(1)
	camera.capture()
	assert(not camera.pending and not game.inventory.preference("wildlife_album",{}).has(subject))
	game.yaw=bearing
	game._update_camera(1)
	await RenderingServer.frame_post_draw
	camera.capture()
	for frame in 10:
		await RenderingServer.frame_post_draw
		if not camera.pending: break
	var album:Dictionary=game.inventory.preference("wildlife_album",{})
	assert(album.has(subject),"快门未写入 "+subject)
	var shot:Dictionary=album[subject]
	assert(not shot.photographer.is_empty() and not shot.region.is_empty() and not shot.time.is_empty() and shot.crew.is_empty())
	assert(shot.at.size()==2 and camera.point(shot.at).distance_to(camera.here())<1.0)
	var bytes:=Marshalls.base64_to_raw(shot.jpeg)
	var img:=Image.new()
	assert(img.load_jpg_from_buffer(bytes)==OK and img.get_size()==Vector2i(512,288) and bytes.size()>4000)
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:
		var dir:=str(args[0])
		DirAccess.make_dir_recursive_absolute(dir)
		assert(img.save_jpg(dir.path_join(str({"drink":"角鹿饮水","bask":"溪蛇晒背","greet":"林狼相遇"}[subject])+".jpg"),.93)==OK)
	print("PHOTOGRAPHED ",subject," ",bytes.size())
