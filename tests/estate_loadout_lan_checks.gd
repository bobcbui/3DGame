extends "res://tests/space_lan_checks.gd"

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),profile)==OK)
	await _spawn_game()
	while game.is_loading() or game.room==null: await process_frame
	var room := game.room
	var site := Game.Estate.RANGE_SITE+Vector2(0,3)
	if role=="host":
		assert(room.host(port).is_empty())
		game._walk_to(game.estate.ground(site)+Vector3.UP*.1)
		_mark("ready")
		await wait_marker("visitor")
		var id := _read("visitor")
		for item in ["sword","staff","bow","stowed"]:
			await wait_until(func():
				if not game._visitors.has(id): return false
				var grip := game._visitors[id].skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D
				return grip and grip.get_meta("item_id")==("bow" if item=="stowed" else item) and grip.bone_name==("J_Bip_C_Chest" if item=="stowed" else "J_Bip_R_Hand"),item)
			_mark(item)
		await wait_marker("done")
	else:
		await wait_marker("ready")
		assert(room.join(endpoint).is_empty())
		await wait_until(func(): return room.mode==Game.Room.Mode.GUEST,"join",35000)
		game._walk_to(game.estate.ground(site+Vector2.RIGHT)+Vector3.UP*.1)
		for i in 10: await physics_frame
		_mark("visitor",game.inventory.player_id())
		for i in 3:
			game._switch_slot(i)
			await wait_marker(["sword","staff","bow"][i])
		game._set_holstered(true)
		await wait_marker("stowed")
		_mark("done")
	room.leave()
	game.free()
	print("ESTATE_LOADOUT_LAN_OK ",role)
	quit()
