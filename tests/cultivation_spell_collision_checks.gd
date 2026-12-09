extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Frost := preload("res://games/cultivation/cultivation_frost_mechanics.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const TRIAL := Data.TRIAL
const GROUND := Vector2(18.0, 15.0)
const ARTS := ["shadowstep", "bamboo_gale", "willow_retreat", "spear_hook", "gust"]
const WALL_X := 1.90
const HP := 500

func _initialize() -> void:
	create_timer(48.0, true, false, true).timeout.connect(func():
		push_error("Cultivation spell collision checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _check_solo())
	assert(await _check_room())
	print("MORPH_CULTIVATION_SPELL_COLLISION_OK")
	quit()

func _check_solo() -> bool:
	var game := _mount("试墙客")
	game.set_physics_process(false)
	game._choose_realm("sand", "")
	assert(game.active_realm == "sand")
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.realm_guardian = null
	_reset_solo(game, TRIAL)
	await _physics(2)
	game._cast_slot(0, TRIAL + Vector3.RIGHT * 4.0)
	assert(_flat(game.player.position).distance_to(_flat(TRIAL) + Vector2.RIGHT * 3.24) < 0.025)
	assert(is_equal_approx(game.cooldowns.shadowstep, 8.0))

	var wall := _wall(game.current_map, TRIAL + Vector3.RIGHT * WALL_X)
	_reset_solo(game, TRIAL)
	await _physics(2)
	assert(_ray_hits_wall(game.current_map, wall))
	game._cast_slot(0, TRIAL + Vector3.RIGHT * 4.0)
	assert(_before_wall(TRIAL, game.player.position), "Shadowstep crossed or failed to approach the physical wall")
	assert(is_equal_approx(game.cooldowns.shadowstep, 8.0) and is_zero_approx(game.dash_left))

	_reset_solo(game, TRIAL)
	var in_front := game._spawn_foe(_entry(Vector3.RIGHT * 0.88), TRIAL)
	var behind := game._spawn_foe(_entry(Vector3.RIGHT * 2.6), TRIAL)
	game._cast_slot(1, TRIAL + Vector3.RIGHT * 7.0)
	assert(_before_wall(TRIAL, game.player.position), "Bamboo landed through the wall")
	assert(in_front.health == HP - 105 and behind.health == HP, "Bamboo struck beyond its physical route")
	_remove_solo_foes(game)

	_reset_solo(game, TRIAL)
	var forward := game._spawn_foe(_entry(Vector3.LEFT * 1.55), TRIAL)
	game._cast_slot(2, TRIAL + Vector3.LEFT * 5.0)
	assert(_before_wall(TRIAL, game.player.position), "Willow retreated through the wall")
	assert(forward.health == HP - 32, "The blocked retreat suppressed the forward strike")
	_remove_solo_foes(game)

	_reset_solo(game, TRIAL)
	var hook := game._spawn_foe(_entry(Vector3.RIGHT * 3.85, ""), TRIAL)
	var hook_before := hook.position
	game._cast_slot(3, TRIAL + Vector3.RIGHT * 6.0)
	assert(hook.health == HP - 29 and hook.position.x > TRIAL.x + WALL_X)
	assert(hook_before.x - hook.position.x > 0.5, "Spear did not pull toward the wall")
	_remove_solo_foes(game)

	_reset_solo(game, TRIAL)
	var pushed := game._spawn_foe(_entry(Vector3.RIGHT * 1.04, ""), TRIAL)
	pushed.windup = 0.35
	game._cast_slot(4)
	assert(pushed.health == HP - int(Data.SKILLS.gust.damage) and is_zero_approx(pushed.windup))
	assert(pushed.position.x > TRIAL.x + 1.20 and pushed.position.x < TRIAL.x + WALL_X,
		"Gust crossed the wall or failed to push a surviving foe")
	_remove_solo_foes(game)

	wall.position.x = TRIAL.x + 0.32
	_reset_solo(game, TRIAL)
	await _physics(2)
	var blocked := game._spawn_foe(_entry(Vector3.RIGHT * 0.65), TRIAL)
	game._cast_slot(1, TRIAL + Vector3.RIGHT * 6.0)
	assert(game.cooldowns.has("bamboo_gale") and game.player.position.x < TRIAL.x + 0.20 and blocked.health == HP)
	wall.queue_free()
	await wall.tree_exited
	_remove_solo_foes(game)
	var inner_edge := TRIAL + Vector3.RIGHT * 7.65
	_reset_solo(game, inner_edge)
	game._cast_slot(0, TRIAL + Vector3.RIGHT * 13.0)
	assert(game.player.position.x > inner_edge.x and game.player.position.x < TRIAL.x + 8.30)
	assert(await _check_frost_pillar(game))
	game.queue_free()
	await game.tree_exited
	return true

func _check_frost_pillar(game: Session) -> bool:
	game._choose_realm("frost", "")
	assert(game.active_realm == "frost" and is_instance_valid(game.frost_mechanics._pillars[1]))
	var pillar := game.frost_mechanics._pillars[1].global_position
	var grazing := pillar + Vector3.BACK * (Frost.PILLAR_RADIUS + 0.10)
	var start := grazing + Vector3.LEFT * 1.50
	_reset_solo(game, start)
	await _physics(2)
	assert(not game.frost_mechanics.blocks_walk(grazing), "The centerline should clear the pillar's analytic point check")
	game._cast_slot(0, grazing + Vector3.RIGHT * 4.0)
	assert(game.player.position.x > start.x + 0.72 and game.player.position.x < pillar.x,
		"The player's body should clip at the side of the built-in Frost pillar")
	return true

func _check_room() -> bool:
	var guest := _mount("连线试墙访客")
	var host := _mount("连线试墙房主", true)
	guest._ground_teleport(GROUND, 0.0)
	host._ground_teleport(GROUND, 0.0)
	await _physics(4)
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and guest.player.is_on_floor() and not _ground_actor(guest).is_empty(),
		"Guest did not register for network ground combat"))
	await _physics(16)
	var ground_direction := Vector3.FORWARD
	var start: Vector3 = _ground_actor(guest).point
	var host_wall := _wall(host.landscape, start + ground_direction * WALL_X, PI * 0.5)
	var guest_wall := _wall(guest.landscape, start + ground_direction * WALL_X, PI * 0.5)
	await _physics(3)
	assert(_ray_hits_wall(host.landscape, host_wall) and _ray_hits_wall(guest.landscape, guest_wall))
	assert(await _check_network_landing(guest, _ground_actor.bind(guest), 0, ground_direction))
	var id := guest.party.multiplayer.get_unique_id()
	var hunter = host.wild._arena.actors[id]
	assert(_before_wall(start, hunter.position, ground_direction) and hunter.retreat_point.is_equal_approx(hunter.position))

	_press(KEY_G)
	_click_realm(guest)
	assert(await _wait(func(): return guest.coop.run_id > 0 and not _realm_actor(guest, id).is_empty(),
		"Guest did not enter network arena"))
	var arena: Arena = host.coop._arenas[guest.coop.run_id]
	var actor: Arena.Fighter = arena.actors[id]
	assert(guest.coop_trial and guest.journal.active_page.is_empty())
	assert(actor.slots[1] == "bamboo_gale" and guest.progress.slots[1] == "bamboo_gale",
		"Guest slots %s differed from authority %s" % [guest.progress.slots, actor.slots])
	assert(await _wait(func(): return guest.player.is_on_floor() and not guest._airborne_for_ground_art() and not actor.airborne,
		"The network guest did not settle on the arena floor"))
	start = actor.position
	for foe: Enemy in arena.combat_enemies():
		foe.behavior = "practice"
		foe.position = TRIAL + Vector3.LEFT * 5.5
	host_wall = _wall(arena.landscape, start + Vector3.RIGHT * WALL_X)
	guest_wall = _wall(guest.current_map, start + Vector3.RIGHT * WALL_X)
	var front_offset := start + Vector3.RIGHT * 0.85 - TRIAL
	var rear_offset := start + Vector3.RIGHT * 2.68 - TRIAL
	var front := arena._spawn(_entry(front_offset))
	var rear := arena._spawn(_entry(rear_offset))
	await _physics(3)
	assert(_ray_hits_wall(arena.landscape, host_wall) and _ray_hits_wall(guest.current_map, guest_wall))
	assert(await _wait(func(): return guest.player.is_on_floor() and not guest._airborne_for_ground_art() and not actor.airborne,
		"Both arena fighters must be on the deck before casting"))
	assert(guest._effective_weapon() == actor.weapon_id and is_zero_approx(guest._jump_left))
	assert(not guest.wild.jump_pending and not guest.coop.jump_pending and not guest._airborne_for_ground_art())
	assert(await _check_network_landing(guest, _realm_actor.bind(guest, id), 1))
	assert(_before_wall(start, actor.position) and actor.retreat_point.is_equal_approx(actor.position))
	assert(front.health == HP - 105 and rear.health == HP, "Authority damaged a foe beyond the Bamboo route")
	assert(await _wait(func(): return _replica_health(guest, front) == HP - 105 and _replica_health(guest, rear) == HP,
		"Authoritative route damage did not match the network copy"))
	var rear_x := rear.position.x
	guest._cast_slot(3, actor.position + Vector3.RIGHT * 4.0)
	assert(await _wait(func(): return _replica_health(guest, rear) == HP - 29, "Realm spear pull did not replicate"))
	assert(rear.health == HP - 29 and rear.position.x < rear_x - 0.20 and rear.position.x > start.x + WALL_X,
		"The authority pulled an enemy through the wall")
	var rear_copy: Vector3 = _replica_enemy(guest, rear).point
	assert(_flat(rear_copy).distance_to(_flat(rear.position)) < 0.06)
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline", "Room did not close"))
	host.queue_free()
	guest.queue_free()
	await process_frame
	await process_frame
	return true

func _check_network_landing(game: Session, snapshot: Callable, slot: int, direction := Vector3.RIGHT) -> bool:
	var row: Dictionary = snapshot.call()
	var start: Vector3 = row.point
	var revision := int(row.get("retreat_revision", 0))
	game._cast_slot(slot, start + direction * 6.0)
	assert(await _wait(func(): return int(snapshot.call().get("retreat_revision", 0)) > revision,
		"Authority did not publish the spell landing"), "Slot %d, cooldowns %s, Qi %.2f, local notice %s and authority notice %s" % [
			slot, snapshot.call().get("cooldowns", {}), game.qi, game.journal.notice_label.text, snapshot.call().get("notice", "")])
	var landing: Vector3 = snapshot.call().retreat_point
	assert(_before_wall(start, landing, direction), "Authoritative landing %s did not approach wall from %s" % [landing, start])
	assert(await _wait(func(): return _flat(game.player.position).distance_to(_flat(landing)) < 0.12,
		"Guest did not reconcile to the authoritative wall-clipped landing"))
	return true

func _before_wall(start: Vector3, landing: Vector3, direction := Vector3.RIGHT) -> bool:
	var offset := _flat(landing - start)
	var axis := _flat(direction)
	var depth := offset.dot(axis)
	return depth > 1.10 and depth < WALL_X and absf(offset.cross(axis)) < 0.08

func _ground_actor(game: Session) -> Dictionary:
	return game.wild.frame.get("actor", {})

func _realm_actor(game: Session, peer: int) -> Dictionary:
	for actor: Dictionary in game.coop.frame.get("participants", []):
		if int(actor.id) == peer:
			return actor
	return {}

func _replica_health(game: Session, foe: Enemy) -> int:
	return int(_replica_enemy(game, foe).get("health", -1))

func _replica_enemy(game: Session, foe: Enemy) -> Dictionary:
	for row: Dictionary in game.coop.frame.get("enemies", []):
		if row.id == foe.get_meta("arena_id"):
			return row
	return {}

func _click_realm(game: Session) -> void:
	assert(game.journal.active_page == "challenges")
	var button := game.journal.page_content.find_child("RealmMode_sand_normal", true, false) as Button
	assert(button != null and not button.disabled)
	button.pressed.emit()

func _reset_solo(game: Session, point: Vector3) -> void:
	game._teleport(point + Vector3.UP * 0.12, 0.0)
	game.qi = 100.0
	game.cooldowns.clear()

func _remove_solo_foes(game: Session) -> void:
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()

func _wall(parent: Node3D, ground: Vector3, yaw := 0.0) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.055, 2.65, 3.1)
	collider.shape = box
	wall.add_child(collider)
	wall.position = ground + Vector3.UP * 1.32
	wall.rotation.y = yaw
	parent.add_child(wall)
	return wall

func _ray_hits_wall(parent: Node3D, wall: StaticBody3D) -> bool:
	var center := wall.global_position
	var axis := wall.global_basis.x * 0.30
	var probe := PhysicsRayQueryParameters3D.create(center - axis, center + axis, 1)
	return parent.get_world_3d().direct_space_state.intersect_ray(probe).get("collider") == wall

func _entry(offset: Vector3, behavior := "practice") -> Dictionary:
	return {"offset": offset, "guardian": false, "display_name": "试墙木人", "health": HP, "behavior": behavior}

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	for slot in ARTS.size():
		if not game.progress.learned(ARTS[slot]):
			assert(game.progress.learn(ARTS[slot]))
		assert(game.progress.assign(ARTS[slot], slot))
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var input := InputEventKey.new()
		input.keycode = key
		input.physical_keycode = key
		input.pressed = down
		root.push_input(input)

static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(check: Callable, message: String) -> bool:
	for frame in 200:
		if check.call():
			return true
		await physics_frame
	push_error(message)
	return false
