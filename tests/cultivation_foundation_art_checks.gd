extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WildArena := preload("res://games/cultivation/cultivation_wild_arena.gd")
const ORIGIN := Data.TRIAL
const CAMP := "station_camp_01"
const HP := 500
const ARTS := {"pierce": "贯云灵符", "nova": "地脉震", "ward": "回春灵诀",
	"golden_barrier": "金缕灵障", "counter": "返照灵纹", "lotus": "灵莲续命"}

func _initialize() -> void:
	create_timer(48.0, true, false, true).timeout.connect(func():
		push_error("Cultivation foundation art checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	var game := _mount("开卷试客")
	for id: String in ARTS:
		assert(game.progress.learn(id), "Test fixture must unlock foundation art " + id)
	game.set_physics_process(false)
	assert(_check_catalog(game))
	assert(_check_actives(game))
	assert(await _check_solo_reactions(game))
	game.queue_free()
	await game.tree_exited
	assert(await _check_room_reactions())
	print("MORPH_CULTIVATION_FOUNDATION_ARTS_OK")
	quit()

func _check_catalog(game: Session) -> bool:
	assert(game.progress.xp == 0 and game.progress.stage == Data.Quest.ARRIVAL and game.progress.realm_clears.is_empty())
	assert(Data.SKILLS.barrier.name == "青岚护印" and Data.SKILLS.barrier.shield == 30)
	var slot := 0
	for id: String in ARTS:
		var title: String = ARTS[id]
		assert(game.progress.learned(id) and game.progress.skill_level(id) == 1 and Data.SKILLS[id].name == title)
		_press(KEY_K)
		assert(game.journal.active_page == "skills")
		_search(game, "SkillSearch", title)
		_click(game, "Slot_%s_%d" % [id, slot])
		assert(game.progress.slots[slot] == id)
		_press(KEY_ESCAPE)
		_press(KEY_F1)
		assert(game.journal.active_page == "help")
		_search(game, "HelpSearch", title)
		var matches := game.journal.page_content.find_children("*", "Label", true, false)
		assert(matches.any(func(entry: Label): return entry.is_visible_in_tree() and title in entry.text))
		_press(KEY_ESCAPE)
		slot += 1
	return game.progress.remaining_skill_points() == 3

func _check_actives(game: Session) -> bool:
	_enter(game)
	var on_line := _spawn(game, Vector3(5.75, 0.0, 0.50))
	var second := _spawn(game, Vector3(3.0, 0.0, -0.43))
	var beyond := _spawn(game, Vector3.RIGHT * 5.78)
	var outside := _spawn(game, Vector3(3.0, 0.0, 0.51))
	var behind := _spawn(game, Vector3.LEFT * 1.0)
	game._cast_slot(0, ORIGIN + Vector3.RIGHT * 8.2)
	assert(on_line.health == HP - 52 and second.health == HP - 52)
	assert(beyond.health == HP and outside.health == HP and behind.health == HP)
	assert(is_equal_approx(game.cooldowns.pierce, 5.0))

	var ring_edge := _spawn(game, Vector3.FORWARD * 2.699)
	var beyond_ring := _spawn(game, Vector3.BACK * 2.701)
	_press(KEY_E)
	assert(ring_edge.health == HP - 55 and behind.health == HP - 55 and beyond_ring.health == HP)
	assert(on_line.health == HP - 52 and is_equal_approx(game.cooldowns.nova, 7.0))

	game.health = game.progress.max_health() - 70.0
	game.qi = 100.0
	_press(KEY_R)
	assert(game.health == game.progress.max_health() - 20.0 and is_equal_approx(game.cooldowns.ward, 10.0))
	game.cooldowns.erase("ward")
	game.combat_feedback.clear()
	_press(KEY_R)
	assert(game.health == game.progress.max_health() and _marks(game) == ["heal/20"])

	game.qi = 100.0
	_press(KEY_1)
	assert(game.ward_health == 45.0 and is_equal_approx(game.ward_left, 5.0))
	assert(is_equal_approx(game.cooldowns.golden_barrier, 14.0))
	var previous_health := game.health
	behind.struck.emit(ORIGIN, 0.5, 40)
	assert(game.health == previous_health and game.ward_health == 5.0)
	assert(game.spells.take_counter() == 0)
	return true

func _check_solo_reactions(game: Session) -> bool:
	_enter(game)
	var attacker := _spawn(game, Vector3.FORWARD * 1.05)
	var inside := _spawn(game, Vector3.RIGHT * 2.015)
	var outside := _spawn(game, Vector3.LEFT * 2.017)
	var half := game.progress.max_health() * 0.50
	game.health = half + 4.0
	game.qi = 0.0
	game.combat_feedback.clear()
	# The hotbar spells are intentionally reversed. Presses must not invoke either auto.
	assert(game.progress.slots[4] == "counter" and game.progress.slots[5] == "lotus")
	_press(KEY_2)
	_press(KEY_3)
	assert(not game.cooldowns.has("counter") and not game.cooldowns.has("lotus") and _marks(game).is_empty())
	attacker.struck.emit(ORIGIN, 0.5, 5)
	assert(game.health == half + 24.0 and game.qi == 0.0)
	assert(game.cooldowns.counter == 8.0 and game.cooldowns.lotus == 15.0)
	assert(attacker.health == HP - 28 and inside.health == HP - 28 and outside.health == HP)
	assert(_marks(game) == ["player_damage/5", "heal/25", "enemy_damage/28", "enemy_damage/28"])
	attacker.struck.emit(ORIGIN, 0.5, 2)
	assert(game.health == half + 22.0 and attacker.health == HP - 28)

	game.cooldowns.clear()
	game.health = half
	game.ward_health = 45.0
	game.ward_left = 5.0
	game.combat_feedback.clear()
	attacker.struck.emit(ORIGIN, 0.5, 6)
	assert(game.health == half and game.ward_health == 39.0 and not game.cooldowns.has("lotus"))
	assert(game.cooldowns.counter == 8.0 and attacker.health == HP - 56)
	assert(_marks(game) == ["absorb/6", "enemy_damage/28", "enemy_damage/28"])

	game.cooldowns.clear()
	game.combat_feedback.clear()
	game._dodged_this_step = true
	attacker.struck.emit(ORIGIN, 0.5, 7)
	assert(_marks(game).is_empty() and game.cooldowns.is_empty() and game.ward_health == 39.0)
	game._dodged_this_step = false
	game.health = half - 1.0
	game.recovery_left = 6.0
	game.set_physics_process(true)
	assert(await _wait(func(): return game.health == half + 24.0, "Lotus did not trigger on a low-health idle tick"))
	game.set_physics_process(false)
	assert(game.cooldowns.lotus > 14.0 and not game.cooldowns.has("counter"))
	assert(game.qi < 4.0 and attacker.health == HP - 56)

	game.cooldowns.clear()
	game.combat_feedback.clear()
	attacker.position = ORIGIN + Vector3.FORWARD * 4.5
	inside.position = ORIGIN + Vector3.RIGHT * 5.0
	attacker.struck.emit(ORIGIN, 0.5, 1)
	assert(game.cooldowns.counter == 8.0 and _marks(game) == ["absorb/1"])
	assert(attacker.health == HP - 56 and inside.health == HP - 56)
	game._leave_trial()
	return true

func _check_room_reactions() -> bool:
	var guest := _mount("同游试客")
	var host := _mount("同游房主", true)
	for id: String in ARTS:
		assert(guest.progress.learn(id), "Test guest must unlock foundation art " + id)
	assert(guest.progress.assign("counter", 0) and guest.progress.assign("lotus", 1))
	var point: Vector2 = Data.Stations.CAMPS[CAMP].point
	guest._ground_teleport(point + Vector2(0.0, 3.6), 0.0)
	host._ground_teleport(point + Vector2(2.0, 3.9), 0.0)
	for frame in 4:
		await physics_frame
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and not guest.wild.frame.get("actor", {}).is_empty(),
		"Room guest did not register for Wild combat"))
	var id := guest.party.multiplayer.get_unique_id()
	var ground: WildArena = host.wild._arena
	assert(await _wait(func(): return is_instance_valid(_find_patrol(ground)), "Wild camp did not stream"))
	var hunter: WildArena.Hunter = ground.actors[id]
	var patrol := _find_patrol(ground)
	for enemy: Enemy in ground.combat_enemies(id):
		enemy.interrupt_attack()
		enemy.recovery = 50.0
		if enemy != patrol and enemy.position.distance_to(hunter.position) < 2.3:
			enemy.position += Vector3.RIGHT * 3.0
	_prepare_authority_strike(hunter, patrol)
	ground._damage(hunter, 5, patrol)
	assert(_authority_strike(hunter, patrol))
	assert(await _wait(func(): return _received_reactions(guest, host, hunter, guest.wild.frame), "Wild reactions did not replicate"))
	_press(KEY_G)
	_click(guest, "RealmSelect_sand")
	_click(guest, "RealmMode_sand_normal")
	assert(await _wait(func(): return guest.coop.run_id > 0 and guest.coop.frame.has("participants"), "Guest did not enter the shared realm"))
	var arena: Arena = host.coop._arenas[guest.coop.run_id]
	var fighter: Arena.Fighter = arena.actors[id]
	var foes := arena.combat_enemies()
	for foe: Enemy in foes:
		foe.behavior = "practice"
		foe.position = ORIGIN + Vector3.RIGHT * 4.5
	var target := foes[0]
	fighter.cooldowns.clear()
	_prepare_authority_strike(fighter, target)
	arena._damage(fighter, 5, target)
	assert(_authority_strike(fighter, target))
	assert(await _wait(func(): return _received_reactions(guest, null, fighter, guest.coop.frame), "Arena reactions did not replicate"))
	fighter.cooldowns.clear()
	fighter.health = 4.0
	arena._damage(fighter, 6, target)
	assert(fighter.health == 0.0 and fighter.cooldowns.is_empty() and target.health == HP - 28)
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline", "Could not close the test room"))
	host.queue_free()
	guest.queue_free()
	await process_frame
	await process_frame
	return true

func _prepare_authority_strike(actor: Arena.Fighter, foe: Enemy) -> void:
	actor.health = actor.health_cap * 0.50 + 4.0
	actor.qi = 0.0
	actor.ward_health = 0.0
	actor.ward_left = 0.0
	actor.recovery_left = 6.0
	foe.position = actor.position + Vector3.FORWARD * 1.1
	foe.health = HP

func _authority_strike(actor: Arena.Fighter, foe: Enemy) -> bool:
	return (actor.health == actor.health_cap * 0.50 + 24.0 and actor.qi == 0.0
		and actor.cooldowns.counter == 8.0 and actor.cooldowns.lotus == 15.0 and foe.health == HP - 28)

func _received_reactions(guest: Session, observer: Session, actor: Arena.Fighter, frame: Dictionary) -> bool:
	var expected := ["player_damage/5", "heal/25", "enemy_damage/28"]
	var feedback: Array[String] = []
	for effect: Dictionary in frame.get("effects", []):
		if effect.has("feedback"):
			feedback.append("%s/%d" % [effect.feedback, effect.amount])
	return (feedback == expected and _marks(guest) == expected and (observer == null or _marks(observer) == expected)
		and guest.health == actor.health and guest.cooldowns.has("lotus") and guest.cooldowns.has("counter"))

func _find_patrol(ground: WildArena) -> Enemy:
	for foe: Enemy in ground.combat_enemies():
		if foe.station_camp == CAMP and foe.station_member == 0:
			return foe
	return null

func _enter(game: Session) -> void:
	if game.in_trial:
		game._leave_trial()
	_press(KEY_G)
	_click(game, "RealmSelect_sand")
	_click(game, "RealmMode_sand_normal")
	assert(game.active_realm == "sand" and game.practice == null)
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.realm_guardian = null
	game._teleport(ORIGIN + Vector3.UP * 0.2, 0.0)
	game.cooldowns.clear()
	game.qi = 100.0
	game.health = game.progress.max_health()

func _spawn(game: Session, offset: Vector3) -> Enemy:
	return game._spawn_foe({"offset": offset, "guardian": false, "display_name": "开卷术法试靶",
		"health": HP, "behavior": "practice"}, ORIGIN)

func _marks(game: Session) -> Array[String]:
	var result: Array[String] = []
	for mark: Node in game.combat_feedback.get_children():
		if not mark.is_queued_for_deletion() and mark.has_meta("kind"):
			result.append("%s/%d" % [mark.get_meta("kind"), mark.get_meta("amount")])
	return result

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _search(game: Session, name: String, title: String) -> void:
	var control := game.journal.find_child(name, true, false) as LineEdit
	assert(control != null)
	control.text = title
	control.text_changed.emit(title)

func _click(game: Session, name: String) -> void:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and not button.disabled and button.is_visible_in_tree(), name)
	button.pressed.emit()

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)

func _port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(check: Callable, message: String) -> bool:
	for frame in 180:
		if check.call():
			return true
		await physics_frame
	push_error(message)
	return false
