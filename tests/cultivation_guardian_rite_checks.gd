extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ZONE_COUNTS := {
	"thunder": [1, 3], "grove": [1, 2], "tide": [3, 5], "sand": [2, 3],
	"bell": [2, 3], "mirror": [2, 3], "kiln": [2, 3], "loom": [4, 5],
	"pine_camp": [1, 2], "trial": [1, 2],
}
const FOCUS := Vector3(0, 0, 2.45)
const OFF_DECK := Vector3(15, 0, 0)

var game: Session

func _initialize() -> void:
	create_timer(50).timeout.connect(func():
		push_error("Cultivation guardian rite checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "守关试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(_check_geometry())
	assert(await _check_default_realms_and_help())
	assert(_check_lantern_guard_and_union())
	assert(await _check_dodge())
	assert(_check_interrupt())
	assert(await _check_shared_rite())
	print("MORPH_CULTIVATION_GUARDIAN_RITES_OK")
	quit()

func _check_default_realms_and_help() -> bool:
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.realm_clears.is_empty())
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "逆晷六针"
	search.text_changed.emit(search.text)
	assert(_help_includes("交叉砂线") and _help_includes("六向交叉"))
	_press(KEY_ESCAPE)
	for id: String in ZONE_COUNTS:
		_enter(id)
		if id == Data.PINE_CAMP:
			_place(Data.PINE_CAPTIVE)
			_press(KEY_F)
			assert(game.pine_route == "rescue")
		var foe := _isolate_guardian()
		var kind: String = {Data.PINE_CAMP: "pine_fire", "trial": "stone_guard"}.get(id, id)
		assert(foe.rite_kind == kind and is_equal_approx(foe.rite_left, 0.55))
		foe.position = Data.TRIAL
		var focus := Data.TRIAL + FOCUS
		foe.tick(0.54, Data.TRIAL + OFF_DECK)
		assert(foe.rite_phase == 0 and foe.windup == 0.0)
		foe.tick(0.02, focus)
		assert(_check_warning(foe, kind, 1, ZONE_COUNTS[id][0]))
		# Damage can change the next phase, but never the shape already shown to the player.
		var shown := foe._active_hazards.duplicate(true)
		game._hit(foe, ceili(foe.health * 0.5))
		foe.tick(0.04, focus + Vector3.RIGHT * 2.4)
		assert(foe.rite_phase == 1 and foe._active_hazards == shown)
		foe.interrupt_attack()
		assert(foe.rite_phase == 0 and foe._active_hazards.is_empty() and not foe._hazard_marker.visible)
		foe.tick(2.05, focus)
		assert(_check_warning(foe, kind, 2, ZONE_COUNTS[id][1]))
		await process_frame
		assert(foe._hazard_marker.is_visible_in_tree())
		game._leave_trial()
		assert(not game.in_trial and foe.is_queued_for_deletion())
	_enter_special_realms()
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.realm_clears.is_empty())
	return true

func _enter_special_realms() -> void:
	_enter("frost")
	var wolf := game.realm_guardian
	assert(game.frost_mechanics != null and wolf.rite_kind.is_empty())
	_enter("bell")
	assert(game.bell_mechanics != null and game.realm_guardian.rite_kind == "bell")
	game._leave_trial()

func _check_geometry() -> bool:
	var origin := Data.TRIAL
	var target := origin + FOCUS
	var heading := Vector2.DOWN
	var storm := Rites.zones("thunder", 2, origin, heading, target)
	assert(_coverage(storm, target) == 1 and _coverage(storm, target + Vector3.RIGHT * 2.088) == 1)
	assert(_coverage(storm, target + Vector3.RIGHT * 1.05) == 0)
	var roots := Rites.zones("grove", 2, origin, heading, target)
	assert(_coverage(roots, origin) == 0 and _coverage(roots, origin + Vector3.RIGHT * 1.4) == 1)
	assert(_coverage(roots, origin + Vector3.RIGHT * 3.2) == 0 and _coverage(roots, origin + Vector3.RIGHT * 4.0) == 1)
	var mirrors := Rites.zones("mirror", 2, origin, heading, target)
	assert(_coverage(mirrors, target) == 2 and _coverage(mirrors, origin - FOCUS) == 2)
	assert(_coverage(mirrors, origin) == 1 and _coverage(mirrors, origin + Vector3.RIGHT * 0.4) == 0)
	return true

func _check_lantern_guard_and_union() -> bool:
	_enter("sand", "lantern")
	var foe := _isolate_guardian()
	foe.position = Data.TRIAL
	_place(Vector3.BACK * 0.96)
	var ordinary: Array[int] = []
	var rites: Array[int] = []
	foe.hazards_struck.connect(func(_zones, damage): ordinary.append(damage))
	foe.rite_struck.connect(func(_zones, damage): rites.append(damage))
	foe.tick(0.01, game.player.position)
	assert(foe.windup > 0.0 and foe.rite_phase == 0 and game.oath_lit)
	var starting_health := game.health
	foe.tick(foe.windup + 0.01, game.player.position)
	assert(ordinary.size() == 1 and rites.is_empty())
	assert(ordinary[0] == Rites.basic("sand").damage and game.health == starting_health - Data.Frontier.hit_damage(ordinary[0], foe.level, game.progress.rank_index() + 1) and game.oath_lit)
	foe.recovery = 0.0
	foe.rite_left = 0.55
	game._hit(foe, ceili(foe.health * 0.5))
	_place(FOCUS)
	foe.tick(0.56, game.player.position)
	assert(_check_warning(foe, "sand", 2, 3))
	assert(_coverage(foe._active_hazards, game.player.position) == 3)
	_press(KEY_E)
	assert(game.ward_health == 30.0)
	var health_before_rite := game.health
	var damage := int(Rites.spec("sand", 2).damage)
	var shown := foe._active_hazards.duplicate(true)
	foe.tick(foe.windup + 0.01, game.player.position)
	assert(rites == [damage] and ordinary.size() == 1)
	assert(game.health == health_before_rite and game.ward_health == 30.0 - Data.Frontier.hit_damage(damage, foe.level, game.progress.rank_index() + 1) and not game.oath_lit)
	assert(foe.rite_afterglow > 0.0 and foe._active_hazards == shown)
	foe.tick(0.30, game.player.position)
	assert(rites == [damage] and foe.rite_phase == 0 and not foe._hazard_marker.visible)
	_claim(foe)
	assert(game.progress.realm_clears.sand == 1 and game.progress.oath_wins("sand", "lantern") == 0)
	game._leave_trial()
	return true

func _check_dodge() -> bool:
	_enter("sand", "lantern")
	var foe := _prepare_second_phase()
	var shown := foe._active_hazards.duplicate(true)
	_place(FOCUS + Vector3.RIGHT * 2.1)
	assert(_coverage(shown, game.player.position) == 0)
	foe.tick(0.10, game.player.position)
	assert(foe._active_hazards == shown)
	_place(FOCUS)
	foe.tick(foe.windup - 0.015, game.player.position)
	assert(foe.windup > 0.0 and foe.rite_afterglow == 0.0)
	await physics_frame
	await physics_frame
	game.cooldowns.erase("dash")
	var hp := game.health
	_press(KEY_Q)
	assert(game.dash_left > 0.0)
	game._physics_process(0.025)
	assert(foe.rite_afterglow > 0.0 and _coverage(shown, game.player.position) >= 1)
	assert(game.health == hp and game.oath_lit)
	_claim(foe)
	assert(game.progress.realm_clears.sand == 2 and game.progress.oath_wins("sand", "lantern") == 1)
	game._leave_trial()
	return true

func _check_interrupt() -> bool:
	_enter("sand")
	var foe := _prepare_second_phase()
	game.progress.learn("mountain_quake")
	_press(KEY_K)
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	assert(search != null)
	search.text = Data.SKILLS.mountain_quake.name
	search.text_changed.emit(search.text)
	_click("Slot_mountain_quake_3")
	_press(KEY_ESCAPE)
	var hits: Array[int] = []
	foe.rite_struck.connect(func(_zones, damage): hits.append(damage))
	var hp := game.health
	var boss_health := foe.health
	_press(KEY_1)
	assert(foe.windup > 0.0 and foe.health == boss_health)
	game.spells.tick(game, 0.56)
	assert(foe.health < boss_health and foe.windup == 0.0)
	assert(foe.rite_phase == 0 and foe.rite_left > 1.0 and foe.rite_afterglow == 0.0)
	assert(foe._active_hazards.is_empty() and not foe._hazard_marker.visible)
	foe.tick(1.08, game.player.position)
	assert(hits.is_empty() and game.health == hp and foe.rite_phase == 0)
	game._leave_trial()
	return true

func _check_shared_rite() -> bool:
	var arena := Arena.new()
	arena.setup("sand", "lantern", 1)
	root.add_child(arena)
	var full := float(Data.health_cap(0, {}))
	for id in [1, 2, 3]:
		assert(arena.join(id, {"health": full}))
	var foe := arena._guardian
	for helper: Enemy in arena.combat_enemies():
		if helper != foe:
			arena.hit_enemy(helper, 9999)
	foe.position = Data.TRIAL
	foe.health = floori(foe.health * 0.5)
	var target := Data.TRIAL + FOCUS
	var outside := target + Vector3.RIGHT * 2.1
	_place_member(arena.actors[1], target + Vector3.BACK * 1.40)
	_place_member(arena.actors[2], target)
	_place_member(arena.actors[3], outside)
	foe.rite_left = 0.01
	arena.tick(0.02)
	assert(_check_warning(foe, "sand", 2, 3))
	var snapshot: Dictionary = arena.snapshot().enemies[0]
	assert(snapshot.rite_name == foe.rite_name and snapshot.rite_phase == 2 and snapshot.rite_afterglow == 0.0)
	assert(snapshot.hazards == foe._active_hazards and _coverage(snapshot.hazards, target) == 3)
	assert(_coverage(snapshot.hazards, outside) == 0)
	for strip: Dictionary in snapshot.hazards:
		assert((strip.origin as Vector3).is_equal_approx(target), "Rite did not select the nearest peer")
	_place_member(arena.actors[1], target + Vector3.RIGHT * 0.14)
	assert(_coverage(snapshot.hazards, arena.actors[1].position) == 3)
	arena.tick(foe.windup + 0.03)
	var damage := float(Rites.spec("sand", 2).damage)
	var after := arena.snapshot()
	assert(float(after.enemies[0].rite_afterglow) > 0.0 and after.enemies[0].hazards == snapshot.hazards)
	for actor: Dictionary in after.participants:
		var caught: bool = actor.id != 3
		assert(actor.health == full - (damage if caught else 0.0) and actor.lantern == (not caught))
	arena.tick(0.37)
	assert(arena.actors[1].health == full - damage and arena.actors[2].health == full - damage)
	assert(arena.snapshot().enemies[0].hazards.is_empty())
	arena.queue_free()
	await arena.tree_exited
	return true

func _check_warning(foe: Enemy, kind: String, phase: int, zone_count: int) -> bool:
	var spec := Rites.spec(kind, phase)
	return foe.rite_phase == phase and foe.rite_afterglow == 0.0 and foe.rite_name == spec.name \
		and is_equal_approx(foe.windup, spec.time) and foe._active_hazards.size() == zone_count \
		and is_instance_valid(foe._hazard_marker) and foe._hazard_marker.visible

func _prepare_second_phase() -> Enemy:
	var foe := _isolate_guardian()
	foe.position = Data.TRIAL
	game._hit(foe, ceili(foe.health * 0.5))
	_place(FOCUS)
	foe.tick(0.56, game.player.position)
	assert(_check_warning(foe, "sand", 2, 3))
	return foe

func _isolate_guardian() -> Enemy:
	var guardian := game.realm_guardian
	if not is_instance_valid(guardian):
		for candidate: Enemy in game.enemies:
			if candidate.guardian:
				guardian = candidate
				break
	assert(is_instance_valid(guardian), "No guardian in " + game.active_realm)
	for helper: Enemy in game.enemies.duplicate():
		if helper != guardian:
			game._hit(helper, 9999)
	assert(game.enemies.size() == 1)
	return guardian

func _coverage(zones: Array, point: Vector3) -> int:
	var hits := 0
	for zone: Dictionary in zones:
		if Enemy.contains_hazard(zone, point):
			hits += 1
	return hits

func _place_member(actor: Arena.Fighter, point: Vector3) -> void:
	actor.position = point
	actor.desired = point

func _enter(realm: String, mode := "normal") -> void:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	_click("RealmSelect_" + realm)
	if mode != "normal":
		_click("RealmRule_" + mode)
	_click("RealmMode_%s_%s" % [realm, mode])
	assert(game.in_trial and game.active_realm == realm and game.oath_id == ("" if mode == "normal" else mode))

func _help_includes(text: String) -> bool:
	for item: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if item.visible and text in item.text:
			return true
	return false

func _claim(foe: Enemy) -> void:
	game._hit(foe, 9999)
	assert(is_instance_valid(game.oath_chest))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.12, 0.0)
	_press(KEY_F)
	assert(game.oath_chest == null)

func _place(offset: Vector3) -> void:
	game._teleport(Data.TRIAL + offset + Vector3.UP * 0.12, 0.0)

func _click(id: String) -> void:
	var button := game.journal.page_content.find_child(id, true, false) as Button
	assert(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Unavailable " + id)
	button.pressed.emit()

func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		root.push_input(event)
