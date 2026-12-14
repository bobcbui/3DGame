extends "res://tests/estate_sandbox_checks.gd"

const Court := Game.Estate.Courtyard
var site := Vector2.ZERO
var field := Vector2.ZERO
var coop := Vector2.ZERO

func build(at: Vector2,i: int,r: int) -> String:
	var home := game.sandbox.home
	game._walk_to(game.estate.ground(at+Vector2(0,3)) + Vector3.UP*.12)
	return home.edit(game.inventory.player_id(),at,i,r,false,home.revision)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	await start()
	var s := game.sandbox
	var bag := s.craft
	var h := s.home
	assert(bag.apply({"plank":64}))
	game.estate.clock.follow_host(16.)
	game._walk_to(game.estate.castle_point(Vector3(13.6,.1,-34)))
	game._show("court_fruit")
	assert(game._near()=="court_fruit")
	for i in 7: Court._trade(game,"wood",false)
	assert(bag.count("coin")==14)
	Court._trade(game,"seed",true)
	Court._trade(game,"hen",true)
	assert(bag.count("coin")==0 and bag.count("hen")==1)
	game.estate.clock.follow_host(23.)
	game.estate.courtyard.step(.2,game.player.position)
	assert(not game.estate.courtyard.staff[2].visible)
	Court._trade(game,"wood",false)
	assert(bag.count("wood")==1)
	game.estate.clock.follow_host(16.)
	game._show("")
	game.indoors = false
	var reasons := {}
	for x in range(42,78,3):
		for z in range(30,69,3):
			var p := Vector2(x,z)
			var error := build(p,0,0)
			reasons[error] = reasons.get(error,0)+1
			if error=="":
				site = p
				break
		if site!=Vector2.ZERO: break
	print("site ",site,reasons)
	assert(site!=Vector2.ZERO)
	key(KEY_F7)
	assert(h.editing and game.hud._modules.visible)
	game.hud._modules.get_child(2).pressed.emit()
	assert(h.selected==2)
	key(KEY_F8)
	assert(h.reserve==4)
	key(KEY_4)
	click(MOUSE_BUTTON_RIGHT)
	assert(h.rows.size()==2)
	key(KEY_F7)
	game._walk_to(game.estate.ground(site+Vector2(0,3)))
	for r in [1,2,3]:
		assert(build(site,2 if r==1 else 1,r)=="")
	assert(build(site,4,0)=="")
	assert(h.rows.size()==6)
	assert(not h.edit(game.inventory.player_id(),site,0,0,true,h.revision).is_empty())
	await walk_through_entry()
	for x in range(-9,10,3):
		for z in range(-6,7,3):
			var q := site+Vector2(x,z)
			if field==Vector2.ZERO and build(q,5,0)=="":
				field = q
			elif field!=Vector2.ZERO and coop==Vector2.ZERO and build(q,6,0)=="":
				coop = q
	assert(field!=Vector2.ZERO and coop!=Vector2.ZERO)
	var garden := h.address(field,"base")
	var pen := h.address(coop,"base")
	game._walk_to(game.estate.ground(field)+Vector3.UP*.2)
	key(KEY_F)
	assert(h.rows[garden].ready>0 and bag.count("seed")==0)
	key(KEY_F)
	assert(bag.count("grain")==0)
	game._walk_to(game.estate.ground(coop)+Vector3.UP*.2)
	key(KEY_F)
	assert(h.rows[pen].hen)
	h.rows[garden]["ready"] = Time.get_unix_time_from_system()-1
	assert(h.save({}))
	if DisplayServer.get_name()!="headless": await pictures()
	game.free()
	await start()
	h = game.sandbox.home
	bag = game.sandbox.craft
	assert(h.rows.size()==8 and h.models.size()==8 and h.rows[pen].hen)
	game.indoors = false
	game._walk_to(game.estate.ground(field)+Vector3.UP*.2)
	key(KEY_F)
	assert(bag.count("grain")==5 and bag.count("seed")==1)
	game._walk_to(game.estate.ground(coop)+Vector3.UP*.2)
	key(KEY_F)
	assert(h.rows[pen].ready>0 and bag.count("grain")==4)
	h.rows[pen]["ready"] = Time.get_unix_time_from_system()-1
	key(KEY_F)
	assert(bag.count("egg")==2)
	assert(bag.craft("flour") and bag.craft("bread"))
	game.health = 25
	key(KEY_N)
	game.sandbox.assign(1,"bread")
	click(MOUSE_BUTTON_RIGHT)
	assert(game.health==61 and not bag.count("bread"))
	var path := game.inventory.path
	game.free()
	for p in [file,path,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(p)
	print("ESTATE_HOMESTEAD_OK construction, farm, shop, NPC, reload, production, cooking")
	quit()

func walk_through_entry() -> void:
	game._walk_to(game.estate.ground(site+Vector2(0,3))+Vector3.UP*.1)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_W
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	for i in 100:
		await physics_frame
		if game.player.position.z-site.y<.45: break
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	print("entry ",game.player.position)
	assert(game.player.position.z-site.y<.6)

func pictures() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	game.sandbox.clear_grass()
	game.sandbox.home.tick(.3)
	game.set_physics_process(false)
	game.character.hide()
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for hour in [12.,18.,23.]:
		game.estate.clock.follow_host(hour)
		game._update_daylight(0,true)
		var origin := game.estate.ground(site)
		game.camera.global_position = origin+Vector3(6,4.5,8)
		game.camera.look_at(origin+Vector3.UP*1.55)
		for i in 8: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_jpg(folder.path_join("house%d.jpg"%hour),.93)==OK)
