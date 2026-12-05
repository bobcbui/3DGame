extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const ORIGIN := Data.TRIAL
const HEALTH := 300
const LEVEL_ONE_MASTERY := 1.08

var profile_path := "user://cultivation_weapon_art_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(35).timeout.connect(func():
		_remove_save()
		push_error("Cultivation weapon art checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_setup())
	assert(_check_willow_arc())
	assert(_check_quake())
	assert(_check_spear_line())
	assert(_check_lethal_hook())
	assert(_check_deck_edge())
	assert(_check_river_bank())
	assert(_check_transition_cleanup())
	if DisplayServer.get_name() != "headless":
		assert(await _check_mouse_hook())
	assert(_check_new_weapon_arts())
	if DisplayServer.get_name() != "headless":
		assert(await _check_mouse_thrust())
	assert(await _check_weapon_loadouts())
	_remove_save()
	print("MORPH_CULTIVATION_WEAPON_ARTS_OK")
	quit()

func _setup() -> bool:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 17,
		"items": {"bamboo_flight": 1, "red_spear": 1}}, save_path) == OK)
	_open_session()
	var ids: Array[String] = ["willow_flurry", "mountain_quake", "spear_hook"]
	for index in ids.size():
		_assign_art(ids[index], index)
	assert(game.progress.slots.slice(0, 3) == ids)
	_press(KEY_B)
	_click("Slot_bamboo_flight_0")
	_click("Slot_red_spear_1")
	_press(KEY_ESCAPE)
	assert(game.progress.held_weapon().is_empty())
	return true

func _check_willow_arc() -> bool:
	_enter_practice()
	var targets: Array[Enemy] = [
		_spawn(Vector3(0, 0, -2.5)), _spawn(Vector3(2.1, 0, -2.4)),
		_spawn(Vector3(2.1, 0, -0.7)), _spawn(Vector3(0, 0, -4.17)),
		_spawn(Vector3(0, 0, 1.7)), _spawn(Vector3(4.8, 0, 3.5)),
	]
	game._cast_slot(0, ORIGIN + Vector3(0, 0, -5.5))
	assert(_check_health(targets, [14, 14, 0, 0, 0, 0]))
	assert(is_equal_approx(game.qi, 100.0 - float(Data.SKILLS.willow_flurry.cost)))
	_turn_and_move(ORIGIN + Vector3(4.3, 0, 3.1), PI)
	_press(KEY_Z)
	assert(game.progress.held_weapon() == "bamboo_flight")
	_tick(0.12)
	assert(_check_health(targets, [14, 14, 0, 0, 0, 0]))
	_tick(0.02)
	assert(_check_health(targets, [28, 28, 0, 0, 0, 0]))
	_tick(0.11)
	assert(_check_health(targets, [28, 28, 0, 0, 0, 0]))
	_tick(0.02)
	assert(_check_health(targets, [42, 42, 0, 0, 0, 0]))
	_tick(0.6)
	assert(_check_health(targets, [42, 42, 0, 0, 0, 0]))
	_enter_practice()
	var scaled_target := _spawn(Vector3(0, 0, -2.5))
	game._cast_slot(0, ORIGIN + Vector3(0, 0, -5.5))
	var damage := roundi(14.0 * float(Data.Equipment.weapon("bamboo_flight").skill_scale)
		* (1.0 + Data.SKILL_FAMILY_BONUS) * LEVEL_ONE_MASTERY)
	assert(scaled_target.health == HEALTH - damage)
	_press(KEY_B)
	_click("Use_bamboo_flight")
	_press(KEY_ESCAPE)
	assert(game.progress.held_weapon().is_empty())
	return true

func _check_quake() -> bool:
	_enter_practice()
	var targets: Array[Enemy] = [
		_spawn(Vector3(0, 0, -2.0), HEALTH, "thunder"),
		_spawn(Vector3(4.8, 0, 0), HEALTH, "thunder"),
		_spawn(Vector3(-5.4, 0, 0), HEALTH, "thunder"),
	]
	for foe in targets:
		foe.windup = 1.25
		foe._warnings[0].show()
	_press(KEY_E)
	assert(_check_health(targets, [0, 0, 0]) and targets[0].windup == 1.25)
	assert(is_equal_approx(game.qi, 100.0 - float(Data.SKILLS.mountain_quake.cost)))
	var fields := game.spells.field_snapshot()
	assert(fields.size() == 1 and fields[0].kind == "mountain_quake")
	assert((fields[0].point as Vector3).distance_to(ORIGIN) < 0.08 and is_equal_approx(float(fields[0].radius), 5.075))
	var warning := game.current_map.find_child("QuakeField", true, false) as Node3D
	assert(warning != null and warning.is_visible_in_tree())
	_turn_and_move(ORIGIN + Vector3(-6.1, 0, 0), PI)
	_tick(0.54)
	assert(_check_health(targets, [0, 0, 0]) and targets[0].windup == 1.25)
	_tick(0.02)
	assert(_check_health(targets, [54, 54, 0]))
	assert(game.spells.field_snapshot().is_empty() and not warning.is_visible_in_tree())
	for index in [0, 1]:
		assert(targets[index].windup == 0.0 and is_equal_approx(targets[index].recovery, 0.25))
		assert(not targets[index]._warnings[0].visible)
	assert(targets[2].windup == 1.25 and targets[2]._warnings[0].visible)
	_tick(0.7)
	assert(_check_health(targets, [54, 54, 0]))
	return true

func _check_spear_line() -> bool:
	_enter_practice()
	var targets: Array[Enemy] = [
		_spawn(Vector3(6.7, 0, 0)), _spawn(Vector3(3.5, 0, 1.18)),
		_spawn(Vector3(4.4, 0, 0.55)), _spawn(Vector3(-2.0, 0, 0)),
		_spawn(Vector3(8.35, 0, 0)), _spawn(Vector3(4.4, 0, 0.71)),
	]
	var foe := targets[2]
	var start := foe.position
	var expected := start.move_toward(ORIGIN, 3.15)
	game._cast_slot(2, ORIGIN + Vector3(5.7, 0, 0))
	assert(_check_health(targets, [0, 0, 29, 0, 0, 0]))
	assert(foe.position.distance_to(expected) < 0.08)
	assert(is_equal_approx(game.qi, 100.0 - float(Data.SKILLS.spear_hook.cost)))
	return true

func _check_lethal_hook() -> bool:
	_enter_practice()
	var dying := _spawn(Vector3(4.1, 0, 0), 20)
	var further := _spawn(Vector3(6.4, 0, 0))
	var start := dying.position
	game._cast_slot(2, ORIGIN + Vector3(6, 0, 0))
	assert(dying.health == 0 and dying not in game.enemies and dying.is_queued_for_deletion())
	assert(dying.position.is_equal_approx(start) and further.health == HEALTH)
	return true

func _check_deck_edge() -> bool:
	_enter_practice()
	var foe := _spawn(Vector3(6.6, 0, 0))
	var start := foe.position
	_turn_and_move(ORIGIN + Vector3(9.4, 0, 0), PI)
	game._cast_slot(2, ORIGIN + Vector3(3.0, 0, 0))
	var relative := foe.position - ORIGIN
	assert(foe.health == HEALTH - 29 and relative.x > 6.63)
	assert(Enemy.PLATFORM_BOUNDS.has_point(Vector2(relative.x, relative.z)))
	assert(absf(relative.y) < 0.08 and foe.position.distance_to(start) <= 3.17)
	return true

func _dry_bank() -> Vector2:
	# Find the dry edge of the current terrain before testing the pull across it.
	var here := Vector2(-28.0, -9.0)
	for sample in 40:
		var z := -9.0 - 0.25 * sample
		if Data.WeaponArts.is_submerged(Vector3(0, game.landscape.road_height_at(here.x, z), 0)):
			here.y = z + 1.0
			break
	return here

func _check_river_bank() -> bool:
	game.journal.travel_requested.emit("home")
	var here := _dry_bank()
	var bank := here - Vector2(0, 7.15)
	game._ground_teleport(bank, 0.0)
	game.cooldowns.clear()
	game.qi = 100.0
	var start := Vector3(here.x, game.landscape.road_height_at(here.x, here.y), here.y)
	var unchecked := start - Vector3(0, 0, 3.15)
	unchecked.y = game.landscape.road_height_at(unchecked.x, unchecked.z)
	assert(not Data.WeaponArts.is_submerged(start) and Data.WeaponArts.is_submerged(unchecked))
	var foe := game._spawn_foe({"offset": Vector3.ZERO, "guardian": false, "display_name": "岸边试靶",
		"health": HEALTH, "behavior": "practice"}, start)
	game._cast_slot(2, start)
	assert(foe.health == HEALTH - 29 and foe.position.z < start.z - 0.15)
	assert(not Data.WeaponArts.is_submerged(foe.position) and foe.position.z > unchecked.z)
	assert(is_equal_approx(foe.position.y, game.landscape.road_height_at(foe.position.x, foe.position.z)))
	return true

func _check_transition_cleanup() -> bool:
	_enter_practice()
	_spawn(Vector3(0, 0, -2.0))
	game._cast_slot(0, ORIGIN + Vector3(0, 0, -5))
	_press(KEY_E)
	_enter_practice()
	var foil := _spawn(Vector3(0, 0, -2.0))
	_tick(0.8)
	assert(foil.health == HEALTH)
	return true

func _check_mouse_hook() -> bool:
	_enter_practice()
	_press(KEY_X)
	assert(game.progress.held_weapon() == "red_spear")
	var foe := _spawn(Vector3(4.7, 0, 0))
	var pixel := game.camera.unproject_position(ORIGIN + Vector3(3.15, 0, 0))
	root.warp_mouse(pixel)
	await process_frame
	_press(KEY_R)
	var damage := roundi(29.0 * float(Data.Equipment.weapon("red_spear").skill_scale)
		* (1.0 + Data.SKILL_FAMILY_BONUS) * LEVEL_ONE_MASTERY)
	assert(foe.health == HEALTH - damage and absf((foe.position - ORIGIN).x - 1.55) < 0.10)
	return true

func _check_new_weapon_arts() -> bool:
	_enter_practice()
	var held := game.progress.held_weapon()
	if not held.is_empty():
		_press(KEY_B)
		_click("Use_" + held)
		_press(KEY_ESCAPE)
	assert(game.progress.held_weapon().is_empty())
	var ids: Array[String] = ["willow_retreat", "mountain_cleave", "spear_thrust", "tide_blade"]
	for index in ids.size():
		_assign_art(ids[index], index)
	assert(game.progress.slots.slice(0, 4) == ids)
	assert(_check_piercing_art("willow_retreat", 0, 0.0, 5.775, 0.77, 32))
	assert(game._location().distance_to(Vector2(ORIGIN.x - 3.325, ORIGIN.z)) < 0.08)
	assert(_check_retreat_edge())
	assert(_check_retreat_bank())
	assert(_check_airborne_retreat())
	assert(_check_cleave())
	assert(_check_piercing_art("spear_thrust", 2, -6.55, 11.725, 0.595, 41))
	assert(game._location().distance_to(Vector2(ORIGIN.x - 6.55, ORIGIN.z)) < 0.08)
	assert(_check_piercing_art("tide_blade", 3, -6.55, 10.85, 1.295, 42))
	assert(game._location().distance_to(Vector2(ORIGIN.x - 6.55, ORIGIN.z)) < 0.08)
	return true

func _check_piercing_art(id: String, slot: int, origin_x: float, reach: float, half_width: float, hit: int) -> bool:
	_enter_practice()
	var start := Vector3(origin_x, 0, 0)
	_turn_and_move(ORIGIN + start, 0.0)
	var foes: Array[Enemy] = [
		_spawn(start + Vector3(2.0, 0, half_width - 0.055)),
		_spawn(start + Vector3(reach - 0.075, 0, -half_width + 0.055)),
		_spawn(start + Vector3(2.5, 0, half_width + 0.065)),
		_spawn(start + Vector3(reach + 0.085, 0, 0)),
		_spawn(start + Vector3(-1.4, 0, 0)),
	]
	game._cast_slot(slot, ORIGIN + start + Vector3(4.0, 0, 0))
	assert(_check_health(foes, [hit, hit, 0, 0, 0]))
	assert(is_equal_approx(game.qi, 100.0 - float(Data.SKILLS[id].cost)))
	return true

func _check_retreat_edge() -> bool:
	_enter_practice()
	_turn_and_move(ORIGIN + Vector3(-7.25, 0, 0), 0.0)
	game._cast_slot(0, ORIGIN)
	var relative := game.player.position - ORIGIN
	assert(relative.x < -7.45 and Enemy.PLATFORM_BOUNDS.has_point(Vector2(relative.x, relative.z)))
	assert(absf(relative.z) < 0.08 and relative.y >= 0.0)
	return true

func _check_retreat_bank() -> bool:
	game.journal.travel_requested.emit("home")
	var bank := _dry_bank()
	game._ground_teleport(bank, 0.0)
	game.cooldowns.clear()
	game.qi = 100.0
	var unchecked := Vector3(bank.x, 0, bank.y - 3.325)
	unchecked.y = game.landscape.road_height_at(unchecked.x, unchecked.z)
	assert(Data.WeaponArts.is_submerged(unchecked))
	game._cast_slot(0, game.player.position + Vector3(0, 0, 4.0))
	var landing := game.player.position
	var surface := Vector3(landing.x, game.landscape.road_height_at(landing.x, landing.z), landing.z)
	assert(landing.z < bank.y - 0.15 and landing.z > unchecked.z)
	assert(not Data.WeaponArts.is_submerged(surface))
	return true

func _check_airborne_retreat() -> bool:
	_enter_practice()
	var foe := _spawn(Vector3(2.6, 0, 0))
	var aim := ORIGIN + Vector3(4.0, 0, 0)
	for pose: Vector2 in [Vector2(0.24, 1.5), Vector2(0.52, 0.0)]:
		var start := ORIGIN + Vector3.UP * pose.x
		game._teleport(start, 0.0)
		game.player.velocity.y = pose.y
		game._cast_slot(0, aim)
		assert(foe.health == HEALTH and game.player.position.is_equal_approx(start))
		assert(is_equal_approx(game.qi, 100.0) and not game.cooldowns.has("willow_retreat"))
	_turn_and_move(ORIGIN, 0.0)
	game._cast_slot(0, aim)
	assert(foe.health == HEALTH - 32 and game.player.position.x < ORIGIN.x - 3.20)
	return true

func _check_cleave() -> bool:
	_enter_practice()
	var foes: Array[Enemy] = [
		_spawn(Vector3(4.95, 0, 0.60)), _spawn(Vector3(3.1, 0, 3.45)),
		_spawn(Vector3(1.0, 0, 2.6)), _spawn(Vector3(5.19, 0, 0)),
		_spawn(Vector3(-1.4, 0, 0)),
	]
	game._cast_slot(1, ORIGIN + Vector3(4, 0, 0))
	assert(_check_health(foes, [62, 62, 0, 0, 0]))
	_tick(0.8)
	assert(_check_health(foes, [62, 62, 0, 0, 0]))
	return true

func _check_mouse_thrust() -> bool:
	_enter_practice()
	var foe := _spawn(Vector3(6.7, 0, 0))
	var original := foe.position
	var pixel := game.camera.unproject_position(ORIGIN + Vector3(3.15, 0, 0))
	root.warp_mouse(pixel)
	await process_frame
	_press(KEY_R)
	assert(foe.health == HEALTH - 41 and foe.position.is_equal_approx(original))
	return true

func _check_weapon_loadouts() -> bool:
	await _close_session()
	var ready: Array[String] = ["bamboo_flight", "red_spear", "falling_tide"]
	var original: Array[String] = ["willow_flurry", "mountain_quake", "spear_hook", "", "", "", ""]
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 17, "xp": 74,
		"items": {"bamboo_flight": 1, "red_spear": 1, "falling_tide": 1, "thunder_spike": 1},
		"weapon_slots": ready, "active_weapon_slot": 0, "slots": original}, save_path) == OK)
	_open_session()
	assert(game.progress.held_weapon() == "bamboo_flight")
	assert(game.progress.slots.slice(0, 3) == original.slice(0, 3))
	assert(game.progress.slots.slice(3) == Data.STARTER_ARTS.slice(3))
	_assign_art("willow_retreat", 0)
	_press(KEY_X)
	assert(_has_loadout("red_spear", "willow_retreat"))
	_assign_art("spear_thrust", 0)
	_press(KEY_C)
	assert(_has_loadout("falling_tide", "spear_thrust"))
	_assign_art("tide_blade", 0)
	_press(KEY_Z)
	assert(_has_loadout("bamboo_flight", "willow_retreat"))
	assert(_check_realm_weapon_lock(ready))
	assert(_check_practice_loadout(ready))
	assert(_check_ground_weapon_lock(ready))
	await _close_session()
	_open_session()
	assert(int(Profile.read_record(save_path).version) >= 18 and game.progress.xp == 74)
	assert(_has_loadout("red_spear", "spear_thrust") and game.progress.weapon_slots == ready)
	_press(KEY_C)
	assert(_has_loadout("falling_tide", "tide_blade"))
	_press(KEY_Z)
	assert(_has_loadout("bamboo_flight", "willow_retreat"))
	_press(KEY_B)
	_click("Use_bamboo_flight")
	_press(KEY_ESCAPE)
	assert(game.progress.held_weapon().is_empty())
	_assign_art("willow_flurry", 0)
	_press(KEY_Z)
	assert(_has_loadout("bamboo_flight", "willow_retreat"))
	_press(KEY_B)
	_click("Use_bamboo_flight")
	_press(KEY_ESCAPE)
	assert(_has_loadout("", "willow_flurry"))
	return true

func _check_realm_weapon_lock(ready: Array[String]) -> bool:
	_press(KEY_G)
	_click("RealmSelect_sand")
	_click("RealmMode_sand_normal")
	assert(game.in_trial and game.active_realm == "sand")
	_press(KEY_E)
	var quake_left := float(game.cooldowns.get("mountain_quake", 0.0))
	var qi_left := game.qi
	assert(quake_left > 0.0 and qi_left < 100.0)
	_press(KEY_X)
	assert(_has_loadout("red_spear", "spear_thrust"))
	_press(KEY_C)
	assert(_has_loadout("falling_tide", "tide_blade"))
	_press(KEY_B)
	assert(_unavailable("Use_bamboo_flight") and _unavailable("Use_falling_tide"))
	assert(_unavailable("Use_thunder_spike") and _unavailable("Slot_thunder_spike_0"))
	assert(_unavailable("Slot_red_spear_2"))
	game.journal.item_requested.emit("bamboo_flight")
	game.journal.item_requested.emit("falling_tide")
	game.journal.item_requested.emit("thunder_spike")
	game.journal.loadout_requested.emit("weapon", "thunder_spike", 0)
	game.journal.loadout_requested.emit("weapon", "red_spear", 2)
	assert(_has_loadout("falling_tide", "tide_blade") and game.progress.weapon_slots == ready)
	_press(KEY_ESCAPE)
	_press(KEY_Z)
	assert(_has_loadout("bamboo_flight", "willow_retreat"))
	_press(KEY_X)
	assert(_has_loadout("red_spear", "spear_thrust"))
	_press(KEY_E)
	assert(is_equal_approx(game.qi, qi_left) and is_equal_approx(float(game.cooldowns.mountain_quake), quake_left))
	return true

func _check_practice_loadout(ready: Array[String]) -> bool:
	_enter_practice()
	_press(KEY_B)
	_click("Slot_thunder_spike_0")
	_click("Use_thunder_spike")
	_press(KEY_ESCAPE)
	assert(_has_loadout("thunder_spike", "spear_thrust"))
	_assign_art("mountain_cleave", 0)
	_press(KEY_X)
	assert(_has_loadout("red_spear", "spear_thrust"))
	_press(KEY_Z)
	assert(_has_loadout("thunder_spike", "mountain_cleave"))
	_press(KEY_X)
	_press(KEY_B)
	_click("Slot_bamboo_flight_0")
	_press(KEY_ESCAPE)
	assert(game.progress.weapon_slots == ready)
	_press(KEY_Z)
	assert(_has_loadout("bamboo_flight", "willow_retreat"))
	_press(KEY_B)
	_click("Use_thunder_spike")
	assert(_has_loadout("thunder_spike", "mountain_cleave"))
	_click("Use_bamboo_flight")
	assert(_has_loadout("bamboo_flight", "willow_retreat") and game.progress.weapon_slots == ready)
	_press(KEY_ESCAPE)
	_press(KEY_X)
	assert(_has_loadout("red_spear", "spear_thrust"))
	game.journal.travel_requested.emit("home")
	return true

func _check_ground_weapon_lock(ready: Array[String]) -> bool:
	assert(not game.in_trial and _has_loadout("red_spear", "spear_thrust"))
	game._ground_teleport(Vector2(0, 25), 0.0)
	_press(KEY_B)
	assert(not _unavailable("Use_thunder_spike"))
	_press(KEY_ESCAPE)
	var point := game.player.position + Vector3(1.1, 0, 0)
	var foe := game._spawn_foe({"offset": Vector3.ZERO, "guardian": false, "display_name": "野外试靶",
		"health": HEALTH, "behavior": "practice"}, point)
	_press(KEY_J)
	assert(foe.health == HEALTH - roundi(float(Data.Equipment.weapon("red_spear").damage) * 1.05 * LEVEL_ONE_MASTERY))
	_press(KEY_B)
	assert(_unavailable("Use_thunder_spike") and _unavailable("Use_red_spear"))
	game.journal.item_requested.emit("thunder_spike")
	game.journal.loadout_requested.emit("weapon", "thunder_spike", 0)
	assert(_has_loadout("red_spear", "spear_thrust") and game.progress.weapon_slots == ready)
	_press(KEY_ESCAPE)
	_press(KEY_C)
	assert(_has_loadout("falling_tide", "tide_blade"))
	_press(KEY_X)
	game.enemies.erase(foe)
	foe.queue_free()
	for step in 58:
		game._physics_process(0.1)
	_press(KEY_B)
	assert(_unavailable("Use_thunder_spike"))
	_press(KEY_ESCAPE)
	for step in 5:
		game._physics_process(0.1)
	_press(KEY_B)
	assert(not _unavailable("Use_thunder_spike"))
	_press(KEY_ESCAPE)
	return true

func _has_loadout(weapon: String, art: String) -> bool:
	var build := game._combat_build()
	return game.progress.held_weapon() == weapon and game.progress.slots[0] == art \
		and build.weapon == weapon and build.slots[0] == art

func _unavailable(name: String) -> bool:
	_select_bag_item(name)
	var button := game.journal.page_content.find_child(name, true, false) as Button
	return button == null or button.disabled or not button.is_visible_in_tree()

func _open_session() -> void:
	game = Session.new()
	game.name = "WeaponArtTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "校验兵诀"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)

func _close_session() -> void:
	var previous := game
	previous.queue_free()
	await previous.tree_exited

func _assign_art(id: String, index: int) -> void:
	assert(game.progress.learned(id) and game.progress.skill_level(id) == 1)
	_press(KEY_K)
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	assert(game.journal.active_page == "skills" and search != null)
	search.text = Data.SKILLS[id].name
	search.text_changed.emit(search.text)
	_click("Slot_%s_%d" % [id, index])
	_press(KEY_ESCAPE)

func _enter_practice() -> void:
	if game.in_trial:
		game.journal.travel_requested.emit("home")
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice")
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.qi = 100.0
	game.cooldowns.clear()
	_turn_and_move(ORIGIN, 0.0)

func _turn_and_move(point: Vector3, facing: float) -> void:
	game._teleport(point + Vector3.UP * 0.24, facing)

func _spawn(offset: Vector3, life := HEALTH, behavior := "practice") -> Enemy:
	return game._spawn_foe({"offset": offset, "guardian": false, "display_name": "武技测试靶",
		"health": life, "behavior": behavior}, ORIGIN)

func _check_health(targets: Array[Enemy], damage: Array) -> bool:
	for index in targets.size():
		var foe := targets[index]
		assert(foe.health == HEALTH - int(damage[index]), "Target %d health %d after expected damage %d" %
			[index, foe.health, damage[index]])
	return true

func _tick(delta: float) -> void:
	game.spells.tick(game, delta)

func _select_bag_item(name: String) -> void:
	if game.journal.active_page == "bag" and (name.begins_with("Slot_") or name.begins_with("Use_")):
		var id := name.trim_prefix("Use_") if name.begins_with("Use_") else name.trim_prefix("Slot_").rsplit("_", true, 1)[0]
		var item := game.journal.page_content.find_child("BagItem_" + id, true, false) as Button
		assert(item != null)
		item.pressed.emit()

func _click(name: String) -> void:
	_select_bag_item(name)
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and button.is_visible_in_tree() and not button.disabled, "Cannot click " + name)
	button.pressed.emit()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _remove_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
