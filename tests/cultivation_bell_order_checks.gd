extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Bell := preload("res://games/cultivation/cultivation_bell_mechanics.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL

var host: Session
var game: Session
var arena: Arena
var rescuer: Arena.Fighter
var captive: Arena.Fighter

func _initialize() -> void:
	create_timer(65.0, true, false, true).timeout.connect(func():
		push_error("Cultivation bell order checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = _mount("BellRescuer", true)
	host = _mount("BellCaptive", false)
	Engine.time_scale = 1.7
	assert(await _join())
	assert(await _check_blind_strike_and_mark())
	assert(await _check_target_loss_and_epoch())
	assert(await _check_cancel_and_break())
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline"))
	print("MORPH_CULTIVATION_BELL_ORDER_OK")
	quit()

func _mount(label: String, visible: bool) -> Session:
	var session := Session.new()
	session.name = label
	session.profile_path = ""
	session.character_data = Profile.validate({"name": label})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path.is_empty() and session.settings.settings_path.is_empty())
	if not visible:
		session.hide()
		session.set_process_input(false)
	return session

func _join() -> bool:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	assert(host.party.host_game(port) == OK)
	assert(game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest" and host.party.members.size() == 2))
	host._choose_realm("bell", "")
	assert(await _wait(func(): return host.coop_trial and host.coop.run_id > 0))
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	_button("RealmSelect_bell").pressed.emit()
	await process_frame
	_button("RealmMode_bell_normal").pressed.emit()
	assert(await _wait(func(): return game.coop_trial and game.coop.run_id == host.coop.run_id and not game.coop.frame.is_empty()))
	arena = host.coop._arenas[host.coop.run_id]
	var guest_id := game.party.multiplayer.get_unique_id()
	assert(arena.actors.has(1) and arena.actors.has(guest_id))
	captive = arena.actors[1]
	rescuer = arena.actors[guest_id]
	for foe in arena.combat_enemies():
		if foe != arena._guardian:
			arena.hit_enemy(foe, 9999)
	return true

func _check_blind_strike_and_mark() -> bool:
	assert(await _start_hold())
	var bell := arena._bell
	var cracked: int = bell.bell_side
	var wrong := (cracked + 1) % Bell.FACES.size()
	assert(game.bell_mechanics._cage.is_visible_in_tree())
	assert(_visible_cracks().is_empty() and not game.bell_mechanics.bell_marked)
	assert(host.bell_mechanics._cracks[cracked].visible)
	assert(int(game.coop.frame.bell.side) == -1)

	assert(await _stage_rescuer(wrong, 4.65))
	var before := rescuer.notice_id
	var pixel := _send_wall_click(wrong, true)
	var start := game._location()
	await _frames(30)
	assert(game._location().distance_to(start) < 0.06)
	assert(rescuer.notice_id == before and bell.wrong_side == -1)
	_mouse(pixel, false)

	assert(await _stage_rescuer(wrong, Bell.BELL_RADIUS + Bell.FACE_STANCE_OFFSET))
	assert(await _wait(func(): return game.basic_cooldown <= 0.0))
	_send_wall_click(wrong)
	assert(await _wait(func(): return rescuer.notice_id == before + 1))
	assert(bell.held() and bell.wrong_side == wrong and not bell.bell_marked)
	assert(rescuer.basic_cooldown > 0.0 and rescuer.basic_cooldown <= float(rescuer.weapon.interval))

	_press(KEY_F, host)
	assert(await _wait(func(): return game.bell_mechanics.bell_marked))
	assert(bell.bell_marked and _visible_cracks() == [cracked])
	assert(int(game.coop.frame.bell.side) == cracked)
	assert(host._bell_held() and not game._bell_held())

	assert(await _stage_rescuer(wrong, Bell.BELL_RADIUS + Bell.FACE_STANCE_OFFSET))
	rescuer.basic_cooldown = 0.48
	assert(await _wait(func(): return game.basic_cooldown > 0.26))
	before = rescuer.notice_id
	_send_wall_click(wrong)
	await _frames(5)
	assert(rescuer.notice_id == before and rescuer.basic_cooldown > 0.0, "Wall was struck before cooldown expired")
	assert(await _wait(func(): return game.basic_cooldown <= 0.0))
	assert(rescuer.notice_id == before, "A left click queued a delayed strike")
	_send_wall_click(wrong)
	assert(await _wait(func(): return rescuer.notice_id == before + 1))
	assert(bell.held() and bell.wrong_side == wrong)
	return true

func _check_target_loss_and_epoch() -> bool:
	var bell := arena._bell
	var expired_epoch: int = bell.bell_count
	var cracked: int = bell.bell_side
	assert(await _stage_rescuer(cracked, 4.8))
	_send_wall_click(cracked)
	var before := rescuer.notice_id
	_expire_hold()
	assert(await _wait(func(): return not game.bell_mechanics.held()))
	assert(rescuer.notice_id == before)

	assert(await _start_hold())
	assert(bell.bell_count > expired_epoch)
	cracked = bell.bell_side
	assert(await _stage_rescuer(cracked, Bell.BELL_RADIUS + Bell.FACE_STANCE_OFFSET))
	before = rescuer.notice_id
	game.coop.strike_bell_face(cracked, expired_epoch)
	await _frames(12)
	assert(bell.held() and bell.wrong_side == -1 and rescuer.notice_id == before)
	assert(is_zero_approx(rescuer.basic_cooldown), "A stale Bell epoch consumed an attack")
	assert(await _stage_rescuer(cracked, 4.8))
	game.coop.strike_bell_face(cracked, bell.bell_count)
	await _frames(12)
	assert(bell.held() and rescuer.notice_id == before and is_zero_approx(rescuer.basic_cooldown))
	return true

func _check_cancel_and_break() -> bool:
	var bell := arena._bell
	var correct: int = bell.bell_side
	var offset := Bell.BELL_RADIUS + Bell.FACE_STANCE_OFFSET
	assert(await _stage_rescuer(correct, offset))
	var before := rescuer.notice_id
	_press(KEY_M)
	_send_wall_click(correct)
	await _frames(4)
	assert(game.journal.active_page == "map" and bell.held() and rescuer.notice_id == before)
	_press(KEY_ESCAPE)

	_press(KEY_F, host)
	assert(await _wait(func(): return game.bell_mechanics.bell_marked))
	assert(_visible_cracks() == [correct])
	var guardian_health := arena._guardian.health
	_send_wall_click(correct)
	assert(await _wait(func(): return rescuer.notice_id == before + 1))
	assert(not bell.held() and bell.bell_echo > 0.0 and arena._guardian.health == guardian_health)
	assert(await _wait(func(): return not host._bell_held() and not game.bell_mechanics.held()))
	assert(_visible_cracks().is_empty())
	return true

func _start_hold() -> bool:
	var bell := arena._bell
	assert(not bell.held())
	var previous: int = bell.bell_count
	_place_actor(host, captive, ORIGIN, 0.0)
	_place_actor(game, rescuer, ORIGIN + Vector3.BACK * 4.6, 0.0)
	arena._guardian.recovery = 20.0
	arena._bell_peer = 1
	bell.bell_wait = 0.02
	assert(await _wait(func(): return game.bell_mechanics.held() and host._bell_held()))
	assert(bell.bell_count == previous + 1 and game.bell_mechanics.bell_count == bell.bell_count)
	assert(_planar(bell.bell_center).distance_to(_planar(ORIGIN)) < 0.06)
	return true

func _expire_hold() -> void:
	var bell := arena._bell
	bell.tick(bell.bell_left + 0.02, captive.position, true)
	assert(not bell.held())

func _stage_rescuer(side: int, distance: float) -> bool:
	var axis: Vector3 = Bell.FACES[side]
	var at: Vector3 = arena._bell.bell_center + axis * distance
	_place_actor(game, rescuer, at, atan2(axis.x, axis.z))
	await _frames(5)
	return await _wait(func():
		return (game.player.is_on_floor() and _planar(game.player.position).distance_to(_planar(at)) < 0.08
			and _planar(rescuer.position).distance_to(_planar(at)) < 0.08)
	)

func _place_actor(session: Session, actor: Arena.Fighter, at: Vector3, facing: float) -> void:
	session.distance = 6.4
	session.pitch = 0.41
	session._teleport(at + Vector3.UP * 0.22, facing)
	actor.position = at
	actor.desired = at

func _visible_cracks() -> Array[int]:
	var visible: Array[int] = []
	for side in Bell.FACES.size():
		if game.bell_mechanics._cracks[side].is_visible_in_tree():
			visible.append(side)
	return visible

func _send_wall_click(side: int, hold := false) -> Vector2:
	var wall: MeshInstance3D = game.bell_mechanics._plates[side]
	assert(wall.is_visible_in_tree())
	var pixel := game.camera.unproject_position(wall.global_position)
	assert(root.get_visible_rect().has_point(pixel))
	assert(game.bell_mechanics.pick_face(game.camera, pixel, game.player.get_rid()) == side)
	_motion(pixel)
	_mouse(pixel, true)
	if not hold:
		_mouse(pixel, false)
	return pixel

func _button(id: String) -> Button:
	var button := game.journal.page_content.find_child(id, true, false) as Button
	assert(button != null and button.is_visible_in_tree() and not button.disabled, id)
	return button

func _wait(check: Callable) -> bool:
	for frame in 210:
		if check.call():
			return true
		await physics_frame
	return check.call()

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _motion(pixel: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	event.button_mask = mask
	root.push_input(event, true)

func _mouse(pixel: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pixel
	event.global_position = pixel
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)

func _press(key: Key, receiver: Session = null) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		if receiver == null:
			root.push_input(event)
		else:
			receiver._input(event)
