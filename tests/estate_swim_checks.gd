extends "res://tests/estate_combat_playtest.gd"
## Replay movement through the actual streamed banks and collision bodies.
## With a display, pass an output directory and optionally 'night' or 'male'.

const Geo:=Game.Estate.Geo
var transitions:=0

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	folder=args[0] if args.size() else "res://build/estate-playtest/swim"
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	var profile:=Game.Profile.defaults("male" if "male" in args else "female")
	assert(Game.Profile.write(profile,file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game.estate.clock.follow_host(21. if "night" in args else 15.45)
	game.indoors=false
	game._sync_weapon_visibility()
	game._focused=true
	game._sync_lock()
	game.distance=3.25
	if "frames" in args:
		await swim_movie()
	else:
		if "preview" not in args: await cove()
		await landings()
		if "preview" not in args:
			await edges()
			check_samples()
	print("ESTATE_SWIM_OK ",transitions," transitions")
	game.free()
	quit()

func place(site:Vector2, angle:float, height:float=NAN) -> void:
	if is_nan(height): height=Geo.floor_at(site)+.08
	game._walk_to(Vector3(site.x,height,site.y),angle)
	game.pitch=.26
	game._update_camera(1.)
	for i in 24: await physics_frame

func travel(frames:int) -> void:
	for i in frames:
		var before:=game.player.position
		var wet:=game.swim.active
		await physics_frame
		frame+=1
		if wet!=game.swim.active:
			transitions+=1
			print("TIDAL change ",game.swim.active," at ",game.player.position)
		assert(game.player.position.distance_to(before)<.40,"unexpected movement %s -> %s"%[before,game.player.position])
		if game.swim.active:
			assert(not game.weapon_hand.visible and not game._skills_ready())
			assert(game.camera.position.y>game.swim.level+.1)

func view(label:String) -> void:
	print("TIDAL ",label," ",game.player.position," swimming ",game.swim.active," depth ",game.swim.depth," speed ",game.player.velocity)
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.95)==OK)

func swim_movie() -> void:
	await place(Vector2(55,211),0.)
	assert(DirAccess.make_dir_recursive_absolute(folder.path_join("frames"))==OK)
	RenderingServer.frame_post_draw.connect(record_frame)
	press("S",true)
	press("Shift",true)
	await travel(150)
	press("S",false)
	press("Shift",false)
	await travel(69)
	assert(game.swim.active and not game.hud._gear.visible)
	press("W",true)
	await travel(60)
	press("Shift",true)
	await travel(140)
	press("W",false)
	press("Shift",false)
	await travel(46)
	await RenderingServer.frame_post_draw
	RenderingServer.frame_post_draw.disconnect(record_frame)
	assert(not game.swim.active and game.hud._gear.visible and transitions==2)
	print("SWIM_MOVIE_END ",frame," ",game.player.position)

func cove() -> void:
	await place(Vector2(-23,82),PI)
	assert(not game.swim.active and game.player.is_on_floor())
	press("W",true)
	await travel(74)
	await view("wade")
	assert(game._wading_depth()>.1 and not game.swim.active)
	await travel(186)
	await view("cruise")
	assert(game.swim.active and game.player.position.z>91.)
	assert(not game.hud._gear.visible and not game.hud._skills[0].is_visible_in_tree())
	assert(not Game.Travel._safe(Vector2(game.player.position.x,game.player.position.z)))
	press("W",false)
	game.pitch=-.29
	await travel(75)
	await view("idle")
	assert(game.player.velocity.slide(Vector3.UP).length()<.05)
	var draft:=Game.Swimming.DRAFT*Game.Profile.height_factor(game.character_data)
	assert(absf(game.player.position.y-(Geo.LAKE_LEVEL-draft))<.07)
	assert(Game.Room._position_allowed(game.player.position,0))
	assert(not Game.Room._position_allowed(game.player.position,1))
	press("E",true)
	press("E",false)
	assert(game.combat.held_slot<0)
	game.pitch=.24
	game.yaw=0.
	press("Shift",true)
	press("W",true)
	await travel(280)
	press("W",false)
	press("Shift",false)
	await view("bank")
	assert(not game.swim.active and game.player.is_on_floor() and game.player.position.z<83.)
	assert(game.weapon_hand.visible and transitions==2)

func landings() -> void:
	await place(Vector2(-55,188),PI*.5,-.94)
	assert(game.swim.active)
	game.pitch=.16
	press("W",true)
	press("Shift",true)
	await travel(55)
	await view("castle")
	assert(game.player.velocity.slide(Vector3.UP).length()>4.)
	game.pitch=.52
	await travel(58)
	await view("stroke")
	await travel(185)
	await view("castle-bank")
	assert(game.player.position.x< -71. and not game.swim.active)
	press("Shift",false)
	press("W",false)
	await place(Vector2(55,224),0.,-.94)
	press("W",true)
	press("Shift",true)
	await travel(54)
	await view("island")
	await travel(166)
	press("W",false)
	press("Shift",false)
	await travel(20)
	await view("beach")
	assert(game.player.position.z<213. and game.player.is_on_floor() and not game.swim.active)

func edges() -> void:
	# Cross the old estate whitelist on a continuous strip of dry ground.
	await place(Vector2(171,-200),-PI*.5)
	press("W",true)
	await travel(170)
	press("W",false)
	assert(game.player.position.x>179. and not game.swim.active)
	assert(Game.Travel.save(game.inventory,game.player.position,game.yaw))
	var dry:=Game.Travel.restore(game.inventory,0.)
	assert(dry and dry.site().distance_to(Vector2(game.player.position.x,game.player.position.z))<.01)
	var edge:=Geo.BOUNDS.end-Vector2(1.5,52.)
	await place(edge,-PI*.5,Geo.surface_water(edge)+3.)
	press("W",true)
	await travel(120)
	press("W",false)
	await view("ocean")
	assert(game.swim.active and game.player.position.x>edge.x)
	assert(game.player.position.x<Geo.BOUNDS.end.x)
	assert(Game.Room._position_allowed(game.player.position,0))
	assert(not Game.Travel.save(game.inventory,game.player.position,game.yaw))
	assert(Game.Travel.restore(game.inventory,0.).site()==dry.site())

func check_samples() -> void:
	var test:=Game.Swimming.new()
	for size:float in [.85,1.,1.15]:
		test.sample(Vector3(-55,8.,188),false,size)
		assert(not test.active)
		test.sample(Vector3(-55,.4-1.34*size,188),false,size)
		assert(test.active)
		test.sample(Vector3(-55,3.,188),false,size)
		assert(not test.active)
	var basin:Vector3=Game.Caves.origin+Vector3(-210,1.28,-19)
	test.sample(basin,true,1.)
	assert(test.active)
