extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Wild := preload("res://games/cultivation/cultivation_wild_arena.gd")
const ORIGIN := Data.TRIAL
const CAMP := "station_camp_01"
const SLOTS := ["springwell", "mountain_quake", "guard", "starfall", "", "", ""]
const STEP := 0.05
const DUE := 0.025
const LATER := 0.075
const HP := 500

func _initialize() -> void:
	create_timer(40.0, true, false, true).timeout.connect(func():
		push_error("Cultivation combat order checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _check_solo())
	assert(_check_coop())
	assert(_check_wild())
	await process_frame
	print("MORPH_CULTIVATION_COMBAT_ORDER_OK")
	quit()

func _check_solo() -> bool:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "时序试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	for slot in range(4):
		assert(game.progress.learn(SLOTS[slot]))
	for slot in range(4):
		assert(game.progress.assign(SLOTS[slot], slot))
	for windup: float in [DUE, LATER]:
		game._choose_realm("sand", "")
		for foe: Enemy in game.enemies:
			foe.queue_free()
		game.enemies.clear()
		game.realm_guardian = null
		game._teleport(ORIGIN + Vector3.UP * 0.2, 0.0)
		game.cooldowns.clear()
		game.qi = 100.0
		game.health = game.progress.max_health()
		var foe := game._spawn_foe(_entry(Vector3.FORWARD), ORIGIN)
		_prepare_step(game, game._cast_slot, ORIGIN, foe, windup)
		game.combat_feedback.clear()
		game._physics_process(STEP)
		var expected := ["player_damage/16", "heal/12", "enemy_damage/54"] if windup == DUE else ["enemy_damage/54"]
		assert(_local_marks(game) == expected, "Solo feedback order was %s" % [_local_marks(game)])
		assert(_step_result(game, foe, game.progress.max_health(), 16, windup == DUE))
		game._leave_trial()
	game.queue_free()
	await game.tree_exited
	return true

func _check_coop() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "", 4701)
	root.add_child(arena)
	var original := arena.combat_enemies()
	var lead := arena._spawn(_entry(Vector3.FORWARD))
	for foe: Enemy in original:
		arena._remove_foe(foe)
	assert(arena.join(1, _build()))
	var actor: Arena.Fighter = arena.actors[1]
	actor.position = ORIGIN
	actor.desired = ORIGIN
	var cast := func(slot: int, point: Vector3): assert(arena.attack(1, slot, point))
	_prepare_step(actor, cast, ORIGIN, lead, DUE)
	var initial := _frame_marks(arena.snapshot()).size()
	arena.tick(STEP)
	assert(_step_result(actor, lead, actor.health_cap, 16, true))
	var marks := _frame_marks(arena.snapshot()).slice(initial)
	assert(marks == ["player_damage/16", "heal/12", "enemy_damage/54"], "Arena feedback order was %s" % [marks])

	# Cross inward under normal AI movement during the same step as the first star pulse.
	actor.cooldowns.clear()
	actor.spells.clear()
	actor.qi = 100.0
	var radius := float(Data.SKILLS.starfall.radius)
	var mover := arena._spawn(_entry(Vector3.RIGHT * (radius + 0.035)))
	assert(mover.position.distance_to(actor.position) > radius)
	assert(arena.attack(1, 3, ORIGIN))
	actor.spells.tick(actor, 0.52)
	assert(mover.health == HP)
	arena.tick(STEP)
	assert(mover.position.distance_to(actor.position) < radius and mover.health == HP - 34)

	actor.cooldowns.clear()
	actor.spells.clear()
	actor.qi = 100.0
	actor.health = actor.health_cap
	lead.health = HP
	_prepare_step(actor, cast, ORIGIN, lead, DUE)
	actor.health = 4.0
	var prior := _frame_marks(arena.snapshot()).size()
	arena.tick(STEP)
	assert(actor.health == 0.0 and lead.health == HP and actor.spells.field_snapshot().is_empty())
	assert(arena.closed and not arena.chest, "A fallen last participant left the realm open")
	assert(_frame_marks(arena.snapshot()).slice(prior) == ["player_damage/4"])
	arena.queue_free()
	return true

func _check_wild() -> bool:
	var wild := Wild.new()
	root.add_child(wild)
	var height := func(_x: float, _z: float) -> float: return 0.0
	wild.setup(height)
	var camp: Vector2 = Data.Stations.CAMPS[CAMP].point
	var center := Vector3(camp.x, 0.0, camp.y) + Vector3.BACK * 1.4
	wild.sync_actor(1, {"world": true, "point": center, "facing": 0.0}, _build())
	var actor: Wild.Hunter = wild.actors[1]
	wild.tick(0.005)
	var lead: Enemy
	for foe: Enemy in wild.combat_enemies():
		foe.recovery = 50.0
		if foe.station_camp == CAMP and foe.station_member == 0:
			lead = foe
	assert(is_instance_valid(lead))
	lead.health = HP
	lead.position = center + Vector3.FORWARD
	_prepare_step(actor, func(slot: int, point: Vector3): assert(wild.attack(1, slot, point)), center, lead, DUE)
	wild.tick(STEP)
	assert(_step_result(actor, lead, actor.health_cap, 14, true))
	var marks := _frame_marks(wild.snapshot(1))
	assert(marks.size() >= 3 and marks.slice(0, 3) == ["player_damage/14", "heal/12", "enemy_damage/54"],
		"Wild feedback order was %s" % [marks])
	wild.queue_free()
	return true

func _prepare_step(actor, cast: Callable, point: Vector3, foe: Enemy, windup: float) -> void:
	cast.call(0, point)
	actor.spells.tick(actor, 0.47)
	cast.call(1, point)
	actor.spells.tick(actor, 0.51)
	assert(foe.health == HP, "Delayed art struck before its scheduled step")
	cast.call(2, point)
	assert(is_equal_approx(actor.spells.guard_left, 2.8))
	actor.spells.guard_left = DUE
	foe.recovery = 0.0
	foe.windup = 0.0
	foe.tick(0.005, point)
	assert(foe.windup > 0.0, "The attacker did not begin a real windup")
	foe.windup = windup

func _step_result(actor, foe: Enemy, cap: float, damage: int, strike_due: bool) -> bool:
	var expected := cap - damage + 12.0 if strike_due else cap
	assert(is_zero_approx(actor.spells.guard_left), "Guard survived the step where it expired")
	assert(is_equal_approx(actor.health, expected), "Expected %s actual %s after strike and pulse" % [expected, actor.health])
	assert(foe.health == HP - 54 and is_zero_approx(foe.windup))
	assert(foe.recovery > 1.6 if strike_due else is_equal_approx(foe.recovery, 0.25))
	return true

func _frame_marks(frame: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for row: Dictionary in frame.effects:
		if row.has("feedback"):
			result.append("%s/%d" % [row.feedback, row.amount])
	return result

func _local_marks(game: Session) -> Array[String]:
	var result: Array[String] = []
	for mark: Node in game.combat_feedback.get_children():
		if not mark.is_queued_for_deletion() and mark.has_meta("kind"):
			result.append("%s/%d" % [mark.get_meta("kind"), mark.get_meta("amount")])
	return result

func _entry(offset: Vector3) -> Dictionary:
	return {"offset": offset, "guardian": false, "display_name": "时序试靶", "health": HP, "behavior": ""}

func _build() -> Dictionary:
	return {"weapon": "", "slots": SLOTS.duplicate(), "health": 190}
