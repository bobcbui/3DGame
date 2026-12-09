extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL
const HEALTH := 500
const ARTS := ["storm_canon", "bamboo_gale", "earth_verdict", "sun_lance", "moon_confluence"]
const TITLES := ["九霄雷坛", "万竹穿林", "三叩山门", "天门贯日", "两海同月"]

var profile_path := "user://cultivation_awakening_check_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(45).timeout.connect(func():
		_remove_save()
		push_error("Cultivation awakening checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "试法山客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(_check_fresh_catalog())
	assert(_check_storm())
	assert(_check_earth())
	assert(_check_moon())
	assert(_check_lance())
	assert(_check_bamboo())
	assert(_check_bamboo_at_edge())
	assert(_check_bamboo_in_air())
	assert(_check_leaving_cancels_waves())
	if DisplayServer.get_name() != "headless":
		assert(await _check_native_storm_target())
	_remove_save()
	print("MORPH_CULTIVATION_AWAKENINGS_OK")
	quit()

func _check_fresh_catalog() -> bool:
	assert(FileAccess.file_exists(save_path), "A new session did not initialize its unique save")
	assert(game.progress.xp == 0 and game.progress.held_weapon().is_empty())
	var points := game.progress.remaining_skill_points()
	for index in ARTS.size():
		var id: String = ARTS[index]
		var title: String = TITLES[index]
		assert(Data.SKILLS[id].name == title and Data.SKILLS[id].awakening)
		_press(KEY_K)
		_search("SkillSearch", title)
		var path := "Slot_%s_%d" % [id, index]
		var button := game.journal.page_content.find_child(path, true, false) as Button
		assert(not game.progress.learned(id) and (button == null or button.disabled or not button.is_visible_in_tree()))
		_press(KEY_ESCAPE)
		assert(game.progress.learn(id))
		assert(game.progress.skill_level(id) == 1)
		_press(KEY_K)
		_search("SkillSearch", title)
		button = game.journal.page_content.find_child(path, true, false) as Button
		assert(button != null and not button.disabled and button.is_visible_in_tree())
		button.pressed.emit()
		_press(KEY_ESCAPE)
		_press(KEY_F1)
		_search("HelpSearch", title)
		assert(_has_label(title), "F1 did not list " + title)
		_press(KEY_ESCAPE)
	assert(game.progress.slots.slice(0, ARTS.size()) == ARTS)
	assert(game.progress.remaining_skill_points() == points and game.progress.xp == 0)
	var reloaded := Progress.new(save_path)
	assert(reloaded.slots.slice(0, ARTS.size()) == ARTS)
	return true

func _check_storm() -> bool:
	_practice(Vector3(-1.0, 0, 3.0))
	var aim := ORIGIN + Vector3(1.15, 0, -2.2)
	var targets: Array[Enemy] = [
		_spawn(aim), _spawn(aim + Vector3(3.10, 0, 0)),
		_spawn(aim + Vector3(3.29, 0, 0)), _spawn(ORIGIN + Vector3(-5.6, 0, 4.3)),
	]
	game._cast_slot(0, aim)
	assert(_check_damage(targets, [43, 43, 0, 0]))
	assert(is_equal_approx(game.qi, 66.0))
	_move(ORIGIN + Vector3(-5.6, 0, 5.1), PI)
	_tick(0.41)
	assert(_check_damage(targets, [43, 43, 0, 0]))
	_tick(0.02)
	assert(_check_damage(targets, [86, 86, 0, 0]))
	_tick(0.40)
	assert(_check_damage(targets, [86, 86, 0, 0]))
	_tick(0.02)
	assert(_check_damage(targets, [129, 129, 0, 0]))
	_tick(0.8)
	assert(_check_damage(targets, [129, 129, 0, 0]))
	return true

func _check_earth() -> bool:
	_practice()
	var targets: Array[Enemy] = []
	for x: float in [1.1, 2.20, 2.28, 4.44, 4.54, 6.67, 6.78]:
		var foe := _spawn(ORIGIN + Vector3(x, 0, 0), "thunder")
		foe.windup = 1.35
		foe._warnings[0].show()
		targets.append(foe)
	_press(KEY_R)
	assert(_check_damage(targets, [105, 105, 0, 0, 0, 0, 0]))
	assert(is_equal_approx(game.qi, 66.0))
	assert(_interrupted_through(targets, 2))
	_move(ORIGIN + Vector3(-6.0, 0, 1.0), PI)
	_tick(0.39)
	assert(_check_damage(targets, [105, 105, 0, 0, 0, 0, 0]))
	_tick(0.02)
	assert(_check_damage(targets, [105, 105, 105, 105, 0, 0, 0]))
	assert(_interrupted_through(targets, 4))
	_tick(0.38)
	assert(_check_damage(targets, [105, 105, 105, 105, 0, 0, 0]))
	_tick(0.02)
	assert(_check_damage(targets, [105, 105, 105, 105, 105, 105, 0]))
	assert(_interrupted_through(targets, 6))
	return true

func _check_moon() -> bool:
	_practice(Vector3(0, 0, 4.6))
	var targets: Array[Enemy] = [
		_spawn(ORIGIN), _spawn(ORIGIN + Vector3(-4.5, 0, 0)), _spawn(ORIGIN + Vector3(4.5, 0, 0)),
		_spawn(ORIGIN + Vector3(0, 0, 1.0)), _spawn(ORIGIN + Vector3(0, 0, -3.97)), _spawn(ORIGIN + Vector3(0, 0, -4.13)),
	]
	game._cast_slot(4, ORIGIN)
	assert(_check_damage(targets, [64, 64, 64, 0, 0, 0]))
	assert(is_equal_approx(game.qi, 65.0))
	_move(ORIGIN + Vector3(-4.5, 0, 3.9), PI * 0.5)
	_tick(0.64)
	assert(_check_damage(targets, [64, 64, 64, 0, 0, 0]))
	_tick(0.02)
	assert(_check_damage(targets, [128, 64, 64, 64, 64, 0]))
	_tick(0.8)
	assert(_check_damage(targets, [128, 64, 64, 64, 64, 0]))
	return true

func _check_lance() -> bool:
	var start := ORIGIN + Vector3(-8.0, 0, 0)
	_practice(start - ORIGIN)
	var targets: Array[Enemy] = [
		_spawn(start + Vector3(2.5, 0, 0.89)), _spawn(start + Vector3(9.20, 0, 0)),
		_spawn(start + Vector3(9.28, 0, -0.89)), _spawn(start + Vector3(15.34, 0, 0)),
		_spawn(start + Vector3(15.49, 0, 0)), _spawn(start + Vector3(4.5, 0, 1.02)), _spawn(start + Vector3(-0.2, 0, 0)),
	]
	game._cast_slot(3, start + Vector3(8.0, 0, 0))
	assert(_check_damage(targets, [87, 87, 131, 131, 0, 0, 0]))
	assert(is_equal_approx(game.qi, 64.0) and game.player.position.distance_to(start + Vector3.UP * 0.24) < 0.05)
	return true

func _check_bamboo() -> bool:
	_practice()
	var targets: Array[Enemy] = [
		_spawn(ORIGIN + Vector3(2.0, 0, 0)), _spawn(ORIGIN + Vector3(5.87, 0, -1.08)),
		_spawn(ORIGIN + Vector3(6.05, 0, 0)), _spawn(ORIGIN + Vector3(2.5, 0, 1.18)),
		_spawn(ORIGIN + Vector3(-0.7, 0, 0)),
	]
	game._cast_slot(1, ORIGIN + Vector3(4.0, 0, 0))
	assert(_check_damage(targets, [105, 105, 0, 0, 0]))
	var distance := game._location().distance_to(Vector2(ORIGIN.x + 5.95, ORIGIN.z))
	assert(distance < 0.08 and is_equal_approx(game.qi, 70.0))
	return true

func _check_bamboo_at_edge() -> bool:
	_practice(Vector3(6.58, 0, 0))
	var inside := _spawn(ORIGIN + Vector3(7.4, 0, 0.3))
	var beyond := _spawn(ORIGIN + Vector3(8.42, 0, 0))
	game._cast_slot(1, ORIGIN + Vector3(8.0, 0, 0))
	var landing := game.player.position - ORIGIN
	assert(landing.x > 7.5 and landing.x < 8.43 and absf(landing.z) < 0.08)
	assert(Enemy.PLATFORM_BOUNDS.has_point(Vector2(landing.x, landing.z)))
	assert(inside.health == HEALTH - 105 and beyond.health == HEALTH)
	_practice(Vector3(8.26, 0, 0))
	var point := game.player.position
	var lateral := _spawn(ORIGIN + Vector3(8.26, 0, 0.4))
	game._cast_slot(1, ORIGIN + Vector3(12.0, 0, 0))
	var margin := game.player.position.x - point.x
	assert(margin >= 0.0 and margin < 0.012 and absf(game.player.position.z - point.z) < 0.001)
	assert(lateral.health == HEALTH, "A sub-centimeter landing must not create a Bamboo damage path")
	return true

func _check_bamboo_in_air() -> bool:
	_practice()
	var foe := _spawn(ORIGIN + Vector3(2.6, 0, 0))
	var aim := ORIGIN + Vector3(4.0, 0, 0)
	for pose: Vector2 in [Vector2(0.24, 1.5), Vector2(0.52, 0.0)]:
		var start := ORIGIN + Vector3.UP * pose.x
		game._teleport(start, 0.0)
		game.player.velocity.y = pose.y
		game._cast_slot(1, aim)
		assert(foe.health == HEALTH and game.player.position.is_equal_approx(start))
		assert(is_equal_approx(game.qi, 100.0) and not game.cooldowns.has("bamboo_gale"))
	_move(ORIGIN, 0.0)
	game._cast_slot(1, aim)
	assert(foe.health == HEALTH - 105 and game.player.position.x > ORIGIN.x + 5.85)
	return true

func _check_leaving_cancels_waves() -> bool:
	_practice(Vector3(0, 0, 3.0))
	_spawn(ORIGIN)
	game._cast_slot(0, ORIGIN)
	game._cast_slot(4, ORIGIN)
	_practice()
	var foe := _spawn(ORIGIN)
	_tick(1.4)
	assert(foe.health == HEALTH and game.spells.field_snapshot().is_empty())
	return true

func _check_native_storm_target() -> bool:
	_practice(Vector3(0, 0, 3.1))
	var aim := ORIGIN + Vector3(2.0, 0, 0.0)
	var near := _spawn(aim)
	var out := _spawn(ORIGIN + Vector3(-3.8, 0, 0))
	root.warp_mouse(game.camera.unproject_position(aim))
	await process_frame
	_press(KEY_Q)
	assert(near.health == HEALTH - 43 and out.health == HEALTH)
	return true

func _interrupted_through(targets: Array[Enemy], count: int) -> bool:
	for index in targets.size():
		var foe := targets[index]
		if index < count:
			assert(foe.windup == 0.0 and foe.recovery >= Rites.INTERRUPT_RECOVERY and not foe._warnings[0].visible)
		else:
			assert(is_equal_approx(foe.windup, 1.35) and foe._warnings[0].visible)
	return true

func _check_damage(targets: Array[Enemy], damage: Array) -> bool:
	for index in targets.size():
		assert(targets[index].health == HEALTH - int(damage[index]), "Foe %d: expected %d damage, got %d." %
			[index, damage[index], HEALTH - targets[index].health])
	return true

func _practice(offset := Vector3.ZERO) -> void:
	if game.in_trial:
		game.journal.travel_requested.emit("home")
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice")
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.qi = 100.0
	game.cooldowns.clear()
	_move(ORIGIN + offset, 0.0)

func _move(point: Vector3, facing: float) -> void:
	game._teleport(point + Vector3.UP * 0.24, facing)

func _spawn(point: Vector3, behavior := "practice") -> Enemy:
	return game._spawn_foe({"offset": point - ORIGIN, "guardian": false, "display_name": "觉醒试靶",
		"health": HEALTH, "behavior": behavior}, ORIGIN)

func _tick(delta: float) -> void:
	game.spells.tick(game, delta)

func _search(node_name: String, query: String) -> void:
	var field := game.journal.find_child(node_name, true, false) as LineEdit
	assert(field != null and field.is_visible_in_tree())
	field.text = query
	field.text_changed.emit(query)

func _has_label(query: String) -> bool:
	for entry: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if query in entry.text:
			return true
	return false

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _remove_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
