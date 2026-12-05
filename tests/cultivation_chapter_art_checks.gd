extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL
const HP := 500
const ARTS := ["sandseal", "hushbell", "mirrorleaf", "hearth"]
const TITLES := ["分晷砂印", "空钟回响", "双岸镜裁", "还薪炉心"]

var game: Session

func _initialize() -> void:
	create_timer(45).timeout.connect(func():
		push_error("Cultivation chapter art checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "研法读卷客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	# This suite exercises the four spells after reading the earned chapter manuals.
	for id: String in ARTS:
		game.progress.learn(id)
	assert(_check_catalog())
	assert(_check_sand())
	assert(_check_hushbell())
	assert(_check_mirror())
	assert(_check_hearth())
	assert(await _check_arena())
	if DisplayServer.get_name() != "headless":
		assert(await _check_native_input())
	print("MORPH_CULTIVATION_CHAPTER_ARTS_OK")
	quit()

func _check_catalog() -> bool:
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.xp == 0)
	assert(game.progress.realm_clears.is_empty() and game.progress.held_weapon().is_empty())
	var points := game.progress.remaining_skill_points()
	for slot in ARTS.size():
		var id: String = ARTS[slot]
		var title: String = TITLES[slot]
		assert(Data.SKILLS[id].name == title and game.progress.learned(id))
		assert(game.progress.skill_level(id) == 1)
		_press(KEY_K)
		assert(game.journal.active_page == "skills")
		_search("SkillSearch", title)
		var button := game.journal.page_content.find_child("Slot_%s_%d" % [id, slot], true, false) as Button
		assert(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled)
		button.pressed.emit()
		_press(KEY_ESCAPE)
		_press(KEY_F1)
		assert(game.journal.active_page == "help")
		_search("HelpSearch", title)
		assert(_has_label(title), "F1 did not list " + title)
		_press(KEY_ESCAPE)
	assert(game.progress.slots.slice(0, ARTS.size()) == ARTS)
	assert(game.progress.remaining_skill_points() == points and game.progress.xp == 0)
	return true

func _check_sand() -> bool:
	var start := ORIGIN + Vector3(-1.7, 0, 4.0)
	var pointer := start + Vector3.FORWARD * 9.5
	var center := start + Vector3.FORWARD * 5.58
	_practice(start)
	var victims: Array[Enemy] = [
		_spawn(center), _spawn(center + Vector3.FORWARD * 1.404), _spawn(center + Vector3.BACK * 1.404),
		_spawn(center + Vector3.RIGHT * 0.63), _spawn(center + Vector3.RIGHT * 0.67),
		_spawn(center + Vector3.FORWARD * 0.702), _spawn(pointer),
	]
	game._cast_slot(0, pointer)
	var rows := game.spells.field_snapshot()
	_check_sand_rows(rows, center, 0)
	assert(_damage(victims, [0, 0, 0, 0, 0, 0, 0]))
	var expired := _spawn(center + Vector3.RIGHT * 0.25)
	_move(ORIGIN + Vector3(4.5, 0, 3.2), PI * 0.5)
	_tick(0.64)
	assert(_damage(victims, [0, 0, 0, 0, 0, 0, 0]) and expired.health == HP)
	expired.position += Vector3.RIGHT * 0.8
	_tick(0.02)
	assert(_damage(victims, [45, 45, 45, 45, 0, 0, 0]) and expired.health == HP)
	_check_sand_rows(game.spells.field_snapshot(), center, 1)
	_tick(0.35)
	assert(game.spells.field_snapshot().is_empty())
	assert(_damage(victims, [45, 45, 45, 45, 0, 0, 0]))
	game.cooldowns.clear()
	game._cast_slot(0, ORIGIN)
	assert(game.spells.field_snapshot().size() == 3)
	_practice(ORIGIN)
	var later := _spawn(ORIGIN)
	_tick(1.0)
	assert(later.health == HP and game.spells.field_snapshot().is_empty())
	return true

func _check_hushbell() -> bool:
	_practice(ORIGIN)
	var victims: Array[Enemy] = []
	for distance: float in [0.70, 0.72, 0.721, 2.0, 3.149, 3.15, 3.17]:
		var guardian := _spawn(ORIGIN + Vector3.RIGHT * distance, "thunder", true)
		guardian.tick(0.56, game.player.position)
		assert(guardian.rite_phase == 1 and guardian.windup > 0.0)
		victims.append(guardian)
	_press(KEY_E)
	assert(_damage(victims, [0, 49, 49, 49, 49, 49, 0]))
	for index in victims.size():
		var foe := victims[index]
		if index in [0, 6]:
			assert(foe.rite_phase == 1 and foe.windup > 0.0 and foe._hazard_marker.visible)
		else:
			assert(foe.rite_phase == 0 and foe.windup == 0.0 and not foe._hazard_marker.visible)
	return true

func _check_mirror() -> bool:
	var start := ORIGIN + Vector3.LEFT * 4.0
	var center := start + Vector3.RIGHT * 6.03
	_practice(start)
	var upper := Vector3(1, 0, 1).normalized()
	var lower := Vector3(1, 0, -1).normalized()
	var requested := ORIGIN + Vector3.RIGHT * 7.0
	var victims: Array[Enemy] = [
		_spawn(center), _spawn(center + upper * 2.50), _spawn(center - lower * 2.48),
		_spawn(center + upper * 2.30 + lower * 0.36), _spawn(center + upper * 2.30 + lower * 0.40),
		_spawn(center + upper * 2.55), _spawn(center + Vector3.RIGHT * 1.35), _spawn(requested),
	]
	game._cast_slot(2, requested)
	assert(_damage(victims, [58, 58, 58, 58, 0, 0, 0, 0]))
	_tick(0.7)
	assert(_damage(victims, [58, 58, 58, 58, 0, 0, 0, 0]))
	return true

func _check_hearth() -> bool:
	var weapon := "reed_rapier"
	game.progress.learn(str(Data.Equipment.weapon(weapon).family)+"_mastery")
	game.progress.adjust(weapon, 1)
	assert(game.progress.assign_weapon(weapon, 1))
	_press(KEY_X)
	assert(game.progress.held_weapon() == weapon)
	assert(is_equal_approx(game.progress.passive_bonus("mastery", weapon), 8.0))
	var mastery := game.progress.passive_bonus("mastery", weapon) / 100.0 + 1.0
	var amount := roundi(46.0 * float(Data.Equipment.weapon(weapon).skill_scale) * mastery)
	assert(amount > 46)
	_practice(ORIGIN)
	var victims: Array[Enemy] = [
		_spawn(ORIGIN + Vector3.RIGHT * 1.9), _spawn(ORIGIN + Vector3.LEFT * 2.07),
		_spawn(ORIGIN + Vector3.FORWARD * 1.5), _spawn(ORIGIN + Vector3.BACK * 0.65),
		_spawn(ORIGIN + Vector3.FORWARD * 2.10),
	]
	game.health = 32.0
	_press(KEY_1)
	assert(_damage(victims, [amount, amount, amount, amount, 0]))
	assert(game.health == 59.0)
	_practice(ORIGIN)
	var single := _spawn(ORIGIN + Vector3.FORWARD)
	game.health = game.progress.max_health() - 5.0
	_press(KEY_1)
	assert(single.health == HP - amount and game.health == game.progress.max_health())
	_practice(ORIGIN)
	var outside := _spawn(ORIGIN + Vector3.RIGHT * 2.16)
	var before := game.progress.max_health() - 35.0
	game.health = before
	_press(KEY_1)
	assert(outside.health == HP and game.health == before and game.cooldowns.get("hearth", 0.0) > 0.0)
	return true

func _check_arena() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "", 203)
	root.add_child(arena)
	var build := {"weapon": "", "slots": ARTS, "health": 33, "max_health": 100}
	assert(arena.join(1, build) and arena.join(2, build))
	var existing := arena.combat_enemies()
	var a_point := ORIGIN + Vector3.LEFT * 2.0
	var b_point := ORIGIN + Vector3.RIGHT * 2.0
	var dummy_a := arena._spawn(_entry(a_point))
	var dummy_b := arena._spawn(_entry(b_point))
	var neutral := arena._spawn(_entry(ORIGIN))
	for foe: Enemy in existing:
		arena.hit_enemy(foe, 9999)
	_place_member(arena.actors[1], a_point + Vector3.BACK * 3.1)
	_place_member(arena.actors[2], b_point + Vector3.BACK * 3.2)
	assert(arena.attack(1, 0, a_point) and arena.attack(2, 0, b_point))
	var frame := arena.snapshot()
	assert(frame.fields.size() == 6)
	var flights: Array = frame.effects.filter(func(effect: Dictionary): return effect.get("projectile", "") == "arc")
	assert(flights.size() == 2, "Expected two replicated sand seal casts, got %s" % [flights])
	assert(flights.all(func(effect: Dictionary): return effect.get("trace", false)))
	_check_sand_rows(_owner_fields(frame, 1), a_point, 0)
	_check_sand_rows(_owner_fields(frame, 2), b_point, 0)
	arena.update_pose(1, ORIGIN + Vector3(-6.4, 0, 4.0), 0.0, 0.0)
	arena.update_pose(2, ORIGIN + Vector3(6.4, 0, 4.0), 0.0, 0.0)
	arena.tick(0.64)
	var test_foes: Array[Enemy] = [dummy_a, dummy_b, neutral]
	assert(_damage(test_foes, [0, 0, 0]))
	arena.tick(0.02)
	assert(_damage(test_foes, [45, 45, 0]))
	frame = arena.snapshot()
	_check_sand_rows(_owner_fields(frame, 1), a_point, 1)
	_check_sand_rows(_owner_fields(frame, 2), b_point, 1)
	_place_member(arena.actors[2], b_point + Vector3.BACK * 1.4)
	assert(arena.attack(2, 2, b_point))
	assert(_damage(test_foes, [45, 103, 0]))
	var traces: Array[Dictionary] = []
	for effect: Dictionary in arena.snapshot().effects:
		if effect.get("trace", false) and not effect.has("projectile"):
			traces.append(effect)
	assert(traces.size() == 2)
	for trace: Dictionary in traces:
		var start: Vector3 = trace.point
		var finish: Vector3 = trace.finish
		assert(_planar((start + finish) * 0.5).distance_to(_planar(b_point)) < 0.04)
		assert(is_equal_approx(_planar(start).distance_to(_planar(finish)), 5.04))
		assert(is_equal_approx(trace.width, 0.756))
	assert(arena.attack(2, 3))
	assert(_damage(test_foes, [45, 149, 0]))
	assert(arena.actors[1].health == 33.0 and arena.actors[2].health == 42.0)
	arena.tick(0.35)
	assert(arena.snapshot().fields.is_empty() and _damage(test_foes, [45, 149, 0]))
	arena.queue_free()
	await arena.tree_exited
	return true

func _check_native_input() -> bool:
	var start := ORIGIN + Vector3.BACK * 3.1
	_practice(start)
	await physics_frame
	await process_frame
	var aim := ORIGIN + Vector3(1.0, 0.0, -1.0)
	var offset: Vector3 = aim - (game.player.position + Vector3.UP * 1.4)
	game.yaw = atan2(-offset.x, -offset.z)
	game.pitch = atan2(-offset.y, Vector2(offset.x, offset.z).length())
	game._update_camera(1.0)
	var pointer: Vector3 = game._camera_spell_target()
	assert(_planar(pointer).distance_to(_planar(aim)) < 0.08, "The center ray missed the known arena point")
	var expected: Vector3 = game._spell_target(pointer, 5.58)
	var target := _spawn(expected)
	_press(KEY_Q)
	var found := false
	for field: Dictionary in game.spells.field_snapshot():
		if _planar(field.point).distance_to(_planar(expected)) < 0.08:
			found = true
	assert(found, "Q did not cast at the crosshair")
	var tracks: Array[Node] = game.current_map.find_children("SpellFlight*", "Node3D", true, false)
	assert(tracks.any(func(flight: Node):
		return flight.get_meta("style", "") == "arc" and flight.has_node("ProjectileHead") and \
			Vector3(flight.get_meta("finish", Vector3.INF)).distance_to(expected + Vector3.UP * 0.19) < 0.09))
	_tick(0.66)
	assert(target.health < HP)
	return true

func _check_sand_rows(rows: Array, center: Vector3, pulses: int) -> void:
	assert(rows.size() == 3)
	var positions: Array[Vector2] = []
	for row: Dictionary in rows:
		assert(row.kind == "sandseal" and is_equal_approx(row.radius, 0.648))
		assert(is_equal_approx(row.duration, 1.0) and row.pulses == pulses and row.left > 0.0)
		positions.append(_planar(row.point))
	for offset: float in [-1.404, 0.0, 1.404]:
		var expected := _planar(center) + Vector2(0, offset)
		assert(positions.any(func(point: Vector2): return point.distance_to(expected) < 0.025))

func _owner_fields(frame: Dictionary, peer: int) -> Array:
	return frame.fields.filter(func(row: Dictionary): return int(row.owner) == peer)

func _place_member(actor: Arena.Fighter, point: Vector3) -> void:
	actor.position = point
	actor.desired = point

func _practice(point: Vector3) -> void:
	if game.in_trial:
		game.journal.travel_requested.emit("home")
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice" and game.practice == null)
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.qi = 100.0
	game.cooldowns.clear()
	_move(point, 0.0)

func _entry(point: Vector3, behavior := "practice", guardian := false) -> Dictionary:
	return {"offset": point - ORIGIN, "guardian": guardian, "display_name": "章法试靶", "health": HP, "behavior": behavior}

func _spawn(point: Vector3, behavior := "practice", guardian := false) -> Enemy:
	return game._spawn_foe(_entry(point, behavior, guardian), ORIGIN)

func _damage(victims: Array[Enemy], expected: Array) -> bool:
	for index in victims.size():
		var damage := HP - victims[index].health
		assert(damage == int(expected[index]), "Foe %d damage %d vs %s" % [index, damage, expected[index]])
	return true

func _tick(delta: float) -> void:
	game.spells.tick(game, delta)

func _move(point: Vector3, facing: float) -> void:
	game._teleport(point + Vector3.UP * 0.20, facing)

static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _search(name: String, query: String) -> void:
	var field := game.journal.find_child(name, true, false) as LineEdit
	assert(is_instance_valid(field) and field.is_visible_in_tree())
	field.text = query
	field.text_changed.emit(query)

func _has_label(query: String) -> bool:
	for item: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if item.is_visible_in_tree() and query in item.text:
			return true
	return false

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var input := InputEventKey.new()
		input.physical_keycode = key
		input.keycode = key
		input.pressed = down
		root.push_input(input)
