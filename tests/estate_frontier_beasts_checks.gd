extends "res://tests/estate_slimes_checks.gd"

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),profile)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=profile
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	while game.is_loading() or game.room==null: await process_frame
	for i in 18: await physics_frame
	game._focused=true
	game._sync_lock()
	game.estate.clock.follow_host(13.8)
	game._equip(Game.Weapon.BOW)
	var herds := game.activities.herds
	for key: int in Herds.FRONTIER:
		var site: Vector2=Herds.FRONTIER[key][0]
		var kind: int=Herds.FRONTIER[key][1]
		var zone := Herds.Geo.biome(site)
		assert(Herds.valid_site(site) and zone==(kind-Fauna.MAPLE_PANDA)/2)
		game._show("quest")
		press("OpenBestiary")
		press("Region%d"%zone)
		press("Species%d"%kind)
		assert(game._page=="" and game.hud._waypoints[0]==site)
		game._walk_to(game.estate.ground(site+Vector2(0,9))+Vector3.UP*.06)
		herds.scan_left=0.
		for i in 20: await physics_frame
		var id := -key*8
		var actor := game.activities.animal(id)
		assert(is_instance_valid(actor) and actor.kind==kind and actor.is_visible_in_tree())
		assert(actor.attack.move==Fauna.SPECIES[kind][5] and actor.rig.head)
		assert(herds.live.has(id-1)==(Fauna.tier(kind)==Fauna.Tier.COMMON))
		for attempt in 16:
			game.combat.cycle(game)
			if game.combat.target==actor: break
		assert(game.combat.target==actor,"Select %s"%Fauna.SPECIES[kind][0])
		if DisplayServer.get_name()!="headless": await capture_field(actor)
		var start := actor.position
		var level := actor.level
		game.combat.cast(game,0,true)
		assert(actor.health<actor.maximum)
		game.activities._settle_animal(game,id)
		assert(not herds.live.has(id) and herds.respawns.has(str(id)))
		var pose := [start,0.,36,kind,level,start,2.,0.]
		var cast := pose+[.52,start,game.player.position,false,false]
		game.activities._receive_snapshot(game,"residents",{id:cast})
		var echo := game.activities.animal(id)
		echo.follow_echo(.05)
		assert(echo.attack.visible and echo.kind==kind and echo.rig.head)
		game.activities._receive_snapshot(game,"residents",{})
		print("FOUND ",Fauna.SPECIES[kind][0]," ",site)
		for i in 44: await physics_frame
	var store := Game.Inventory.new(profile)
	for row: Array in Herds.FRONTIER.values():
		assert(store.preference("beast_counts",{}).get(str(row[1]))==1)
	game.free()
	print("ESTATE_FRONTIER_BEASTS_OK")
	quit()

func capture_field(actor: Beast) -> void:
	game.set_physics_process(false)
	var camera := game.camera.global_transform
	var fov := game.camera.fov
	var size := float(Fauna.SPECIES[actor.kind][3])
	for hour in [13,23]:
		game.estate.clock.follow_host(hour)
		game._update_daylight(0.,true)
		game.camera.global_transform=camera
		game.camera.fov=fov
		for view in ["play","close"]:
			if view=="close":
				game.camera.global_position=actor.position+actor.basis*Vector3(.85,1.43,3.14)*size
				game.camera.look_at(actor.position+Vector3.UP*Fauna.aim_height(actor.kind))
				game.camera.fov=46.
			for i in 3: await RenderingServer.frame_post_draw
			var shot:=game.viewport.get_texture().get_image()
			assert(shot.save_jpg("res://build/estate-fauna/field-%d-%s-%d.jpg"%[actor.kind,view,hour],.94)==OK)
	game.estate.clock.follow_host(13.8)
	game._update_daylight(0.,true)
	game.camera.global_transform=camera
	game.camera.fov=fov
	game.set_physics_process(true)
