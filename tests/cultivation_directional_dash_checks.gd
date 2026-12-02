extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const HotbarSlot := preload("res://games/cultivation/cultivation_hud_slot.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ART := "dash"
const CENTER := Data.TRIAL + Vector3(0, 0, 3.65)
const OPEN_GROUND := Vector2(18.0, 15.0)
const SPEED := 22.0
const DURATION := 0.18
const DISTANCE := 3.96
const COOLDOWN := 2.8
const COST := 15.0

var game: Session
var profile_path := "user://cultivation_directional_dash_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	create_timer(56.0, true, false, true).timeout.connect(func():
		_hold(KEY_W, false)
		_hold(KEY_D, false)
		_remove_fixture()
		push_error("Cultivation directional dash checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	Engine.time_scale = 1.5
	game = _mount(profile_path, "掠风试客")
	assert(await _check_controls())
	assert(await _check_facing_and_refusal())
	assert(await _check_boundaries())
	game.queue_free()
	await game.tree_exited
	_remove_fixture()
	assert(await _check_authority())
	print("MORPH_CULTIVATION_DIRECTIONAL_DASH_OK")
	quit()

func _check_controls() -> bool:
	assert(game.progress.slots[0] == ART)
	var art: Dictionary = Data.SKILLS[ART]
	assert(art.speed == SPEED and art.duration == DURATION and art.cooldown == COOLDOWN and art.cost == COST)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	for foe in game.enemies:
		foe.queue_free()
	game.enemies.clear()

	assert(await _place(CENTER))
	var current_goal := CENTER + Vector3(-2.4, 0, -0.5)
	assert(_aim_camera(current_goal))
	var origin := game.player.position
	var direction := _flat(origin).direction_to(_flat(current_goal))
	_press(KEY_Q)
	assert(_began_dash(100.0, direction))
	_hold(KEY_W, true)
	assert(Input.is_physical_key_pressed(KEY_W))
	var actual := await _follow_dash(origin, KEY_W)
	assert(actual.distance_to(direction * DISTANCE) < 0.13, "Held movement bent or extended the current-ray dash")

	var old_qi := game.qi
	var old_cooldown := float(game.cooldowns[ART])
	_press(KEY_Q)
	assert(game.dash_left <= 0.0 and game.qi == old_qi and game.cooldowns[ART] == old_cooldown)
	assert(await _wait(func(): return float(game.cooldowns.get(ART, 0.0)) <= 0.0, 175, "Normal dash cooldown did not expire"))
	assert(not _hotbar()._cooldown.visible)

	assert(await _place(CENTER))
	var hud_goal := CENTER + Vector3(2.2, 0, -0.7)
	assert(_aim_camera(hud_goal))
	origin = game.player.position
	direction = _flat(origin).direction_to(_flat(hud_goal))
	_click(_hotbar().get_global_rect().get_center())
	assert(_began_dash(100.0, direction))
	actual = await _follow_dash(origin)
	assert(actual.distance_to(direction * DISTANCE) < 0.13, "Hotbar dash ignored the center of the camera")
	return true

func _check_facing_and_refusal() -> bool:
	_reset_art()
	assert(await _place(CENTER))
	game.yaw = -PI * 0.5
	game.pitch = -0.22
	game._update_camera(1.0)
	assert(not game._ground_spell_aim_at(root.get_visible_rect().get_center()).is_finite())
	var origin := game.player.position
	_press(KEY_Q)
	assert(_began_dash(100.0, Vector2.RIGHT))
	assert((await _follow_dash(origin)).distance_to(Vector2.RIGHT * DISTANCE) < 0.13,
		"Missing ground used an aim outside the current view")

	_reset_art()
	assert(await _place(CENTER))
	assert(_aim_camera(CENTER + Vector3(-2.4, 0, -0.5)))
	game.qi = COST - 2.0
	_press(KEY_Q)
	assert(game.dash_left == 0.0 and not game.cooldowns.has(ART) and game.qi == COST - 2.0)
	game.qi = 100.0
	_press(KEY_M)
	_press(KEY_Q)
	assert(game.journal.active_page == "map" and game.dash_left == 0.0 and not game.cooldowns.has(ART))
	_press(KEY_ESCAPE)
	return true

func _check_boundaries() -> bool:
	assert(await _place(CENTER))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.28, 2.8, 3.5)
	shape.shape = box
	wall.add_child(shape)
	game.current_map.add_child(wall)
	wall.position = CENTER + Vector3(2.20, 1.4, 0)
	await physics_frame
	await physics_frame
	assert(_aim_camera(CENTER + Vector3(1.15, 0, 0)))
	var origin := game.player.position
	_press(KEY_Q)
	assert(_began_dash(100.0, Vector2.RIGHT))
	var traveled := await _follow_dash(origin)
	assert(traveled.x > 1.15 and traveled.x < 2.12 and absf(traveled.y) < 0.10, "Dash crossed a solid wall")

	_reset_art()
	assert(await _place(CENTER))
	wall.position.x = CENTER.x + 0.50
	await physics_frame
	await physics_frame
	game.yaw = -PI * 0.5
	game.pitch = -0.22
	game._update_camera(1.0)
	origin = game.player.position
	_press(KEY_Q)
	assert(_began_dash(100.0, Vector2.RIGHT))
	assert((await _follow_dash(origin)).length() < 0.22, "Blocked dash crossed the nearby wall")
	wall.queue_free()
	await wall.tree_exited

	_reset_art()
	var deck := Data.TRIAL + Vector3(6.95, 0, -0.15)
	assert(await _place(deck))
	assert(_aim_camera(deck + Vector3(1.0, 0, 0)))
	origin = game.player.position
	_click(_hotbar().get_global_rect().get_center())
	assert(_began_dash(100.0, Vector2.RIGHT))
	traveled = await _follow_dash(origin)
	assert(traveled.x > 0.40 and traveled.x < 1.56 and absf(traveled.y) < 0.12)
	assert(game.in_trial and await _floor())

	game._leave_trial()
	_reset_art()
	var bank := Vector2(-19.6, -10.3)
	game._ground_teleport(bank, 0.0)
	assert(await _floor())
	var opposite := Vector2(bank.x, Data.Journey.river_center(bank.x) - Data.Journey.river_half_width(bank.x) - 1.35)
	assert(_aim_camera(_ground(opposite), 0.20))
	origin = game.player.position
	_press(KEY_Q)
	assert(_began_dash(100.0, Vector2.UP))
	traveled = await _follow_dash(origin)
	assert(traveled.length() > 0.6 and traveled.length() < DISTANCE - 0.10)
	assert(game._location().y > Data.Journey.river_center(bank.x) and not Data.WeaponArts.is_submerged(game.player.position))
	assert(await _floor())
	return true

func _check_authority() -> bool:
	Engine.time_scale = 1.18
	game = _mount("", "GuestDash")
	var host := _mount("", "HostDash")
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
		220, "Guest did not reach shared ground"))
	var id := game.party.multiplayer.get_unique_id()
	var actor: Arena.Fighter = host.wild._arena.actors[id]
	assert(await _wait(func(): return (game.player.is_on_floor() and not actor.airborne
		and _flat(actor.position).distance_to(game._location()) < 0.12), 105, "Guest and host disagree on initial ground position"))
	var origin := actor.position
	var target := _ground(_flat(origin) + Vector2(0, -3.0))
	assert(_aim_camera(target))
	_click(_hotbar().get_global_rect().get_center())
	assert(game._location().distance_to(_flat(origin)) < 0.14 and not actor.cooldowns.has(ART))
	assert(await _follow_shared_dash(actor, origin, target, "ground"))

	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop_trial, 115, "Host did not open a shared realm"))
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	var choice := game.journal.page_content.find_child("RealmMode_sand_normal", true, false) as Button
	assert(choice != null and not choice.disabled)
	choice.pressed.emit()
	assert(await _wait(func(): return game.coop_trial and game.coop.run_id == host.coop.run_id,
		175, "Guest did not join the host realm"))
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	actor = arena.actors[id]
	assert(await _wait(func(): return (game.player.is_on_floor() and not actor.airborne
		and float(actor.cooldowns.get(ART, 0.0)) <= 0.0), 230, "Guest was not ready to dash in shared realm"))
	origin = actor.position
	target = Data.TRIAL + Vector3(2.6, 0, 0.9)
	assert(_aim_camera(target))
	_press(KEY_Q)
	assert(await _follow_shared_dash(actor, origin, target, "realm"))
	var landing := game._location()
	_hold(KEY_D, true)
	var walked := await _wait(func(): return game._location().distance_to(landing) > 0.36, 45,
		"Ordinary movement did not resume after the shared dash")
	_hold(KEY_D, false)
	assert(walked)
	assert(await _wait(func(): return _flat(actor.position).distance_to(landing) > 0.20,
		45, "Host did not accept a normal pose after the confirmed landing"))
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline" and not game.coop_trial,
		116, "Guest did not release the shared instance"))
	game.queue_free()
	await game.tree_exited
	host.queue_free()
	await host.tree_exited
	await process_frame
	return true

func _follow_shared_dash(actor: Arena.Fighter, origin: Vector3, aim: Vector3, scope: String) -> bool:
	assert(await _wait(func(): return float(actor.cooldowns.get(ART, 0.0)) > 0.0, 65, "Host did not accept " + scope + " dash"))
	var direction := _flat(origin).direction_to(_flat(aim))
	var expected := _flat(origin) + direction * DISTANCE
	assert(await _wait(func(): return actor.dash_left <= 0.0, 60, "Authority did not finish " + scope + " dash"))
	assert(actor.dash_finished_revision > 0 and actor.dash_finished_revision == actor.retreat_revision)
	var landed := _flat(actor.position)
	assert(landed.distance_to(expected) < 0.27, "%s authority landed at %s rather than %s" % [scope, landed, expected])
	assert(await _wait(func(): return (game._location().distance_to(landed) < 0.23 and game.dash_left <= 0.0
		and float(game.cooldowns.get(ART, 0.0)) > 0.0), 65, "Guest did not receive " + scope + " landing"))
	for frame in 9:
		await physics_frame
		assert(game._location().distance_to(landed) < 0.26 and _flat(actor.position).distance_to(landed) < 0.26,
			"An ordinary pose replaced the authoritative " + scope + " landing")
	return true

func _began_dash(qi_before: float, direction: Vector2) -> bool:
	assert(game.dash_left > 0.0 and is_equal_approx(game.dash_speed, SPEED))
	assert(_flat(game.dash_direction).distance_to(direction) < 0.05, "Dash did not use its intended direction")
	assert(is_equal_approx(game.qi, qi_before - COST) and is_equal_approx(float(game.cooldowns[ART]), COOLDOWN))
	assert(_hotbar()._caption.text == "掠风诀" and _hotbar()._cooldown.is_visible_in_tree())
	return true

func _follow_dash(origin: Vector3, held_key: Key = KEY_NONE) -> Vector2:
	var previous := _flat(origin)
	for frame in 36:
		await physics_frame
		var point := game._location()
		assert(point.distance_to(previous) < 0.65, "Dash motion skipped a simulation step")
		previous = point
		if game.dash_left <= 0.0:
			break
	if held_key != KEY_NONE:
		_hold(held_key, false)
	assert(game.dash_left <= 0.0 and not game._directional_dash_active)
	return game._location() - _flat(origin)

func _reset_art() -> void:
	game.cooldowns.erase(ART)
	game.qi = 100.0
	game._refresh_hud()

func _hotbar() -> HotbarSlot:
	return game.journal.hotkeys[0] as HotbarSlot

func _place(point: Vector3) -> bool:
	game.pitch = 0.39
	game.distance = 7.55
	game._teleport(point + Vector3.UP * 0.24, 0.0)
	return await _floor()

func _floor() -> bool:
	await physics_frame
	await physics_frame
	return await _wait(game.player.is_on_floor, 50, "Player did not settle on the floor")

func _aim_camera(point: Vector3, tolerance := 0.12) -> bool:
	var offset := point - (game.player.position + Vector3.UP * 1.4)
	var direction := Vector2(offset.x, offset.z)
	game.yaw = atan2(-direction.x, -direction.y)
	game.pitch = atan2(-offset.y, direction.length())
	game._update_camera(1.0)
	var ray := game._camera_spell_target()
	var direction_error := _flat(game.player.position).direction_to(_flat(ray)).distance_to(direction.normalized())
	return direction_error < tolerance

func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x, game.landscape.road_height_at(point.x, point.y), point.y)

func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _mount(path: String, title: String) -> Session:
	var session := Session.new()
	session.profile_path = path
	session.character_data = Profile.validate({"name": title})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path == ("" if path.is_empty() else path.get_basename() + ".cultivation.json"))
	assert(session.settings.settings_path == ("" if path.is_empty() else path.get_basename() + ".cultivation.settings.cfg"))
	return session

func _remove_fixture() -> void:
	for suffix: String in [".cultivation.json", ".cultivation.settings.cfg", ".party.json"]:
		var path := profile_path.get_basename() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _wait(check: Callable, frames: int, failure: String) -> bool:
	for frame in frames:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		root.push_input(_key_event(key, down), true)

func _hold(key: Key, pressed: bool) -> void:
	Input.parse_input_event(_key_event(key, pressed))
	Input.flush_buffered_events()

func _key_event(key: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	return event

func _motion(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	root.push_input(event, true)

func _click(pixel: Vector2) -> void:
	root.push_input(_key_event(KEY_ALT, true), true)
	_motion(pixel)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	root.push_input(_key_event(KEY_ALT, false), true)
