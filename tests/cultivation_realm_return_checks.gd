extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const REALM := "sand"
const REALM_STONES := 60
const REALM_XP := 58
const FOE_STONES := 8
const FOE_XP := 6
const WEAPON_DROP := "sand_needle"
const OUTFIT_DROP := "fox_mask"
const GUARDIAN_FALL := Data.TRIAL + Vector3(3.5, 0.0, -2.5)
const DISTANT_POINT := Vector2(Data.TRIAL_ENTRY.x - 4.2, Data.TRIAL_ENTRY.z)

var fixture_prefix := "user://realm_return_check_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var fixtures: Array[String] = []

func _initialize() -> void:
	create_timer(45.0, true, false, true).timeout.connect(func():
		_remove_fixtures()
		push_error("Cultivation realm return checks timed out")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _check_solo())
	assert(await _check_room())
	_remove_fixtures()
	print("MORPH_CULTIVATION_REALM_RETURN_OK")
	quit()

func _check_solo() -> bool:
	var game := _mount("solo")
	assert(_check_help(game))
	assert(await _check_no_combat_rewards(game))
	var origin := _gate() + Vector2(0.0, 1.0)
	var heading := 0.46
	var world_viewport := game.viewport
	var avatar := game.character
	game._ground_teleport(origin, heading)
	assert(await _wait(game.player.is_on_floor, "Solo player could not reach the physical gate"))
	assert(_enter_at_gate(game))
	assert(await _wait(func(): return game.in_trial and game.enemies.size() == 3, "Solo realm did not start"))
	assert(game.coop.run_id == 0 and game.outside_realm.is_equal_approx(origin))
	assert(_inside_independent_map(game))
	assert(game.character == avatar and game.viewport != world_viewport)
	var realm_map := game.current_map
	game.journal.open_page("map")
	assert(game.journal.page_content.get_child(0).name == "RealmChart")
	assert(game.journal._realm_map_state.exit == game._return_site())
	var world_atlas := game.journal.find_child("RealmOverworldButton", true, false) as Button
	world_atlas.pressed.emit()
	assert(game.journal.page_content.find_child("AtlasChart", true, false) != null)
	assert(game.journal.player_map == origin)
	game.journal.close_page()
	var before := _combat_progress(game)
	var felled := 0
	for foe: Enemy in game.enemies.duplicate():
		if not foe.guardian:
			game._hit(foe, 1)
			assert(_combat_progress(game) == _foe_rewards(before, felled), "A nonlethal hit paid a reward")
			game._hit(foe, 9999)
			felled += 1
			assert(_combat_progress(game) == _foe_rewards(before, felled))
			game._hit(foe, 9999)
			assert(_combat_progress(game) == _foe_rewards(before, felled), "A removed foe paid twice")
	_press_f(game)
	assert(game.in_trial and game.enemies.size() == 1 and not is_instance_valid(game.oath_chest))
	assert(_clear_count(game) == 0, "F settled before the guardian fell")
	game.enemies[0].position = GUARDIAN_FALL
	game._hit(game.enemies[0], 9999)
	assert(is_instance_valid(game.oath_chest) and _clear_count(game) == 0)
	assert(_combat_progress(game) == _foe_rewards(before, 3))
	assert(not game.journal.chest_reward.visible)
	game._teleport(Data.TRIAL_ENTRY, 0.0)
	assert(not game._can_claim_oath())
	_press_f(game)
	assert(game.in_trial and _clear_count(game) == 0, "F settled the chest outside its reach")
	game._teleport(game.oath_chest.position + Vector3.UP * 0.2, 0.0)
	assert(game._can_claim_oath())
	game.realm_chest_seed = _seed_for(WEAPON_DROP)
	before = _combat_progress(game)
	_press_f(game)
	assert(await _wait(func(): return not game.in_trial, "Solo F opened the chest without returning"))
	assert(_returned(game, origin, heading) and _rewards(game, 1))
	assert(game.viewport == world_viewport and game.character == avatar)
	assert(not is_instance_valid(realm_map) or not realm_map.is_inside_tree())
	assert(_chest_rewards(game, before))
	assert(game.progress.count(WEAPON_DROP) == 1 and _reward_card(game, WEAPON_DROP, 1))
	var first := _combat_progress(game)
	_press_f(game)
	assert(_rewards(game, 1) and _combat_progress(game) == first, "Repeated F paid the same solo chest twice")
	game.journal.close_page()
	assert(_enter_at_gate(game))
	var guardian := game.realm_guardian
	guardian.position = GUARDIAN_FALL + Vector3.UP * 0.6
	game._hit(guardian, 9999)
	var sealed := game.oath_chest
	assert(is_instance_valid(sealed) and sealed.position.is_equal_approx(GUARDIAN_FALL))
	assert(not game.realm_chest_ready and game.realm_chest_seed == -1 and game.enemies.size() == 2)
	assert((sealed.get_node("ChestSeal") as Node3D).visible)
	game._teleport(sealed.position + Vector3.UP * 0.2, 0.0)
	assert("余敌 2" in game._prompt())
	_press_f(game)
	assert(game.in_trial and _rewards(game, 1) and "剩余 2" in game.journal.notice_label.text)
	for foe: Enemy in game.enemies.duplicate():
		game._hit(foe, 9999)
	assert(_combat_progress(game) == _foe_rewards(first, 3))
	assert(game.oath_chest == sealed and game.realm_chest_ready and game.realm_chest_seed >= 0)
	assert(not (sealed.get_node("ChestSeal") as Node3D).visible)
	game._teleport(Data.OATH_CHEST + Vector3.UP * 0.2, 0.0)
	assert(not game._can_claim_oath())
	_press_f(game)
	assert(game.in_trial and _rewards(game, 1))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.2, 0.0)
	game.realm_chest_seed = _seed_for(WEAPON_DROP)
	before = _combat_progress(game)
	_press_f(game)
	assert(_returned(game, origin, heading) and _rewards(game, 2))
	var duplicate_stones := Data.Wishes.duplicate_stones(WEAPON_DROP)
	assert(_chest_rewards(game, before, duplicate_stones))
	assert(game.progress.count(WEAPON_DROP) == 1 and _reward_card(game, WEAPON_DROP, 2, duplicate_stones))
	var card_timer := game.journal.chest_reward.find_child("ChestRewardTimer", true, false) as Timer
	assert(card_timer != null and is_equal_approx(card_timer.wait_time, 6.5) and not card_timer.is_stopped())
	await card_timer.timeout
	assert(not game.journal.chest_reward.visible)
	assert(_chest_rewards(game, before, duplicate_stones))
	assert(_check_solo_failure(game, origin, heading))
	assert(await _check_pine_courier_unlock(game))
	game.queue_free()
	await game.tree_exited
	return true

func _check_solo_failure(game: Session, origin: Vector2, heading: float) -> bool:
	var before := _combat_progress(game)
	assert(_enter_at_gate(game) and game.in_trial)
	game.cooldowns["spark"] = 1.19
	game.medicine_cooldown = 2.5
	game.jump_cooldown = 3.3
	game.qi = 25.0
	game.journal.open_page("map")
	game._apply_enemy_damage(9999, game.realm_guardian, false)
	assert(_returned(game, origin, heading) and game.journal.active_page.is_empty())
	assert(game.health == game.progress.max_health() and game.qi == 100.0 and game.recovery_left == 0.0)
	assert("挑战未完成，已返回出发处" in game.journal.notice_label.text)
	assert(_combat_progress(game) == before and _rewards(game, 2))
	var saved := Progress.new(game.progress.path)
	assert(saved.journey_checkpoint.point.is_equal_approx(origin))
	assert(is_equal_approx(float(saved.journey_checkpoint.health), game.health))
	assert(is_equal_approx(float(saved.journey_checkpoint.cooldowns.spark), 1.19)
		and is_equal_approx(float(saved.journey_checkpoint.medicine_cooldown), 2.5)
		and is_equal_approx(float(saved.journey_checkpoint.jump_cooldown), 3.3))
	return true

func _check_no_combat_rewards(game: Session) -> bool:
	var before := _combat_progress(game)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and not game.enemies.is_empty())
	for target: Enemy in game.enemies.duplicate():
		game._hit(target, 9999)
	assert(game.progress.practice_best_ms > 0 and _combat_progress(game) == before)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.24, 0.0)
	_press_f(game)
	assert(not game.in_trial)
	game.journal.realm_rule_requested.emit(Data.PINE_CAMP, "")
	assert(game.active_realm == Data.PINE_CAMP)
	game._teleport(Data.TRIAL + Data.PINE_WAGON + Vector3.UP * 0.24, 0.0)
	_press_f(game)
	assert(game.pine_route == "cargo" and is_instance_valid(game.pine_courier))
	game.pine_courier.position = Data.TRIAL + Data.PINE_ESCAPE
	assert(await _wait(func(): return game.pine_courier == null, "Courier did not escape through the normal exit"))
	assert(game.enemies.size() == 1 and not is_instance_valid(game.oath_chest))
	assert(_combat_progress(game) == before, "An escaped courier paid a defeat reward")
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.24, 0.0)
	_press_f(game)
	assert(not game.in_trial)
	return true

func _check_pine_courier_unlock(game: Session) -> bool:
	game.journal.realm_rule_requested.emit(Data.PINE_CAMP, "")
	assert(game.active_realm == Data.PINE_CAMP)
	game._teleport(Data.TRIAL + Data.PINE_WAGON + Vector3.UP * 0.24, 0.0)
	_press_f(game)
	assert(game.pine_route == "cargo" and is_instance_valid(game.pine_courier))
	game.realm_guardian.position = Data.TRIAL + Vector3.LEFT * 15.0
	var expected := Data.TRIAL + Vector3.LEFT * (absf(Enemy.PLATFORM_BOUNDS.position.x) - Data.REALM_CHEST_EDGE_CLEARANCE)
	game._hit(game.realm_guardian, 9999)
	var sealed := game.oath_chest
	assert(sealed.position.is_equal_approx(expected) and not game.realm_chest_ready)
	var before_escape := _combat_progress(game)
	game.pine_courier.position = Data.TRIAL + Data.PINE_ESCAPE
	assert(await _wait(func(): return game.pine_courier == null and game.realm_chest_ready,
		"The escaped courier did not unlock the existing chest"))
	assert(game.oath_chest == sealed and sealed.position.is_equal_approx(expected) and game.realm_chest_seed >= 0)
	assert(_combat_progress(game) == before_escape, "An escaped courier paid a defeat reward")
	game._leave_trial()
	return not is_instance_valid(game.oath_chest)

func _check_help(game: Session) -> bool:
	var help := game.journal.find_child("HelpButton", true, false) as Button
	assert(help != null and help.is_visible_in_tree())
	help.pressed.emit()
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	var titles := {
		"回城传送": "立即打开九城传送列表", "开匣返程": "秘境祈愿与印记兑换", "全队返程": "联机秘境共战",
		"击败奖励": "秘境击败与通关奖励", "逐招统计": "自由试招与连段记录",
		"宝匣封印": "首领宝匣与开匣返程",
		"队友规则": "联机秘境共战",
		"战败返程": "秘境倒下与返程",
	}
	for query: String in titles:
		search.text = query
		search.text_changed.emit(query)
		var found := false
		for result: Label in game.journal.page_content.find_children("*", "Label", true, false):
			if str(titles[query]) in result.text:
				found = true
				break
		assert(found, "Help did not find " + query)
	game.journal.close_page()
	return true

func _check_room() -> bool:
	var guest := _mount("guest")
	var host := _mount("host", true)
	var port := _loopback_port()
	var host_origin := _gate() + Vector2(-0.7, 0.95)
	var guest_origin := _gate() + Vector2(0.65, 0.80)
	var host_heading := -0.7
	var guest_heading := 0.4
	host._ground_teleport(host_origin, host_heading)
	assert(await _wait(host.player.is_on_floor, "Host could not reach the physical gate"))
	assert(host.party.host_game(port) == OK)
	assert(guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return (guest.party.mode == "guest" and guest.party.remotes.has(1)
		and host.party.members.size() == 2), "Loopback party handshake failed"))
	var guest_id := guest.party.multiplayer.get_unique_id()
	guest._ground_teleport(guest_origin, guest_heading)
	assert(await _wait(func(): return guest.player.is_on_floor() and host.party.remotes.has(guest_id),
		"Guest could not reach the physical gate"))
	guest.progress.adjust(WEAPON_DROP, 1)
	var host_before := _combat_progress(host)
	var guest_before := _combat_progress(guest)
	assert(_enter_at_gate(guest))
	assert(await _wait(func(): return guest.coop.run_id > 0 and guest.enemies.size() == 3, "Guest could not open a room encounter"))
	assert(_inside_independent_map(guest) and host.current_map == host.landscape)
	var serial := guest.coop.run_id
	var arena: Arena = host.coop._arenas[serial]
	arena.hit_enemy(arena.combat_enemies()[0], 9999, guest_id)
	assert(await _wait(func(): return _combat_progress(guest) == _foe_rewards(guest_before, 1), "First defeat receipt did not arrive"))
	assert(not host.in_trial and _combat_progress(host) == host_before)
	guest.coop._accept_defeat(serial, guest.coop._seen_defeat_receipt)
	assert(_combat_progress(guest) == _foe_rewards(guest_before, 1), "A replayed defeat receipt paid twice")
	assert(_enter_at_gate(host))
	assert(await _wait(func(): return _shared_pair_ready(host, guest, guest_id), "Host could not join in progress"))
	assert(_inside_independent_map(host))
	var host_world := host.current_map.get_world_3d()
	var guest_world := guest.current_map.get_world_3d()
	assert(host_world != guest_world)
	assert(arena.landscape.get_world_3d() != host_world and arena.landscape.get_world_3d() != guest_world)
	assert(host.coop.run_id == serial and _combat_progress(host) == host_before, "Late arrival earned an earlier kill")
	assert(host.outside_realm.is_equal_approx(host_origin) and guest.outside_realm.is_equal_approx(guest_origin))
	var host_receipts: Array[Dictionary] = []
	var guest_receipts: Array[Dictionary] = []
	host.coop.reward_received.connect(func(receipt: Dictionary): host_receipts.append(receipt))
	guest.coop.reward_received.connect(func(receipt: Dictionary): guest_receipts.append(receipt))
	_press_f(guest)
	assert(guest.in_trial and _clear_count(host) == 0 and _clear_count(guest) == 0)
	var guardian := arena._guardian
	guardian.position = GUARDIAN_FALL
	arena.hit_enemy(guardian, 9999, guest_id)
	assert(arena.closed and not arena.chest and arena._chest_seed == -1 and arena.combat_enemies().size() == 1)
	assert(await _wait(func(): return _sealed_chest_at(host) and _sealed_chest_at(guest),
		"The locked chest did not replicate its guardian's position"))
	var sealed := guest.oath_chest
	assert(await _approach(guest, _chest_point(guest)))
	assert(await _wait(func(): return Data.in_realm_chest_reach(arena.actors[guest_id].position, arena.chest_point),
		"The guest could not reach the locked chest"))
	_press_f(guest)
	assert("剩余 1" in guest.journal.notice_label.text)
	assert(arena.claim(guest_id).is_empty() and arena.claim_and_return(guest_id).is_empty())
	assert(host_receipts.is_empty() and guest_receipts.is_empty())
	assert(await _check_late_entry(port, arena))
	var old_point := Vector2(Data.OATH_CHEST.x, Data.OATH_CHEST.z)
	assert(await _approach(guest, old_point))
	assert(await _wait(func(): return _near_authority(arena, guest_id, old_point, 0.7),
		"The guest could not reach the former fixed chest position"))
	_defeat_arena(arena, guest_id)
	arena._chest_seed = _seed_for(WEAPON_DROP)
	assert(await _wait(func(): return _chest_ready(host) and _chest_ready(guest), "Shared chest did not replicate"))
	assert(guest.oath_chest == sealed and guest.oath_chest.position.is_equal_approx(GUARDIAN_FALL))
	assert(arena.claim(guest_id).is_empty() and arena.claim_and_return(guest_id).is_empty())
	assert(await _wait(func(): return (_combat_progress(host) == _foe_rewards(host_before, 2)
		and _combat_progress(guest) == _foe_rewards(guest_before, 3)), "The active players did not both earn later defeats"))
	host_before = _combat_progress(host)
	guest_before = _combat_progress(guest)
	assert(not guest._can_claim_oath())
	_press_f(guest)
	await _frames(8)
	assert(host.in_trial and guest.in_trial and host_receipts.is_empty() and guest_receipts.is_empty())

	# The opening client actually traverses the deck and sends a normal F. Its teammate is far away with a menu open.
	var chest_point := _chest_point(guest)
	assert(await _approach(host, DISTANT_POINT))
	assert(await _approach(guest, chest_point))
	assert(await _wait(func(): return (_near_authority(arena, guest_id, chest_point, 0.7)
		and _near_authority(arena, 1, DISTANT_POINT, 0.7)), "Authoritative positions did not match the players"))
	assert(guest._can_claim_oath() and not host._can_claim_oath())
	assert(_rewards(host, 0) and _rewards(guest, 0))
	host.journal.open_page("map")
	assert(host.journal.active_page == "map")
	_press_f(guest)
	_press_f(guest)
	assert(await _wait(func(): return not host.in_trial and not guest.in_trial,
		"Opening the shared chest did not return both eligible players"))
	assert(_returned(host, host_origin, host_heading) and _returned(guest, guest_origin, guest_heading))
	assert(host.journal.active_page.is_empty() and guest.journal.active_page.is_empty())
	assert(host.party.mode == "host" and guest.party.mode == "guest")
	assert(await _wait(func(): return _room_visits_visible(host, guest, guest_id), "Players did not reappear in their room"))
	assert(host_receipts.size() == 1 and guest_receipts.size() == 1
		and int(host_receipts[0].seed) == int(guest_receipts[0].seed))
	assert(_rewards(host, 1) and _rewards(guest, 1))
	var duplicate_stones := Data.Wishes.duplicate_stones(WEAPON_DROP)
	assert(_chest_rewards(host, host_before) and _chest_rewards(guest, guest_before, duplicate_stones))
	assert(_reward_card(host, WEAPON_DROP, 1) and _reward_card(guest, WEAPON_DROP, 1, duplicate_stones))
	assert(host.progress.count(WEAPON_DROP) == 1 and guest.progress.count(WEAPON_DROP) == 1)

	# A new run settles normally while a fallen participant earns no second clear.
	assert(await _enter_pair(host, guest, guest_id))
	assert(host.coop.run_id != serial)
	arena = host.coop._arenas[host.coop.run_id]
	host_before = _combat_progress(host)
	guest_before = _combat_progress(guest)
	arena._damage(arena.actors[1], 9999, arena._guardian)
	_defeat_arena(arena, guest_id)
	arena._chest_seed = _seed_for(OUTFIT_DROP)
	assert(await _wait(func(): return not host.in_trial and _chest_ready(guest),
		"Fallen teammate did not leave the arena through the defeat path"))
	assert(_returned(host, host_origin, host_heading) and not host.coop.has_assignment(1))
	assert(await _wait(func(): return _combat_progress(guest) == _foe_rewards(guest_before, 3),
		"Live claimant did not earn the second round's defeats"))
	assert(_combat_progress(host) == host_before, "Fallen teammate earned a defeat reward")
	guest_before = _combat_progress(guest)
	chest_point = _chest_point(guest)
	assert(await _approach(guest, chest_point))
	assert(await _wait(func(): return _near_authority(arena, guest_id, chest_point, 0.7),
		"Second-round claimant did not reach the chest"))
	_press_f(guest)
	assert(await _wait(func(): return not guest.in_trial, "Second-round chest did not return its claimant"))
	assert(_returned(guest, guest_origin, guest_heading))
	assert(host_receipts.size() == 1 and guest_receipts.size() == 2)
	assert(_rewards(host, 1) and _rewards(guest, 2), "A fallen teammate was paid during the second clear")
	assert(_combat_progress(host) == host_before and _chest_rewards(guest, guest_before))
	assert(guest.progress.count(OUTFIT_DROP) == 1 and _reward_card(guest, OUTFIT_DROP, 2))
	assert(host.party.mode == "host" and guest.party.mode == "guest")
	assert(await _check_guest_failure(host, guest, guest_origin, guest_heading))
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline", "Room did not close after the checks"))
	guest.queue_free()
	host.queue_free()
	await process_frame
	await process_frame
	return true

func _check_guest_failure(host: Session, guest: Session, origin: Vector2, heading: float) -> bool:
	var id := guest.party.multiplayer.get_unique_id()
	assert(await _enter_pair(host, guest, id))
	var serial := host.coop.run_id
	var ticket := guest.coop._admitted_ticket
	var arena: Arena = host.coop._arenas[serial]
	var before := _combat_progress(guest)
	# The reliable failure receipt must work even when combat snapshots are unavailable.
	guest.coop.frame_changed.disconnect(guest._sync_coop_trial)
	guest.journal.open_page("map")
	arena.actors[id].cooldowns["spark"] = 1.18
	arena.actors[id].medicine_cooldown = 2.2
	arena.actors[id].jump_cooldown = 3.1
	arena._damage(arena.actors[id], 9999, arena._guardian)
	assert(await _wait(func(): return (not guest.in_trial and not host.coop.has_assignment(id)
		and guest.coop.room_runs.get(REALM, {}).get("members", 0) == 1), "Guest still occupied the room encounter after falling"))
	assert(_returned(guest, origin, heading) and guest.journal.active_page.is_empty())
	assert(guest.health == guest.progress.max_health() and guest.qi == 100.0)
	assert("挑战未完成" in guest.journal.notice_label.text and host.in_trial and host.coop.run_id == serial)
	assert(_combat_progress(guest) == before and _rewards(guest, 2))
	var saved := Progress.new(guest.progress.path)
	assert(is_equal_approx(float(saved.journey_checkpoint.cooldowns.spark), 1.18)
		and is_equal_approx(float(saved.journey_checkpoint.medicine_cooldown), 2.2)
		and is_equal_approx(float(saved.journey_checkpoint.jump_cooldown), 3.1))
	guest.coop.frame_changed.connect(guest._sync_coop_trial)
	assert(_enter_at_gate(guest))
	assert(await _wait(func(): return _shared_pair_ready(host, guest, id), "Guest could not rejoin the live round"))
	assert(guest.coop.run_id == serial and guest.coop._admitted_ticket != ticket)
	guest.coop._accept_failure(serial, ticket, {})
	assert(guest.coop_trial and guest.coop.run_id == serial, "Previous failure removed a later participant")

	arena._damage(arena.actors[1], 9999, arena._guardian)
	arena._damage(arena.actors[id], 9999, arena._guardian)
	assert(await _wait(func(): return (not host.in_trial and not guest.in_trial
		and host.coop.room_runs.is_empty() and guest.coop.room_runs.is_empty()), "A fully fallen round was retained"))
	assert(_returned(guest, origin, heading) and not host.coop._arenas.has(serial))
	return _combat_progress(guest) == before and _rewards(guest, 2)

func _mount(role: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = fixture_prefix + "_" + role + ".json"
	var base := game.profile_path.get_basename()
	fixtures.append_array([base + ".cultivation.json", base + ".cultivation.settings.cfg", base + ".party.json"])
	game.character_data = Profile.validate({"name": "宝匣试客" + role})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path == base + ".cultivation.json")
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _check_late_entry(port: int, arena: Arena) -> bool:
	var late := _mount("late", true)
	assert(late.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return late.party.mode == "guest" and late.party.members.size() == 3,
		"The late player did not join the party"))
	late._ground_teleport(_gate() + Vector2(0.0, 1.0), 0.0)
	assert(await _wait(late.player.is_on_floor, "The late player did not reach the physical gate"))
	var peer_id := late.party.multiplayer.get_unique_id()
	assert(await _wait(func(): return bool(late.coop.room_runs.get(REALM, {}).get("closed", false)),
		"A new teammate did not receive the closed run status"))
	_press_f(late)
	assert(late.journal.active_page == "realm_wishes")
	var status := late.journal.find_child("RealmRoomRun_" + REALM, true, false) as Label
	var enter := late.journal.find_child("RealmMode_%s_normal" % REALM, true, false) as Button
	assert(status != null and "停止加入" in status.text and enter != null and enter.disabled)
	late._choose_realm(REALM, "")
	assert(late.coop.pending > 0)
	assert(await _wait(func(): return late.coop.pending == 0, "Late entry did not receive a reply"))
	assert(late.coop.run_id == 0 and not late.in_trial and not arena.actors.has(peer_id))
	assert("无法加入" in late.journal.notice_label.text and not arena.chest)
	late.party.leave_game()
	late.queue_free()
	await late.tree_exited
	return true

func _gate() -> Vector2:
	return Data.site(REALM).point

func _enter_at_gate(game: Session) -> bool:
	_press_f(game)
	assert(game.journal.active_page == "realm_wishes" and game.journal.wish_realm == REALM,
		"F did not activate the nearby physical realm gate")
	var button := game.journal.find_child("RealmMode_sand_normal", true, false) as Button
	assert(button != null and not button.disabled)
	button.pressed.emit()
	return true

func _enter_pair(host: Session, guest: Session, guest_id: int) -> bool:
	assert(_enter_at_gate(host))
	assert(_enter_at_gate(guest))
	return await _wait(func(): return _shared_pair_ready(host, guest, guest_id), "Both peers did not enter the shared realm")

func _shared_pair_ready(host: Session, guest: Session, guest_id: int) -> bool:
	return (host.coop.run_id > 0 and guest.coop.run_id == host.coop.run_id
		and host.coop_teammates.has(guest_id) and guest.coop_teammates.has(1))

func _press_f(game: Session) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F
		event.physical_keycode = KEY_F
		event.pressed = pressed
		if game.is_visible_in_tree():
			root.push_input(event, true)
		else:
			game._input(event)

func _defeat_arena(arena: Arena, claimant: int) -> void:
	assert(not arena.combat_enemies().is_empty())
	for foe: Enemy in arena.combat_enemies():
		if foe.guardian:
			foe.position = GUARDIAN_FALL
		arena.hit_enemy(foe, 9999, claimant)

func _chest_ready(game: Session) -> bool:
	return game.realm_chest_ready and game.enemies.is_empty() and is_instance_valid(game.oath_chest)

func _sealed_chest_at(game: Session) -> bool:
	return is_instance_valid(game.oath_chest) and not game.realm_chest_ready \
		and game.oath_chest.position.is_equal_approx(GUARDIAN_FALL) and game.enemies.size() == 1

func _chest_point(game: Session) -> Vector2:
	var point := game.oath_chest.position
	return Vector2(point.x, point.z)

func _approach(game: Session, destination: Vector2) -> bool:
	# Walking-speed samples stay on the deck and are validated through the standard ENet pose path.
	for frame in 145:
		if game._location().distance_to(destination) <= 0.35:
			return true
		var step := game._location().move_toward(destination, 0.085)
		game.player.position.x = step.x
		game.player.position.z = step.y
		await physics_frame
	push_error("Player could not reach %s from %s" % [destination, game._location()])
	return false

func _near_authority(arena: Arena, peer: int, point: Vector2, distance: float) -> bool:
	var actor: Arena.Fighter = arena.actors.get(peer)
	return actor != null and Vector2(actor.position.x, actor.position.z).distance_to(point) <= distance

func _inside_independent_map(game: Session) -> bool:
	assert(game.in_trial and game.current_map != game.landscape)
	assert(game.current_map.has_node("TrialCollision") and not game.landscape.has_node("TrialCollision"))
	var active_world := game.current_map.get_world_3d()
	assert(active_world != game.landscape.get_world_3d())
	assert(game.player.get_world_3d() == active_world and game.camera.get_world_3d() == active_world)
	assert(game.camera == game.viewport.get_camera_3d())
	assert(not (game.landscape.get_viewport().get_parent() as SubViewportContainer).visible)
	for foe in game.enemies:
		assert(foe.get_parent() == game.current_map)
	return true

func _returned(game: Session, point: Vector2, heading: float) -> bool:
	assert(not game.in_trial and not game.coop_trial and game.coop.run_id == 0)
	assert(game.current_map == game.landscape and game.player.get_parent() == game.landscape)
	assert(game.camera == game.viewport.get_camera_3d() and (game.viewport.get_parent() as SubViewportContainer).visible)
	assert(not is_instance_valid(game.oath_chest) and game.enemies.is_empty() and game.coop_teammates.is_empty())
	assert(game._location().distance_to(point) < 0.12, "%s returned to %s instead of %s" % [game.character_data.name, game._location(), point])
	assert(absf(angle_difference(game.yaw, heading)) <= 0.015, "Chest return lost the original facing")
	return true

func _room_visits_visible(host: Session, guest: Session, guest_id: int) -> bool:
	return (host.party.remotes.has(guest_id) and host.party.remotes[guest_id].visible
		and guest.party.remotes.has(1) and guest.party.remotes[1].visible)

func _clear_count(game: Session) -> int:
	return int(game.progress.realm_clears.get(REALM, 0))

func _rewards(game: Session, count: int) -> bool:
	assert(_clear_count(game) == count and game.progress.wish_book.opened(REALM) == count)
	assert(game.progress.wish_book.balance(REALM) == count)
	assert(game.progress.count("stone") == mini(count, 1))
	assert(game.progress.count(Data.first_clear_weapon(REALM)) == mini(count, 1))
	if count > 0:
		var saved := Progress.new(game.progress.path)
		assert(int(saved.realm_clears.get(REALM, 0)) == count and saved.wish_book.opened(REALM) == count)
	return true

func _combat_progress(game: Session) -> Vector3i:
	return Vector3i(game.progress.spirit_stones, game.progress.xp, game.progress.defeated)

func _foe_rewards(before: Vector3i, count: int) -> Vector3i:
	return before + Vector3i(FOE_STONES, FOE_XP, 1) * count

func _chest_rewards(game: Session, before: Vector3i, duplicate := 0) -> bool:
	var expected := before + Vector3i(REALM_STONES + duplicate, REALM_XP, 0)
	assert(_combat_progress(game) == expected, "Expected chest totals %s, received %s" % [expected, _combat_progress(game)])
	var saved := Progress.new(game.progress.path)
	assert(Vector3i(saved.spirit_stones, saved.xp, saved.defeated) == expected)
	return true

func _seed_for(id: String) -> int:
	for seed in 100:
		if Data.Wishes.roll(REALM, "", seed) == id:
			return seed
	assert(false, "Missing seeded realm drop " + id)
	return -1

func _reward_card(game: Session, item: String, total: int, duplicate := 0) -> bool:
	var card := game.journal.chest_reward
	assert(card.visible and card.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(_card_label(card, "ChestRewardTitle") == Data.ITEMS[item][0])
	var is_weapon := Data.Equipment.WEAPONS.has(item)
	assert(_card_label(card, "ChestRewardQuality") == (Data.Equipment.quality(item).name if is_weapon else "外观"))
	var marks := _card_label(card, "ChestRewardMarks")
	assert(Data.Wishes.TOKEN_NAMES[REALM] in marks and "+1" in marks and str(total) in marks)
	var result := _card_label(card, "ChestRewardResult")
	if duplicate > 0:
		assert("重复" in result and str(duplicate) in result and "灵石" in result)
	else:
		assert(("背包" if is_weapon else "衣橱") in result)
	return true

func _card_label(card: Control, identifier: String) -> String:
	var note := card.find_child(identifier, true, false) as Label
	assert(note != null)
	return note.text

func _loopback_port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(check: Callable, failure: String) -> bool:
	for frame in 240:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _remove_fixtures() -> void:
	for path: String in fixtures:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
