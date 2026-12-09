extends "res://tests/estate_woodland_checks.gd"

const Winter := Game.Estate.Winter


func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not winter_profile():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://winter-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await approach(Atlas.position_of(83))
	game._refresh()
	if not verify_locations():
		quit(1)
		return
	if folder.is_empty():
		if not await playthrough():
			quit(1)
			return
		print("ESTATE_WINTER_OK ten landmarks, connected to highland passes, walk across snow bridge, steps, winter village and lake pier")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()


func winter_profile() -> bool:
	var samples := 0
	var blocked := 0
	for spec: Array in Winter.Plan.data.routes:
		var trace: Array = spec[2]
		var faults := 0
		for i in range(1,trace.size()):
			var a := Winter.pixel(trace[i-1][0],trace[i-1][1])
			var b := Winter.pixel(trace[i][0],trace[i][1])
			var divisions := maxi(1,ceili(a.distance_to(b)/2.25))
			for j in divisions+1:
				var at := a.lerp(b,float(j)/divisions)
				samples += 1
				if is_finite(Atlas.deck_at(at)) or (Geo.playable(at) and Geo.floor_normal(at).y>.71): continue
				faults += 1
				if faults<5: print("Route ",spec[0]," blocked at ",Atlas.to_pixel(at)," grade ",Geo.floor_at(at)," normal ",Geo.floor_normal(at).y)
		blocked += faults
	print("ESTATE_WINTER_PROFILE ",samples," samples, ",blocked," blocked")
	return blocked==0


func verify_locations() -> bool:
	var winter := game.estate.outside.get_node("AtlasNorthernWinter")
	for node: String in ["Winter81/FirstSnowCabin","Winter83/SnowRidgeWatchhouse","Winter85/SnowLadenFirs",
			"Winter86/ShelvedIcefall","Winter86/IceCurtainIcicles","Winter87/SnowlineStepTreads",
			"Winter88/VillageNorthInn","Winter88/VillageWoodwright","Winter89/WinterLakePier/WinterPierDeck",
			"Winter90/WarmValleyFarmhouse"]:
		if winter.has_node(node): continue
		push_error("Missing winter landmark: "+node)
		return false
	var pins := game.hud.chart._map_pins()
	var graph: AStar2D = game.estate.trails.roads[0]
	var start := graph.get_closest_point(Atlas.position_of(81))
	for title: String in Winter.pins():
		var spot: Vector2 = Winter.pins()[title]
		if pins.get(title,Vector2.INF)!=spot or Winter.name_at(spot)!=title: return false
		var target := graph.get_closest_point(spot)
		if target==start: continue
		if graph.get_point_path(start,target).size()>1 and graph.get_point_position(target)==spot: continue
		push_error("Disconnected winter waypoint: "+title)
		return false
	for id: int in [22,23,103,54]:
		if graph.get_point_path(start,graph.get_closest_point(Atlas.position_of(id))).size()<2:
			push_error("Winter route fails to connect to atlas landmark "+str(id))
			return false
	return game.hud.area.text=="雪岭哨屋"


func playthrough() -> bool:
	var snow_bridge: Atlas.Crossing
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title=="雪谷木桥" and is_finite(Atlas.deck_at(Atlas.position_of(84))):
			snow_bridge = bridge
			break
	if snow_bridge==null: return false
	var head := snow_bridge.grade[0]
	await approach(Vector2(head.x,head.z))
	for i in range(3,snow_bridge.grade.size(),3):
		var row := snow_bridge.grade[i]
		if not await walk(Vector2(row.x,row.z)): return false
	var landing := snow_bridge.grade[-1]
	if not await walk(Vector2(landing.x,landing.z)): return false
	print("Crossed winter bridge over meltwater")
	await approach(Atlas.position_of(87))
	var upper := Winter.pixel(847,192)
	if not await walk(upper) or not await walk(Atlas.position_of(87)): return false
	print("Descended and climbed the snowline stairway")
	await approach(Winter.pixel(615,145))
	if not await walk(Atlas.position_of(86)): return false
	var plaza := Atlas.position_of(88)
	await approach(plaza+Vector2(-6.5,3.3))
	if not await walk(plaza+Vector2(10.5,3.4)): return false
	var dock := Atlas.winter_dock_grade()
	await approach(Atlas.position_of(89))
	for i in range(1,dock.size()):
		var at := Vector2(dock[i].x,dock[i].z)
		if i==dock.size()-1: at -= (at-Vector2(dock[i-1].x,dock[i-1].z)).normalized()*1.22
		if not await walk(at): return false
	var actual := Vector2(game.player.position.x,game.player.position.z)
	var deck := Atlas.winter_dock_at(actual)
	if game.player.is_on_floor() and absf(game.player.position.y-deck)<.28:
		print("Reached the winter lake pier above the ice water")
		return true
	print("Winter pier mismatch at ",Atlas.to_pixel(actual)," player ",game.player.position.y," deck ",deck)
	return false


func view_ground(at: Vector2) -> Vector3:
	var ground := super.view_ground(at)
	var dock := Atlas.winter_dock_at(at)
	if is_finite(dock): ground.y = maxf(ground.y,dock)
	return ground


func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for shot: Array in [
		[81,"first-snow",Vector2(-10.9,-4.8),Vector2(-4.6,-1.4),Vector2(15,-4.8),2.45,1.98,14.35,65.0],
		[82,"pine-shore",Vector2(-3.2,6.3),Vector2(.73,5.2),Vector2(23.5,5.65),2.59,1.49,14.7,66.0],
		[83,"ridge-watchhouse",Vector2(15.8,1.04),Vector2(10.2,.35),Vector2(-8.83,-10.4),2.62,3.38,15.63,67.0],
		[84,"snow-bridge",Vector2(-11.9,-5.4),Vector2(-4.9,-2.8),Vector2(22.9,.5),2.25,1.74,15.61,66.0],
		[85,"dusk-firs",Vector2(-11.5,1.7),Vector2(-1.95,1.72),Vector2(18.2,7.5),2.67,1.64,18.60,66.0],
		[86,"frozen-falls",Vector2(-3.5,9.1),Vector2(1.95,4.2),Vector2(31.1,-9.0),2.71,12.3,15.5,67.0],
		[87,"snowline-steps",Vector2(1.82,15.65),Vector2(.35,10.8),Vector2(.2,-8.2),2.33,1.47,14.8,68.0],
		[88,"snow-village",Vector2(-9.1,6.3),Vector2(-4.3,5.2),Vector2(20.7,-5.7),2.44,2.5,16.72,65.0],
		[89,"lake-winter-night",Vector2(.73,-6.4),Vector2(-3.0,-2.53),Vector2(-22,14),2.51,1.4,21.21,66.0],
		[90,"thaw-valley",Vector2(-11.2,-2.2),Vector2(-4.7,1.1),Vector2(18.7,-7.9),2.54,2.45,14.34,65.0],
	]:
		var anchor := Atlas.position_of(shot[0])
		var stand: Vector2 = anchor+shot[3]
		var focus: Vector2 = anchor+shot[4]
		var eye := view_ground(anchor+shot[2])+Vector3.UP*float(shot[5])
		game._walk_to(view_ground(stand)+Vector3.UP*.07,atan2(stand.x-focus.x,stand.y-focus.y))
		for i in 93: game.estate.stream.follow(stand)
		game.estate.lighting.apply(shot[7],eye)
		game.camera.global_position = eye
		game.camera.look_at(view_ground(focus)+Vector3.UP*float(shot[6]))
		game.camera.fov = shot[8]
		for i in 6: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(shot[1]+".png"))==OK)
	print("ESTATE_WINTER_RENDER_OK")
