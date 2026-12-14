extends "res://tests/space_lan_checks.gd"

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),profile)==OK)
	await _spawn_game()
	for i in 10: await physics_frame
	var room := game.room
	var h := game.sandbox.home
	var bag := game.sandbox.craft
	if role=="host":
		assert(bag.apply({"plank":20}))
		for x in range(42,78,3):
			for z in range(30,69,3):
				var p := Vector2(x,z)
				game._walk_to(game.estate.ground(p+Vector2(0,3))+Vector3.UP*.12)
				if h.edit(game.inventory.player_id(),p,0,0,false,h.revision)=="":
					point = p
					break
			if point!=Vector2.ZERO: break
		assert(point!=Vector2.ZERO)
		h.reserve = 4
		assert(h.save({"plank":-4}))
		assert(room.host(port).is_empty())
		_mark("site","%d,%d"%[point.x,point.y])
		await wait_marker("guest")
		var id := _read("guest")
		await wait_until(func(): return room.positions.has(id) and room.positions[id][0].distance_to(game.player.position)<6.,"presence")
		assert(not h.edit(id,point,1,2,false,h.revision).is_empty())
		room.authorize(id,true)
		await wait_until(func(): return h.rows.size()==2,"guest wall")
		assert(h.reserve==2 and bag.count("plank")==12)
		assert(not h.edit(id,point,1,3,false,h.revision-1).is_empty())
		assert(not h.edit(id,point+Vector2(30,0),0,0,false,h.revision).is_empty())
		room.authorize(id,false)
		await wait_marker("left")
		assert(h.rows.size()==2 and h.reserve==2)
		assert(Inventory.new(profile).preference("estate_crafting",{}).world.home.parts.size()==2)
	else:
		await wait_marker("site")
		var xy := _read("site").split(",")
		point = Vector2(int(xy[0]),int(xy[1]))
		assert(room.join(endpoint).is_empty())
		await wait_until(func(): return room.mode==Game.Room.Mode.GUEST,"join",35000)
		assert(not room.can_build() and h.rows.size()==1)
		game._walk_to(game.estate.ground(point+Vector2(0,3))+Vector3.UP*.12)
		_mark("guest",game.inventory.player_id())
		await wait_until(func(): return room.can_build(),"permission")
		room.request_module(point,1,2,false,h.revision)
		await wait_until(func(): return h.rows.size()==2 and not room.can_build(),"sync and revoke")
		assert(h.reserve==2 and h.models.size()==2)
		room.request_module(point,1,3,false,h.revision)
		assert(h.rows.size()==2 and bag.world().is_empty())
		room.leave()
		assert(h.rows.is_empty() and h.models.is_empty() and bag.world().is_empty())
		_mark("left")
	room.leave()
	game.free()
	print("ESTATE_COBUILD_OK ",role)
	quit()
