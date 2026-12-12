extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Plan := Game.Harbor
const Geo := Game.Estate.Geo
var game: Game

func _initialize() -> void:
	# The expanded atlas alone has a 3.2 km causeway and two 6 km sailings.
	var coast_seconds:=Plan.town.distance_to(Plan.shore)/5.1
	var boat_seconds:=Plan.board(0).distance_to(Plan.board(1))/Game.Ferry.TOP_SPEED
	create_timer(350.0+coast_seconds+2.0*boat_seconds).timeout.connect(func():
		push_error("Harbor walking and ferry checks timed out")
		quit(1))
	verify.call_deferred()

func verify() -> void:
	game = preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path = "user://atlas-port-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults(),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	assert(game.estate.port_town.staff.size()==6)
	for i in 6:
		assert(game.estate.port_town.speakers.has("harbor_staff_%d"%i))
	assert(game.estate.outside.has_node("LakeHarborTown"))
	assert(Game.Estate.Geo.pedestrian_only(Plan.ISLAND_BOARD))
	assert(game.estate.protection_at(Plan.port_board,.5).contains("渡口"))
	var start: Vector3 = Plan.island_approach[0]
	game._walk_to(game.estate.ground(Vector2(start.x,start.z))+Vector3.UP*.10)
	await settle()
	for row: Vector3 in Plan.island_approach:
		assert(await walk(Vector2(row.x,row.z)),"Island approach ramp")
	assert(await walk(Plan.ISLAND_BOARD),"Island pier entry")
	await settle()
	print("ATLAS_PORT_ISLAND_WALK_OK")
	assert(await sail(1,0),"Ferry from the castle to the harbor")
	print("ATLAS_PORT_OUTBOUND_OK")
	var route: Array = Plan.Layout.data.connecting_roads[2].duplicate()
	route.reverse()
	for raw: Array in route.slice(0,-1):
		assert(await walk(Plan.Atlas.to_world(Vector2(raw[0],raw[1])),true),"Port causeway segment %s" % str(raw))
	# The atlas route ends at the town centre. Walk around the inn's eastern
	# wall and follow the east-west street for the last block.
	for corner in [Vector2(79,40),Vector2(62,30),Vector2(62,0),Vector2.ZERO]:
		assert(await walk(Plan.town+corner,true),"Port approach %s"%corner)
	assert(await walk(Plan.town+Vector2(-33,0)))
	assert(await walk(Plan.town+Vector2(-33,20.9)))
	await settle()
	assert(game._near()=="harbor_staff_0")
	press(KEY_F)
	assert(game._page=="talk")
	game._show("")
	assert(game.hud.chart._map_pins()[Plan.PORT_NAME]==Plan.port_board)
	assert(game.hud.chart._map_pins().has("图书院天井"))
	print("ATLAS_PORT_MARKET_WALK_OK")
	assert(await gallery_and_terrace(),"Market gallery and terrace access")
	assert(await old_town_walk(),"Hillside lane, waterfront gallery and canal bridge access")
	assert(await rooftop_and_reading_court(),"Roof stairs and step-free reading court entrance")
	game._walk_to(Vector3(Plan.port_board.x,Plan.DECK_Y+.10,Plan.port_board.y))
	await settle()
	assert(await sail(0,1),"Ferry return to the castle")
	print("ESTATE_PORT_OK walked castle and market approaches, talked to a merchant and sailed both ways")
	game.queue_free()
	await process_frame
	quit()

func gallery_and_terrace() -> bool:
	var district := game.estate.outside.get_node("LakeHarborTown/MarketGalleryDistrict")
	for path: String in ["FourBayStoneGallery/WalkableGalleryFloor","MarketBellTower","HarborRidgeBluff","HarborRidgeCascade"]:
		if not district.has_node(path): return false
	var arcade := Plan.market_site("gallery")
	for route: Vector2 in [Vector2(-10.2,-4.4),Vector2(-10.2,-.38),Vector2(10.2,-.38),Vector2(10.2,-4.4)]:
		if not await walk(arcade+route): return false
		await settle()
		if not game.player.is_on_floor(): return false
	var terrace := Plan.market_site("terrace")
	if not await walk(terrace-Vector2(4.12,0)): return false
	var base := game.player.position.y
	if not await walk(terrace+Vector2(4.22,0)): return false
	await settle()
	if game.player.position.y<base+.86: return false
	var ridge := Plan.market_pixel(Plan.Layout.data.market.ridge)
	if Geo.floor_at(ridge)<48.0: return false
	print("ATLAS_PORT_GALLERY_OK walked all four bays and the market terrace")
	return true

func old_town_walk() -> bool:
	var district := game.estate.outside.get_node("LakeHarborTown/OldPortDistrict")
	for path: String in ["HillsideIvyGate","HillsideStepsLowerWalkway","HillsideStepsUpperWalkway",
			"CanalArcade0","CanalArcade1","SurveyedCanalQuayMasonry"]:
		if not district.has_node(path): return false
	var route := Plan.hillside_lane
	game._walk_to(game.estate.ground(route[0])+Vector3.UP*.07)
	await settle()
	var base := game.player.position.y
	for i in range(1,route.size()-1):
		if not await walk(route[i],true) or not game.player.is_on_floor(): return false
	if game.player.position.y-base<3.5: return false
	print("ATLAS_PORT_HILLSIDE_OK walked both stair runs and passed under the ivy gate")
	var entrance := Plan.canal_walk[0]
	game._walk_to(game.estate.ground(entrance)+Vector3.UP*.065)
	await settle()
	for z: float in [20.0,7.1,-5.0,-19.0]:
		if not await walk(Vector2(entrance.x,Plan.town.y+z),true): return false
	var profile: Array = Plan.Layout.data.old_town.canal
	var water := Plan.town+Vector2(profile[0],-8.0)
	var depth := Plan.Atlas.water_level(water)-Geo.floor_at(water)
	if Plan.Atlas.water_kind(water)!=Plan.Atlas.WATER_RIVER or depth<1.4:
		print("Canal depth or water class incorrect: ",depth,", ",Plan.Atlas.water_kind(water))
		return false
	var road: Array = Plan.Layout.data.old_town.crossing
	var east := Plan.town_point(road[-1])+Vector2(1.25,0)
	if not await walk(Vector2(east.x,Plan.town.y-19.0)): return false
	if not await walk(east): return false
	var graph: AStar2D = game.estate.trails.roads[0]
	var west := Plan.town_point(road[0])
	var connected := graph.get_point_path(graph.get_closest_point(west),graph.get_closest_point(Plan.town))
	if connected.size()<3 or not connected.has(Plan.town_point(road[-1])):
		print("Canal bridge route is not connected to the market graph: ",connected)
		return false
	for bridge: Plan.Atlas.Crossing in Plan.Atlas.crossings():
		if bridge.title!="青渠石桥": continue
		for i in range(bridge.grade.size()-1,-1,-2):
			var at := bridge.grade[i]
			if not await walk(Vector2(at.x,at.z)) or not game.player.is_on_floor(): return false
		print("ATLAS_PORT_CANAL_OK walked the covered canal and crossed to the western bank")
		return true
	return false

func rooftop_and_reading_court() -> bool:
	var town := game.estate.outside.get_node("LakeHarborTown")
	if not town.has_node("SlopingRoofPromenade/BlueRoofStonePromenade/ConnectedRoofWalkingSurface"):
		return false
	if not town.has_node("ReadingCourt/BooksInTheRecessedStoneApse"):
		return false
	var start := Plan.town+Vector2(-31.05,-43.10)
	game._walk_to(game.estate.ground(start)+Vector3.UP*.07)
	await settle()
	for x: float in [-29.15,-24.4,-16.4,-12.6,11.25,20.65,25.85,28.9,31.24,34.4,41.7,48.78,50.15]:
		if not await walk(Plan.town+Vector2(x,-43.10)): return false
		await settle()
		if not game.player.is_on_floor(): return false
		if x==31.24 and game.player.global_position.y<21.9: return false
		if not Game.Room._position_allowed(game.player.global_position,0): return false
	print("ATLAS_ROOF_WALK_OK")
	for p: Vector2 in [Vector2(53.5,-28),Vector2(53.6,-21.5),Vector2(52.02,-16.02),Vector2(48.4,-13.72),
		Vector2(42.22,-13.42),Vector2(38.82,-16.1),Vector2(37.9,-19.38),Vector2(32.88,-19.13),
		Vector2(32.88,-27.15),Vector2(47.89,-27.8),Vector2(47.89,-19.45),Vector2(44.35,-19.14)]:
		if not await walk(Plan.town+p,true): return false
		await settle()
		if not game.player.is_on_floor(): return false
	if game._near()!="harbor_staff_1": return false
	press(KEY_F)
	if game._page!="talk": return false
	game._show("")
	print("ATLAS_READING_COURT_OK")
	return true

func sail(from: int,to: int) -> bool:
	if game._near()!="ferry_%d" % from: return false
	press(KEY_F)
	if not game.ferry.active(): return false
	var seen_water := false
	var frames := 0
	while game.ferry.active():
		var point := game.player.global_position
		if not Game.Room._position_allowed(point,Plan.FERRY_RIDE): return false
		if frames%18==0:
			var at := Vector2(point.x,point.z)
			if Geo.floor_at(at)>Plan.WATER_Y-.12:
				print("Ferry path touches terrain at ",point," bed=",Geo.floor_at(at))
				return false
			seen_water = seen_water or not Geo.playable(at)
		frames += 1
		await physics_frame
	await settle()
	var arrived := Vector2(game.player.position.x,game.player.position.z)
	return seen_water and game.player.is_on_floor() and arrived.distance_to(Plan.board(to)) < .42

func walk(target: Vector2,sprint := false) -> bool:
	var start := Vector2(game.player.position.x,game.player.position.z)
	var speed := 5.1 if sprint else 3.1
	var frames := ceili(start.distance_to(target)*60.0/speed)+115
	hold(KEY_W,true)
	if sprint: hold(KEY_SHIFT,true)
	for _i in frames:
		var from := Vector2(game.player.position.x,game.player.position.z)
		var direction := target-from
		if direction.length()<.36:
			hold(KEY_W,false)
			if sprint: hold(KEY_SHIFT,false)
			return true
		game.yaw = atan2(-direction.x,-direction.y)
		await physics_frame
	hold(KEY_W,false)
	if sprint: hold(KEY_SHIFT,false)
	print("Stopped at ",game.player.position," heading to ",target)
	return false

func settle() -> void:
	for _i in 14: await physics_frame
	game._update_location()
	game._refresh()

func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = true
	game._input(key)

func hold(code: Key,down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()
