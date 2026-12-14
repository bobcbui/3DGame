extends SceneTree
## Exercise the playable island, including the physics step after a jump.

const Hub := preload("res://scripts/game_hub.gd")
const Game := preload("res://games/princess/game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const DNA := preload("res://scripts/character_dna.gd")

func _initialize() -> void:
	create_timer(180.0, true, false, true).timeout.connect(func():
		push_error("Island character test timed out")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	var spaces := Hub.GAMES.filter(func(entry): return entry.title.begins_with("我的空间"))
	assert(spaces.size() == 1 and spaces[0].scene_path == Game.resource_path)
	var game := Game.instantiate()
	var data := Profile.defaults("male")
	data.wardrobe = {"glasses":"round_gold", "top":"mint_jacket"}
	var packet := DNA.encode(data, 8412)
	game.profile_path = "res://build/hybrid-game-%d.json" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	assert(Profile.write(Profile.defaults("male"),game.profile_path)==OK)
	game.character_data = packet
	root.add_child(game)
	while not game.initial_content_built: await process_frame
	assert(game.indoors)
	var original = game.character
	await _blocked_trip(game)
	game._show("map")
	assert(game.hud._yunlan_trip.is_visible_in_tree())
	game.hud._yunlan_trip.pressed.emit()
	while game._teleporting: await process_frame
	for frame in 24: await physics_frame
	assert(game.character == original and not game.indoors)
	assert(game.hud.area.text=="漂游岛" and game.is_physics_processing())
	print("YUNLAN_LANDED ",game.player.global_position)
	assert(game.initial_content_built and game.player.is_on_floor())
	assert(game.character.export_dna() == packet and game.character.sculpted)
	assert(game.character.motion.contact_body == game.player)
	assert(game.yunlan._residents.size() == 3)
	var skeletons := [game.character.skeleton]
	for resident in game.yunlan._residents:
		assert(resident.rig.sculpted and not skeletons.has(resident.rig.skeleton))
		skeletons.append(resident.rig.skeleton)
	var items := game.find_child("ItemHotbar", true, false) as HBoxContainer
	# The gathering bar is contextual. Use the same input path as the player
	# and leave gathering mode before testing the normal movement controller.
	assert(items and not items.is_visible_in_tree() and not game.sandbox.active)
	var gather := InputEventKey.new()
	gather.physical_keycode = KEY_N
	gather.pressed = true
	game._focused = true
	game._sync_lock()
	game._input(gather)
	assert(game.sandbox.active and items.is_visible_in_tree() and items.get_child_count() == 9)
	game._input(gather)
	assert(not game.sandbox.active and not items.is_visible_in_tree())

	# Simulate releasing the direction key while moving, then jumping in place.
	game._locked = false
	game._set_holstered(true)
	game.character.rotation.y = 1.25
	var origin: Vector3 = game.player.global_position
	game.player.velocity.x = game._movement_speed(false)
	for frame in 22: await physics_frame
	assert(game.player.global_position.x > origin.x + 0.1)
	assert(is_zero_approx(game.player.velocity.x))
	var stopped_yaw: float = game.character.rotation.y
	game.jump_buffer = 0.12
	for frame in 11: await physics_frame
	assert(not game.player.is_on_floor() and game.player.velocity.y > 0.0)
	var peak: float = game.player.global_position.y
	for frame in 70:
		await physics_frame
		peak = maxf(peak, game.player.global_position.y)
		assert(game.character.locks.attachment.global_transform.is_finite())
		assert(game.camera.global_transform.is_finite())
	assert(peak > origin.y + 0.4 and game.player.is_on_floor())
	assert(is_equal_approx(game.character.rotation.y, stopped_yaw))
	# Follow the switchbacks in small physical steps, without warping across the gate.
	var island = game.yunlan
	var body: CharacterBody3D = game.player
	for step in 310:
		var pos: Vector3 = island.to_local(body.global_position)
		if pos.z < 4.8: break
		var dir := Vector2(island.Terrain.path_center(pos.z-0.35)-pos.x,-0.35).normalized()
		body.velocity.x = dir.x*4.0
		body.velocity.z = dir.y*4.0
		await physics_frame
	print("GATE_APPROACH ",island.to_local(body.global_position))
	assert(game._near()=="yunlan" and game._island_interaction().id=="gate")
	for step in 24:
		body.velocity.z = -4.0
		await physics_frame
	assert(island.to_local(body.global_position).z > 3.2)
	game._interact()
	assert(island._gate_open)
	for step in 150:
		if island.to_local(body.global_position).z < -2.9: break
		body.velocity.z = -4.0
		await physics_frame
	print("HALL_APPROACH ",island.to_local(body.global_position))
	assert(game._near()=="yunlan" and game._island_interaction().id=="hall")
	game._interact()
	assert(island._hall_open)
	for step in 50:
		body.velocity.z = -4.0
		await physics_frame
	assert(island.to_local(body.global_position).z < -4.8)
	game._walk_to(island.to_global(island.people[2].position + Vector3(0,.12,.8)))
	assert(game._island_interaction().id=="npc")
	game._interact()
	assert(game.hud.notice.text.contains(island.people[2].name))
	var resume: Vector3 = game._spawn_position()
	assert(resume.distance_to(origin) < 0.6)
	game._show("map")
	assert(game.hud._castle_trip.is_visible_in_tree())
	game.hud._castle_trip.pressed.emit()
	while game._teleporting: await process_frame
	for frame in 20: await physics_frame
	assert(game.is_physics_processing() and original == game.character and body.is_on_floor())
	assert(Vector2(body.position.x,body.position.z).distance_to(game.Estate.GATE)<6)
	print("CASTLE_RETURN ",body.global_position)
	var profile: String = game.profile_path
	game.free()
	await process_frame
	var restored := Game.instantiate()
	restored.profile_path = profile
	root.add_child(restored)
	while not restored.initial_content_built: await process_frame
	for frame in 22: await physics_frame
	var reentry: Vector3 = restored.player.global_position
	assert(restored.player.is_on_floor() and not restored.indoors)
	assert(Vector2(reentry.x,reentry.z).distance_to(restored.Estate.GATE)<6)
	restored.free()
	await process_frame
	print("HYBRID_GAME_OK")
	quit()


func _blocked_trip(game) -> void:
	var trip = game.Travel.resolve(game.Map.Views.YUNLAN_ID, -1, game.yaw)
	assert(trip != null and game.Travel.resolve(-1, 9999, 0.0) == null)
	var blocker := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(14, 32, 14)
	collision.shape = shape
	blocker.add_child(collision)
	game.estate.add_child(blocker)
	blocker.global_position = trip.position
	await physics_frame
	game._show("map")
	var previous: Vector3 = game.player.global_position
	var saved: Variant = game.inventory.preference("last_map_teleport", {})
	await game._teleport_map_view(game.Map.Views.YUNLAN_ID, trip.region)
	assert(game.indoors and game.player.global_position.is_equal_approx(previous))
	assert(game.inventory.preference("last_map_teleport", {}) == saved)
	assert(not game._teleporting and not game.is_loading() and game.is_physics_processing())
	assert(game._page == "map" and not game._locked)
	game._show("")
	assert(game._locked)
	blocker.free()
	await physics_frame
	print("BLOCKED_TRIP_OK")
