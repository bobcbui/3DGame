extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL
const HP := 500
const ARTS := ["fold", "fan", "shadowstep", "frost", "springwell", "wave", "guard"]
const TITLES := ["紫霄连雷", "流萤符刃", "虚空遁", "玄冰梅阵", "甘霖灵阵", "沧浪灵印", "归元护体"]

var game: Session

func _initialize() -> void:
	create_timer(45.0).timeout.connect(func():
		push_error("Cultivation base art checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "七法试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	for id: String in ARTS + ["tide_echo"]:
		game.progress.learn(id)
	assert(_check_catalog())
	assert(_check_fold())
	assert(_check_fan())
	assert(_check_shadowstep())
	assert(_check_frost())
	assert(_check_wave())
	assert(_check_springwell())
	assert(_check_guard())
	assert(await _check_authority())
	print("MORPH_CULTIVATION_BASE_ARTS_OK")
	quit()

func _check_catalog() -> bool:
	assert(game.progress.xp == 0 and game.progress.held_weapon().is_empty())
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.realm_clears.is_empty())
	var points := game.progress.remaining_skill_points()
	for slot in ARTS.size():
		var id: String = ARTS[slot]
		var title: String = TITLES[slot]
		assert(Data.SKILLS[id].name == title and game.progress.learned(id) and game.progress.skill_level(id) == 1)
		_select_art(id, slot)
		_press(KEY_F1)
		assert(game.journal.active_page == "help")
		_search("HelpSearch", title)
		assert(_has_label(title), "F1 did not list " + title)
		_press(KEY_ESCAPE)
	assert(game.progress.slots == ARTS and game.progress.remaining_skill_points() == points)
	assert(game.progress.xp == 0 and game.progress.realm_clears.is_empty())
	return true

func _check_fold() -> bool:
	_practice()
	var targets: Array[Enemy] = [
		_spawn(Vector3(0.2, 0, 0.45)), _spawn(Vector3(4.62, 0, 0.0)), _spawn(Vector3(5.0, 0, 1.8)),
		_spawn(Vector3(6.0, 0, 3.3)), _spawn(Vector3(7.2, 0, 4.8)),
	]
	game._cast_slot(0, ORIGIN + Vector3.RIGHT * 4.7)
	assert(_damage(targets, [0, 52, 42, 33, 0]))
	assert(is_equal_approx(game.cooldowns.get("fold", 0.0), 3.0))
	_practice()
	var in_range := _spawn(Vector3.RIGHT * 6.03)
	var closer_to_cursor := _spawn(Vector3.RIGHT * 6.28)
	game._cast_slot(0, ORIGIN + Vector3.RIGHT * 8.0)
	assert(_damage([in_range, closer_to_cursor], [52, 42]))
	_practice()
	var decoy := _spawn(Vector3.RIGHT * 0.5)
	game._cast_slot(0, ORIGIN + Vector3.BACK * 5.0)
	assert(decoy.health == HP and game.cooldowns.has("fold"))

	_practice(Vector3.BACK * 3.0)
	_select_art("tide_echo", 5)
	targets = [_spawn(Vector3.ZERO), _spawn(Vector3.LEFT), _spawn(Vector3.RIGHT), _spawn(Vector3.FORWARD * 2.0)]
	game._cast_slot(5, ORIGIN)
	assert(_fields(game.spells.field_snapshot(), "tide_pool").size() == 1)
	assert(_damage(targets, [30, 30, 30, 30]))
	game._cast_slot(0, ORIGIN)
	assert(_damage(targets, [82, 82, 82, 82]) and _fields(game.spells.field_snapshot(), "tide_pool").is_empty())
	_tick(0.56)
	assert(_damage(targets, [112, 112, 112, 112]))
	_select_art("wave", 5)
	return true

func _check_fan() -> bool:
	_practice()
	var upper := Vector3(cos(0.28), 0, sin(0.28))
	var lower := Vector3(cos(0.28), 0, -sin(0.28))
	var targets: Array[Enemy] = [
		_spawn(Vector3.RIGHT * 0.28), _spawn(Vector3.RIGHT * 5.38),
		_spawn(upper * 5.2), _spawn(lower * 5.2),
		_spawn(Vector3(4.9, 0, 0.26)), _spawn(Vector3(4.9, 0, 0.29)),
		_spawn(Vector3.RIGHT * 5.43), _spawn(Vector3.LEFT * 0.1),
	]
	game._cast_slot(1, ORIGIN + Vector3.RIGHT * 6.0)
	assert(_damage(targets, [35, 35, 35, 35, 35, 0, 0, 0]))
	_tick(1.0)
	assert(_damage(targets, [35, 35, 35, 35, 35, 0, 0, 0]))
	return true

func _check_shadowstep() -> bool:
	_practice()
	var aim := ORIGIN + Vector3(3, 0, 4)
	game.player.velocity.y = 1.4
	game._cast_slot(2, aim)
	assert(_planar(game.player.position).is_equal_approx(_planar(ORIGIN)) and not game.cooldowns.has("shadowstep"))
	game._teleport(ORIGIN + Vector3.UP * 0.70, 0.0)
	game._cast_slot(2, aim)
	assert(game.player.position.y > ORIGIN.y + 0.60 and not game.cooldowns.has("shadowstep"))
	_move(ORIGIN)
	game._cast_slot(2, aim)
	var landing := _planar(game.player.position)
	var expected := _planar(ORIGIN) + Vector2(3, 4).normalized() * 3.24
	assert(landing.distance_to(expected) < 0.025 and game.dash_left == 0.0 and game.player.velocity.is_zero_approx())
	assert(is_equal_approx(game.cooldowns.get("shadowstep", 0.0), 8.0))
	_practice(Vector3.RIGHT * 7.65)
	game._cast_slot(2, ORIGIN + Vector3.RIGHT * 14.0)
	landing = _planar(game.player.position - ORIGIN)
	assert(landing.x > 7.68 and landing.x <= 8.28 and absf(landing.y) < 0.02)
	assert(Enemy.PLATFORM_BOUNDS.has_point(landing) and game.dash_left == 0.0)
	_practice()
	game._cast_slot(2, ORIGIN + Vector3.RIGHT * 0.72)
	assert(_planar(game.player.position).distance_to(_planar(ORIGIN + Vector3.RIGHT * 0.72)) < 0.02)
	return true

func _check_frost() -> bool:
	_practice()
	var center := Vector3.RIGHT * 6.48
	var guardian := _spawn(center, "thunder", true)
	var hit := _spawn(center + Vector3.FORWARD * 1.889)
	var outside := _spawn(center + Vector3.BACK * 1.91)
	var near_player := _spawn(Vector3.RIGHT * 0.5)
	var impacts: Array[int] = []
	guardian.rite_struck.connect(func(_zones, damage): impacts.append(damage))
	guardian.tick(0.56, guardian.position + Vector3.LEFT * 2.2)
	assert(guardian.rite_phase == 1 and guardian.windup > 0.0)
	var remaining := guardian.windup
	var locked := guardian._active_hazards.duplicate(true)
	game._cast_slot(3, ORIGIN + Vector3.RIGHT * 8.0)
	assert(_damage([guardian, hit, outside, near_player], [25, 25, 0, 0]))
	assert(is_equal_approx(guardian.root_left, 2.0) and is_equal_approx(hit.root_left, 2.0))
	assert(outside.root_left == 0.0 and near_player.root_left == 0.0)
	assert(guardian.rite_phase == 1 and guardian.windup == remaining and guardian._active_hazards == locked)
	var at := guardian.position
	guardian.tick(remaining + 0.01, game.player.position)
	assert(guardian.position == at and guardian.root_left > 0.0 and guardian.rite_afterglow > 0.0)
	assert(impacts == [18])
	return true

func _check_wave() -> bool:
	_practice()
	var center := Vector3.FORWARD * 7.02
	var targets: Array[Enemy] = [
		_spawn(center), _spawn(center + Vector3.RIGHT * 1.71),
		_spawn(center + Vector3.LEFT * 1.75), _spawn(Vector3.FORWARD * 1.1),
	]
	game._cast_slot(5, ORIGIN + Vector3.FORWARD * 15.0)
	assert(_damage(targets, [46, 46, 0, 0]))
	assert(game.spells.field_snapshot().is_empty() and is_equal_approx(game.cooldowns.get("wave", 0.0), 8.0))
	_tick(1.1)
	assert(_damage(targets, [46, 46, 0, 0]))
	return true

func _check_springwell() -> bool:
	_practice()
	var target := ORIGIN + Vector3.RIGHT * 5.4
	game.health = 20.0
	game._cast_slot(4, ORIGIN + Vector3.RIGHT * 8.0)
	_check_spring_row(game.spells.field_snapshot(), target, 0)
	_tick(0.99)
	assert(game.health == 20.0)
	_check_spring_row(game.spells.field_snapshot(), target, 0)
	_tick(0.02)
	_check_spring_row(game.spells.field_snapshot(), target, 1)
	assert(game.health == 20.0)
	_move(target + Vector3.FORWARD * 1.79)
	_tick(1.0)
	assert(game.health == 32.0)
	_check_spring_row(game.spells.field_snapshot(), target, 2)
	_move(target + Vector3.BACK * 1.82)
	_tick(1.0)
	_check_spring_row(game.spells.field_snapshot(), target, 3)
	assert(game.health == 32.0)
	_move(target)
	_tick(1.0)
	assert(game.health == 44.0 and game.spells.field_snapshot().is_empty())
	_tick(1.0)
	assert(game.health == 44.0)
	_practice()
	game.health = game.progress.max_health() - 9.0
	game._cast_slot(4, ORIGIN)
	_tick(4.0)
	assert(game.health == game.progress.max_health() and game.spells.field_snapshot().is_empty())
	_practice()
	game.health = 25.0
	game._cast_slot(4, ORIGIN)
	_practice()
	_tick(4.1)
	assert(game.health == 25.0 and game.spells.field_snapshot().is_empty())
	return true

func _check_guard() -> bool:
	_enter("sand", "lantern")
	var guardian := game.realm_guardian
	_move(ORIGIN)
	game.health = 40.0
	_press(KEY_4)
	assert(game.health == 75.0 and is_equal_approx(game.spells.guard_left, 2.8))
	game.ward_health = 6.0
	guardian.struck.emit(ORIGIN, 0.5, 40)
	assert(game.health == 71.0 and game.ward_health == 0.0 and game.oath_lit)
	game.ward_health = 12.0
	var zone: Array[Dictionary] = [Enemy._disk(ORIGIN, 0.6)]
	guardian.rite_struck.emit(zone, 20)
	assert(game.health == 71.0 and game.ward_health == 7.0 and not game.oath_lit)
	_tick(2.79)
	assert(game.spells.guard_left > 0.0)
	guardian.struck.emit(ORIGIN, 0.5, 8)
	assert(game.health == 71.0 and game.ward_health == 5.0)
	_tick(0.02)
	assert(game.spells.guard_left == 0.0)
	guardian.struck.emit(ORIGIN, 0.5, 20)
	assert(game.health == 56.0 and game.ward_health == 0.0)
	_enter(Data.PINE_CAMP, "lantern")
	_move(ORIGIN + Data.PINE_CAPTIVE)
	_press(KEY_F)
	guardian = game.realm_guardian
	assert(is_instance_valid(guardian) and game.pine_ward and game.oath_lit)
	_press(KEY_4)
	assert(game.spells.guard_left > 0.0)
	var before := game.health
	zone.assign([Enemy._disk(ORIGIN + Data.PINE_CAPTIVE, 0.6)])
	guardian.rite_struck.emit(zone, 40)
	assert(game.health == before and not game.pine_ward and game.oath_lit and game.spells.guard_left > 0.0)
	guardian.rite_struck.emit(zone, 40)
	assert(game.health == before - 10.0 and not game.oath_lit)
	game._leave_trial()
	assert(is_zero_approx(game.spells.guard_left))
	return true

func _check_authority() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "", 477)
	root.add_child(arena)
	var old := arena.combat_enemies()
	var enemies: Array[Enemy] = []
	for offset: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD * 1.5]:
		enemies.append(arena._spawn(_entry(offset)))
	var decoy := arena._spawn(_entry(Vector3.RIGHT * 6.4))
	var loadout := ARTS.duplicate()
	loadout[5] = "tide_echo"
	var build := {"weapon": "", "slots": loadout, "health": 20, "max_health": 100}
	assert(arena.join(1, build) and arena.join(2, build))
	for foe: Enemy in old:
		arena.hit_enemy(foe, 9999)
	var host := arena.actors[1]
	var guest := arena.actors[2]
	_place_member(host, ORIGIN + Vector3.BACK * 3.0)
	_place_member(guest, ORIGIN + Vector3(0.05, 0, 3.1))
	assert(arena.attack(1, 5, ORIGIN))
	assert(arena.attack(2, 0, ORIGIN))
	var pool := _fields(arena.snapshot().fields, "tide_pool")
	assert(pool.size() == 1 and pool[0].owner == 1)
	assert(_sorted_damage(enemies) == [30, 63, 72, 82])
	assert(arena.attack(1, 0, ORIGIN))
	assert(_fields(arena.snapshot().fields, "tide_pool").is_empty())
	assert(_sorted_damage(enemies) == [82, 115, 124, 134] and decoy.health == HP)

	_place_member(guest, ORIGIN + Vector3.RIGHT * 6.05)
	var effects_before := _last_effect(arena.snapshot())
	assert(arena.attack(2, 2, ORIGIN + Vector3.RIGHT * 11.0))
	var snapshot := arena.snapshot()
	assert(guest.position.x - ORIGIN.x > 6.1 and guest.position.x - ORIGIN.x <= 8.28)
	assert(guest.retreat_revision == 1 and guest.retreat_point == guest.position and guest.dash_left == 0.0)
	var endpoints := _impacts_after(snapshot, effects_before)
	assert(endpoints.size() == 2)
	assert(_planar(endpoints[0].point).distance_to(_planar(ORIGIN + Vector3.RIGHT * 6.05)) < 0.025)
	assert(_planar(endpoints[1].point).distance_to(_planar(guest.position)) < 0.025)

	_place_member(host, ORIGIN)
	_place_member(guest, ORIGIN)
	assert(arena.attack(1, 4, ORIGIN))
	var spring := _fields(arena.snapshot().fields, "springwell")
	assert(spring.size() == 1 and spring[0].owner == 1 and spring[0].pulses == 0)
	arena.tick(1.02)
	assert(host.health == 32.0 and guest.health == 20.0)
	spring = _fields(arena.snapshot().fields, "springwell")
	assert(spring.size() == 1 and spring[0].owner == 1 and spring[0].pulses == 1)
	_place_member(host, ORIGIN + Vector3.FORWARD * 3.6)
	for pulse in [2, 3, 4]:
		effects_before = _last_effect(arena.snapshot())
		arena.tick(1.0)
		snapshot = arena.snapshot()
		assert(host.health == 32.0 and guest.health == 20.0)
		var ripples := _impacts_after(snapshot, effects_before)
		assert(ripples.size() == 1 and is_equal_approx(ripples[0].radius, 1.8))
		assert(_planar(ripples[0].point).is_equal_approx(_planar(ORIGIN)))
		if pulse < 4:
			assert(snapshot.fields[0].pulses == pulse)
		else:
			assert(snapshot.fields.is_empty())

	_place_member(guest, ORIGIN + Vector3.BACK * 3.0)
	effects_before = _last_effect(arena.snapshot())
	assert(arena.attack(2, 0, ORIGIN + Vector3.BACK * 3.0))
	assert(guest.cooldowns.get("fold", 0.0) > 0.0)
	assert(arena.snapshot().effects.any(func(row: Dictionary): return int(row.id) > effects_before and row.get("trace", false)))
	assert(arena.attack(2, 6))
	assert(guest.health == 55.0 and host.health == 32.0 and guest.spells.guard_left > 0.0)
	guest.ward_health = 5.0
	arena._damage(guest, 40, decoy)
	assert(guest.health == 50.0 and guest.ward_health == 0.0 and host.health == 32.0)
	arena.queue_free()
	await arena.tree_exited
	return true

func _check_spring_row(rows: Array, center: Vector3, pulses: int) -> void:
	assert(rows.size() == 1)
	var row: Dictionary = rows[0]
	assert(row.kind == "springwell" and row.pulses == pulses and is_equal_approx(row.radius, 1.8))
	assert(is_equal_approx(row.duration, 4.0) and _planar(row.point).distance_to(_planar(center)) < 0.02)

func _fields(rows: Array, kind: String) -> Array:
	return rows.filter(func(row: Dictionary): return row.kind == kind)

func _impacts_after(frame: Dictionary, baseline: int) -> Array:
	return frame.effects.filter(func(row: Dictionary): return int(row.id) > baseline and row.has("radius"))

func _last_effect(frame: Dictionary) -> int:
	return 0 if frame.effects.is_empty() else int(frame.effects.back().id)

func _place_member(actor: Arena.Fighter, point: Vector3) -> void:
	actor.position = point
	actor.desired = point

func _practice(offset := Vector3.ZERO) -> void:
	if game.in_trial:
		game.journal.travel_requested.emit("home")
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.qi = 100.0
	game.cooldowns.clear()
	_move(ORIGIN + offset)

func _enter(realm: String, mode: String) -> void:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	var selector := game.journal.page_content.find_child("RealmMode_%s_%s" % [realm, mode], true, false) as Button
	assert(is_instance_valid(selector) and not selector.disabled)
	selector.pressed.emit()
	assert(game.active_realm == realm and game.oath_id == mode)
	game.qi = 100.0
	game.cooldowns.clear()

func _entry(offset: Vector3, behavior := "practice", guardian := false) -> Dictionary:
	return {"offset": offset, "guardian": guardian, "display_name": "基础术法试靶", "health": HP, "behavior": behavior}

func _spawn(offset: Vector3, behavior := "practice", guardian := false) -> Enemy:
	return game._spawn_foe(_entry(offset, behavior, guardian), ORIGIN)

func _damage(victims: Array, expected: Array) -> bool:
	for index in victims.size():
		var damage := HP - int(victims[index].health)
		assert(damage == expected[index], "Target %d expected %d damage and received %d" % [index, expected[index], damage])
	return true

func _sorted_damage(victims: Array[Enemy]) -> Array[int]:
	var result: Array[int] = []
	for foe: Enemy in victims:
		result.append(HP - foe.health)
	result.sort()
	return result

func _select_art(id: String, slot: int) -> void:
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	_search("SkillSearch", Data.SKILLS[id].name)
	var choice := game.journal.page_content.find_child("Slot_%s_%d" % [id, slot], true, false) as Button
	assert(is_instance_valid(choice) and choice.is_visible_in_tree() and not choice.disabled)
	choice.pressed.emit()
	_press(KEY_ESCAPE)

func _search(name: String, query: String) -> void:
	var field := game.journal.find_child(name, true, false) as LineEdit
	assert(is_instance_valid(field) and field.is_visible_in_tree())
	field.text = query
	field.text_changed.emit(query)

func _has_label(query: String) -> bool:
	for entry: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if entry.is_visible_in_tree() and query in entry.text:
			return true
	return false

static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _move(point: Vector3) -> void:
	game._teleport(point + Vector3.UP * 0.2, 0.0)

func _tick(delta: float) -> void:
	game.spells.tick(game, delta)

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var input := InputEventKey.new()
		input.physical_keycode = key
		input.keycode = key
		input.pressed = down
		root.push_input(input)
