extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Views := preload("res://games/princess/estate_scene_views.gd")
const Atlas := Views.Atlas


func _initialize() -> void:
	create_timer(420.0).timeout.connect(func(): quit(1))
	run.call_deferred()


func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty() or DisplayServer.get_name()=="headless":
		push_error("Run with a renderer and pass the screenshot directory after --")
		quit(1)
		return
	var folder := arguments[0]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("Could not create the screenshot directory")
		quit(1)
		return
	var game := preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path = "user://estate-view-survey-%d.json" % OS.get_process_id()
	assert(Game.Profile.write(Game.Profile.defaults(),game.profile_path)==OK)
	root.add_child(game)
	while game.is_loading() or not game.initial_content_built: await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	(game.viewport.get_parent() as SubViewportContainer).stretch = false
	game.viewport.size = Vector2i(800,600)
	game.character.hide()
	game.player.hide()
	if is_instance_valid(game.weapon_hand): game.weapon_hand.hide()
	if is_instance_valid(game.weapon_view): game.weapon_view.hide()
	var entries := Views.entries()
	assert(entries.size()==100)
	var results: Array[Dictionary] = []
	var ids: Array[int] = []
	if arguments.size()>2:
		for id in range(int(arguments[1]),int(arguments[2])+1): ids.append(id)
	elif arguments.size()>1:
		for token: String in str(arguments[1]).split(","):
			if token.is_valid_int(): ids.append(int(token))
	else:
		for id in range(1,101): ids.append(id)
	for id in ids:
		var view: Dictionary = entries[id]
		if bool(view.below)!=game.underground:
			var portals := game.estate.caves
			game._walk_to(portals.arrivals[0] if game.underground else portals.thresholds[0])
			game._use_cave_portal(0)
			assert(game.underground==view.below)
		var stand: Vector3 = view.stand
		var eye: Vector3 = view.eye
		var aim: Vector3 = view.aim
		var terrain := Vector2(stand.x,stand.z)
		if not view.below:
			game.estate.stream.follow(terrain,true,true)
			while not game.estate.stream.queue.is_empty():
				game.estate.stream.follow(terrain)
				await process_frame
		game._walk_to(stand+Vector3.UP*.05,deg_to_rad(-view.yaw))
		game.player.hide()
		game.character.hide()
		if is_instance_valid(game.weapon_hand): game.weapon_hand.hide()
		if is_instance_valid(game.weapon_view): game.weapon_view.hide()
		await physics_frame
		await physics_frame
		var probe := PhysicsRayQueryParameters3D.create(stand+Vector3.UP*1.4,stand-Vector3.UP*2.2)
		probe.exclude = [game.player.get_rid()]
		var floor_hit := game.player.get_world_3d().direct_space_state.intersect_ray(probe)
		var sight := PhysicsRayQueryParameters3D.create(eye,aim)
		sight.exclude = [game.player.get_rid()]
		var obstruction := game.player.get_world_3d().direct_space_state.intersect_ray(sight)
		var blocked := not obstruction.is_empty() and eye.distance_to(obstruction.position)<eye.distance_to(aim)-1.25
		if view.below:
			game.estate.caves.update_lights(stand,1.0)
		else:
			game.estate.lighting.apply(view.time,eye)
		game.camera.fov = view.fov
		game.camera.global_position = eye
		game.camera.look_at(aim)
		for frame in 3: await RenderingServer.frame_post_draw
		var filename := "%03d.png" % id
		assert(game.viewport.get_texture().get_image().save_png(folder.path_join(filename))==OK)
		var hit_height: Variant = floor_hit.position.y if not floor_hit.is_empty() else null
		var water: Variant = null
		if not view.below and Atlas.water_kind(terrain)!=Atlas.WATER_NONE:
			water = Atlas.water_level(terrain)
		if hit_height==null:
			push_error("Scene view %03d did not land on a walkable surface" % id)
		elif water!=null and float(hit_height)<float(water)-.33:
			push_error("Scene view %03d camera foot is under water" % id)
		results.append({
			"id":id,"name":view.name,"region":view.region,"source":view.source,"file":filename,
			"note":view.note,"context":view.context,"below":view.below,"time":view.time,"fov":view.fov,
			"landmark":_coordinates(Vector3(view.landmark.x,0,view.landmark.y)),
			"entry":[view.entry.x,view.entry.y],"stand":_coordinates(stand),"eye":_coordinates(eye),
			"aim":_coordinates(aim),"yaw":view.yaw,"floor":hit_height,"water":water
		})
		print("ESTATE_SCENE_VIEW %03d %s ground=%s water=%s sight=%s" % [id,view.name,hit_height,water,"blocked" if blocked else "clear"])
	var record := FileAccess.open(folder.path_join("views.json"),FileAccess.WRITE)
	assert(record!=null)
	record.store_string(JSON.stringify(results,"\t")+"\n")
	record.close()
	print("ESTATE_SCENE_VIEWS_CAPTURE_OK %d" % results.size())
	game.queue_free()
	await process_frame
	quit()


func _coordinates(value: Vector3) -> Array[float]:
	return [value.x,value.y,value.z]
