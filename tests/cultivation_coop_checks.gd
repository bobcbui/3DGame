extends SceneTree
## Run each role in its own Godot process with -- host|guest <rendezvous directory> <loopback port> <run ID>.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const REALM := "sand"
const WEAPON := "wish_kiln_pike"
const HOST_NAME := "砂门同行"
const GUEST_NAME := "临晷剑客"

var role := ""
var rendezvous := ""
var port := 0
var profile_path := ""
var save_path := ""
var prefs_path := ""
var game: Session
var last_strike_health_before := 0
var last_strike_health_after := 0

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 4 or arguments[0] not in ["host", "guest"] or not arguments[3].is_valid_identifier():
		push_error("Pass host|guest, an isolated rendezvous directory, a loopback port and a unique run identifier")
		quit(1)
		return
	role = arguments[0]
	rendezvous = arguments[1]
	port = arguments[2].to_int()
	profile_path = "user://cultivation_coop_check_%s_%s.json" % [arguments[3], role]
	save_path = profile_path.get_basename() + ".cultivation.json"
	prefs_path = profile_path.get_basename() + ".party.json"
	create_timer(90).timeout.connect(func():
		_remove_fixture()
		push_error("Cultivation co-op %s checks did not complete" % role)
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_write_fixture())
	_open_session()
	if role == "host":
		assert(await _check_host())
	else:
		assert(await _check_guest())
	_remove_fixture()
	print("MORPH_CULTIVATION_COOP_%s_OK" % role.to_upper())
	quit()

func _check_host() -> bool:
	game._ground_teleport(Data.city_gate_point("home"), 0.0)
	_press(KEY_P)
	_line("PartyPort", str(port))
	_click("PartyHostButton")
	assert(game.party.mode == "host")
	_mark("host_ready")
	assert(await _wait_mark("guest_first_attack"))
	assert(game.party.mode == "host" and not game.in_trial and game.enemies.is_empty())
	assert(game.coop.run_id == 0 and not game.progress.realm_clears.has(REALM))
	var first := _read("guest_first_attack")
	var reduced_health := int(first.hp)
	assert(reduced_health > 0 and reduced_health < int(first.before))
	_press(KEY_G)
	_click("RealmSelect_trial")
	_click("RealmMode_trial_normal")
	assert(game.in_trial and game.active_realm == "trial" and game.coop.run_id == 0)
	assert(game.coop_teammates.is_empty() and game.enemies.size() == 3)
	assert(await _leave_realm())
	assert(await _wait(func(): return game.coop.room_runs.has(REALM), "guest's run did not appear on the host"))
	assert(await _open_realm("sealed", "thunder"))
	var separate_run := game.coop.run_id
	var separate_enemies := game.enemies.duplicate()
	var return_point := game.outside_realm
	assert(separate_run != int(first.run) and not separate_enemies.is_empty())
	assert(game.coop_teammates.is_empty() and game.oath_id == "sealed")
	_press(KEY_G)
	_click("RealmSelect_" + REALM)
	var status := game.journal.find_child("RealmRoomRun_" + REALM, true, false) as Label
	var normal := game.journal.find_child("RealmMode_%s_normal" % REALM, true, false) as Button
	var sealed := game.journal.find_child("RealmMode_%s_sealed" % REALM, true, false) as Button
	assert(status != null and "常规 · 1 人 · 可加入" in status.text)
	assert(normal != null and normal.text == "加入常规" and not normal.disabled)
	assert(sealed != null and sealed.disabled)
	game._choose_realm(REALM, "sealed")
	assert(game.coop.run_id == separate_run and game.active_realm == "thunder" and game.enemies == separate_enemies)
	assert("相同的挑战规则" in game.journal.notice_label.text and game.coop._arenas.size() == 2)
	_mark("host_separate_run")
	assert(await _wait_mark("guest_saw_separate_run"))
	assert(await _open_realm("normal"))
	assert(await _wait(func(): return _arena_ready(3) and _teammate_ready(), "host could not join existing guest arena"))
	assert(game.coop.run_id == int(first.run) and _total_health() == reduced_health)
	assert(game.outside_realm.is_equal_approx(return_point) and not game.coop._arenas.has(separate_run))
	assert(game.coop_teammates.values()[0].name_tag.text == GUEST_NAME)
	assert(await _wait_mark("guest_saw_teammate"))
	assert(await _strike_once(KEY_J))
	var remaining := _total_health()
	assert(remaining < last_strike_health_before and remaining > 0)
	_mark("host_struck", {"hp": remaining})
	assert(await _wait_mark("guest_saw_strike"))
	assert(await _finish_fight())
	assert(game.enemies.is_empty() and is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has(REALM))
	_mark("host_saw_chest")
	assert(await _wait_mark("guest_saw_chest"))
	assert(await _open_reward())
	assert(_assert_reward(false))
	_mark("host_opened_chest")
	assert(await _wait_mark("guest_opened_chest"))
	assert(game.coop_teammates.is_empty() and game.party.mode == "host")
	assert(await _wait(_overworld_teammate_visible, "guest did not reappear after shared arena"))
	_mark("host_saw_guest_after_realm")
	assert(await _check_host_pine())
	assert(await _wait_mark("guest_done"))
	_press(KEY_P)
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline")
	return true

func _check_guest() -> bool:
	assert(await _wait_mark("host_ready"))
	_press(KEY_P)
	_line("PartyAddress", "127.0.0.1:%d" % port)
	_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.mode == "guest" and _overworld_teammate_visible(), "guest room handshake did not finish"))
	assert(await _open_realm("normal"))
	assert(await _wait(func(): return _arena_ready(3), "guest arena never subscribed"))
	assert(game.coop_teammates.is_empty() and not game.enemies.is_empty() and _total_health() > 0)
	var guardian := game.enemies.back() as Enemy
	await _walk_toward(Vector2(guardian.position.x, guardian.position.z + 3.8), 0.35)
	assert(await _wait(func():
		return guardian.rite_phase == 1 and guardian.rite_name == "日影贯针" and guardian.windup > 0.0 \
			and guardian._active_hazards.size() == 2 and guardian._hazard_marker.visible,
		"host's first-phase rite warning did not reach the guest"))
	assert(await _strike_once(KEY_1))
	var original_run: int = game.coop.run_id
	var reduced_health := _total_health()
	assert(reduced_health < last_strike_health_before and reduced_health > 0)
	await _walk_toward(Vector2(Data.TRIAL_ENTRY.x, Data.TRIAL_ENTRY.z), 0.45)
	_mark("guest_first_attack", {"run": original_run, "hp": reduced_health, "before": last_strike_health_before})
	assert(await _wait_mark("host_separate_run"))
	assert(game.coop.run_id == original_run and game.coop_teammates.is_empty())
	assert(_total_health() == reduced_health and game.oath_id.is_empty())
	assert(await _wait(func(): return game.coop.room_runs.get("thunder", {}).get("rule") == "sealed",
		"The visitor did not see the host's challenge rule"))
	var current_enemies := game.enemies.duplicate()
	var origin := game.outside_realm
	game._choose_realm("thunder", "")
	assert(game.coop.pending > 0 and game.coop.run_id == original_run)
	assert(await _wait(func(): return game.coop.pending == 0, "The room did not reject the mismatched entry"))
	assert(game.coop.run_id == original_run and game.outside_realm == origin and game.enemies == current_enemies)
	assert("封药" in game.journal.notice_label.text and _total_health() == reduced_health)
	_mark("guest_saw_separate_run")
	assert(await _wait(_teammate_ready, "guest could not see host in the same arena"))
	assert(game.coop_teammates.values()[0].name_tag.text == HOST_NAME)
	var last_slash := int(game.sounds._last_cue_ms.get("slash", -1))
	_mark("guest_saw_teammate")
	assert(await _wait_mark("host_struck"))
	var expected_hp := int(_read("host_struck").hp)
	assert(await _wait(func(): return _total_health() == expected_hp, "host health change did not mirror to guest"))
	assert(game.sounds._last_cue_ms.get("slash", -1) > last_slash, "host's accepted basic attack did not play on guest")
	_mark("guest_saw_strike")
	assert(await _wait_mark("host_saw_chest"))
	assert(await _wait(_chest_ready, "guest chest stayed unavailable after shared boss death"))
	assert(not game.progress.realm_clears.has(REALM) and game.progress.chapter_book.step_index("echo_03") == 3)
	_mark("guest_saw_chest")
	assert(await _wait_mark("host_opened_chest"))
	assert(await _wait_for_reward(REALM))
	assert(_assert_reward(true))
	_mark("guest_opened_chest")
	assert(game.coop_teammates.is_empty() and game.party.mode == "guest")
	assert(await _wait(_overworld_teammate_visible, "host did not reappear after shared arena"))
	assert(await _wait_mark("host_saw_guest_after_realm"))
	assert(await _check_guest_pine())
	_press(KEY_P)
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline" and game.party.remotes.is_empty())
	_mark("guest_done")
	return true

func _check_host_pine() -> bool:
	assert(await _wait_mark("guest_rescued"))
	assert(not game.in_trial and game.progress.pine_results == 0)
	assert(await _open_realm("normal", Data.PINE_CAMP))
	assert(await _wait(func(): return _arena_ready(1) and _teammate_ready(), "host did not join shared pine camp"))
	assert(game.pine_route == "rescue" and game.enemies[0].guardian)
	assert(game.coop.run_id == int(_read("guest_rescued").run))
	assert(await _finish_fight())
	assert(game.progress.pine_results == 0 and not game.progress.realm_clears.has(Data.PINE_CAMP))
	_mark("host_saw_pine_chest")
	assert(await _wait_mark("guest_opened_pine"))
	assert(await _wait_for_reward(Data.PINE_CAMP))
	assert(_pine_reward_saved())
	_mark("host_opened_pine")
	return true

func _check_guest_pine() -> bool:
	assert(await _open_realm("normal", Data.PINE_CAMP))
	assert(await _wait(func(): return _arena_ready(0), "guest pine camp did not start"))
	assert(game.pine_route.is_empty())
	var captive := Data.TRIAL + Data.PINE_CAPTIVE
	var cage_approach := Vector2(captive.x, captive.z + 1.62)
	await _walk_toward(cage_approach, 0.18)
	await create_timer(0.18).timeout
	_press(KEY_F)
	assert(await _wait(func(): return game.pine_route == "rescue" and game.enemies.size() == 1, "F did not rescue the pine captive"))
	assert(game.progress.pine_results == 0)
	await _walk_toward(Vector2(Data.TRIAL_ENTRY.x, Data.TRIAL_ENTRY.z), 0.9)
	_mark("guest_rescued", {"run": game.coop.run_id})
	assert(await _wait_mark("host_saw_pine_chest"))
	assert(await _wait(_chest_ready, "guest cannot see shared pine chest"))
	assert(game.progress.pine_results == 0 and not game.progress.realm_clears.has(Data.PINE_CAMP))
	assert(await _open_reward(Data.PINE_CAMP))
	assert(_pine_reward_saved())
	_mark("guest_opened_pine")
	assert(await _wait_mark("host_opened_pine"))
	return true

func _pine_reward_saved() -> bool:
	assert(game.progress.pine_results == Data.PINE_RESCUED and is_instance_valid(game.landscape.pine_master))
	var saved := Progress.new(save_path)
	assert(saved.pine_results == Data.PINE_RESCUED and saved.realm_clears[Data.PINE_CAMP] == 1)
	assert(saved.wish_book.balance(Data.PINE_CAMP) == 1 and saved.wish_book.opened(Data.PINE_CAMP) == 1)
	return true

func _write_fixture() -> bool:
	var chapter := {"tracked": "echo_03", "records": {"echo_03": {"step": 3, "count": 0}}} if role == "guest" else {}
	return Profile.write_record({"format": Progress.FORMAT, "version": 15, "items": {WEAPON: 1, "pill": 8},
		"xp": 840, "spirit_stones": 73 if role == "host" else 44, "weapon_slots": [WEAPON, "", ""],
		"active_weapon_slot": 0, "chapter_book": chapter}, save_path) == OK

func _open_session() -> void:
	game = Session.new()
	game.name = "CoopTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": HOST_NAME if role == "host" else GUEST_NAME})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.held_weapon() == WEAPON)

func _open_realm(mode: String, realm := REALM) -> bool:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges", "%s could not open %s from page %s (%s)" %
		[role, realm, game.journal.active_page, game.journal.page_title.text])
	_click("RealmSelect_" + realm)
	_click("RealmRule_" + mode)
	_click("RealmMode_%s_%s" % [realm, mode])
	return await _wait(func(): return game.in_trial and game.active_realm == realm, "realm entry did not finish")

func _arena_ready(count: int) -> bool:
	return game.coop.run_id > 0 and game.enemies.size() == count and not game.coop.frame.is_empty()

func _teammate_ready() -> bool:
	return game.coop_teammates.size() == 1 and game.coop_teammates.values()[0].visible

func _overworld_teammate_visible() -> bool:
	return game.party.remotes.size() == 1 and game.party.remotes.values()[0].visible

func _leave_realm() -> bool:
	game._leave_trial()
	return await _wait(func(): return not game.in_trial and game.coop.run_id == 0, "realm did not close")

func _strike_once(key: Key) -> bool:
	assert(await _approach_enemy(4.15))
	await create_timer(0.14).timeout
	last_strike_health_before = _total_health()
	_press(key)
	var changed := await _wait(func(): return _total_health() < last_strike_health_before,
		"normal attack failed to change shared health")
	last_strike_health_after = _total_health()
	return changed

func _finish_fight() -> bool:
	var deadline := Time.get_ticks_msec() + 25000
	while not _chest_ready() and Time.get_ticks_msec() < deadline:
		if game.enemies.is_empty():
			await process_frame
			continue
		assert(await _approach_enemy(4.0))
		if game.health < game.progress.max_health() * 0.66:
			_press(KEY_5)
		_press(KEY_E)
		_press(KEY_J)
		_press(KEY_1)
		await create_timer(0.47).timeout
	assert(_chest_ready(), "legitimate basic attacks and spells did not finish shared arena")
	return true

func _approach_enemy(reach: float) -> bool:
	var deadline := Time.get_ticks_msec() + 5000
	while not game.enemies.is_empty() and game._closest_enemy(reach) == null and Time.get_ticks_msec() < deadline:
		var target := game._closest_enemy(30.0)
		assert(is_instance_valid(target))
		_step_toward(Vector2(target.position.x, target.position.z))
		await physics_frame
	return game.enemies.is_empty() or game._closest_enemy(reach) != null

func _walk_toward(target: Vector2, stop_at: float) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while game._location().distance_to(target) > stop_at and Time.get_ticks_msec() < deadline:
		_step_toward(target)
		await physics_frame
	assert(game._location().distance_to(target) <= stop_at,
		"%s could not reach %s from %s in %s" % [role, target, game._location(), game.active_realm])

func _step_toward(target: Vector2) -> void:
	# Scripted walking samples stay inside the same arena and use normal pose replication.
	var next := game._location().move_toward(target, 0.087)
	game.player.position.x = next.x
	game.player.position.z = next.y

func _total_health() -> int:
	var health := 0
	for enemy: Enemy in game.enemies:
		health += enemy.health
	return health

func _chest_ready() -> bool:
	return game.enemies.is_empty() and is_instance_valid(game.oath_chest)

func _open_reward(realm := REALM) -> bool:
	assert(is_instance_valid(game.oath_chest))
	var point := game.oath_chest.position
	await _walk_toward(Vector2(point.x, point.z), 0.55)
	assert(await _wait(game._can_claim_oath, "could not interact with shared chest on this profile"))
	_press(KEY_F)
	return await _wait_for_reward(realm)

func _wait_for_reward(realm: String) -> bool:
	assert(await _wait(func(): return game.progress.realm_clears.get(realm, 0) == 1 and not game.in_trial,
		"shared chest did not settle and return this participant"))
	assert(game.coop.run_id == 0 and game.oath_chest == null)
	return game._location().distance_to(game.outside_realm) < 0.15

func _assert_reward(advances_chapter: bool) -> bool:
	assert(game.progress.wish_book.opened(REALM) == 1 and game.progress.wish_book.balance(REALM) == 1)
	assert(game.progress.realm_clears[REALM] == 1 and game.progress.oath_wins(REALM, "sealed") == 0)
	assert(game.progress.count("stone") == 1 and game.progress.count(Data.first_clear_weapon(REALM)) == 1)
	assert(game.progress.chapter_book.step_index("echo_03") == (4 if advances_chapter else 0))
	var saved := Progress.new(save_path)
	assert(saved.realm_clears[REALM] == 1 and saved.wish_book.opened(REALM) == 1)
	assert(saved.chapter_book.step_index("echo_03") == (4 if advances_chapter else 0))
	assert(saved.spirit_stones >= (73 if role == "host" else 44))
	return true

func _wait(check: Callable, message: String, seconds := 12.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), "%s: %s" % [role, message])
	return true

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "timed out waiting for " + name, 33.0)

func _read(name: String) -> Dictionary:
	return Profile.read_record(rendezvous.path_join(name + ".json"))

func _mark(name: String, data := {}) -> void:
	assert(Profile.write_record(data, rendezvous.path_join(name + ".json")) == OK)

func _remove_fixture() -> void:
	for path: String in [save_path, prefs_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _line(name: String, text: String) -> void:
	var field := game.journal.page_content.find_child(name, true, false) as LineEdit
	assert(field != null and field.is_visible_in_tree())
	field.text = text
	field.text_changed.emit(text)

func _click(name: String) -> void:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and button.is_visible_in_tree() and not button.disabled, "Cannot click " + name)
	button.pressed.emit()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
