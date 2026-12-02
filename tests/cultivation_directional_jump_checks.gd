extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Jump := preload("res://games/cultivation/cultivation_directional_jump.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const CENTER := Data.TRIAL + Vector3(0, 0, 3.8)
const OPEN_GROUND := Vector2(18.0, 15.0)

var game: Session
var profile_path := "user://cultivation_directional_jump_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(func():
		_clean_fixture()
		push_error("Cultivation directional jump checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	Engine.time_scale = 1.8
	game = _mount(profile_path, "疾跃试客")
	assert(_check_help())
	assert(await _check_hud_and_current_aim())
	assert(await _check_boundaries())
	assert(await _check_unavailable())
	assert(await _check_sandbox_restore())
	assert(await _check_checkpoint())
	game.queue_free()
	await game.tree_exited
	_clean_fixture()
	assert(await _check_room())
	print("MORPH_CULTIVATION_DIRECTIONAL_JUMP_OK")
	quit()

func _check_help() -> bool:
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var field := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(field != null and field.has_focus())
	field.text = "疾跃"
	field.text_changed.emit(field.text)
	var labels := game.journal.page_content.find_children("*", "Label", true, false)
	assert(labels.any(func(label: Label): return "疾跃" in label.text and "5 秒" in label.text))
	_press(KEY_ESCAPE)
	return game.journal.active_page.is_empty()

func _check_hud_and_current_aim() -> bool:
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice")
	for foe in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	assert(await _place(CENTER))
	assert(Jump.DISTANCE == 4.284 and Jump.HEIGHT == 0.828)
	assert(Jump.DURATION == 0.48 and Jump.COOLDOWN == 5.0)
	assert(game.journal.jump_button.name == "JumpButton")

	var aim := CENTER + Vector3(2.2, 0, -0.9)
	assert(_aim_camera(aim))
	var origin := game.player.position
	var direction := _flat(origin).direction_to(_flat(aim))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _await_takeoff())
	assert(game.journal.jump_button.disabled)
	var status := game.journal.find_child("JumpStatus", true, false) as Label
	assert(status != null and "秒" in status.text)
	_press(KEY_Q)
	assert(game._jump_left > 0.0 and game.dash_left == 0.0 and not game.cooldowns.has("dash"))
	assert(await _follow_jump(origin, direction, Jump.DISTANCE))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(game._jump_left == 0.0 and game.jump_cooldown > 0.0)
	assert(await _wait(func(): return game.jump_cooldown <= 0.0, 220, "Jump cooldown did not expire"))
	assert(not game.journal.jump_button.disabled and status.text == "疾跃")

	return true

func _check_boundaries() -> bool:
	game.jump_cooldown = 0.0
	assert(await _place(CENTER))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.28, 2.8, 3.5)
	shape.shape = box
	wall.add_child(shape)
	game.current_map.add_child(wall)
	wall.position = CENTER + Vector3(2.2, 1.4, 0)
	await physics_frame
	await physics_frame
	assert(_aim_camera(CENTER + Vector3(1.15, 0, 0)))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _await_takeoff() and await _await_landing())
	var blocked_distance := game.player.position.x - CENTER.x
	assert(blocked_distance > 1.1 and blocked_distance < 2.12, "Jump passed through a solid wall")
	wall.queue_free()
	await wall.tree_exited

	game.jump_cooldown = 0.0
	var deck := Data.TRIAL + Vector3(6.95, 0, -0.1)
	assert(await _place(deck))
	assert(_aim_camera(deck + Vector3(1.05, 0, 0)))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _await_takeoff())
	assert(await _await_landing())
	var deck_distance := _flat(game.player.position).distance_to(_flat(deck))
	assert(deck_distance > 0.45 and deck_distance < 1.55, "Deck edge was crossed or stopped the entire jump")
	assert(game.in_trial and game.active_realm == "practice")

	game._leave_trial()
	var bank := Vector2(-19.6, -9.3)
	game._ground_teleport(bank, 0.0)
	assert(await _floor())
	game.jump_cooldown = 0.0
	var opposite := Vector2(bank.x, Data.Journey.river_center(bank.x) - Data.Journey.river_half_width(bank.x) - 1.35)
	var far_shore := _ground(opposite)
	game._request_directional_jump(far_shore)
	assert(await _await_takeoff())
	assert(await _await_landing())
	assert(game._location().distance_to(bank) > 1.25 and game._location().distance_to(bank) < Jump.DISTANCE - 0.10)
	assert(game._location().y > Data.Journey.river_center(bank.x), "Jump reached the opposite shore")
	assert(not Data.WeaponArts.is_submerged(game.player.position), "Jump landed in the river channel")
	return true

func _check_unavailable() -> bool:
	game.jump_cooldown = 0.0
	game._ground_teleport(OPEN_GROUND, 0.0)
	assert(await _floor())
	game._request_directional_jump(Vector3.INF)
	assert(await _no_takeoff())

	var target := _ground(OPEN_GROUND + Vector2(0.0, -3.0))
	assert(_aim_camera(target))
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _no_takeoff())
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())
	game.dash_left = 0.30
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(game._jump_left == 0.0 and game.jump_cooldown == 0.0)
	game.dash_left = 0.0

	game._ground_teleport(Data.Journey.FERRY_SOUTH, 0.0)
	assert(await _floor())
	_press(KEY_F)
	assert(game.ferry_side == 1)
	game.journal.jump_requested.emit()
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _no_takeoff())
	game._ride_ferry(Data.Journey.FERRY_SECONDS)
	assert(game.ferry_side == 0)

	game._choose_realm("bell", "")
	assert(game.active_realm == "bell" and is_instance_valid(game.realm_guardian))
	for foe in game.enemies.duplicate():
		if foe != game.realm_guardian:
			game._hit(foe, 9999)
	assert(await _place(CENTER))
	var bell := game.bell_mechanics
	game._tick_realm_mechanics(bell.bell_wait + 0.01, false)
	game._tick_realm_mechanics(1.16, false)
	assert(bell.held())
	game.journal.jump_requested.emit()
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _no_takeoff() and game.journal.jump_button.disabled)
	game._leave_trial()
	return true

func _check_checkpoint() -> bool:
	game._ground_teleport(OPEN_GROUND, 0.0)
	assert(await _floor())
	var target := _ground(OPEN_GROUND + Vector2(0.0, -2.8))
	assert(_aim_camera(target))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _await_takeoff())
	assert(await _await_landing())
	var landing := game._location()
	var cooldown := game.jump_cooldown
	assert(cooldown > 3.7 and cooldown < 5.0 and game._save_journey() == OK)
	game.queue_free()
	await game.tree_exited

	game = _mount(profile_path, "疾跃试客")
	assert(await _floor())
	assert(game._location().distance_to(landing) < 0.12)
	assert(game.jump_cooldown > cooldown - 0.28 and game.jump_cooldown <= cooldown + 0.02)
	assert(game._jump_left == 0.0)
	assert(game.journal.jump_button.disabled)
	return true

func _check_sandbox_restore() -> bool:
	game.jump_cooldown = 3.4
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	_press(KEY_U)
	assert(game.journal.active_page == "practice")
	var sandbox := game.journal.find_child("PracticeModeSandbox", true, false) as Button
	assert(sandbox != null and not sandbox.disabled)
	var real_cooldown := game.jump_cooldown
	sandbox.pressed.emit()
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.practice != null and game.jump_cooldown == 0.0)
	assert(await _place(CENTER))
	assert(_aim_camera(CENTER + Vector3(2.0, 0, -1.25)))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _await_takeoff() and await _await_landing())
	assert(game.jump_cooldown > real_cooldown + 0.5)
	_press(KEY_U)
	var timed := game.journal.find_child("PracticeModeTimed", true, false) as Button
	assert(timed != null and not timed.disabled)
	timed.pressed.emit()
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.practice == null and absf(game.jump_cooldown - real_cooldown) < 0.15)
	assert(game._jump_left == 0.0)
	game._leave_trial()
	game.jump_cooldown = 0.0
	return true

func _check_room() -> bool:
	Engine.time_scale = 1.2
	game = _mount("", "GuestJump")
	var host := _mount("", "HostJump")
	host.hide()
	host.set_process_input(false)
	host._ground_teleport(OPEN_GROUND, 0.0)
	await physics_frame
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	assert(host.party.host_game(port) == OK and game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest" and not game.wild.frame.get("actor", {}).is_empty(),
		235, "Guest did not reach shared ground"))
	var guest_id := game.party.multiplayer.get_unique_id()
	var actor: Arena.Fighter = host.wild._arena.actors[guest_id]
	assert(await _wait(func(): return (game.player.is_on_floor() and not actor.airborne
		and not game.journal.jump_button.disabled and _flat(actor.position).distance_to(game._location()) < 0.12),
		90, "Guest and host did not settle at the same point on shared ground"))
	var ground_origin := actor.position
	var ground_aim := _ground(_flat(ground_origin) + Vector2(0, -3.0))
	assert(_aim_camera(ground_aim))
	var replies: Array[bool] = []
	var record_reply := func(accepted: bool): replies.append(accepted)
	game.wild.jump_resolved.connect(record_reply)
	_click(game.journal.jump_button.get_global_rect().get_center())
	var took_off := await _wait(func(): return actor.jump_id > 0 and actor.jump_left > 0.0, 45,
		"Guest HUD jump never began on the host")
	game.wild.jump_resolved.disconnect(record_reply)
	assert(took_off, "Jump replies %s. Host pose %s, airborne %s, ready %s, origin %s aim %s seat %s" % [
		replies, actor.position, actor.airborne, not game.journal.jump_button.disabled, ground_origin, ground_aim, game.player.position])
	assert(await _observe_shared_jump(actor, ground_origin, _flat(ground_aim), false))
	assert(await _wait(func(): return (_flat(game.player.position).distance_to(_flat(actor.jump_landing)) < 0.28
		and game._jump_left <= 0.0 and game.jump_cooldown > 0.0), 70, "Guest did not settle at the host's ground landing"))

	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop_trial, 110, "Host did not open a shared realm"))
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	var choose := game.journal.page_content.find_child("RealmMode_sand_normal", true, false) as Button
	assert(choose != null and not choose.disabled)
	choose.pressed.emit()
	assert(await _wait(func(): return game.coop_trial and game.coop.run_id == host.coop.run_id,
		175, "Guest did not enter the host's realm"))
	assert(game.jump_cooldown > 0.0 and game._jump_left <= 0.0)
	var realm: Arena = host.coop._arenas[host.coop.run_id]
	actor = realm.actors[guest_id]
	assert(await _floor())
	_press(KEY_SPACE)
	assert(await _wait(func(): return actor.jump_height > 0.16, 45, "The ordinary jump was not sent to the room"))
	assert(await _wait(func(): return game.player.is_on_floor() and actor.jump_height < 0.08, 75,
		"The ordinary jump did not settle in the room"))
	assert(await _wait(func(): return (not game.journal.jump_button.disabled and game.player.is_on_floor()
		and actor.jump_cooldown <= 0.0), 320, "Ground cooldown did not expire in the shared realm"))
	var deck_origin := actor.position
	var deck_aim := Data.TRIAL + Vector3(2.2, 0, 1.2)
	assert(_aim_camera(deck_aim))
	_click(game.journal.jump_button.get_global_rect().get_center())
	assert(await _wait(func(): return actor.jump_id > 0 and actor.jump_left > 0.0, 45,
		"Guest HUD jump never began on the host"))
	assert(await _observe_shared_jump(actor, deck_origin, _flat(deck_aim), true))
	assert(await _wait(func(): return (_flat(game.player.position).distance_to(_flat(actor.jump_landing)) < 0.28
		and game._jump_left <= 0.0), 70, "Guest did not settle at the host's realm landing"))
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline" and not game.coop_trial,
		125, "Guest did not release the shared realm"))
	game.queue_free()
	await game.tree_exited
	host.queue_free()
	await host.tree_exited
	await process_frame
	return true

func _observe_shared_jump(actor: Arena.Fighter, origin: Vector3, aim: Vector2, on_deck: bool) -> bool:
	var id := actor.jump_id
	assert(_flat(actor.jump_origin).distance_to(_flat(origin)) < 0.15, "Authority started outside the settled pose")
	var direction := _flat(actor.jump_origin).direction_to(aim)
	var delta := _flat(actor.jump_landing) - _flat(actor.jump_origin)
	assert(delta.distance_to(direction * Jump.DISTANCE) < 0.26,
		"Authority planned %s → %s (scope deck=%s) for measured origin %s and aim %s" % [
			actor.jump_origin, actor.jump_landing, on_deck, origin, aim])
	var guest_peak := 0.0
	var host_peak := 0.0
	var prior := actor.position
	for frame in 80:
		await physics_frame
		assert(actor.jump_id == id and _flat(actor.position).distance_to(_flat(prior)) < 0.48)
		prior = actor.position
		var host_floor := Data.TRIAL.y if on_deck else _ground(_flat(actor.position)).y
		var guest_floor := Data.TRIAL.y if on_deck else _ground(game._location()).y
		host_peak = maxf(host_peak, actor.position.y - host_floor)
		guest_peak = maxf(guest_peak, game.player.position.y - guest_floor)
		if actor.jump_left <= 0.0 and game._jump_left <= 0.0:
			break
	assert(actor.jump_left <= 0.0 and actor.position.distance_to(actor.jump_landing) < 0.12)
	assert(host_peak > 0.65 and guest_peak > 0.50, "The host arc or guest's visible arc did not rise")
	return true

func _mount(path: String, title: String) -> Session:
	var result := Session.new()
	result.profile_path = path
	result.character_data = Profile.validate({"name": title})
	result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(result)
	assert(result.profile_path == path)
	assert(result.progress.path == ("" if path.is_empty() else path.get_basename() + ".cultivation.json"))
	assert(result.settings.settings_path == ("" if path.is_empty() else path.get_basename() + ".cultivation.settings.cfg"))
	return result

func _clean_fixture() -> void:
	for suffix: String in [".cultivation.json", ".party.json", ".cultivation.settings.cfg"]:
		var path := profile_path.get_basename() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _place(point: Vector3) -> bool:
	game.pitch = 0.38
	game.distance = 7.65
	game._teleport(point + Vector3.UP * 0.24, 0.0)
	return await _floor()

func _floor() -> bool:
	await physics_frame
	await physics_frame
	return await _wait(game.player.is_on_floor, 45, "Player did not settle on its staging floor")

func _aim_camera(point: Vector3) -> bool:
	var offset := point - (game.player.position + Vector3.UP * 1.4)
	var direction := Vector2(offset.x, offset.z)
	game.yaw = atan2(-direction.x, -direction.y)
	game.pitch = atan2(-offset.y, direction.length())
	game._update_camera(1.0)
	var ray := game._camera_spell_target()
	return _flat(game.player.position).direction_to(_flat(ray)).distance_to(direction.normalized()) < 0.02

func _await_takeoff() -> bool:
	assert(await _wait(func(): return game._jump_left > 0.0, 18, "Jump did not take off"))
	assert(game.jump_cooldown >= Jump.COOLDOWN - 0.35 and game.jump_cooldown <= Jump.COOLDOWN)
	return true

func _await_landing() -> bool:
	return await _wait(func(): return game._jump_left <= 0.0 and game.player.is_on_floor(),
		65, "Jump did not return to walkable ground")

func _follow_jump(origin: Vector3, direction: Vector2, distance: float) -> bool:
	var prior := _flat(origin)
	var peak := 0.0
	var samples := 0
	while game._jump_left > 0.0 and samples < 45:
		await physics_frame
		samples += 1
		var current := game.player.position
		var delta := _flat(current) - prior
		assert(delta.length() < 0.52 and delta.dot(direction) >= -0.03, "Non-continuous or backward jump frame")
		prior = _flat(current)
		peak = maxf(peak, current.y - origin.y)
	assert(await _await_landing())
	var traveled := _flat(game.player.position) - _flat(origin)
	assert(samples >= 8 and peak > Jump.HEIGHT - 0.14 and peak < Jump.HEIGHT + 0.13)
	assert(traveled.distance_to(direction * distance) < 0.18, "Jump moved %s rather than %s" % [traveled, direction * distance])
	return true

func _no_takeoff() -> bool:
	await physics_frame
	await physics_frame
	return game._jump_left == 0.0 and game.jump_cooldown == 0.0

func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, game.landscape.road_height_at(point.x, point.y), point.y)

func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _wait(check: Callable, frames: int, failure: String) -> bool:
	for frame in frames:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _press(key: Key) -> void:
	_key_state(key, true)
	_key_state(key, false)

func _key_state(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	root.push_input(event, true)

func _motion(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	root.push_input(event, true)

func _click(pixel: Vector2) -> void:
	var release_cursor := game.journal.active_page.is_empty()
	if release_cursor:
		_key_state(KEY_ALT, true)
	_motion(pixel)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	if release_cursor:
		_key_state(KEY_ALT, false)
