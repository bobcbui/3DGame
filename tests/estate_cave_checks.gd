extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Plan := Game.Caves
var game: Game

func _initialize() -> void:
	create_timer(360.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	game = preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path = "user://atlas-cave-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults(),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	game._focused = true
	game._sync_lock()
	var cave := game.estate.caves
	assert(cave.arrivals.size()==7 and cave.thresholds.size()==7)
	assert(Plan.rooms.size()==11 and Plan.corridors.size()==10)
	await physics_frame
	var samples := 0
	for room: Dictionary in Plan.rooms.values():
		assert(has_floor(Plan.point(room.point)),"Chamber floor %d" % int(room.id))
	for id: String in Plan.corridors:
		var path: PackedVector2Array = Plan.corridors[id]
		for i in range(1,path.size()):
			var intervals := ceili(path[i-1].distance_to(path[i])/1.60)
			for step in intervals:
				var at := path[i-1].lerp(path[i],float(step)/intervals)
				assert(has_floor(at),"Corridor floor %s at %s" % [id,at])
				samples += 1
	print("ATLAS_CAVE_MESH_OK ",samples," corridor samples and all 11 chamber floors")
	for index in cave.thresholds.size():
		var base: Vector3 = cave.thresholds[index]
		var site := Vector2(base.x,base.z)
		assert(Game.Estate.Geo.playable(site) and Game.Estate.Geo.wading_depth(site)==0.0,
				"Portal %d needs a walkable landing above the waterline at %s" % [index, site])
		assert(await enter(index),"Entrance %d" % index)
		assert(await leave(index),"Return %d" % index)
	print("ATLAS_CAVE_PORTALS_OK all 7 approaches and both transitions at each")
	assert(await enter(0))
	press(KEY_M)
	assert(game._page=="map" and game.hud.chart.underground)
	press(KEY_M)
	# Underground, neither a double tap nor V may start a combat move.
	# Check both inputs before walking the bends with genuine W releases.
	var start:=Plan.local_xz(game.player.position)
	var stamina:=game.combat.endurance
	for code:Key in [KEY_W,KEY_W,KEY_V]:
		hold(code,true)
		hold(code,false)
		assert(game.combat.motion_left==0. and game.combat.endurance==stamina,"Cave input started a dodge")
	await settle()
	assert(Plan.local_xz(game.player.position).distance_to(start)<.10,"Moving after cave input was released")
	for route: String in ["61:62","62:63"]:
		assert(await walk_path(Plan.corridors[route]),route)
	assert(await walk(Vector2(-39.0,28.4)))
	assert(await walk(Vector2(-39.0,31.75)))
	assert(await walk(Vector2(-36.1,31.75)))
	assert(await walk(Vector2(5.4,31.75)))
	assert(game.player.is_on_floor() and absf(game.player.position.y-(Plan.origin.y+1.82))<.72)
	assert(await walk(Vector2(5.5,28.9)))
	assert(await walk_path(Plan.corridors["63:66"]))
	assert(await walk(Plan.local_xz(cave.arrivals[2])))
	assert(await leave(2))
	print("ATLAS_CAVE_WALK_OK from 鹰隼岩廊 across the boardwalk to 港城仓库外廊")
	assert(await enter(1))
	var west: PackedVector2Array = Plan.corridors["61:105"].duplicate()
	west.reverse()
	assert(await walk_path(west),"Spring approach")
	for route: String in ["61:62","62:64","64:65","65:68","68:70","70:69","69:67"]:
		assert(await walk_path(Plan.corridors[route]),route)
	assert(await walk(Plan.local_xz(cave.arrivals[6])))
	assert(await leave(6))
	print("ATLAS_CAVE_COMPLETE_WALK_OK all ten passages, spring to tidal reef")
	game.queue_free()
	await process_frame
	quit()

func has_floor(at: Vector2) -> bool:
	var point := Plan.ground(at)
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.24,point-Vector3.UP*.36,1,[game.player.get_rid()])
	query.hit_back_faces = true
	var hit := game.player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or Plan.clearance(at)<.70:
		print("Floor probe at ",at," expected ",point.y," clearance ",Plan.clearance(at)," hit ",hit)
		return false
	return absf(hit.position.y-point.y)<.13

func enter(index: int) -> bool:
	var cave := game.estate.caves
	game._walk_to(cave.thresholds[index]+Vector3.UP*.11)
	await settle()
	if not game.player.is_on_floor() or game._near()!="cave_%d" % index:
		print("Entrance at ",game.player.position," expected ",cave.thresholds[index]," found ",game._near())
		return false
	press(KEY_F)
	await settle()
	var at := game.player.global_position
	return game.underground and cave.structure.visible and game.player.is_on_floor() and at.distance_to(cave.arrivals[index])<.25 \
		and game.camera.environment==cave.environment and game.hud.chart.underground and game.hud.mini.underground \
		and game.hud.chart._map_pins().size()==Plan.rooms.size() \
		and Game.Room._position_allowed(at,0) and not Game.Room._position_allowed(at,1)

func leave(index: int) -> bool:
	await settle()
	if game._near()!="cave_%d" % index: return false
	press(KEY_F)
	await settle()
	return not game.underground and not game.estate.caves.structure.visible and game.camera.environment==null and not game.hud.chart.underground \
		and game.player.global_position.distance_to(game.estate.caves.thresholds[index])<.25

func walk_path(route: PackedVector2Array) -> bool:
	for at: Vector2 in route:
		if not await walk(at): return false
	return true

func walk(target: Vector2) -> bool:
	var limit := ceili(Plan.local_xz(game.player.position).distance_to(target)*12.0)+155
	hold(KEY_W,true)
	hold(KEY_SHIFT,true)
	assert(game.combat.motion_left==0.,"Unexpected dash starting cave segment to %s" % target)
	for i in limit:
		var heading := target-Plan.local_xz(game.player.position)
		if heading.length()<.31:
			hold(KEY_SHIFT,false)
			hold(KEY_W,false)
			return true
		game.yaw=atan2(-heading.x,-heading.y)
		await physics_frame
	hold(KEY_SHIFT,false)
	hold(KEY_W,false)
	print("Stopped at ",game.player.position-Plan.origin," on the way to ",target)
	for i in game.player.get_slide_collision_count():
		var hit := game.player.get_slide_collision(i)
		print("Collision ",hit.get_position()-Plan.origin," normal ",hit.get_normal()," collider ",hit.get_collider())
	return false

func settle() -> void:
	for i in 15: await physics_frame
	game._update_location()
	game._refresh()

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	game._input(event)

func hold(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
