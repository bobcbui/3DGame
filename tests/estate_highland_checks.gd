extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Plan := Game.Estate.Highlands
const Geo := Game.Estate.Geo
const Atlas := Geo.Atlas
var game: Game
var test_profile := "user://highland-walk-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(400.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var passable := verify_profiles()
	assert(passable,"All authored approaches must be walkable")
	var stream := preload("res://games/princess/estate_stream.gd")
	assert(Atlas.water_kind(Plan.tarn)==Atlas.WATER_LAKE)
	assert(Atlas.water_level(Plan.tarn)-Geo.floor_at(Plan.tarn)>4.0)
	assert(Atlas.water_kind(Plan.pixel(643,229))==Atlas.WATER_NONE)
	assert(Atlas.water_kind(Plan.pixel(654,197))==Atlas.WATER_GLACIER)
	assert(Geo.floor_at(Plan.pixel(710,360))-Geo.floor_at(Atlas.position_of(25))>70.0)
	assert(Geo.floor_at(Plan.pixel(769,366))-Geo.floor_at(Atlas.position_of(25))>70.0)
	var bridge: Atlas.Crossing
	for row: Atlas.Crossing in Atlas.crossings():
		if row.rope: bridge = row
	assert(bridge!=null and bridge.title=="崖边索桥")
	var mid := bridge.grade[bridge.grade.size()/2]
	assert(mid.y-Geo.floor_at(Vector2(mid.x,mid.z))>28.0)
	game = preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path=test_profile
	assert(Game.Profile.write(Game.Profile.defaults(),test_profile)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await game.estate.prepare_scenery(Atlas.position_of(23))
	var landmarks := game.estate.outside.get_node("AtlasHighlands")
	for name in ["PastureHut","TalusSteps","SunriseTerrace","CliffOutpost","FalconRockEave"]:
		assert(landmarks.has_node(name))
	var main: Array = Plan.Layout.data.main
	await approach(Atlas.position_of(21))
	game._refresh()
	assert(game.hud.area.text=="盘山石道")
	assert(game.hud.chart._map_pins()["高原牧屋"]==Atlas.position_of(23))
	assert(game.hud.chart._map_pins()["崖边索桥"]==Atlas.position_of(26))
	await approach(at(main[6]))
	var start_height := game.player.position.y
	for i in range(7,22):
		assert(await walk(at(main[i])),"Switchback row %d" % i)
	assert(game.player.position.y-start_height>45.0)
	assert(game.estate.stream.tiles.has(stream.key_for(at(main[21]))))
	print("ATLAS_HIGHLAND_ASCENT_OK switchbacks and the talus stairway")
	var head := bridge.grade[0]
	var tail := bridge.grade[-1]
	await approach(Vector2(head.x,head.z)-Vector2(3.3,0.0))
	for i in range(0,bridge.grade.size(),5):
		var sample := bridge.grade[i]
		assert(await walk(Vector2(sample.x,sample.z)),"Rope deck %d" % i)
	assert(await walk(Vector2(tail.x+4.0,tail.z+1.0)))
	print("ATLAS_HIGHLAND_ROPE_OK traversed the gorge bridge")
	var cave := game.estate.caves.thresholds[0]
	await approach(Plan.pixel(787.2,335.3))
	assert(await walk(Vector2(cave.x,cave.z)))
	for i in 8: await physics_frame
	assert(game._near()=="cave_0")
	game._use_cave_portal(0)
	assert(game.underground)
	game._use_cave_portal(0)
	assert(not game.underground)
	await approach(Plan.pixel(929.8,348.6))
	assert(await walk(Atlas.position_of(27)),"Traverse the redstone arch")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(test_profile)
	print("ATLAS_HIGHLAND_OK watershed, slopes, ascent, ropes, map pins and underground connection")
	quit()

func verify_profiles() -> bool:
	var rows: Array = [Plan.Layout.data.main]+Plan.Layout.data.branches.slice(0,6)
	var samples := 0
	var failures := 0
	var worst := 0.0
	for route_index in rows.size():
		var route: Array = rows[route_index]
		for j in range(1,route.size()):
			var a := at(route[j-1])
			var b := at(route[j])
			var divisions := ceili(a.distance_to(b)/3.3)
			for n in divisions:
				var point := a.lerp(b,float(n)/divisions)
				var normal := Geo.floor_normal(point).y
				if Atlas.terrain_weight(point)<.80 or is_finite(Atlas.deck_at(point)): continue
				if Geo.playable(point) and normal>.70:
					worst = maxf(worst,acos(normal))
				else:
					failures += 1
					if failures<12: print("Grade obstacle route ",route_index," segment ",j," pixel ",Atlas.to_pixel(point)," normal ",normal," wet ",Atlas.water_kind(point))
				samples += 1
	print("ATLAS_HIGHLAND_PROFILE ",samples," samples, max grade angle ",rad_to_deg(worst),", blocked ",failures)
	return failures==0

func approach(point: Vector2) -> void:
	game._walk_to(game.estate.ground(point)+Vector3.UP*.12)
	game._focused = true
	game._sync_lock()
	for i in 15: await physics_frame
	game._update_location()

func walk(target: Vector2) -> bool:
	var limit := ceili(Vector2(game.player.position.x,game.player.position.z).distance_to(target)*13.3)+120
	hold(KEY_W,true)
	hold(KEY_SHIFT,true)
	var reached := false
	for i in limit:
		var diff := target-Vector2(game.player.position.x,game.player.position.z)
		if diff.length()<.35:
			reached=true
			break
		game.yaw=atan2(-diff.x,-diff.y)
		await physics_frame
	hold(KEY_W,false)
	hold(KEY_SHIFT,false)
	if not reached:
		print("Walk blocked at ",game.player.position," going to ",target)
		for i in game.player.get_slide_collision_count():
			var hit := game.player.get_slide_collision(i)
			print("Hit ",hit.get_position()," ",hit.get_normal()," ",hit.get_collider())
	return reached

func at(row: Array) -> Vector2:
	return Plan.pixel(row[0],row[1])

func hold(code: Key,down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode=code
	key.keycode=code
	key.pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()
