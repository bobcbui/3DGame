extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Journey := Data.Journey
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")

var game: Session

func _initialize() -> void:
	create_timer(35.0, true, false, true).timeout.connect(func():
		push_error("Cultivation swimming checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "涉水试客"})
	root.add_child(game)
	assert(game.landscape.has_node("IslandWater"))
	var islands := game.landscape.get_node("OffshoreIslands") as MeshInstance3D
	assert(islands != null and islands.get_child_count() == 0)
	assert(await _cross_river())
	assert(await _cross_lake())
	assert(await _swim_spring())
	assert(await _cross_coast())
	assert(await _check_sea_limit())
	assert(await _check_party_swimmer())
	print("MORPH_CULTIVATION_SWIM_OK")
	quit()

func _cross_river() -> bool:
	var x := -42.0
	var center := Journey.river_center(x)
	var bank := Journey.river_half_width(x) + 1.8
	game._ground_teleport(Vector2(x, center + bank), 0.0)
	return await _cross_to(center - bank + 0.5, "river")

func _cross_lake() -> bool:
	var center := Journey.LAKE_CENTER
	var bank := Journey.LAKE_RADII.y * 1.25
	game._ground_teleport(center + Vector2(0, bank), 0.0)
	return await _cross_to(center.y - bank + 0.5, "lake")

func _cross_to(target_z: float, label: String) -> bool:
	await _step_frames(16)
	game.yaw = 0.0
	_drive(KEY_W, true)
	var waded_in := false
	var swam := false
	var waded_out := false
	for frame in 380:
		await physics_frame
		if game._swimming:
			swam = true
		elif game._water_depth > 0.0:
			assert(game._water_depth <= Journey.SHALLOW_LIMIT)
			waded_in = waded_in or not swam
			waded_out = waded_out or swam
		if game.player.position.z <= target_z and game.player.is_on_floor() and game._water_depth <= 0.0:
			break
	_drive(KEY_W, false)
	var reached := game.player.position.z <= target_z and game._water_depth <= 0.0
	if not reached or not (waded_in and swam and waded_out):
		push_error("%s crossing ended at %s, depth %.2f, waded/swum/waded %s/%s/%s" %
			[label, game.player.position, game._water_depth, waded_in, swam, waded_out])
	return reached and waded_in and swam and waded_out

func _swim_spring() -> bool:
	var water := Journey.spring_level
	var center := Journey.spring_center
	var mountain := game.landscape.get_node("YunlingRange")
	assert(is_equal_approx((mountain.get_node("SectSpringPool") as Node3D).position.y, water))
	assert(mountain.find_child("SectSpringFalls", true, false) != null)
	assert(not game._is_journey_ground(center))
	assert(game.landscape.ground_height(center.x, center.y) < water - 3.0)
	game._teleport(Vector3(center.x, water - Journey.SWIM_DRAFT, center.y), -PI * 0.5)
	await _step_frames(20)
	assert(game._swimming and game._area() == "映泉潭" and game._water_depth > 3.0)
	assert(absf(game.player.position.y - (water - Journey.SWIM_DRAFT)) < 0.08)
	assert(game.camera.position.y > water and game.party._valid_pose(game.player.position, 0.0))
	var waded := false
	_drive(KEY_W, true)
	for i in 370:
		await physics_frame
		waded = waded or (not game._swimming and game._water_depth > 0.0)
		if game.player.position.x > center.x + 9.0 and game.player.is_on_floor():
			break
	_drive(KEY_W, false)
	return waded and not game._swimming and game._water_depth == 0.0 and game.player.is_on_floor()

func _cross_coast() -> bool:
	game._ground_teleport(Vector2(85.0, 4.0), -PI / 2.0)
	await _step_frames(16)
	_drive(KEY_W, true)
	for frame in 320:
		if game._swimming and game._water_depth > 2.1:
			break
		await physics_frame
	_drive(KEY_W, false)
	assert(game._swimming and game._area() == "青岚外海")
	_drive(KEY_S, true)
	for frame in 300:
		if game._water_depth == 0.0 and game.player.is_on_floor():
			break
		await physics_frame
	_drive(KEY_S, false)
	return not game._swimming and game._water_depth == 0.0 and game.player.is_on_floor()

func _check_sea_limit() -> bool:
	var surface := Journey.WATER_Y - Journey.SWIM_DRAFT
	game._teleport(Vector3(Journey.SWIM_LIMIT - 1.2, surface, 4.0), -PI / 2.0)
	await _step_frames(12)
	assert(game._swimming and game._water_depth > 4.0)
	assert(game.camera.position.y > Journey.WATER_Y)
	_drive(KEY_W, true)
	await _step_frames(70)
	_drive(KEY_W, false)
	assert(is_equal_approx(game.player.position.x, Journey.SWIM_LIMIT))
	assert(game._swimming and game._swim_boundary_notice)
	_drive(KEY_S, true)
	await _step_frames(65)
	_drive(KEY_S, false)
	return game.player.position.x < Journey.SWIM_LIMIT - 1.5 and game._swimming

func _check_party_swimmer() -> bool:
	var guest := Session.new()
	guest.profile_path = ""
	guest.character_data = Profile.validate({"name": "同游试客"})
	root.add_child(guest)
	guest.hide()
	game._ground_teleport(Journey.LAKE_CENTER + Vector2.DOWN * 7.0, 0.0)
	await _step_frames(12)
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	assert(game.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	for frame in 180:
		if guest.party.mode == "guest" and guest.party.remotes.has(1):
			break
		await physics_frame
	assert(guest.party.mode == "guest" and guest.party.remotes.has(1))
	var target := Vector3(Journey.SWIM_LIMIT - 1.0, Journey.WATER_Y - Journey.SWIM_DRAFT, 6.0)
	game._teleport(target, -PI / 2.0)
	var replica := guest.party.remotes[1]
	for frame in 130:
		if replica.visible and replica._swim_depth >= 4.0 and replica.position.distance_to(target) < 0.22:
			break
		await physics_frame
	var matched := replica.visible and replica._swim_depth >= 4.0 and replica.position.distance_to(target) < 0.22
	guest.party.leave_game()
	game.party.leave_game()
	guest.queue_free()
	return matched

func _step_frames(count: int) -> void:
	for step in count:
		await physics_frame

func _drive(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
