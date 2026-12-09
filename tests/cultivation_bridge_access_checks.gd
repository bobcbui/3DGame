extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WalkRoute := preload("res://games/cultivation/cultivation_walk_route.gd")
const Journey := Data.Journey

func _initialize() -> void:
	create_timer(35.0).timeout.connect(func():
		push_error("Cultivation bridge access checks did not complete")
		quit(1)
	)
	call_deferred("_run")

func _run() -> void:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "青篁桥测试"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	Engine.time_scale = 1.7
	for _frame in 5: await physics_frame
	var bridge: Dictionary = Journey.BRIDGES.filter(func(item: Dictionary): return item.id == "bamboo")[0]
	var south := Journey.bridge_approach(bridge, 1)
	var north := Journey.bridge_approach(bridge, -1)
	var forward := WalkRoute.find(game, Vector3(south.x, game.landscape.road_height_at(south.x, south.y), south.y),
		Vector3(north.x, game.landscape.road_height_at(north.x, north.y), north.y))
	var reverse := WalkRoute.find(game, Vector3(north.x, game.landscape.road_height_at(north.x, north.y), north.y),
		Vector3(south.x, game.landscape.road_height_at(south.x, south.y), south.y))
	print("BAMBOO_ROUTE forward=%d reverse=%d" % [forward.size(), reverse.size()])
	var blocked := false
	for side in [1, -1]:
		var start: Vector2 = south if side == 1 else north
		game._ground_teleport(start, 0.0 if side == 1 else PI)
		for _frame in 4: await physics_frame
		var key := InputEventKey.new()
		key.keycode = KEY_W
		key.physical_keycode = KEY_W
		key.pressed = true
		Input.parse_input_event(key)
		for _frame in 180: await physics_frame
		key.pressed = false
		Input.parse_input_event(key)
		var location := game._location()
		var crossed: bool = location.y < float(bridge.north_z) - 0.5 if side == 1 else location.y > float(bridge.south_z) + 0.5
		print("BAMBOO_WALK side=%d deck=[%.3f,%.3f] end=%s crossed=%s" % [side, bridge.north_z, bridge.south_z, location, crossed])
		if not crossed:
			blocked = true
	game.queue_free()
	if blocked:
		push_error("Player could not walk across the bamboo bridge in both directions")
		quit(1)
		return
	print("BAMBOO_BRIDGE_ACCESS_OK")
	quit()
