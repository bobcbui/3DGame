extends "res://tests/estate_woodland_checks.gd"

const Frontier := Game.Estate.Frontier
const Gondola := Game.Gondola

func _initialize() -> void:
	# The enlarged atlas takes over six minutes for the two cable crossings
	# alone. Include the actual walking distance and loading in the guard.
	create_timer(1200.).timeout.connect(func(): quit(1))
	verify.call_deferred()


func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not profile_frontier():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://frontier-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	# This seed used to raise the island ground through the exit ramp.
	assert(Game.Inventory.new(game.profile_path).set_preference(Game.WorldSeed.KEY,1811577248))
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await approach(Atlas.position_of(91))
	game._refresh()
	if not verify_locations():
		quit(1)
		return
	if folder.is_empty():
		if not await walk_frontier() or not await ride_round_trip():
			quit(1)
			return
		print("ESTATE_FRONTIER_OK ten frontier sites, land routes, gorge bridge, thermal pool and round trip gondola")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()


func profile_frontier() -> bool:
	var samples := 0
	var faults := 0
	for route: Array in Frontier.routes():
		var blocked := 0
		for index in range(1,route.size()):
			var a: Vector2 = route[index-1]
			var b: Vector2 = route[index]
			var count := maxi(1,ceili(a.distance_to(b)/2.16))
			for i in count+1:
				var place := a.lerp(b,float(i)/count)
				samples+=1
				if is_finite(Atlas.deck_at(place)) or (Geo.playable(place) and Geo.floor_normal(place).y>.70): continue
				blocked += 1
				if blocked<7: print("Frontier route ",Atlas.to_pixel(route[0])," blocked at ",Atlas.to_pixel(place)," height ",Geo.floor_at(place)," normal ",Geo.floor_normal(place).y)
		faults += blocked
	var separation := INF
	for i in 127:
		var at := Gondola.cabin_point(float(i)/126.0)
		separation = minf(separation,at.y-Geo.floor_at(Vector2(at.x,at.z)))
		if not Game.Room._position_allowed(at+Vector3.UP*.079,Gondola.RIDE): return false
	var hot := Frontier.pixel(579,820)
	var depth := Geo.wading_depth(hot)
	var open_sea := Gondola.cabin_point(.5)
	print("ESTATE_FRONTIER_PROFILE ",samples," samples, ",faults," blocked, gondola clearance ",separation," m, spring depth ",depth," m")
	return faults==0 and separation>.4 and depth>.55 and not Game.Room._position_allowed(open_sea,0) \
		and not Game.Room._position_allowed(open_sea+Vector3.RIGHT*8.0,Gondola.RIDE)


func verify_locations() -> bool:
	var district := game.estate.outside.get_node("AtlasSouthernFrontier")
	for path: String in ["Frontier91/TerraceSpringSource","Frontier92/WindCutStoneForest",
			"Frontier93/MeadowBluff","Frontier94/LavenderRows1","Frontier95/BlackStoneTidalReefs",
			"Frontier97/SaltPansStoneRims","Frontier98/OasisDatePalms","Frontier99/FrontierWeatherShelter",
			"Frontier100/TwinGondolaCables","Frontier100/GondolaStation0","Frontier100/BoardingRamp1"]:
		if district.has_node(path): continue
		push_error("Frontier scene missing: "+path)
		return false
	var pins := game.hud.chart._map_pins()
	var graph: AStar2D = game.estate.trails.roads[0]
	var start := graph.get_closest_point(Atlas.position_of(91))
	for title: String in Frontier.pins():
		var target: Vector2 = Frontier.pins()[title]
		if pins.get(title,Vector2.INF)!=target or Frontier.name_at(target)!=title: return false
		if title==Gondola.NAMES[1] or target==Atlas.position_of(91): continue
		if graph.get_point_path(start,graph.get_closest_point(target)).size()<2:
			push_error("Frontier disconnected map location: "+title)
			return false
	for id: int in [32,79,97,19]:
		if graph.get_point_path(start,graph.get_closest_point(Atlas.position_of(id))).size()<2:
			push_error("Frontier disconnected from neighboring area: "+str(id))
			return false
	return game.hud.area.text=="红叶温泉台"


func walk_frontier() -> bool:
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title!="石梁峡谷跨桥": continue
		var start := bridge.grade[0]
		await approach(Vector2(start.x,start.z))
		for i in range(3,bridge.grade.size(),3):
			var at := bridge.grade[i]
			if not await walk(Vector2(at.x,at.z)): return false
		var finish := bridge.grade[-1]
		if not await walk(Vector2(finish.x,finish.z)): return false
		print("Crossed the stone gorge bridge from the western bank")
		var at := Vector2(finish.x,finish.z)
		if not await walk(at+Vector2(7.9,.0)): return false
		await approach(Frontier.pixel(575.1,820))
		if not await walk(Frontier.pixel(579,820)): return false
		if game._wading_depth()<.55: return false
		await approach(Atlas.position_of(97))
		return await walk(Frontier.pixel(1265,847.8))
	return false


func ride_round_trip() -> bool:
	var approach_point := Gondola.station(0)-Gondola.forward(0)*10.2
	await approach(Vector2(approach_point.x,approach_point.z))
	var start := Gondola.board(0)
	if not await walk(Vector2(start.x,start.z)):
		print("Station approach floor ",Geo.floor_at(Vector2(approach_point.x,approach_point.z)),
			", player ",game.player.position,", deck ",start)
		for index in game.player.get_slide_collision_count():
			var collider := game.player.get_slide_collision(index).get_collider() as Node
			if collider!=null: print("Station approach collider ",collider.get_path())
		return false
	for bank in 2:
		if game._near()!="gondola_%d" % bank:
			print("Could not board ",bank," at ",game.player.position," expected ",Gondola.board(bank))
			return false
		game._interact()
		if not game.gondola.active(): return false
		var complete := false
		var total := ceili(game.gondola.duration*60.0)+55
		for i in total:
			await physics_frame
			if not game.gondola.active():
				complete = true
				break
			if not Game.Room._position_allowed(game.player.position,Gondola.RIDE): return false
			if game._skills_ready(): return false
		for i in 16: await physics_frame
		if not complete or not game.player.is_on_floor() or game.player.position.distance_to(Gondola.board(1-bank))>2.0:
			print("Incorrect disembarkation ",game.player.position," expected ",Gondola.board(1-bank))
			return false
		if bank==0:
			var lookout := Frontier.pixel(1346,847)
			var ramp := Gondola.board(1)
			var exit := ramp-Gondola.forward(1)*10.7
			if not await walk(Vector2(exit.x,exit.z)): return false
			if not await walk(lookout): return false
			if not await walk(Vector2(exit.x,exit.z)) or not await walk(Vector2(ramp.x,ramp.z)): return false
		print("Completed gondola leg ",bank," with safe landing")
	return true


func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for shot: Array in [
		[91,"maple-springs",Vector2(-4.9,6.2),Vector2(-.83,6.9),Vector2(19.0,3.0),2.36,1.42,15.51,66.0],
		[92,"stone-forest",Vector2(-10.9,-1.8),Vector2(-4.4,-.78),Vector2(19.1,10.7),2.61,2.34,14.88,65.0],
		[93,"meadow-ring",Vector2(-7.8,4.7),Vector2(1.5,1.6),Vector2(34,-10.6),2.53,9.55,15.19,66.0],
		[94,"lavender-slope",Vector2(-9.1,11.6),Vector2(-2.71,8.42),Vector2(14.8,15.0),2.55,1.54,16.79,66.0],
		[95,"black-stone-beach",Vector2(6.2,-11.07),Vector2(10.6,-5.5),Vector2(26.5,14.2),2.63,1.20,14.38,66.0],
		[96,"gorge-bridge",Vector2(-28.4,-1.17),Vector2(-23.63,.31),Vector2(12.2,1.21),2.49,1.35,15.42,65.0],
		[97,"tidal-saltworks",Vector2(-5.8,-2.4),Vector2(-2.3,-.72),Vector2(8.4,19.8),2.63,1.44,15.61,65.0],
		[98,"palm-oasis",Vector2(-5.03,-1.45),Vector2(1.52,-1.1),Vector2(31.8,-6),2.64,2.16,15.77,65.0],
		[99,"weather-shelter",Vector2(-9.05,-1.6),Vector2(-3.7,1.7),Vector2(-3.5,12.7),2.74,2.1,17.16,65.0],
		[100,"coastal-cableway",Vector2(23.2,20.2),Vector2(24.3,25.8),Vector2(25.0,41.3),3.25,5.6,15.98,64.0],
	]:
		var anchor := Atlas.position_of(shot[0])
		var stand: Vector2 = anchor+shot[3]
		var look: Vector2 = anchor+shot[4]
		game._walk_to(view_ground(stand)+Vector3.UP*.05,atan2(stand.x-look.x,stand.y-look.y))
		for i in 83: game.estate.stream.follow(stand)
		var camera := view_ground(anchor+shot[2])+Vector3.UP*float(shot[5])
		game.estate.lighting.apply(shot[7],camera)
		game.camera.global_position = camera
		game.camera.look_at(view_ground(look)+Vector3.UP*float(shot[6]))
		game.camera.fov = shot[8]
		for i in 7: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(shot[1]+".png"))==OK)
	game._walk_to(Gondola.board(0)+Vector3.UP*.083)
	game._update_location()
	assert(game.gondola.begin(game,0))
	game.gondola.step(game,game.gondola.duration*.36)
	var passenger := game.player.global_position
	for i in 102: game.estate.stream.follow(Vector2(passenger.x,passenger.z))
	var eye := passenger-Gondola.forward(0)*7.15+Gondola.forward(0).cross(Vector3.UP)*3.9+Vector3.UP*3.25
	game.estate.lighting.apply(15.8,eye)
	game.camera.global_position = eye
	game.camera.look_at(passenger+Gondola.forward(0)*12.0+Vector3.UP*2.78)
	game.camera.fov = 67.0
	for i in 8: await RenderingServer.frame_post_draw
	assert(game.viewport.get_texture().get_image().save_png(folder.path_join("gondola-in-flight.png"))==OK)
	print("ESTATE_FRONTIER_RENDER_OK")
