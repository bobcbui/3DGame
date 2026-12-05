extends SceneTree
## The visible guest receives actual key events and shares the room over localhost ENet.

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const BLADE := "blade"
const SPEAR := "red_spear"
const TIDE := "abyss_moon"
const PREPARED: Array[String] = [BLADE, SPEAR, TIDE]
const Q_ARTS := {BLADE: "barrier", SPEAR: "springwell", TIDE: "guard"}
const NEXT_ART := "gust"

var host: Session
var guest: Session
var guest_id := 0

func _initialize() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func():
		push_error("Cultivation quick switch checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	guest = _mount("QuickSwitchGuest", true)
	host = _mount("QuickSwitchHost", false)
	assert(await _join())
	assert(await _check_world_order())
	assert(await _check_expiry())
	assert(await _enter_shared_realm())
	assert(await _check_realm_order())
	assert(await _check_modal())
	assert(await _check_scope_change())
	assert(await _check_rejection())
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline" and not guest.wild.attached,
		"guest did not leave closed room"))
	guest.queue_free()
	await guest.tree_exited
	host.queue_free()
	await host.tree_exited
	await process_frame
	await process_frame
	print("MORPH_CULTIVATION_QUICK_SWITCH_OK")
	quit()

func _mount(label: String, visible: bool) -> Session:
	var session := Session.new()
	session.name = label
	session.profile_path = ""
	session.character_data = Profile.validate({"name": label})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path.is_empty() and session.settings.settings_path.is_empty())
	session.progress.adjust(Data.Equipment.ORE, 2)
	for weapon: String in PREPARED:
		session.progress.items[weapon] = 1
		session.progress.learn(Q_ARTS[weapon])
		session.progress.weapon_art_loadouts[weapon] = [Q_ARTS[weapon], NEXT_ART, "", "", "", "", ""]
	session.progress.weapon_slots.assign(PREPARED)
	session._select_weapon(0)
	assert(session.progress.forge_weapon(SPEAR))
	assert(session.progress.held_weapon() == BLADE and session.progress.slots[0] == Q_ARTS[BLADE])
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
	assert(guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and host.party.members.size() == 2,
		"localhost room did not admit guest"))
	guest_id = guest.party.multiplayer.get_unique_id()
	return await _wait(func(): return _world_ready(BLADE), "authority did not register guest's beginning build")

func _check_world_order() -> bool:
	var actor := _world_actor()
	var replies: Array[Array] = []
	var on_reply := func(request: int, accepted: bool) -> void:
		replies.append([request, accepted, Time.get_ticks_msec()])
	guest.wild.weapon_switch_resolved.connect(on_reply)
	var started := Time.get_ticks_msec()
	assert(_matches(actor, BLADE) and actor.cooldowns.is_empty())
	multiplayer_poll = false
	_press(KEY_X)
	_press(KEY_Q)
	_press(KEY_C)
	_press(KEY_Q)
	assert(guest._quick_switch_request > 0 and not guest._quick_inputs.is_empty())
	assert(guest.progress.held_weapon() == BLADE and actor.cooldowns.is_empty())
	assert(await _poll_host_until(func(): return _matches(actor, SPEAR)))
	assert(guest.progress.held_weapon() == BLADE and actor.cooldowns.is_empty(),
		"Guest cast or applied its next bar before it received confirmation")
	multiplayer_poll = true
	var resolved := await _wait(func(): return _world_ready(TIDE) and _cast(actor, Q_ARTS[SPEAR]) and _cast(actor, Q_ARTS[TIDE]),
		"X→Q→C→Q failed to cast both corresponding arts on the ground")
	guest.wild.weapon_switch_resolved.disconnect(on_reply)
	assert(resolved, "Started %d, replies %s, local %s, authoritative %s %s, pending %d/%s" % [started, replies,
		guest.progress.held_weapon(), actor.weapon_id, actor.cooldowns, guest._quick_switch_request, guest._quick_inputs])
	assert(not _cast(actor, Q_ARTS[BLADE]) and guest._quick_inputs.is_empty())
	assert(_cast_elapsed(actor, Q_ARTS[SPEAR]) + 0.001 >= _cast_elapsed(actor, Q_ARTS[TIDE]))
	assert(await _check_stale_intents(guest.wild, actor, TIDE))
	return true

func _check_expiry() -> bool:
	var actor := _world_actor()
	_ready_arts(actor)
	multiplayer_poll = false
	_press(KEY_Z)
	for index in 9:
		_press(KEY_Q)
	assert(guest._quick_switch_request > 0 and guest._quick_inputs.size() == 6)
	var queued_at := int(guest._quick_inputs[0].time)
	assert(await _poll_host_until(func(): return _matches(actor, BLADE)))
	assert(guest.progress.held_weapon() == TIDE and actor.cooldowns.is_empty())
	while Time.get_ticks_msec() - queued_at <= 1850:
		await process_frame
	await process_frame
	assert(guest._quick_switch_request > 0 and guest.progress.held_weapon() == TIDE)
	assert(guest._quick_inputs.is_empty(), "Buffered casts did not expire on the wall clock")
	assert(actor.cooldowns.is_empty(), "A cast reached the host while the switch reply was withheld")
	multiplayer_poll = true
	assert(await _wait(func(): return _world_ready(BLADE) and guest._quick_inputs.is_empty(),
		"Late reply did not settle the weapon switch"))
	_press(KEY_E)
	assert(await _wait(func(): return _cast(actor, NEXT_ART), "A new key did not reach ground authority"))
	assert(not _cast(actor, Q_ARTS[BLADE]), "The expired Q was served after the delayed reply")
	return true

func _enter_shared_realm() -> bool:
	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop_trial and host.coop.run_id > 0, "host did not enter sand realm"))
	_press(KEY_G)
	assert(guest.journal.active_page == "challenges")
	var choice := guest.journal.page_content.find_child("RealmMode_sand_normal", true, false) as Button
	assert(choice != null and not choice.disabled)
	choice.pressed.emit()
	return await _wait(func(): return _realm_ready(BLADE), "guest did not enter the host's sand realm")

func _check_realm_order() -> bool:
	var actor := _realm_actor()
	_ready_arts(actor)
	_press(KEY_C)
	_press(KEY_Q)
	_press(KEY_X)
	var aim := _point_at(Data.TRIAL + Vector3(2.0, 0, 1.0))
	_click_hotbar(0)
	assert(_point_at(Data.TRIAL + Vector3(-2.0, 0, 1.0)).distance_to(aim) > 3.0)
	assert(guest._quick_switch_request > 0 and guest.progress.held_weapon() == BLADE)
	assert(await _wait(func(): return _realm_ready(SPEAR) and _cast(actor, Q_ARTS[TIDE]) and _cast(actor, Q_ARTS[SPEAR]),
		"C→Q→X→Q failed to cast both corresponding arts in the realm"))
	assert(not _cast(actor, Q_ARTS[BLADE]) and guest._quick_inputs.is_empty())
	assert(_cast_elapsed(actor, Q_ARTS[TIDE]) + 0.001 >= _cast_elapsed(actor, Q_ARTS[SPEAR]))
	var fields := actor.spells.field_snapshot()
	assert(fields.size() == 1 and fields[0].kind == "springwell")
	assert((fields[0].point as Vector3).distance_to(aim) < 0.18, "Queued art resampled the changed camera aim")
	assert(await _check_stale_intents(guest.coop, actor, SPEAR))
	return true

func _check_stale_intents(channel: Node, actor: Arena.Fighter, held: String) -> bool:
	_ready_arts(actor)
	channel.cast_bound(0, Vector3.INF, BLADE, Q_ARTS[held])
	channel.cast_bound(0, Vector3.INF, held, Q_ARTS[BLADE])
	_press(KEY_E)
	assert(await _wait(func(): return _cast(actor, NEXT_ART), "following reliable cast did not reach authority"))
	assert(not _cast(actor, Q_ARTS[held]), "Authority served Q despite the wrong expected weapon or art")
	_press(KEY_Q)
	return await _wait(func(): return _cast(actor, Q_ARTS[held]), "the matching fresh Q failed")

func _check_modal() -> bool:
	var actor := _realm_actor()
	_ready_arts(actor)
	_press(KEY_C)
	_press(KEY_Q)
	assert(guest._quick_switch_request > 0)
	_press(KEY_B)
	assert(guest.journal.active_page == "bag" and guest._quick_inputs.is_empty())
	assert(await _wait(func(): return guest._quick_switch_request == 0 and guest._quick_inputs.is_empty(),
		"Opening bag did not settle pending input"))
	assert(actor.cooldowns.is_empty(), "A command cast while the bag was open")
	_press(KEY_ESCAPE)
	_press(KEY_E)
	assert(await _wait(func(): return _cast(actor, NEXT_ART), "gameplay input did not resume after leaving bag"))
	assert(not _cast(actor, Q_ARTS[TIDE]), "Closing the bag replayed the suppressed Q")
	return true

func _check_scope_change() -> bool:
	var actor := _realm_actor()
	_ready_arts(actor)
	guest._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.24, guest.yaw)
	_press(KEY_Z)
	_press(KEY_Q)
	assert(guest._quick_switch_request > 0 and not guest._quick_inputs.is_empty())
	_press(KEY_F)
	assert(not guest.in_trial)
	assert(await _wait(func(): return _world_ready(guest.progress.held_weapon()) and guest._quick_switch_request == 0,
		"guest did not re-register on the ground"))
	assert(guest._quick_inputs.is_empty() and not _cast(actor, Q_ARTS[BLADE]))
	var ground := _world_actor()
	_ready_arts(ground)
	_press(KEY_E)
	assert(await _wait(func(): return _cast(ground, NEXT_ART), "fresh command failed after returning to ground"))
	assert(not _cast(ground, Q_ARTS[BLADE]), "Old realm input leaked to another scope")
	return true

func _check_rejection() -> bool:
	var actor := _world_actor()
	_ready_arts(actor)
	var held := actor.weapon_id
	var denied_slot := 1 if held != SPEAR else 2
	var denied_weapon := PREPARED[denied_slot]
	assert(guest.progress.weapon_slots[denied_slot] == denied_weapon)
	# Simulate a host preparation revision the player has yet to receive.
	actor.prepared[denied_slot] = ""
	actor.combat_left = 5.0
	host.wild._members[guest_id].build["prepared"] = actor.prepared.duplicate()
	_press(Data.WEAPON_KEYS[denied_slot])
	_press(KEY_Q)
	assert(guest._quick_switch_request > 0)
	assert(await _wait(func(): return guest._quick_switch_request == 0 and guest._quick_inputs.is_empty(),
		"Host refusal did not release the pending switch"))
	assert(guest.progress.held_weapon() == held and _matches(actor, held))
	assert(guest.progress.weapon_slots == actor.prepared, "Guest retained a stale prepared slot after refusal")
	_press(KEY_E)
	assert(await _wait(func(): return _cast(actor, NEXT_ART), "fresh command failed after a denied switch"))
	assert(not _cast(actor, Q_ARTS[denied_weapon]) and not _cast(actor, Q_ARTS[held]),
		"A rejected switch retargeted the queued Q to the old weapon")
	return true

func _world_actor() -> Arena.Fighter:
	return host.wild._arena.actors.get(guest_id) if is_instance_valid(host.wild._arena) else null

func _realm_actor() -> Arena.Fighter:
	var arena: Arena = host.coop._arenas.get(guest.coop.run_id)
	return arena.actors.get(guest_id) if is_instance_valid(arena) else null

func _world_ready(weapon: String) -> bool:
	return (guest.wild.attached and not guest.wild.frame.get("actor", {}).is_empty()
		and guest.progress.held_weapon() == weapon and _matches(_world_actor(), weapon))

func _realm_ready(weapon: String) -> bool:
	return (guest.coop_trial and guest.coop.run_id == host.coop.run_id and not guest.coop.frame.is_empty()
		and guest.progress.held_weapon() == weapon and _matches(_realm_actor(), weapon))

func _matches(actor: Arena.Fighter, weapon: String) -> bool:
	if actor == null or actor.weapon_id != weapon or actor.slots[0] != Q_ARTS[weapon]:
		return false
	var multiplier := 1.08 if weapon == SPEAR else 1.0
	return is_equal_approx(actor._cultivation_damage_scale(), Data.combat_damage_scale(actor.cultivation_rank, actor.mastery) * multiplier)

func _ready_arts(actor: Arena.Fighter) -> void:
	actor.cooldowns.clear()
	actor.qi = 100.0

func _cast(actor: Arena.Fighter, art: String) -> bool:
	return actor.cooldowns.get(art, 0.0) > 0.0

func _cast_elapsed(actor: Arena.Fighter, art: String) -> float:
	return float(Data.SKILLS[art].cooldown) - float(actor.cooldowns[art])

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		_key_state(key, down)

func _key_state(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	root.push_input(event, true)

func _point_at(point: Vector3) -> Vector3:
	var offset := point - (guest.player.position + Vector3.UP * 1.4)
	guest.yaw = atan2(-offset.x, -offset.z)
	guest.pitch = atan2(-offset.y, Vector2(offset.x, offset.z).length())
	guest._update_camera(1.0)
	var aim := guest._camera_spell_target()
	assert(aim.distance_to(point) < 0.12, "Camera target %s, center ray returned %s" % [point, aim])
	return aim

func _move_pointer(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	root.push_input(event, true)

func _click_hotbar(index: int) -> void:
	_key_state(KEY_ALT, true)
	var pixel := guest.journal.hotkeys[index].get_global_rect().get_center()
	_move_pointer(pixel)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)
	_key_state(KEY_ALT, false)

func _poll_host_until(check: Callable) -> bool:
	guest.party.multiplayer.poll()
	for frame in 60:
		host.party.multiplayer.poll()
		if check.call():
			return true
		await physics_frame
	return false

func _wait(check: Callable, failure: String) -> bool:
	for frame in 240:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false
