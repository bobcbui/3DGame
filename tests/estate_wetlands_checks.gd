extends "res://tests/estate_woodland_checks.gd"

const Wetlands := Game.Estate.Wetlands


func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not audit_profile():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://wetlands-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await approach(Atlas.position_of(71))
	game._refresh()
	if not verify_locations():
		quit(1)
		return
	if folder.is_empty():
		if not await playthrough():
			quit(1)
			return
		print("ESTATE_WETLANDS_OK 13 named sites, boardwalk, stone bridge, wadeable ford and estuary")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()


func audit_profile() -> bool:
	var samples := 0
	var blocked := 0
	var max_ford_depth := 0.0
	for spec: Array in Wetlands.Plan.data.routes:
		var trace: Array = spec[2]
		for index in range(1,trace.size()):
			var a := Wetlands.pixel(trace[index-1][0],trace[index-1][1])
			var b := Wetlands.pixel(trace[index][0],trace[index][1])
			var steps := maxi(1,ceili(a.distance_to(b)/2.0))
			for i in steps+1:
				var p := a.lerp(b,float(i)/steps)
				samples += 1
				if is_finite(Atlas.deck_at(p)) and spec[1]!="ford": continue
				if spec[1]=="ford":
					max_ford_depth = maxf(max_ford_depth,Geo.wading_depth(p))
				if Geo.playable(p) and Geo.floor_normal(p).y>.68: continue
				blocked += 1
				if blocked<10: print(spec[0]," impassable at ",Atlas.to_pixel(p))
	print("ESTATE_WETLANDS_PROFILE ",samples," samples, ",blocked," blocked, ford depth ",max_ford_depth)
	return blocked==0 and max_ford_depth>.30 and max_ford_depth<.75


func verify_locations() -> bool:
	var district := game.estate.outside.get_node("AtlasWetlands")
	for id: int in Wetlands.SITES:
		if not district.has_node(NodePath("Wetland%d" % id)): return false
	for path: String in ["Wetland71/FloatingLilyPads","Wetland74/RustCypressGrove","Wetland76/FordSteppingSlabs",
			"Wetland78/LakeFogPavilion","Wetland79/LimestoneSpringSource/SpringOverflow",
			"Wetland80/MoonlitReedBanks","Wetland14/FishingNetRack"]:
		if district.has_node(path): continue
		push_error("Wetland landmark missing: " + path)
		return false
	var pins := game.hud.chart._map_pins()
	var graph: AStar2D = game.estate.trails.roads[0]
	var entrance := graph.get_closest_point(Atlas.position_of(32))
	for title: String in Wetlands.pins():
		var point: Vector2 = Wetlands.pins()[title]
		if pins.get(title,Vector2.INF)!=point or Wetlands.name_at(point)!=title:
			push_error("Wetland map pin missing: " + title)
			return false
		var next := graph.get_closest_point(point)
		if graph.get_point_path(entrance,next).size()<2 or graph.get_point_position(next).distance_to(point)>5.9:
			push_error("Wetland navigation missing: " + title)
			return false
	var shore := graph.get_closest_point(Geo.Harbor.shore)
	return graph.get_point_path(shore,entrance).size()>2


func playthrough() -> bool:
	for title: String in ["晨雾木道","雾谷石桥","沙洲木栈桥"]:
		var selected: Atlas.Crossing
		for bridge: Atlas.Crossing in Atlas.crossings():
			if bridge.title==title and (selected==null or bridge.grade.size()>selected.grade.size()): selected = bridge
		if selected==null: return false
		var begin := selected.grade[0]
		await approach(Vector2(begin.x,begin.z))
		for i in range(3,selected.grade.size(),3):
			var sample := selected.grade[i]
			if not await walk(Vector2(sample.x,sample.z)): return false
		var finish := selected.grade[-1]
		if not await walk(Vector2(finish.x,finish.z)): return false
		print("Crossed ",title)
	var ford := Wetlands.ford_points()
	await approach(ford[0])
	for at: Vector2 in ford:
		if not await walk(at): return false
	await approach(Atlas.position_of(78))
	game._refresh()
	return game.player.is_on_floor() and game.hud.area.text=="湖雾木亭"


func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for shot: Array in [
		[71,"lily-bay",Vector2(-4.8,3.2),Vector2(21,-6),2.60,1.15,13.95],
		[72,"morning-boardwalk",Vector2(-14.5,-12.42),Vector2(14.0,10.0),2.26,1.17,7.25],
		[73,"willow-bank",Vector2(-12.5,-3.55),Vector2(15,1.7),2.2,1.44,14.82],
		[74,"cypress-grove",Vector2(-1.0,-6.4),Vector2(12.6,15.1),2.5,4.23,16.89],
		[75,"stone-crossing",Vector2(5.0,-3.6),Vector2(52,-20),2.74,2.20,15.9],
		[76,"iris-ford",Vector2(-19.8,-9.4),Vector2(17.0,8.5),2.33,1.71,14.73],
		[77,"peat-meadow",Vector2(-8.72,-2.8),Vector2(11.2,8.1),2.39,1.76,16.4],
		[78,"lake-pavilion",Vector2(-11.1,-4.84),Vector2(1.2,3.4),2.81,2.75,17.62],
		[79,"stone-spring",Vector2(3.45,-3.84),Vector2(-15.61,12.28),2.68,1.04,15.98],
		[80,"moonlit-reeds",Vector2(3.1,3.3),Vector2(19.3,-3.8),2.21,1.09,22.2],
		[14,"fishing-village",Vector2(-10.5,3.1),Vector2(6.3,3.5),2.37,1.95,16.16],
		[15,"reedy-estuary",Vector2(-3.43,-3.43),Vector2(14.5,9.7),2.41,1.54,16.32],
		[19,"sandbar-walkway",Vector2(-7.64,-3.15),Vector2(19.82,4.25),2.44,1.32,15.67],
	]:
		var anchor := Atlas.position_of(shot[0])
		var standing: Vector2 = anchor.lerp(anchor+Vector2(shot[2]),.62)
		var look: Vector2 = anchor+shot[3]
		var eye := view_ground(anchor+shot[2])+Vector3.UP*float(shot[4])
		eye.y = maxf(eye.y,.4+float(shot[4]))
		game._walk_to(view_ground(standing)+Vector3.UP*.045,atan2(standing.x-look.x,standing.y-look.y))
		for i in 84: game.estate.stream.follow(standing)
		game.estate.lighting.apply(shot[6],eye)
		game.camera.global_position = eye
		var view := view_ground(look)
		view.y = maxf(view.y,.4)+float(shot[5])
		game.camera.look_at(view)
		game.camera.fov = 68.0
		for i in 6: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(shot[1]+".png"))==OK)
	print("ESTATE_WETLANDS_RENDER_OK")
