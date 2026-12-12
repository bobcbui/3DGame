extends "res://tests/estate_woodland_checks.gd"

const Country := Game.Estate.Country

func _initialize() -> void:
	# The irrigation span and quay alone now cover almost a kilometre.
	create_timer(480.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not audit_profile():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://country-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	# Visit the ten streaming neighbourhoods before inspecting the full district.
	for id in range(31,41):
		for job: Dictionary in game.estate.pending_scenery(Atlas.position_of(id)):
			game.estate.load_scenery(job)
	var district := game.estate.outside.get_node("AtlasCountryside")
	assert(district.get_child_count()==10)
	# Check the assembled scenes, including the transforms used by physics.
	for house: Node3D in district.find_children("VillageCottage*", "Node3D", true, false):
		assert(house.scale.y * (2.22 - .04) >= 2.31)
		var body := house.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
		var footprint := (body.get_child(0).shape as BoxShape3D).size
		assert(footprint.x >= 8.85 and footprint.z >= 5.69)
	for shed: Node3D in district.find_children("CountryOpenShed*", "Node3D", true, false):
		assert(shed.scale.y >= 1.0)
		assert(shed.find_children("*", "StaticBody3D", true, false).size()==6)
	for route: String in ["Country31/CultivatedFurrows","Country33/FloweringPearRows","Country36/VillageCottage",
		"Country38/CountryPier/CountryPierDeck","Country38/MooringSkiff0","Country39/ApiaryGardenWall","Country40/VillageGateFlagstones"]:
		assert(district.has_node(route),route)
	var orchard := district.get_node("Country33/FloweringPearRows") as MultiMeshInstance3D
	assert(orchard.multimesh.instance_count>10)
	await approach(Atlas.position_of(40))
	game._refresh()
	assert(game.hud.area.text=="雨檐村口")
	for name: String in Country.pins(): assert(game.hud.chart._map_pins()[name]==Country.pins()[name])
	if folder.is_empty():
		if not verify_route_graph() or not await playthrough():
			quit(1)
			return
		print("ESTATE_COUNTRY_OK all ten sites, cultivated roads, irrigation crossing, village eaves and accessible pier")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()

func audit_profile() -> bool:
	var count := 0
	var blocked := 0
	for spec: Array in Country.Plan.data.routes:
		var trace: Array = spec[2]
		var faults := 0
		for j in range(1,trace.size()):
			var a := Country.pixel(trace[j-1][0],trace[j-1][1])
			var b := Country.pixel(trace[j][0],trace[j][1])
			var tests := maxi(1,ceili(a.distance_to(b)/3.75))
			for sample in tests:
				var p := a.lerp(b,float(sample)/tests)
				count += 1
				if is_finite(Atlas.deck_at(p)) or (Geo.playable(p) and Geo.floor_normal(p).y>.68): continue
				faults += 1
				if faults<=4: print("Country route blocked ",spec[0]," at ",Atlas.to_pixel(p)," floor ",Geo.floor_at(p)," normal ",Geo.floor_normal(p).y)
		blocked += faults
	print("ESTATE_COUNTRY_PROFILE ",count," samples, ",blocked," obstacles")
	return blocked==0

func verify_route_graph() -> bool:
	var graph: AStar2D = game.estate.trails.roads[0]
	var field := Atlas.position_of(36)
	var rain := Atlas.position_of(40)
	var mill := Atlas.position_of(101)
	var port := Atlas.position_of(50)
	var north := graph.get_point_path(graph.get_closest_point(field),graph.get_closest_point(mill))
	var east := graph.get_point_path(graph.get_closest_point(rain),graph.get_closest_point(port))
	var label: String = game.estate.trails.direction_at(rain,mill,0.0,false)
	print("Country walking graph ",north.size()," nodes toward the mill, ",east.size()," toward the old town")
	return north.has(mill) and east.has(Atlas.position_of(38)) and east.has(port) and label.contains("河畔水磨")

func playthrough() -> bool:
	if not await country_section("下坡村田埂",0,1,18.0): return false
	if not await country_section("乡野渡口沿岸路",0,1,20.0): return false
	var bridge: Atlas.Crossing
	for span: Atlas.Crossing in Atlas.crossings():
		if span.title=="麦田与水渠菜圃":
			bridge = span
			break
	if bridge==null:
		push_error("Irrigation crossing has no bridge")
		return false
	var first := Vector2(bridge.grade[0].x,bridge.grade[0].z)
	var next := Vector2(bridge.grade[1].x,bridge.grade[1].z)
	await approach(first-first.direction_to(next)*3.2)
	for i in range(0,bridge.grade.size(),3):
		if not await walk(Vector2(bridge.grade[i].x,bridge.grade[i].z)): return false
	var last := bridge.grade[-1]
	if not await walk(Vector2(last.x,last.z)): return false
	await approach(Atlas.position_of(38))
	var dock := Atlas.country_dock_grade()
	for i in range(1,dock.size()):
		var point := Vector2(dock[i].x,dock[i].z)
		if i==dock.size()-1: point -= (point-Vector2(dock[i-1].x,dock[i-1].z)).normalized()*1.35
		if not await walk(point): return false
	var end := Vector2(game.player.position.x,game.player.position.z)
	return Geo.playable(end) and absf(game.player.position.y-Atlas.country_dock_at(end))<.24 and game.player.is_on_floor()

func country_section(title: String,start: int,end: int,length: float) -> bool:
	for spec: Array in Country.Plan.data.routes:
		if spec[0]!=title: continue
		var trace: Array = spec[2]
		var a := Country.pixel(trace[start][0],trace[start][1])
		var b := Country.pixel(trace[end][0],trace[end][1])
		await approach(a)
		return await walk(a+a.direction_to(b)*minf(a.distance_to(b),length))
	return false

func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for row: Array in [
		[31,"wheat-lane",Vector2(13.9,19.1),Vector2(11.57,13.6),Vector2(4.1,-2.5),2.63,2.18,14.7,66.0],
		[32,"rice-terraces",Vector2(11.9,10.9),Vector2(12.9,6.63),Vector2(45.3,-15.4),2.88,3.14,14.0,67.0],
		[33,"pear-orchard",Vector2(12.6,2.4),Vector2(2.3,.55),Vector2(-14.6,-5.3),1.96,2.10,15.4,65.0],
		[34,"pumpkin-farm",Vector2(-9.1,3.88),Vector2(-2.27,.1),Vector2(15.47,-9.36),2.55,2.53,15.3,66.0],
		[35,"vineyard-slope",Vector2(10.2,3.45),Vector2(4.0,-3.4),Vector2(-18.1,-10.0),2.61,2.54,15.4,67.0],
		[36,"hillside-village",Vector2(7.3,13.3),Vector2(2.3,3.5),Vector2(-9.53,-10.63),2.48,2.62,14.5,68.0],
		[37,"garden-channel",Vector2(-1.35,9.85),Vector2(1.7,6.5),Vector2(-7.1,-6.2),2.62,1.61,14.28,65.0],
		[38,"farm-quay",Vector2(11.1,13.1),Vector2(14.8,19.68),Vector2(19.0,35.9),2.51,1.3,16.58,66.0],
		[39,"stone-apiary",Vector2(-1.4,7.6),Vector2(2.7,3.46),Vector2(13.14,-12.17),2.44,1.91,15.85,65.0],
		[40,"rain-eaves",Vector2(-16.8,-2.9),Vector2(-4.63,.05),Vector2(11.28,.73),2.25,1.84,18.77,67.0],
	]:
		var anchor := Atlas.position_of(row[0])
		var standing: Vector2 = anchor+row[3]
		var target: Vector2 = anchor+row[4]
		game._walk_to(view_ground(standing)+Vector3.UP*.07,atan2(standing.x-target.x,standing.y-target.y))
		for i in 84: game.estate.stream.follow(standing)
		var eye := view_ground(anchor+row[2])+Vector3.UP*float(row[5])
		game.estate.lighting.apply(row[7],eye)
		game.camera.global_position = eye
		game.camera.look_at(view_ground(target)+Vector3.UP*float(row[6]))
		game.camera.fov = row[8]
		for i in 7: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(row[1]+".png"))==OK)
	print("ESTATE_COUNTRY_RENDER_OK")

func view_ground(at: Vector2) -> Vector3:
	var ground := super.view_ground(at)
	var deck := Atlas.country_dock_at(at)
	if is_finite(deck): ground.y = maxf(deck,ground.y)
	return ground
