extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Forest := Game.Estate.Woodland
const Atlas := Forest.Atlas
const Geo := Game.Estate.Geo
var game: Game
var folder := ""

func _initialize() -> void:
	create_timer(245.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not audit_profile():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://woodland-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	await game.estate.prepare_scenery(Atlas.position_of(8))
	var forest := game.estate.outside.get_node("AtlasWoodland")
	assert(forest.get_child_count()==10)
	assert(forest.has_node("Woodland3/AncientOak"))
	assert(forest.has_node("Woodland7/FallenFernValleyOak"))
	assert(forest.has_node("Woodland8/WhiteFlowerWindmill/WindmillAxle"))
	assert(forest.has_node("Woodland9/MapleStairTreads"))
	assert(forest.has_node("Woodland10/PineTrailPuddle"))
	await approach(Atlas.position_of(8))
	game._refresh()
	for title: String in Forest.pins(): assert(game.hud.chart._map_pins()[title]==Forest.pins()[title])
	assert(game.hud.area.text=="白花丘陵")
	if folder.is_empty():
		if not verify_route_graph() or not await playthrough():
			quit(1)
			return
		print("ESTATE_WOODLAND_OK ten landmarks, trail directions, fern crossing, open gate, maple steps and rotating windmill")
	else:
		await render_gallery()
	game.queue_free()
	await process_frame
	quit()

func audit_profile() -> bool:
	var count := 0
	var blocked := 0
	for i in Forest.Plan.data.routes.size():
		var spec: Array = Forest.Plan.data.routes[i]
		var trace: Array = spec[2]
		var faults := 0
		for j in range(1,trace.size()):
			var a := Forest.pixel(trace[j-1][0],trace[j-1][1])
			var b := Forest.pixel(trace[j][0],trace[j][1])
			var tests := maxi(1,ceili(a.distance_to(b)/3.75))
			for sample in tests:
				var p := a.lerp(b,float(sample)/tests)
				count += 1
				if is_finite(Atlas.deck_at(p)) or (Geo.playable(p) and Geo.floor_normal(p).y>.68): continue
				faults += 1
				if faults<=3: print("Woodland route blocked ",spec[0]," at ",Atlas.to_pixel(p)," floor ",Geo.floor_at(p)," normal ",Geo.floor_normal(p).y)
		blocked += faults
	print("ESTATE_WOODLAND_PROFILE ",count," samples, ",blocked," obstacles")
	return blocked==0

func verify_route_graph() -> bool:
	var graph: AStar2D = game.estate.trails.roads[0]
	var edge := Atlas.position_of(6)
	var flowers := Atlas.position_of(8)
	var river_mill := Atlas.position_of(101)
	var ridge := Atlas.position_of(102)
	var route := graph.get_point_path(graph.get_closest_point(edge),graph.get_closest_point(ridge))
	var joined := route.has(edge) and route.has(flowers) and route.has(ridge)
	var pine_entry := graph.get_closest_point(Forest.pixel(487,277))
	var direct := graph.are_points_connected(pine_entry,graph.get_closest_point(ridge))
	var fern_path := graph.get_point_path(graph.get_closest_point(flowers),graph.get_closest_point(Atlas.position_of(7)))
	var mill_path := graph.get_point_path(graph.get_closest_point(flowers),graph.get_closest_point(river_mill))
	var sign: String = game.estate.trails.direction_at(flowers,river_mill,0.0,false)
	print("Woodland walking graph ",route.size()," vertices to Autumn Ridge, ",mill_path.size()," to watermill")
	return joined and direct and fern_path.has(Atlas.position_of(7)) and mill_path.has(river_mill) and sign.contains("河畔水磨")

func playthrough() -> bool:
	if not await section("牧场南门",0,1): return false
	if not await section("桦林石丘环径",2,4): return false
	if not await section("古橡树至枫林",5,6): return false
	var span: Atlas.Crossing
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title=="蕨谷栈道":
			span = bridge
			break
	if span==null: return false
	var first := Vector2(span.grade[0].x,span.grade[0].z)
	var next := Vector2(span.grade[1].x,span.grade[1].z)
	await approach(first-first.direction_to(next)*3.0)
	for i in range(0,span.grade.size(),3):
		if not await walk(Vector2(span.grade[i].x,span.grade[i].z)): return false
	var finish := Vector2(span.grade[-1].x,span.grade[-1].z)
	if not await walk(finish): return false
	await approach(Forest.pixel(418,557))
	if not await walk(Forest.pixel(417.2,556.0)): return false
	var spinning := game.estate.woodland.sails
	var starting := spinning.rotation.z
	for i in 35: await physics_frame
	return absf(angle_difference(spinning.rotation.z,starting))>.08

func section(title: String,first: int,last: int) -> bool:
	for row: Array in Forest.Plan.data.routes:
		if row[0]!=title: continue
		var path: Array = row[2]
		await approach(Forest.pixel(path[first][0],path[first][1]))
		for index in range(first+1,last+1):
			if not await walk(Forest.pixel(path[index][0],path[index][1])):
				print("Failed woodland section: ",title)
				return false
		return true
	return false

func approach(point: Vector2) -> void:
	var base := game.estate.ground(point)
	var deck := Atlas.deck_at(point)
	if is_finite(deck): base.y = maxf(deck,base.y)
	game._walk_to(base+Vector3.UP*.095)
	game._focused = true
	game._sync_lock()
	for i in 18: await physics_frame
	game._update_location()

func walk(to: Vector2) -> bool:
	var start := Vector2(game.player.position.x,game.player.position.z)
	var maximum := ceili(start.distance_to(to)*21.0)+115
	var arrived := false
	hold(true)
	for i in maximum:
		var direction := to-Vector2(game.player.position.x,game.player.position.z)
		if direction.length()<.30:
			arrived = true
			break
		game.yaw = atan2(-direction.x,-direction.y)
		await physics_frame
	hold(false)
	if arrived: return true
	print("Walk blocked at ",Atlas.to_pixel(Vector2(game.player.position.x,game.player.position.z))," to ",Atlas.to_pixel(to))
	for i in game.player.get_slide_collision_count():
		var hit := game.player.get_slide_collision(i)
		print("Collider ",hit.get_collider()," normal ",hit.get_normal())
	return false

func hold(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func render_gallery() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for scene: Array in [
		[1,"bluebell-slope",Vector2(-4.6,5.9),Vector2(-.8,1.05),Vector2(-8.0,-7.5),2.6,2.75,14.4,65.0],
		[2,"birch-fork",Vector2(5.0,5.8),Vector2(0.4,0.2),Vector2(-8.0,-5.2),2.25,2.60,14.0,62.0],
		[3,"ancient-oak",Vector2(-5.9,8.0),Vector2(-.1,2.26),Vector2(7.0,-5.0),2.35,4.65,15.0,63.0],
		[6,"morning-forest",Vector2(-6.5,5.2),Vector2(-1.1,1.1),Vector2(9.3,-9.0),2.0,3.15,7.1,66.0],
		[7,"fern-boardwalk",Vector2(6.8,-.10),Vector2(2.9,.05),Vector2(-8.3,-1.8),2.41,2.95,14.1,66.0],
		[8,"whiteflower-windmill",Vector2(-7.2,7.8),Vector2(-1.40,1.8),Vector2(6.8,-14.5),2.55,4.45,13.5,65.0],
		[9,"maple-stairs",Vector2(2.7,10.2),Vector2(.66,5.35),Vector2(-2.7,-1.15),2.2,1.5,15.9,68.0],
		[10,"pine-trail",Vector2(-7.1,10.0),Vector2(-1.2,2.06),Vector2(12.4,-1.3),2.29,1.65,16.8,64.0],
	]:
		var anchor := Atlas.position_of(scene[0])
		var at: Vector2 = anchor+scene[3]
		var focus: Vector2 = anchor+scene[4]
		game._walk_to(view_ground(at)+Vector3.UP*.07,atan2(at.x-focus.x,at.y-focus.y))
		for i in 96: game.estate.stream.follow(at)
		var eye := view_ground(anchor+scene[2])+Vector3.UP*float(scene[5])
		game.estate.woodland.step(1.0,eye,scene[7])
		game.estate.lighting.apply(scene[7],eye)
		game.camera.global_position = eye
		game.camera.look_at(view_ground(focus)+Vector3.UP*float(scene[6]))
		game.camera.fov = scene[8]
		for i in 7: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(scene[1]+".png"))==OK)
	print("ESTATE_WOODLAND_RENDER_OK")

func view_ground(at: Vector2) -> Vector3:
	var result := game.estate.ground(at)
	var deck := Atlas.deck_at(at)
	if is_finite(deck): result.y = maxf(result.y,deck)
	return result
