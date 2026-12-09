extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const HubScene := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Journey := Data.Journey
const STATE_KEYS := ["health", "qi", "basic_cooldown", "medicine_cooldown", "recovery_left"]

var token := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var path := "user://cultivation_journey_check_%s.json" % token
var legacy_path := "user://cultivation_journey_legacy_check_%s.json" % token
var checkpoint_path := path.get_basename() + ".cultivation.json"
var legacy_checkpoint_path := legacy_path.get_basename() + ".cultivation.json"
var hub: Control
var game: Session

func _initialize() -> void:
	create_timer(70.0).timeout.connect(func():
		_remove_files()
		push_error("Cultivation journey checkpoint checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _check_fresh_and_legacy())
	assert(_check_schema_normalization())
	assert(await _open_lobby())
	assert(await _check_save_and_reload())
	assert(await _check_private_modes())
	assert(await _check_ferry())
	assert(await _check_guest())
	assert(_check_solo_recovery())
	assert(await _check_arena_recovery())
	hub.queue_free()
	await hub.tree_exited
	_remove_files()
	print("MORPH_CULTIVATION_JOURNEY_CHECKPOINT_OK")
	quit()

func _check_fresh_and_legacy() -> bool:
	var fresh := _new_session("", "FreshJourney")
	assert(fresh.progress.path.is_empty() and fresh.settings.settings_path.is_empty())
	assert(fresh.progress.journey_checkpoint.is_empty())
	var spawn := fresh._location()
	assert(fresh.health == fresh.progress.max_health() and fresh.qi == 100)
	assert(fresh.cooldowns.is_empty() and fresh.recovery_left == 0.0 and not fresh.in_trial)
	fresh.queue_free()
	await fresh.tree_exited
	var record := {
		"format": Progress.FORMAT, "version": 18, "stage": Data.Quest.REPORT, "xp": 86, "spirit_stones": 123,
		"items": {"deep_moon": 1, "pill": 3}, "weapon_slots": ["", "deep_moon", ""], "active_weapon_slot": 1,
		"slots": ["dash", "barrier", "", "spark", "restore", "tide_echo", ""],
		"weapon_runes": {"deep_moon": "returning"}, "practice_best_ms": 1375,
	}
	assert(Profile.write_record(record, legacy_checkpoint_path) == OK)
	var legacy := _new_session(legacy_path, "LegacyJourney")
	assert(legacy.progress.journey_checkpoint.is_empty(), "A v18 profile invented a checkpoint")
	assert(legacy._location().is_equal_approx(spawn) and legacy.health == legacy.progress.max_health())
	assert(legacy.qi == 100 and legacy.recovery_left == 0.0)
	assert(legacy.cooldowns.is_empty() and legacy.basic_cooldown == 0.0 and legacy.medicine_cooldown == 0.0)
	assert(legacy.progress.stage == Data.Quest.REPORT and legacy.progress.xp == 86 and legacy.progress.spirit_stones == 123)
	assert(legacy.progress.guide_complete() and not legacy.progress.skill_task_complete())
	assert(legacy.progress.held_weapon() == "deep_moon" and legacy.progress.weapon_rune("deep_moon") == "returning")
	assert(legacy.progress.count("pill") == 3 and legacy.progress.practice_best_ms == 1375)
	assert(legacy._save_journey() == OK)
	var rewritten := Profile.read_record(legacy_checkpoint_path)
	assert(int(rewritten.version) == Progress.SAVE_VERSION and rewritten.journey_checkpoint.point is Array)
	legacy.queue_free()
	await legacy.tree_exited
	var submerged := Vector2(-12.5, Journey.river_center(-12.5))
	rewritten.journey_checkpoint.point = [submerged.x, submerged.y]
	assert(Profile.write_record(rewritten, legacy_checkpoint_path) == OK)
	var protected := _new_session(legacy_path, "UnsafeJourney")
	var restored := protected._location()
	assert(restored.distance_to(submerged) > 1.0)
	assert(protected.landscape.road_height_at(restored.x, restored.y) >= Journey.WATER_Y)
	assert(not protected.in_trial and protected.ferry_side == 0 and protected.progress.xp == 86)
	protected.queue_free()
	await protected.tree_exited
	var former_meadow := Vector2(50.0, Journey.river_center(50.0) + 0.20)
	rewritten.journey_checkpoint.point = [former_meadow.x, former_meadow.y]
	assert(Profile.write_record(rewritten, legacy_checkpoint_path) == OK)
	var relocated := _new_session(legacy_path, "FormerMeadow")
	assert(relocated._location().distance_to(Journey.dry_bank(former_meadow)) < 1.4)
	assert(relocated.progress.xp == 86 and relocated._is_journey_ground(relocated._location()))
	relocated.queue_free()
	await relocated.tree_exited
	return true

func _check_schema_normalization() -> bool:
	var progress := Progress.new()
	var point := Data.city_gate_point("snow")
	assert(progress.set_journey_checkpoint({"point": point, "facing": TAU + 0.5, "health": 400.0,
		"qi": -7, "stamina": 0, "sprint_exhausted": true, "cooldowns": {"dash": 400, "made_up": 4, "spark": -1},
		"basic_cooldown": -1, "medicine_cooldown": 999, "recovery_left": 9}))
	var checkpoint := progress.journey_checkpoint
	assert(checkpoint.point == point and is_equal_approx(checkpoint.facing, 0.5))
	assert(checkpoint.health == progress.max_health() and checkpoint.qi == 0)
	assert(not checkpoint.has("stamina") and not checkpoint.has("sprint_exhausted"))
	assert(checkpoint.cooldowns == {"dash": float(Data.SKILLS.dash.cooldown)})
	assert(checkpoint.basic_cooldown == 0.0 and checkpoint.medicine_cooldown == Data.Equipment.MEDICINE_COOLDOWN)
	assert(checkpoint.recovery_left == 6.0)
	assert(not progress.set_journey_checkpoint({"point": Vector2(10000, 0), "health": 1}))
	assert(progress.journey_checkpoint == checkpoint)
	return true

func _open_lobby() -> bool:
	assert(Profile.write(Profile.validate({"name": "归途访客"}), path) == OK)
	hub = HubScene.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	assert(hub.screen.name == "Lobby")
	await _play()
	assert(game.profile_path == path and game.progress.path == checkpoint_path)
	return true

func _check_save_and_reload() -> bool:
	var first := Data.city_gate_point("snow")
	_set_state(first, 0.63, 71.5, 4.8)
	var initial := _expect_capture(first, 0.63)
	assert(game._save_journey() == OK)
	_assert_fields(_read_checkpoint(), initial)
	var second := Data.city_gate_point("forge")
	_set_state(second, -0.32, 59.25, 1.1)
	var changed := _expect_capture(second, -0.32)
	game._advance_journey_save(7.99)
	_assert_fields(_read_checkpoint(), initial)
	game._advance_journey_save(0.02)
	_assert_fields(_read_checkpoint(), changed)
	var latest := Data.city_gate_point("way_south")
	_set_state(latest, 1.32, 66.5, 5.2)
	var before_lobby := _expect_capture(latest, 1.32)
	_to_lobby()
	_assert_fields(_read_checkpoint(), before_lobby)
	await _play()
	await process_frame
	_assert_restored(before_lobby)
	assert(game.player.position.y > game.landscape.road_height_at(latest.x, latest.y) - 0.05)
	var airborne := Data.city_gate_point("home")
	var floor_level := game.landscape.road_height_at(airborne.x, airborne.y)
	game._teleport(Vector3(airborne.x, floor_level + 4.0, airborne.y), -0.8)
	_set_vitals(46.0, 2.0)
	var safe := _expect_capture(latest, -0.8)
	assert(safe.health == 46.0)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert_fields(_read_checkpoint(), safe)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	return true

func _check_private_modes() -> bool:
	var origin := Data.city_gate_point("steppe")
	_set_state(origin, -1.1, 61.5, 2.4)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	_set_vitals(53.0, 1.8)
	var timed := _expect_capture(origin, -1.1)
	assert(timed.health == 53.0 and timed.recovery_left == 1.8)
	_to_lobby()
	await _play()
	await process_frame
	_assert_restored(timed)

	_set_state(origin, -0.66, 74.0, 4.0)
	_press(KEY_G)
	_click(game.journal, "RealmSelect_sand")
	_click(game.journal, "RealmMode_sand_normal")
	assert(game.active_realm == "sand" and game.practice == null)
	_set_vitals(57.0, 3.1)
	var trial := _expect_capture(origin, -0.66)
	assert(trial.health == 57.0 and trial.recovery_left == 3.1)
	_to_lobby()
	await _play()
	await process_frame
	_assert_restored(trial)

	_set_state(origin, 0.96, 67.0, 4.3)
	var outside := _expect_capture(origin, 0.96)
	game.journal.travel_requested.emit("practice")
	_press(KEY_U)
	_click(game.journal, "PracticeModeSandbox")
	_close_page()
	assert(game.practice != null and not game.fire_drill)
	_set_vitals(155.0, 0.0)
	game.qi = 100.0
	game.cooldowns = {"storm_canon": 17.0}
	_assert_fields(game._capture_journey(), outside)
	_to_lobby()
	await _play()
	await process_frame
	_assert_restored(outside)

	var pine := Data.Cities.practice_point("pine_town")
	_set_state(pine, -0.47, 78.0, 3.6)
	outside = _expect_capture(pine, -0.47)
	_press(KEY_F)
	assert(game.active_realm == "practice" and game.practice != null)
	_press(KEY_U)
	_click(game.journal, "PracticeModeFire")
	_close_page()
	assert(game.active_realm == Data.PINE_PRACTICE and game.fire_drill)
	_set_vitals(128.0, 0.0)
	game.cooldowns = {"gust": 0.7}
	_assert_fields(game._capture_journey(), outside)
	assert(game._save_journey() == OK)
	_assert_fields(_read_checkpoint(), outside)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game._location().is_equal_approx(pine) and game.practice == null)
	_assert_fields(_runtime_state(), outside, false)
	return true

func _check_ferry() -> bool:
	var bank: Vector2 = Journey.landing(1)
	game._ground_teleport(bank, 0.25)
	assert(await _stand_on_bank(1))
	_set_vitals(55.0, 2.5)
	_press(KEY_F)
	assert(game.ferry_side == 0 and "脱离战斗" in game.journal.notice_label.text)
	_set_vitals(55.0, 0.0)
	_press(KEY_F)
	assert(game.ferry_side == 1)
	game._ride_ferry(Journey.FERRY_SECONDS * 0.49)
	assert(game.ferry_side == 1 and game._location().distance_to(bank) > 1.0)
	var ride: Dictionary = game._capture_journey()
	assert((ride.point as Vector2).is_equal_approx(bank))
	assert(ride.health == 55.0 and ride.recovery_left == 0.0)
	_to_lobby()
	await _play()
	await process_frame
	_assert_restored(ride)
	assert(game.ferry_side == 0 and game._location().is_equal_approx(bank))

	assert(await _stand_on_bank(1))
	_press(KEY_F)
	assert(game.ferry_side == 1)
	game._ride_ferry(Journey.FERRY_SECONDS + 0.02)
	var destination: Vector2 = Journey.landing(-1)
	assert(game.ferry_side == 0 and game._location().is_equal_approx(destination))
	var arrived: Dictionary = game._capture_journey()
	assert((arrived.point as Vector2).is_equal_approx(destination))
	_to_lobby()
	await _play()
	_assert_restored(arrived)
	return true

func _stand_on_bank(side: int) -> bool:
	game.set_physics_process(true)
	await physics_frame
	await physics_frame
	var ready := await _wait(game.player.is_on_floor, 4.0)
	game.set_physics_process(false)
	return ready and Journey.ferry_side(game._location()) == side

func _check_guest() -> bool:
	var before_join := Data.city_gate_point("snow")
	_set_state(before_join, -1.58, 62.0, 4.25)
	var host := _new_session("", "JourneyLoopbackHost")
	host.set_process_input(false)
	host._ground_teleport(Data.city_gate_point("way_south"), 0.4)
	var port := _host_room(host)
	assert(port > 0)
	assert(game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest" and game._location().distance_to(host._location()) < 3.0, 8.0))
	assert(game._location().distance_to(before_join) > 12.0)
	_set_vitals(48.0, 2.75)
	var guest := _expect_capture(before_join, -1.58)
	assert(guest.health == 48.0 and guest.recovery_left == 2.75)
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.party.mode == "guest")
	_assert_fields(game._capture_journey(), guest)
	_to_lobby()
	host.party.leave_game()
	host.queue_free()
	await host.tree_exited
	await _play()
	_assert_restored(guest)
	assert(game.party.mode == "offline")
	return true

func _check_solo_recovery() -> bool:
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	game._teleport(Data.TRIAL + Vector3.UP * 0.23, 0.0)
	game.ward_health = 0.0
	game.ward_left = 0.0
	game.health = 82.0
	game.recovery_left = 0.0
	var source: Enemy = game.enemies[0]
	source.struck.emit(Data.TRIAL, 0.6, 20)
	assert(game.health == 62.0 and is_equal_approx(game.recovery_left, 6.0))
	game._tick_recovery(5.98)
	assert(game.health == 62.0 and is_equal_approx(game.recovery_left, 0.02))
	game._tick_recovery(0.02)
	assert(is_equal_approx(game.health, 62.0) and is_zero_approx(game.recovery_left))
	game._tick_recovery(1.0)
	assert(is_equal_approx(game.health, 66.5))
	source.struck.emit(Data.TRIAL, 0.6, 5)
	game._tick_recovery(6.5)
	assert(is_equal_approx(game.health, 63.75) and is_zero_approx(game.recovery_left))
	game._tick_recovery(60.0)
	assert(is_equal_approx(game.health, float(game.progress.max_health())))
	game.health = 55.0
	game.recovery_left = 0.2
	game._physics_process(0.7)
	assert(is_equal_approx(game.health, 57.25) and is_zero_approx(game.recovery_left))
	source.position = Data.TRIAL + Vector3.BACK * 0.8
	game.basic_cooldown = 0.0
	_press(KEY_J)
	assert(source.health < 90 and is_equal_approx(game.recovery_left, 6.0))
	game._tick_recovery(0.5)
	game.qi = 100.0
	game.cooldowns.clear()
	_press(KEY_3)
	assert(is_equal_approx(game.recovery_left, 6.0))
	game._leave_trial()
	return true

func _check_arena_recovery() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "", 371)
	root.add_child(arena)
	assert(arena.join(1, {"weapon": "", "max_health": 100, "health": 82, "recovery_left": 1.45}))
	assert(arena.join(2, {"weapon": "", "max_health": 100, "health": 77}))
	var one := arena.actors[1]
	var two := arena.actors[2]
	assert(is_equal_approx(one.recovery_left, 1.45))
	var foe := arena._guardian
	arena._damage(one, 20, foe)
	assert(one.health == 62.0 and is_equal_approx(one.recovery_left, 6.0) and two.health == 77.0)
	one.tick_resources(5.98)
	assert(one.health == 62.0 and is_equal_approx(one.recovery_left, 0.02))
	one.tick_resources(0.02)
	assert(is_equal_approx(one.health, 62.0) and is_zero_approx(one.recovery_left))
	one.tick_resources(1.0)
	assert(is_equal_approx(one.health, 66.5))
	arena._damage(one, 5, foe)
	one.tick_resources(6.5)
	var frame := arena.snapshot()
	var rows: Array = frame.participants.filter(func(row: Dictionary): return row.id == 1)
	assert(rows.size() == 1 and is_equal_approx(rows[0].health, 63.75) and is_zero_approx(rows[0].recovery_left))
	one.tick_resources(60.0)
	assert(one.health == one.health_cap and two.health == 77.0)
	arena.queue_free()
	await arena.tree_exited
	return true

func _new_session(profile: String, label: String) -> Session:
	var session := Session.new()
	session.name = label
	session.profile_path = profile
	session.character_data = Profile.validate({"name": label})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	session.set_physics_process(false)
	return session

func _play() -> void:
	assert(hub.screen.name == "Lobby")
	hub._launch(preload("res://games/cultivation/game.tres"))
	await hub.game_entered
	game = hub.screen as Session
	assert(is_instance_valid(game) and game.profile_path == path)
	game.map_loading_enabled = false
	game.set_physics_process(false)

func _to_lobby() -> void:
	_close_page()
	_press(KEY_ESCAPE)
	assert(game.journal.active_page == "settings")
	_click(game.journal, "CultivationExitButton")
	assert(hub.screen.name == "Lobby")

func _host_room(host: Session) -> int:
	var socket := PacketPeerUDP.new()
	if socket.bind(0, "127.0.0.1") != OK:
		return 0
	var port := socket.get_local_port()
	socket.close()
	return port if host.party.host_game(port) == OK else 0

func _expect_capture(point: Vector2, facing: float) -> Dictionary:
	var captured: Dictionary = game._capture_journey()
	assert((captured.point as Vector2).is_equal_approx(point), "Checkpoint location %s rather than %s" % [captured.point, point])
	assert(absf(angle_difference(captured.facing, facing)) <= 0.02,
		"Checkpoint facing %s rather than %s" % [captured.facing, facing])
	return captured

func _assert_restored(expected: Dictionary) -> void:
	assert(not game.in_trial and game.practice == null and game.ferry_side == 0)
	var actual := _runtime_state()
	_assert_fields(actual, expected)

func _runtime_state() -> Dictionary:
	return {"point": game._location(), "facing": game.yaw, "health": game.health, "qi": game.qi,
		"recovery_left": game.recovery_left,
		"cooldowns": game.cooldowns, "basic_cooldown": game.basic_cooldown, "medicine_cooldown": game.medicine_cooldown}

func _assert_fields(actual: Dictionary, expected: Dictionary, check_pose := true) -> void:
	if check_pose:
		assert((actual.point as Vector2).distance_to(expected.point) < 0.025)
		assert(absf(angle_difference(actual.facing, expected.facing)) <= 0.02)
	for key: String in STATE_KEYS:
		assert(is_equal_approx(float(actual[key]), float(expected[key])), "%s changed (%s vs %s)" % [key, actual[key], expected[key]])
	assert(actual.cooldowns.size() == expected.cooldowns.size())
	for art: String in expected.cooldowns:
		assert(actual.cooldowns.has(art) and is_equal_approx(float(actual.cooldowns[art]), float(expected.cooldowns[art])))

func _read_checkpoint() -> Dictionary:
	var raw := Profile.read_record(checkpoint_path)
	assert(int(raw.version) == Progress.SAVE_VERSION and raw.journey_checkpoint.point is Array)
	return Progress.new(checkpoint_path).journey_checkpoint

func _set_state(point: Vector2, facing: float, hp: float, recovery: float) -> void:
	game._ground_teleport(point, facing)
	_set_vitals(hp, recovery)

func _set_vitals(hp: float, recovery: float) -> void:
	game.health = hp
	game.qi = 39.5
	game.cooldowns = {"dash": 1.9, "spark": 0.8}
	game.basic_cooldown = 0.22
	game.medicine_cooldown = 4.0
	game.recovery_left = recovery

func _wait(check: Callable, seconds: float) -> bool:
	var ending := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < ending:
		await process_frame
	return check.call()

func _click(parent: Control, id: String) -> void:
	var button := parent.find_child(id, true, false) as Button
	assert(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Missing " + id)
	button.pressed.emit()

func _close_page() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var input := InputEventKey.new()
		input.physical_keycode = key
		input.keycode = key
		input.pressed = down
		root.push_input(input)

func _remove_files() -> void:
	for profile: String in [path, legacy_path]:
		for extension: String in ["", ".cultivation.json", ".cultivation.settings.cfg", ".party.json"]:
			var artifact := profile if extension.is_empty() else profile.get_basename() + extension
			if FileAccess.file_exists(artifact):
				DirAccess.remove_absolute(artifact)
