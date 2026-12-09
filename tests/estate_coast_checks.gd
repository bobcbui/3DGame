extends "res://tests/estate_woodland_checks.gd"

const Coast := Game.Estate.Coast


func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not profile_coast():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://coast-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await approach(Atlas.position_of(18))
	game._refresh()
	if not verify_map():
		quit(1)
		return
	if folder.is_empty():
		if not await playthrough():
			quit(1)
			return
		print("ESTATE_COAST_OK four coast landmarks, lake stair descent, reef and clifftop walks, both sea cave entrances and lighthouse")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()


func profile_coast() -> bool:
	var samples := 0
	var blocked := 0
	for route: Array in Coast.routes():
		for i in range(1,route.size()):
			var a: Vector2 = route[i-1]
			var b: Vector2 = route[i]
			var count := maxi(1,ceili(a.distance_to(b)/2.0))
			for j in count+1:
				var p := a.lerp(b,float(j)/count)
				samples += 1
				if is_finite(Atlas.deck_at(p)) or (Geo.playable(p) and Geo.floor_normal(p).y>.73): continue
				blocked += 1
				if blocked<=18: print("Coast route blocked at ",Atlas.to_pixel(p)," floor ",Geo.floor_at(p)," grade ",Geo.floor_normal(p).y)
	var landing := Atlas.position_of(18)
	var stairs := Coast.Plan.data.stairs
	var descent := Geo.floor_at(landing)-Geo.floor_at(Coast.stair_point(landing,float(stairs[3])-.15))
	var dry_plateau := Atlas.height_at(Coast.pixel(1392,579))
	print("ESTATE_COAST_PROFILE ",samples," samples, ",blocked," blocked, lakeside descent ",descent," m, eastern trench fixed at ",dry_plateau," m")
	return blocked==0 and descent>2.8 and descent<3.6 and dry_plateau>8.0


func verify_map() -> bool:
	var coast := game.estate.outside.get_node("AtlasEastCoast")
	for node: String in ["Coast13/ExposedTidalReefs","Coast16/FjordLighthouse/HarbourBeaconLens",
			"Coast18/CurvedLakeStairTreads","Coast20/SeaCliffLimestoneArch"]:
		if coast.has_node(node): continue
		push_error("Missing coast landmark: "+node)
		return false
	var pins := game.hud.chart._map_pins()
	for title: String in Coast.pins():
		if pins.get(title,Vector2.INF)==Coast.pins()[title]: continue
		push_error("Missing coast map pin: "+title)
		return false
	var graph: AStar2D = game.estate.trails.roads[0]
	for destination: int in [13,14,16,20,55,58,78]:
		var route := graph.get_point_path(graph.get_closest_point(Atlas.position_of(18)),graph.get_closest_point(Atlas.position_of(destination)))
		if route.size()>1 and route[-1].is_equal_approx(Atlas.position_of(destination)): continue
		push_error("Disconnected east coast navigation: "+str(destination))
		return false
	return true


func playthrough() -> bool:
	var lake := Atlas.position_of(18)
	await approach(lake+Vector2(1.1,0))
	for depth: float in [5.2,10.4,15.6]:
		if not await walk(Coast.stair_point(lake,depth)): return false
	if not game.player.is_on_floor() or game.player.position.y>1.25: return false
	if not await walk(lake): return false
	for probe: Array in [[13,Coast.pixel(1410,623)],[20,Coast.pixel(1419,317)],[16,Coast.pixel(1430,119)]]:
		var first := Atlas.position_of(probe[0])
		var last: Vector2 = probe[1]
		await approach(first)
		if not await walk(first.lerp(last,minf(1.0,20.5/first.distance_to(last)))): return false
	if not await test_portals(): return false
	var at := Atlas.position_of(16)
	await approach(at)
	game._refresh()
	game.estate.lighting.apply(23.0,game.player.global_position)
	game.estate.coast.step(.2,game.player.global_position,game.estate.lighting.lamp_strength)
	var glow: bool = game.estate.coast._ray.visible and game.estate.coast._lens.emission_energy_multiplier>0.0
	return glow and game.hud.area.text=="峡湾灯塔"


func test_portals() -> bool:
	var cave := game.estate.caves
	for index: int in [5,6]:
		var mark: Vector3 = cave.thresholds[index]
		var at := Vector2(mark.x,mark.z)
		var portal: Dictionary = Game.Caves.Layout.data.portals[index]
		var direction := Vector2(sin(portal.heading),cos(portal.heading))
		await approach(at+direction*6.0)
		if not await walk(at): return false
		if game._near()!="cave_%d" % index: return false
		game._interact()
		for i in 14: await physics_frame
		if not game.underground or game.player.position.distance_to(cave.arrivals[index])>.29: return false
		game._interact()
		for i in 14: await physics_frame
		if game.underground or game.player.position.distance_to(mark)>.31: return false
		print("East coast cave entered and exited: ",portal.room)
	return true


func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	var reef := Atlas.position_of(13)
	var tower := Atlas.position_of(16)
	var landing := Atlas.position_of(18)
	var ledge := Coast.pixel(1462,309)
	for shot: Array in [
		["tidal-shelf",reef+Vector2(-4.5,5.4),reef+Vector2(3.4,3.8),reef+Vector2(38,-2.7),2.88,1.1,15.4,65.0],
		["lake-steps",landing+Vector2(2.6,7.8),landing+Vector2(.84,3.2),landing+Vector2(-17.6,-.36),2.65,1.2,14.7,63.0],
		["sea-arch",ledge+Vector2(-9.25,3.6),ledge+Vector2(-2.85,1.24),Coast.pixel(1474,313.8),2.33,15.4,15.8,63.0],
		["lighthouse",tower+Vector2(7.6,21.6),tower+Vector2(4.3,11.2),tower+Vector2(-9.2,-4.7),2.90,7.7,16.27,62.0],
		["lighthouse-night",tower+Vector2(6.9,14.5),tower+Vector2(2.8,8.1),tower+Vector2(-9.2,-4.7),2.83,9.08,21.45,70.0],
	]:
		var eye := view_ground(shot[1])+Vector3.UP*float(shot[4])
		var aim := view_ground(shot[3])
		var position: Vector2 = shot[2]
		var looking: Vector2 = shot[3]
		game._walk_to(view_ground(position)+Vector3.UP*.06,atan2(position.x-looking.x,position.y-looking.y))
		for i in 98: game.estate.stream.follow(position)
		game.estate.lighting.apply(shot[6],eye)
		game.estate.coast.step(.14,eye,game.estate.lighting.lamp_strength)
		game.camera.global_position = eye
		aim.y = maxf(aim.y,.4)+float(shot[5])
		game.camera.look_at(aim)
		game.camera.fov = shot[7]
		for i in 7: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(shot[0]+".png"))==OK)
	print("ESTATE_COAST_RENDER_OK")
