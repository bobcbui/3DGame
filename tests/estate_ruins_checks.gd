extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Ruins := Game.Estate.Ruins
const Atlas := Ruins.Atlas
const Geo := Game.Estate.Geo
var game: Game

func _initialize() -> void:
	create_timer(310.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var route_clear := verify_routes()
	game = preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path = "user://estate-ruins-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults(),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	var quarter := game.estate.outside.get_node("AtlasEasternRuins")
	assert(quarter.get_child_count()==10 and Ruins.pins().size()==10)
	assert(quarter.has_node("Ruins58/CollapsedBridgeRemnant"))
	assert(quarter.has_node("Ruins59/OpenObservatoryRing"))
	assert(quarter.has_node("Ruins59/ObservatorySteps"))
	assert(await walk_through(52,-2.48,20.0),"Walk through 三拱古渠")
	assert(game.hud.chart._map_pins()["三拱古渠"]==Atlas.position_of(52))
	assert(await walk_through(57,.54,13.0),"Walk through 树冠古塔")
	assert(await walk_through(54,1.69,11.5),"Walk through 古道石门")
	print("ATLAS_RUINS_ARCHES_OK walk through aqueduct, round tower and old gateway")
	assert(await walk_crossing("溪边步桥"),"Walk across the brook")
	assert(await walk_crossing("断桥旁石堤"),"Walk across the causeway")
	print("ATLAS_RUINS_WATER_OK both modern crossing routes are walkable")
	for index: int in [3,4]: assert(await use_entry(index),"Cave entrance %d" % index)
	await approach(Atlas.to_world(Vector2(1086.0,212.25)))
	assert(await walk(Atlas.to_world(Vector2(1098.0,209.25))),"Highland road joins the ruins plateau")
	assert(route_clear,"All surface routes in the ruins plan must be traversable")
	print("ATLAS_EASTERN_RUINS_OK all ten landmarks, map pins, bridges and cave entries")
	game.queue_free()
	await process_frame
	quit()

func verify_routes() -> bool:
	var samples := 0
	var problems := 0
	for route: Array in Ruins.Plan.data.routes:
		var path: Array = route[4]
		var faults := 0
		for index in range(1,path.size()):
			var from := pixel(path[index-1])
			var to := pixel(path[index])
			var count := ceili(from.distance_to(to)/3.75)
			for i in count:
				var at := from.lerp(to,float(i)/count)
				samples += 1
				if is_finite(Atlas.deck_at(at)): continue
				var steepness := Geo.floor_normal(at).y
				if Geo.playable(at) and steepness>.68: continue
				faults += 1
				if faults<=2:
					print("Blocked route ",route[2]," at ",Atlas.to_pixel(at)," normal=",steepness," atlas=",Atlas.terrain_weight(at))
		if faults>0: print("Blocked samples for ",route[2]," ",faults)
		problems += faults
	print("ATLAS_RUINS_PROFILE ",samples," samples, ",problems," obstacles")
	return problems==0

func walk_through(id: int,angle: float,dist: float) -> bool:
	var center := Atlas.position_of(id)
	var heading := Vector2(sin(angle),cos(angle))
	await approach(center-heading*dist)
	if not await walk(center): return false
	return await walk(center+heading*dist)

func walk_crossing(title: String) -> bool:
	var crossing: Atlas.Crossing
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title==title:
			crossing=bridge
			break
	if crossing==null: return false
	var foot := crossing.grade[0]
	var next := crossing.grade[1]
	var p := Vector2(foot.x,foot.z)
	var approach_vector := (Vector2(next.x,next.z)-p).normalized()
	await approach(p-approach_vector*3.4)
	for i in range(0,crossing.grade.size(),4):
		var sample := crossing.grade[i]
		if not await walk(Vector2(sample.x,sample.z)): return false
	var last := crossing.grade[-1]
	var last_from := crossing.grade[-2]
	var finish := Vector2(last.x,last.z)
	return await walk(finish+(finish-Vector2(last_from.x,last_from.z)).normalized()*3.2)

func use_entry(index: int) -> bool:
	var door := game.estate.caves.thresholds[index]
	await approach(Vector2(door.x,door.z))
	if not game.player.is_on_floor() or game._near()!="cave_%d" % index: return false
	press(KEY_F)
	for i in 12: await physics_frame
	if not game.underground: return false
	press(KEY_F)
	for i in 12: await physics_frame
	return not game.underground

func approach(p: Vector2) -> void:
	game._walk_to(game.estate.ground(p)+Vector3.UP*.10)
	game._focused = true
	game._sync_lock()
	for i in 15: await physics_frame
	game._update_location()
	game._refresh()

func walk(to: Vector2) -> bool:
	var origin := Vector2(game.player.position.x,game.player.position.z)
	var max_frames := ceili(origin.distance_to(to)*20.0)+160
	var reached := false
	hold(KEY_W,true)
	for i in max_frames:
		var delta := to-Vector2(game.player.position.x,game.player.position.z)
		if delta.length()<.31:
			reached=true
			break
		game.yaw=atan2(-delta.x,-delta.y)
		await physics_frame
	hold(KEY_W,false)
	if not reached:
		print("Walk blocked at ",game.player.position," heading to ",to)
		for i in game.player.get_slide_collision_count():
			var hit := game.player.get_slide_collision(i)
			print("Collider ",hit.get_collider()," at ",hit.get_position()," normal ",hit.get_normal())
	return reached

func pixel(row: Array) -> Vector2:
	return Atlas.to_world(Vector2(row[0],row[1]))

func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode=code
	key.keycode=code
	key.pressed=true
	game._input(key)

func hold(code: Key,down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode=code
	key.keycode=code
	key.pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()
