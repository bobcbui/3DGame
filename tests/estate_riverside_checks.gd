extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const River := Game.Estate.Riverside
const Atlas := River.Atlas
const Geo := Game.Estate.Geo
var game: Game
var folder := ""

func _initialize() -> void:
	create_timer(230.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): folder = args[0]
	if not audit_routes() or not audit_hydrology():
		quit(1)
		return
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = "user://river-check-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults("male"),game.profile_path)==OK)
	root.add_child(game)
	while not game.initial_content_built or game.is_loading(): await process_frame
	var district := game.estate.outside.get_node("AtlasUpperRiver")
	assert(district.has_node("RiverMill") and district.has_node("WaterfallLookout"))
	for index: int in River.Plan.data.drops: assert(district.has_node("Waterfall%d" % index))
	await approach(Atlas.position_of(101))
	game._refresh()
	for name: String in River.pins(): assert(game.hud.chart._map_pins()[name]==River.pins()[name])
	if folder.is_empty():
		assert(await playthrough(),"River walk and mill checks")
		print("ESTATE_RIVER_OK both drops, three footbridges, mill wheel, lookout and map pins")
	else:
		await pictures()
	game.queue_free()
	await process_frame
	quit()

func playthrough() -> bool:
	await approach(River.pixel(512,309))
	if not await walk(River.pixel(516,315)): return false
	game._refresh()
	if game.hud.area.text!="瀑布观景台": return false
	for title: String in ["瀑潭栈桥","激流石桥","水磨木桥"]:
		if not await bridge_walk(title): return false
	await approach(Atlas.position_of(101))
	if not await walk(River.pixel(488.1,543.5)): return false
	var wheel := game.estate.riverside.wheel
	var before := wheel.rotation.x
	for i in 24: await physics_frame
	return absf(angle_difference(wheel.rotation.x,before))>.12

func audit_routes() -> bool:
	var samples := 0
	var obstacles := 0
	for spec: Array in River.Plan.data.routes:
		var trace: Array = spec[2]
		var faults := 0
		for i in range(1,trace.size()):
			var a := River.pixel(trace[i-1][0],trace[i-1][1])
			var b := River.pixel(trace[i][0],trace[i][1])
			var steps := maxi(1,ceili(a.distance_to(b)/3.75))
			for j in steps:
				var at := a.lerp(b,float(j)/steps)
				samples += 1
				if is_finite(Atlas.deck_at(at)): continue
				if Geo.playable(at) and Geo.floor_normal(at).y>=.68: continue
				faults += 1
				if faults<=3: print("River route blocked ",spec[0]," at ",Atlas.to_pixel(at)," ground ",Geo.floor_at(at)," normal ",Geo.floor_normal(at).y," water ",Atlas.water_level(at))
		if faults>0: print("River route obstacles ",spec[0]," ",faults)
		obstacles += faults
	print("ESTATE_RIVER_PROFILE ",samples," samples, ",obstacles," obstacles")
	return obstacles==0

func audit_hydrology() -> bool:
	for index: int in River.Plan.data.drops:
		var a: Array = River.Plan.data.upper[index]
		var b: Array = River.Plan.data.upper[index+1]
		var head := River.pixel(a[0],a[1])
		var foot := River.pixel(b[0],b[1])
		if Atlas.water_kind(head)!=Atlas.WATER_RIVER or Atlas.water_kind(foot)!=Atlas.WATER_RIVER:
			push_error("Missing water at a waterfall run")
			return false
		if (Atlas.water_level(head)-Atlas.water_level(foot)) < (a[2]-b[2])-.15:
			push_error("Waterfall levels disagree with the river survey")
			return false
	for sample: Array in River.Plan.data.millrace:
		var at := River.pixel(sample[0],sample[1])
		if Atlas.water_kind(at)!=Atlas.WATER_RIVER or Geo.floor_at(at)>=Atlas.water_level(at)-.25:
			push_error("Millrace loses water at %s" % str(sample))
			return false
	return true

func approach(at: Vector2) -> void:
	game._walk_to(game.estate.ground(at)+Vector3.UP*.09)
	game._focused = true
	game._sync_lock()
	for i in 19: await physics_frame
	game._update_location()

func bridge_walk(title: String) -> bool:
	var span: Atlas.Crossing
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title==title and (span==null or bridge.grade.size()>span.grade.size()): span = bridge
	if span==null: return false
	var first := Vector2(span.grade[0].x,span.grade[0].z)
	var next := Vector2(span.grade[1].x,span.grade[1].z)
	await approach(first-first.direction_to(next)*3.1)
	for i in range(0,span.grade.size(),4):
		var point := span.grade[i]
		if not await walk(Vector2(point.x,point.z)): return false
	var end := span.grade[-1]
	return await walk(Vector2(end.x,end.z))

func walk(to: Vector2) -> bool:
	var at := Vector2(game.player.position.x,game.player.position.z)
	var frames := ceili(at.distance_to(to)*22.0)+140
	forward(true)
	for i in frames:
		var delta := to-Vector2(game.player.position.x,game.player.position.z)
		if delta.length()<.31:
			forward(false)
			return true
		game.yaw = atan2(-delta.x,-delta.y)
		await physics_frame
	forward(false)
	print("River walk blocked at ",game.player.position," heading to ",to)
	for i in game.player.get_slide_collision_count():
		var hit := game.player.get_slide_collision(i)
		print(hit.get_collider()," at ",hit.get_position()," normal ",hit.get_normal())
	return false

func forward(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func pictures() -> void:
	assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	game.set_physics_process(false)
	game.set_process(false)
	game._set_holstered(true)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(1440,900)
	for view: Array in [
		["river-lookout",Vector2(516,315),Vector2(514.9,316.9),Vector2(533,306),3.25,57.0,68.0],
		["river-mill",Vector2(480.4,543.75),Vector2(478.7,543.6),Vector2(486.1,545),2.35,10.0,66.0],
		["river-stone-bridge",Vector2(510,423),Vector2(509,426),Vector2(531,424),2.9,11.7,67.0],
	]:
		var at := Atlas.to_world(view[1])
		var base := game.estate.ground(at)
		var deck := Atlas.deck_at(at)
		if is_finite(deck): base.y = maxf(base.y,deck)
		var look := Atlas.to_world(view[3])
		game._walk_to(base+.05*Vector3.UP,atan2(at.x-look.x,at.y-look.y))
		for i in 93: game.estate.stream.follow(at)
		var eye := game.estate.ground(Atlas.to_world(view[2]))+Vector3.UP*float(view[4])
		game.estate.lighting.apply(14.2,eye)
		game.camera.global_position = eye
		game.camera.look_at(Vector3(look.x,view[5],look.y))
		game.camera.fov = view[6]
		for i in 9: await RenderingServer.frame_post_draw
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(view[0]+".png"))==OK)
	print("ESTATE_RIVER_RENDER_OK")
