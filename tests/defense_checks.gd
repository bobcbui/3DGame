extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/defense/defense_session.gd")
const Rules := preload("res://games/defense/defense_rules.gd")

var profile_path := "user://defense_test_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(260.0).timeout.connect(func():
		push_error("Defense checks timed out")
		_clean()
		quit(1))
	call_deferred("_play")

func _play() -> void:
	var saved := Profile.seeded_character("starlamp_test", {"name": "星灯守卫", "chin": 67.0})
	assert(Profile.write(saved, profile_path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = profile_path
	root.add_child(hub)
	var launch := hub.screen.find_child("PlayDefense", true, false) as Button
	assert(is_instance_valid(launch) and launch.find_children("*", "Label", true, false).any(
		func(child: Node) -> bool: return child is Label and child.text == "保卫萝莉"))
	launch.pressed.emit()
	var meter := hub.find_child("LoadingProgress", true, false) as ProgressBar
	assert(hub.screen.name == "Lobby" and is_instance_valid(meter))
	var progress: Array[float] = []
	meter.value_changed.connect(func(amount: float): progress.append(amount))
	await hub.game_entered
	var game := hub.screen as Session
	assert(game.character.settings == saved and game.player.is_on_floor())
	assert(progress.size() >= 5 and progress.back() == 100.0 and not game.is_loading())
	assert(game.board.relay_distances[0] < game.board.relay_distances[1] and game.board.relay_distances[1] < game.board.relay_distances[2])
	assert(game.board.pads.size() == 16 and game.defense_hud.shop_button.disabled)
	assert(game.first_person and game.pointer_locked and game.aim_reticle.visible)
	assert(is_equal_approx(game.camera.global_position.y - game.player.global_position.y, game.character.eye_y * 2.35 * 0.55 * Profile.height_factor(saved)))
	assert(not game.camera.get_cull_mask_value(Session.LOCAL_AVATAR_LAYER))
	var before_yaw := game.yaw
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(42, 17)
	root.push_input(move, true)
	assert(game.yaw < before_yaw, "Mouse look should work at eye level")
	var aim := game.board.at(Session.Board.PADS[6], 0.173) - game.camera.global_position
	game.yaw = atan2(-aim.x, -aim.z)
	game.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
	game._update_camera(1.0)
	_click(root.get_visible_rect().get_center())
	assert(game.selected == 6, "The center of the first-person view should select a build pad")
	_hold_key(KEY_ALT, true)
	assert(not game.pointer_locked and not game.aim_reticle.visible)
	_hold_key(KEY_ALT, false)
	assert(game.pointer_locked)
	var camera_pose := game.camera.global_transform
	_key(KEY_M)
	await _frames(3)
	assert(game.tactical_open and game.defense_hud.map_modal.visible and not game.pointer_locked)
	assert(game.camera.global_transform.is_equal_approx(camera_pose), "The map should leave the camera at eye level")
	var map := game.defense_hud.tactical_map
	for i in map._pads.size():
		var hit := map._pads[i].get_global_rect()
		assert(map.get_global_rect().encloses(hit))
		for j in range(i):
			assert(not hit.intersects(map._pads[j].get_global_rect()), "重叠的建造位 %d 和 %d" % [i + 1, j + 1])
	for pad_index in map._pads.size():
		_click(map._pads[pad_index].get_global_rect().get_center())
		assert(game.selected == pad_index and not game.tactical_open and game.pointer_locked)
		assert(game.defense_hud.pad_number.text == "%02d" % (pad_index + 1))
		assert(Vector2(game.board._selection.position.x, game.board._selection.position.z) == Session.Board.PADS[pad_index])
		_key(KEY_M)
		await process_frame
	assert(not game.defense_hud.readouts.is_visible_in_tree())
	_click(map._pads[4].get_global_rect().get_center())
	assert(game.selected == 4 and not game.tactical_open and game.pointer_locked)
	print("MORPH_DEFENSE_ENTRY_OK")

	game._random.seed = 61
	var opening_gold := game.gold
	_key(KEY_E)
	assert(game.traps.has(4) and game.traps[4].kind != "frost" and game.gold == opening_gold - Rules.DRAW_PRICE)
	assert(game.energy >= 3)
	_key(KEY_U)
	assert(game.traps[4].tier == 2 and game.gold == opening_gold - Rules.DRAW_PRICE - 80)
	game.defense_hud.sell_button.pressed.emit()
	assert(not game.traps.has(4) and game.gold > 190)
	for slot in [0, 1]:
		game._select(slot)
		game.defense_hud.draw_button.pressed.emit()
	assert(game.traps.has(0) and game.traps.has(1))
	var left_before := game.relay_health.duplicate()
	_key(KEY_SPACE)
	await _frames(47)
	assert(game.phase == Session.Phase.FIGHTING and game._spawned > 0)
	var first = game.enemies[0]
	var before: int = first.health
	game.player.position = first.model.position + Vector3(1.9, 0.08, 0)
	_key(KEY_F)
	assert(first.health < before and game.pulse_left > 1.0)
	_key(KEY_ESCAPE)
	var spawn_count := game._spawned
	await _frames(55)
	assert(game.phase == Session.Phase.PAUSED and game._spawned == spawn_count and not game.pointer_locked)
	_key(KEY_ESCAPE)
	assert(game.pointer_locked)
	await _wave_end(game)
	assert(game.wave == 2 and game.cleared == 1 and game.defeated_enemies > 0 and game.relay_health == left_before)
	assert(game.gold > Rules.DRAW_PRICE and not game.defense_hud.shop_button.disabled)
	print("MORPH_DEFENSE_BUILD_OK")

	game._select(4)
	_key(KEY_Z)
	assert(game.defense_hud.shop_panel.visible and game._stock.size() == 3 and not game.pointer_locked)
	var before_refresh := game.gold
	game.defense_hud.refresh_button.pressed.emit()
	assert(game.gold == before_refresh and game._total_refresh == 1)
	var kind := game._stock[0]
	game.defense_hud.offers[0].pressed.emit()
	assert(game.traps[4].kind == kind and game._stock[0].is_empty())
	_key(KEY_Z)
	assert(game.pointer_locked)
	game.energy = Rules.ENERGY_LIMIT
	game._select(3)
	var price := game.gold
	_key(KEY_E)
	assert(game.traps[3].tier == 2 and game.gold == price - Rules.DRAW_PRICE and game.energy == 0)
	print("MORPH_DEFENSE_SHOP_OK")

	var boss_seen := false
	for wave_id in range(2, 6):
		assert(game.wave == wave_id and game.phase == Session.Phase.PREPARING)
		_fortify(game)
		_key(KEY_SPACE)
		for frame in 2120:
			await physics_frame
			for enemy in game.enemies:
				boss_seen = boss_seen or enemy.kind == "boss"
			if game.phase != Session.Phase.FIGHTING:
				break
	assert(boss_seen and game.phase == Session.Phase.VICTORY and game.cleared == Rules.WAVES.size(),
		"Defense failed at wave %d with %d durability" % [game.wave, game._total_health()])
	assert(game.defense_hud.modal.visible and game.defense_hud.modal_title.text == "星灯堡守住了")
	print("MORPH_DEFENSE_VICTORY_OK")
	assert(Profile.Collection.owned(profile_path, {}).has_all(["berry_beanie", "violet_pack"]))

	_key(KEY_R)
	assert(game.phase == Session.Phase.PREPARING and game.traps.is_empty() and game.defeated_enemies == 0 and game.gold == Rules.START_GOLD)
	for wave_id in range(1, 6):
		if game.phase == Session.Phase.DEFEAT:
			break
		_key(KEY_SPACE)
		if wave_id == 1:
			await _frames(29)
			_key(KEY_M)
			assert(not map._enemies.is_empty())
			var contact := map._enemies[0]
			await _frames(12)
			assert(map._enemies[0].distance_to(contact) > 0.1)
			_key(KEY_M)
		await _wave_end(game)
	assert(game.phase == Session.Phase.DEFEAT and game.active_relay == 3 and game._total_health() == 0)
	assert(game.defense_hud.modal_title.text == "星灯堡失守")
	_key(KEY_ESCAPE)
	assert(hub.screen.name == "Lobby" and hub.lobby_avatar.settings == saved)
	_clean()
	print("MORPH_DEFENSE_CHECKS_OK")
	quit()

func _fortify(game: Session) -> void:
	for slot in [2, 5, 6, 8, 10, 12]:
		game._select(slot)
		if game.traps.has(slot):
			game._upgrade()
		else:
			game._draw_trap()
		if game.gold < 80:
			break

func _wave_end(game: Session) -> void:
	for frame in 2800:
		if game.phase != Session.Phase.FIGHTING:
			return
		await physics_frame
	assert(game.phase != Session.Phase.FIGHTING)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _key(code: Key) -> void:
	_hold_key(code, true)

func _hold_key(code: Key, held: bool) -> void:
	var pressed := InputEventKey.new()
	pressed.keycode = code
	pressed.physical_keycode = code
	pressed.pressed = held
	root.push_input(pressed, true)

func _click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for held: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		event.pressed = held
		root.push_input(event, true)

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(profile_path)
	if FileAccess.file_exists(profile_path):
		DirAccess.remove_absolute(profile_path)
