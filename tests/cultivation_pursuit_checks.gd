extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL
const START := Vector3(0, 0, 4.7)
const HP := 500

var game: Session

func _initialize() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func():
		push_error("Cultivation manual attack checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "追击试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	Engine.time_scale = 2.0
	assert(await _check_manual_attack_and_cadence())
	assert(await _check_practice())
	print("MORPH_CULTIVATION_MANUAL_ATTACK_OK")
	quit()

func _check_manual_attack_and_cadence() -> bool:
	assert(await _practice())
	var target := _spawn(START + Vector3(0.8, 0, -3.1), "远处木靶")
	var start := game._location()
	var pointer := _pixel_for_enemy(target)
	_mouse_button(pointer, true)
	await _advance(0.9)
	_mouse_button(pointer, false)
	assert(target.health == HP and game._location().distance_to(start) < 0.06,
		"Clicking a distant enemy should leave the player in place")

	target.position = game.player.position + Vector3(0.6, 0, -0.7)
	var decoy := _spawn(START + Vector3(1.2, 0, -1.15), "次近木靶")
	assert(await _wait(func(): return game.basic_cooldown <= 0.0, 60))
	pointer = _pixel_for_enemy(target)
	var weapon := Data.Equipment.weapon(game._effective_weapon())
	var damage := roundi(float(weapon.damage) * game._combat_damage_scale())
	_mouse_button(pointer, true)
	assert(target.health == HP - damage and decoy.health == HP)
	_mouse_button(pointer, false)
	_mouse_button(pointer, true)
	assert(target.health == HP - damage, "One weapon interval permitted two hits")
	await _advance(0.95)
	_mouse_button(pointer, false)
	assert(target.health == HP - damage and game._location().distance_to(start) < 0.06)
	_mouse_button(pointer, true)
	_mouse_button(pointer, false)
	assert(target.health == HP - damage * 2)
	return true

func _check_practice() -> bool:
	assert(await _practice())
	_press(KEY_U)
	var option := game.journal.page_content.find_child("PracticeModeSandbox", true, false) as Button
	assert(option != null and not option.disabled)
	option.pressed.emit()
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.practice != null)
	_remove_targets()
	assert(await _place())
	var target := _spawn(START + Vector3(0.7, 0, -0.55), "练法木靶")
	var decoy := _spawn(Vector3(-1.0, 0, 3.9), "未选木靶")
	var before := [game.progress.xp, game.progress.spirit_stones, game.progress.defeated]
	var pixel := _pixel_for_enemy(target)
	_mouse_motion(pixel)
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	assert(await _wait(func(): return game.basic_cooldown <= 0.0, 90))
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	var stats := game.practice.snapshot()
	var weapon := game._effective_weapon()
	var mastery := game.practice.passive_bonus("mastery", weapon)
	var damage := roundi(float(Data.Equipment.weapon(weapon).damage) * 1.30 * (1.0 + mastery / 100.0))
	assert(stats.casts == 2 and stats.hits == 2 and int(stats.damage) == damage * 2)
	assert(stats.rows["@" + weapon] == {"casts": 2, "hits": 2, "damage": float(damage * 2)})
	assert(target.health == HP and decoy.health == HP)
	assert([game.progress.xp, game.progress.spirit_stones, game.progress.defeated] == before)

	var before_move := game._location()
	var ground := ORIGIN + Vector3(-3.0, 0, 2.4)
	pixel = _screen_for(ground)
	_mouse_button(pixel, true)
	_mouse_button(pixel, false)
	await _advance(0.75)
	assert(game._location().distance_to(before_move) < 0.06)
	assert(stats.hits == game.practice.snapshot().hits)
	return true

func _practice(offset := START) -> bool:
	if game.in_trial:
		game._leave_trial()
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice" and game.practice == null)
	_remove_targets()
	return await _place(offset)

func _place(offset := START) -> bool:
	game.pitch = 0.46
	game.distance = 7.65
	game._teleport(ORIGIN + offset + Vector3.UP * 0.25, 0.0)
	game.basic_cooldown = 0.0
	await _frames(3)
	return await _wait(game.player.is_on_floor, 60)

func _remove_targets() -> void:
	for target: Enemy in game.enemies:
		target.queue_free()
	game.enemies.clear()

func _spawn(offset: Vector3, title: String, hp := HP) -> Enemy:
	return game._spawn_foe({"offset": offset, "guardian": false, "display_name": title, "health": hp,
		"behavior": "practice", "encounter": "practice_sandbox" if game.practice != null else ""})

func _pixel_for_enemy(foe: Enemy) -> Vector2:
	return _screen_for(foe.global_position + Vector3.UP * 1.12)

func _screen_for(point: Vector3) -> Vector2:
	assert(not game.camera.is_position_behind(point))
	var projected := game.camera.unproject_position(point)
	assert(root.get_visible_rect().has_point(projected), "Target is outside the gameplay view")
	return projected

static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _advance(seconds: float) -> void:
	await _frames(ceili(seconds / game.get_physics_process_delta_time()))

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _wait(check: Callable, count: int) -> bool:
	for frame in count:
		if check.call():
			return true
		await physics_frame
	return check.call()

func _mouse_motion(pixel: Vector2, mask := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	event.button_mask = mask
	root.push_input(event, true)

func _mouse_button(pixel: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pixel
	event.global_position = pixel
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event, true)

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
