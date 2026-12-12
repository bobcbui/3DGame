extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Atlas := preload("res://games/cultivation/cultivation_map.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const World := preload("res://games/cultivation/cultivation_world.gd")
const FerryView := preload("res://games/cultivation/cultivation_ferry_view.gd")
const Journey := Data.Journey
const RoadEvent := preload("res://games/cultivation/cultivation_road_event.gd")

var profile_path := "user://cultivation_check_%d.json" % OS.get_process_id()
var path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(path)
		push_error("Cultivation checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(Profile.write_record({
		"format": Progress.FORMAT, "version": 1, "slots": ["restore", "seal", "spark"], "knows_seal": true
	}, path) == OK)
	var legacy := Progress.new(path)
	assert(legacy.slots == ["dash", "barrier", "gust", "restore", "seal", "spark", "fan"])
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 2, "stage": 3, "items": {"manual": 1}}, path) == OK)
	var former_study := Progress.new(path)
	assert(former_study.stage == Data.Quest.TRIAL and former_study.learned("seal") and former_study.count("manual") == 1)
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 2, "stage": 7}, path) == OK)
	var former_clear := Progress.new(path)
	assert(former_clear.realm_clears.trial == 1 and former_clear.count("bronze_oracle") == 1)
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 3, "items": {"blade": 1}, "sword_equipped": true}, path) == OK)
	var former_weapon := Progress.new(path)
	assert(former_weapon.held_weapon() == "blade" and former_weapon.weapon_slots == ["blade", "", ""])
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 4, "slots": former_weapon.slots}, path) == OK)
	var former_art := Progress.new(path)
	assert(former_art.slots == former_weapon.slots and former_art.learned("iron_body") and not former_art.learned("ember_shot") and former_art.max_health() == 190)
	assert(former_art.remaining_skill_points() == Progress.STARTING_SKILL_POINTS)
	assert(Profile.write_record({
		"format": Progress.FORMAT, "version": 5, "realm_clears": {"trial": 2}, "items": {"pill": 2},
	}, path) == OK)
	var former_realm := Progress.new(path)
	assert(former_realm.realm_clears.trial == 2 and former_realm.oath_wins("trial", "sealed") == 0)
	assert(former_realm.equipped_mantle.is_empty() and former_realm.count("sealed_mantle") == 0)
	assert(DirAccess.remove_absolute(path) == OK)

	assert(await _check_oaths())
	assert(await _check_pine_camp())
	assert(await _check_open_arts())
	assert(await _check_waypoints())
	assert(await _check_river_journey())
	assert(await _check_city_travel())
	assert(await _check_open_world())
	_open_session()
	for frame in 35:
		await physics_frame
	assert(game.player.is_on_floor())
	assert(game.character.settings == game.character_data)
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

	_at(Data.GUIDE)
	_press(KEY_E)
	assert(game.progress.stage == Data.Quest.ARRIVAL)
	_press(KEY_F)
	assert(game.progress.stage == Data.Quest.DEWDROPS)
	assert(game.journal.active_page == "dialogue")
	_press(KEY_E)
	assert(game.journal.active_page == "dialogue")
	_press(KEY_F)
	for point: Vector2 in Data.HERBS:
		_at(point)
		_press(KEY_F)
		_press(KEY_F)
	assert(game.progress.stage == Data.Quest.REPORT)
	assert(game.progress.count("dew") == 3)
	assert(not game.landscape.herbs[0].visible)
	_at(Data.GUIDE)
	_press(KEY_F)
	_press(KEY_F)
	assert(game.progress.count("dew") == 0 and game.progress.count("manual") == 1)

	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	assert(_click_named(game.journal.page_content, "BagItem_manual"))
	var study := _find_button(game.journal.page_content, "参悟")
	assert(study != null)
	study.pressed.emit()
	assert(game.progress.learned("seal") and game.progress.count("manual") == 0)
	assert(game.progress.slots == Data.STARTER_ARTS)
	_press(KEY_ESCAPE)
	_check_skill_keys()
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	game.journal.slot_requested.emit("dash", 0)
	game.journal.slot_requested.emit("barrier", 2)
	game.journal.slot_requested.emit("spark", 3)
	game.journal.slot_requested.emit("seal", 1)
	game.journal.slot_requested.emit("restore", 6)
	_press(KEY_ESCAPE)
	game.health = game.progress.max_health()
	game.qi = 100
	game.cooldowns.clear()

	_at(Data.GATE)
	_press(KEY_F)
	assert(game.in_trial and game.enemies.size() == 3)
	for frame in 29:
		await physics_frame
	assert(game.player.is_on_floor())
	var foe := game._closest_enemy(8.0)
	assert(foe != null)
	var initial := foe.health
	_press(KEY_1)
	assert(foe.health == initial - 32 and game.qi < 100)
	initial = foe.health
	_press(KEY_1)
	assert(foe.health == initial)
	game._enemy_strike(game.player.position, 3.0, 40)
	_press(KEY_5)
	assert(game.health == game.progress.max_health() and game.progress.count("pill") == 1)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.progress.stage == Data.Quest.TRIAL)
	_at(Data.GATE)
	_press(KEY_F)
	assert(game.in_trial and game.enemies.size() == 3)
	for i in 12:
		if game.enemies.is_empty():
			break
		game._teleport(game.enemies[0].position + Vector3(0, 0, 0.85), 0.0)
		game.cooldowns.clear()
		game.qi = 100
		_press(KEY_E)
	assert(game.progress.stage == Data.Quest.RETURN)
	assert(game.enemies.is_empty() and game.progress.count("stone") == 1)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)
	_at(Data.GUIDE)
	_press(KEY_F)
	_press(KEY_F)
	assert(game.progress.stage == Data.Quest.COMPLETE)
	assert(game.progress.learned(Data.GUIDE_HERB_ART) and game.progress.learned(Data.GUIDE_REALM_ART))
	assert(game.progress.count(Data.Equipment.ORE) == Data.GUIDE_HERB_ORE + Data.GUIDE_REALM_ORE)
	assert(game.progress.rank() == "炼气中期" and game.health == 120 and game.progress.max_health() == 120)
	assert(game.progress.spirit_stones == 35 + 3 * Data.Realms.DEFEAT_STONES)
	_press(KEY_B)
	assert(_click_named(game.journal.page_content, "BagItem_blade"))
	var equip := game.journal.find_child("Use_blade", true, false) as Button
	assert(equip != null)
	equip.pressed.emit()
	assert(game.progress.held_weapon() == "blade" and is_instance_valid(game.held_prop))
	_press(KEY_H)
	var buy := game.journal.find_child("Buy_sigil_sword", true, false) as Button
	assert(buy != null)
	buy.pressed.emit()
	game.journal.open_shop("marsh")
	buy = game.journal.find_child("Buy_herb", true, false) as Button
	assert(buy != null)
	buy.pressed.emit()
	_press(KEY_B)
	assert(_click_named(game.journal.page_content, "BagItem_sigil_sword"))
	var quick_slot := game.journal.find_child("Slot_sigil_sword_1", true, false) as Button
	assert(quick_slot != null)
	quick_slot.pressed.emit()
	assert(_click_named(game.journal.page_content, "BagItem_herb"))
	quick_slot = game.journal.find_child("Slot_herb_1", true, false) as Button
	assert(quick_slot != null)
	quick_slot.pressed.emit()
	_press(KEY_ESCAPE)
	await _click_atlas("practice")
	for frame in 3:
		await physics_frame
	for target in game.enemies.duplicate():
		game._hit(target, 1000)
	var saved_record := game.progress.practice_best_ms
	assert(saved_record > 0)

	root.remove_child(game)
	game.queue_free()
	_open_session()
	assert(game.progress.stage == Data.Quest.COMPLETE)
	assert(game.progress.held_weapon() == "blade" and game.progress.learned("seal"))
	assert(game.progress.practice_best_ms == saved_record)
	assert(game.progress.weapon_slots == ["blade", "sigil_sword", ""] and game.progress.medicine_slots == ["pill", "herb", ""])
	assert(game.landscape.guide.settings == Profile.seeded_character("guide", Data.GUIDE_APPEARANCE))
	assert(game.progress.slots == ["dash", "seal", "barrier", "spark", "gust", "fan", "restore"])
	assert(game.progress.count("stone") == 1 and game.progress.count("pill") == 3)
	_at(Data.GATE)
	_press(KEY_F)
	var rematch := game._closest_enemy(8.0)
	assert(rematch != null)
	var before := rematch.health
	var rematch_damage := roundi(40.0 * (1.0 + float(Data.RANKS[game.progress.rank_index()].damage) / 100.0))
	_press(KEY_1)
	assert(rematch.health == before - rematch_damage and game.progress.stage == Data.Quest.COMPLETE)
	assert(game.character.settings == game.character_data)
	DirAccess.remove_absolute(path)
	print("MORPH_CULTIVATION_OK: 52 atlas sites, 39 linked destinations including the northern range, nine city gates and route markers, ferry and both road routes, 11 realms, open realm oaths, pine rescue and cargo, %d catalogued arts, mastery, searchable help, loadouts, shop, timed practice, story, persistence, shared cast" % Data.SKILLS.size())
	quit()

func _check_oaths() -> bool:
	_open_session()
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.realm_clears.is_empty())
	_press(KEY_M)
	assert(game.journal.active_page == "map" and _click_named(game.journal, "RealmRulesButton"))
	assert(game.journal.active_page == "challenges")
	var mode_count := 0
	for realm_id: String in Data.REALM_REWARD_ORDER:
		for mode: String in ["normal", "sealed", "lantern"]:
			var action := game.journal.page_content.find_child("RealmMode_%s_%s" % [realm_id, mode], true, false) as Button
			assert(action != null and not action.disabled, realm_id + "/" + mode)
			mode_count += 1
	assert(mode_count == 33)
	assert(game.journal.page_content.find_child("RealmMode_practice_sealed", true, false) == null)
	_press(KEY_ESCAPE)
	_press(KEY_F1)
	var help_search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(help_search != null and game.journal.active_page == "help")
	for mode: String in ["封药", "护灯"]:
		_filter_art(help_search, mode)
		assert(_has_label_text(game.journal.page_content, mode + "试炼"), mode)
	_press(KEY_ESCAPE)

	for id: String in Data.Equipment.CONSUMABLES:
		game.progress.adjust(id, 1)
	assert(game.progress.assign_medicine("herb", 1) and game.progress.assign_medicine("salve", 2))
	assert(_start_oath("trial", "sealed"))
	assert(game.in_trial and game.active_realm == "trial" and game.oath_id == "sealed")
	var status := game.journal.find_child("OathStatus", true, false) as Label
	assert(status != null and status.visible and "封药" in status.text)
	game.health = 29.0
	var medicine_stock := game.progress.items.duplicate()
	for key: Key in [KEY_5, KEY_6, KEY_7]:
		_press(key)
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	for id: String in Data.Equipment.CONSUMABLES:
		assert(_click_named(game.journal.page_content, "BagItem_" + id))
		var medicine := game.journal.page_content.find_child("Use_" + id, true, false) as Button
		assert(medicine != null, id)
		if not medicine.disabled:
			medicine.pressed.emit()
		else:
			game._use_item(id)
	_press(KEY_ESCAPE)
	assert(game.health == 29.0 and game.progress.items == medicine_stock and game.medicine_cooldown == 0.0)
	_press(KEY_2)
	assert(game.health == 67.0 and game.qi < 100.0)

	_defeat_oath_roster()
	assert(is_instance_valid(game.oath_chest) and game.progress.realm_clears.is_empty())
	assert(game.progress.oath_wins("trial", "sealed") == 0 and game.progress.count("sealed_mantle") == 0)
	game._teleport(Data.TRIAL + Vector3(-7.5, 0.24, 4.0), 0.0)
	_press(KEY_F)
	assert(game.progress.count("sealed_mantle") == 0)
	_claim_oath_chest()
	assert(game.progress.realm_clears.trial == 1 and game.progress.oath_wins("trial", "sealed") == 1)
	assert(game.progress.count("stone") == 1 and game.progress.count("bronze_oracle") == 1)
	assert(game.progress.count("sealed_mantle") == 1 and game.progress.stage == Data.Quest.ARRIVAL)

	assert(_start_oath("frost", "sealed"))
	_defeat_oath_roster()
	await _click_atlas("home")
	assert(game.progress.realm_clears.get("frost", 0) == 0 and game.progress.oath_wins("frost", "sealed") == 0)
	assert(game.oath_id.is_empty() and not status.visible and not is_instance_valid(game.oath_chest))
	assert(_start_oath("frost", "sealed"))
	_defeat_oath_roster()
	_claim_oath_chest()
	assert(game.progress.oath_wins("frost", "sealed") == 1 and game.progress.count("sealed_mantle") == 1)

	assert(_start_oath("trial", "lantern"))
	assert(game.oath_lit and is_instance_valid(game.oath_view) and game.oath_view.get_parent() == game.character.skeleton)
	var near := game.player.position
	var minor: Enemy = game.enemies.front()
	var guardian: Enemy = game.enemies.back()
	assert(not minor.guardian and guardian.guardian)
	minor.struck.emit(near, 0.4, 1)
	guardian.struck.emit(near + Vector3.LEFT * 5.0, 0.4, 1)
	assert(game.oath_lit)
	guardian.struck.emit(near, 0.4, 1)
	assert(game.oath_lit)
	var stone_wave: Array[Dictionary] = [Enemy._disk(Vector3(near.x, Data.TRIAL.y, near.z), 0.4)]
	guardian.rite_struck.emit(stone_wave, 1)
	assert(not game.oath_lit and is_instance_valid(game.oath_view))
	await _click_atlas("home")
	assert(game.oath_id.is_empty() and not is_instance_valid(game.oath_view))

	assert(_start_oath("sand", "lantern"))
	guardian = game.enemies.back()
	var deck := Vector3(game.player.position.x, Data.TRIAL.y, game.player.position.z)
	var miss: Array[Dictionary] = [Enemy._disk(deck + Vector3.RIGHT * 3.0, 1.0)]
	var hit: Array[Dictionary] = [Enemy._disk(deck, 1.0)]
	guardian.rite_struck.emit(miss, 9)
	assert(game.oath_lit)
	game.ward_left = 2.0
	game.ward_health = 18.0
	var health := game.health
	var incoming := game.spells.guarded_damage(float(Data.Frontier.hit_damage(9, guardian.level, game.progress.rank_index() + 1)))
	var absorbed := minf(18.0, incoming)
	var expected_ward := 18.0 - absorbed
	var expected_health := maxf(0.0, health - (incoming - absorbed))
	guardian.rite_struck.emit(hit, 9)
	assert(not game.oath_lit and is_equal_approx(game.health, expected_health) and is_equal_approx(game.ward_health, expected_ward))
	_defeat_oath_roster()
	_claim_oath_chest()
	assert(game.progress.realm_clears.sand == 1 and game.progress.oath_wins("sand", "lantern") == 0)
	assert(game.progress.count("lantern_mantle") == 0 and game.progress.count("sun_dial") == 1)
	await _click_atlas("home")
	assert(_start_oath("sand", "lantern"))
	assert(game.oath_lit)
	_defeat_oath_roster()
	_claim_oath_chest()
	assert(game.progress.realm_clears.sand == 2 and game.progress.oath_wins("sand", "lantern") == 1)
	assert(game.progress.count("lantern_mantle") == 1)

	_press(KEY_B)
	assert(_click_named(game.journal.page_content, "BagItem_sealed_mantle"))
	assert(_click_named(game.journal.page_content, "Mantle_sealed_mantle"))
	assert(game.progress.equipped_mantle == "sealed_mantle" and is_instance_valid(game.mantle_view))
	var former_mantle := game.mantle_view
	assert(_click_named(game.journal.page_content, "BagItem_lantern_mantle"))
	assert(_click_named(game.journal.page_content, "Mantle_lantern_mantle"))
	assert(game.progress.equipped_mantle == "lantern_mantle" and game.mantle_view != former_mantle)
	assert(_click_named(game.journal.page_content, "Mantle_lantern_mantle"))
	assert(game.progress.equipped_mantle.is_empty() and not is_instance_valid(game.mantle_view))
	assert(_click_named(game.journal.page_content, "Mantle_lantern_mantle"))

	root.remove_child(game)
	game.queue_free()
	_open_session()
	assert(game.progress.realm_clears.sand == 2 and game.progress.oath_wins("sand", "lantern") == 1)
	assert(game.progress.oath_wins("trial", "sealed") == 1 and game.progress.oath_wins("frost", "sealed") == 1)
	assert(game.progress.equipped_mantle == "lantern_mantle" and game.progress.count("lantern_mantle") == 1)
	assert(is_instance_valid(game.mantle_view) and game.mantle_view.get_parent() == game.character.skeleton)
	assert(game.oath_id.is_empty())
	assert(_start_oath("trial", "normal"))
	_defeat_oath_roster()
	assert(not is_instance_valid(game.oath_chest) and game.progress.realm_clears.trial == 2)
	assert(game.progress.oath_wins("trial", "sealed") == 1)
	root.remove_child(game)
	game.queue_free()
	return DirAccess.remove_absolute(path) == OK

func _has_label_text(parent: Node, query: String) -> bool:
	for child in parent.find_children("*", "Label", true, false):
		if query in child.text:
			return true
	return false

func _start_oath(realm_id: String, mode: String) -> bool:
	_press(KEY_G)
	if game.journal.active_page != "challenges":
		return false
	return _click_named(game.journal.page_content, "RealmMode_%s_%s" % [realm_id, mode])

func _defeat_oath_roster() -> void:
	for foe in game.enemies.duplicate():
		game._hit(foe, 1000)

func _claim_oath_chest() -> void:
	assert(is_instance_valid(game.oath_chest))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.28, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and not is_instance_valid(game.oath_chest))

func _check_pine_camp() -> bool:
	_open_session()
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.pine_results == 0)
	var master := game.landscape.pine_master
	assert(is_instance_valid(master) and master.skeleton != null and master.skeleton != game.character.skeleton)
	assert(_check_pine_master_view(master, true))
	_press(KEY_F1)
	var help := game.journal.find_child("HelpSearch", true, false) as LineEdit
	for query in ["营救顾燧", "追截劫货", "火印演练"]:
		_filter_art(help, query)
		assert(_has_label_text(game.journal.page_content, query), query)
	_filter_art(help, "松岫符师")
	assert(_has_label_text(game.journal.page_content, "松岫镇顾燧"))
	assert(_has_label_text(game.journal.page_content, "传讯") and _has_label_text(game.journal.page_content, "替命符"))
	_press(KEY_ESCAPE)
	assert(await _check_open_pine_master())

	await _click_atlas("pine_town")
	assert(not game.in_trial and game.landscape.region_at(game._location()) == "松岫镇")
	assert(_check_pine_shop(false))
	_press(KEY_F)
	var drill := _find_button(game.journal.page_content, "火印实战对练")
	assert(drill != null)
	drill.pressed.emit()
	assert(game.active_realm == Data.PINE_PRACTICE and not game.pine_ward)
	var defeated := game.progress.defeated
	var xp := game.progress.xp
	_defeat_oath_roster()
	assert(game.progress.defeated == defeated and game.progress.xp == xp)
	assert(not is_instance_valid(game.oath_chest) and game.progress.realm_clears.is_empty())

	await _click_atlas(Data.PINE_CAMP)
	assert(game.active_realm == Data.PINE_CAMP and game.oath_id.is_empty())
	assert(game.pine_route.is_empty() and game.enemies.is_empty())
	var captive := game.realm_decoration.get_node("Captive/Apprentice") as Avatar
	assert(captive != null and captive.skeleton != game.character.skeleton)
	var captive_appearance := captive.settings.duplicate()
	assert(master.settings == captive_appearance and master.skeleton != captive.skeleton)
	_at_pine(Data.PINE_WAGON)
	_press(KEY_F)
	assert(game.pine_route == "cargo" and game.pine_cargo == Session.PineCargo.PURSUIT)
	var courier := game.pine_courier
	var boss: Enemy = game.enemies.front()
	assert(courier != null and boss.guardian and boss.species == "wolf" and courier.species == "stag")
	assert(boss.station_beast != null and courier.station_beast != null and boss.station_beast != courier.station_beast)
	_at_pine(Data.PINE_CAPTIVE)
	_press(KEY_F)
	assert(game.pine_route == "cargo" and game.pine_courier == courier and not game.pine_ward)
	var exit := Data.TRIAL + Data.PINE_ESCAPE
	var distance := courier.position.distance_to(exit)
	for frame in 8:
		await physics_frame
	assert(courier.position.distance_to(exit) < distance)
	game._hit(boss, 1000)
	var sealed_chest := game.oath_chest
	assert(is_instance_valid(sealed_chest) and not game.realm_chest_ready)
	courier.position = exit - Vector3(0.03, 0, 0)
	await physics_frame
	await physics_frame
	assert(game.pine_cargo == Session.PineCargo.ESCAPED and not is_instance_valid(game.pine_courier))
	assert(game.oath_chest == sealed_chest and game.realm_chest_ready)
	_claim_pine()
	assert(game.progress.realm_clears.get(Data.PINE_CAMP, 0) == 1 and game.progress.pine_results == 0)
	assert(_check_pine_shop(false))

	await _click_atlas("pine_town")
	var scout := game.landscape.pine_scout
	assert(scout != null and scout.skeleton != game.character.skeleton)
	_at(World.PINE_SCOUT_POINT)
	_press(KEY_F)
	var camp_entry := _find_button(game.journal.page_content, "进入松岫劫营")
	assert(camp_entry != null)
	camp_entry.pressed.emit()
	assert(game.active_realm == Data.PINE_CAMP and game.pine_route.is_empty())

	assert(_start_oath(Data.PINE_CAMP, "lantern"))
	_at_pine(Data.PINE_CAPTIVE)
	_press(KEY_F)
	assert(game.pine_route == "rescue" and game.pine_ward and game.oath_lit and game.enemies.size() == 1)
	_at_pine(Data.PINE_WAGON)
	_press(KEY_F)
	assert(game.pine_route == "rescue" and not is_instance_valid(game.pine_courier))
	boss = game.enemies.front()
	var fire: Array[Dictionary] = [Enemy._disk(Vector3(game.player.position.x, Data.TRIAL.y, game.player.position.z), 1.0)]
	var hp := game.health
	var fire_damage := Data.Frontier.hit_damage(7, boss.level, game.progress.rank_index() + 1)
	boss.rite_struck.emit(fire, 7)
	assert(not game.pine_ward and game.oath_lit and game.health == hp)
	boss.rite_struck.emit(fire, 7)
	assert(not game.oath_lit and game.health == hp - fire_damage)
	_defeat_oath_roster()
	assert(game.progress.pine_results == 0 and _check_pine_master_view(master, true))
	_claim_pine()
	assert(game.progress.pine_results == Data.PINE_RESCUED and game.progress.oath_wins(Data.PINE_CAMP, "lantern") == 0)
	assert(_check_pine_master_view(master, false) and master.settings == captive_appearance)

	assert(_start_oath(Data.PINE_CAMP, "sealed"))
	_at_pine(Data.PINE_WAGON)
	_press(KEY_F)
	assert(game.pine_route == "cargo" and game.oath_id == "sealed")
	courier = game.pine_courier
	assert(courier != null)
	game.progress.learn("white_vine")
	_press(KEY_K)
	assert(_click_named(game.journal.page_content, "SkillSelect_white_vine"))
	assert(_click_named(game.journal.page_content, "Slot_white_vine_2"))
	_press(KEY_ESCAPE)
	var courier_start := courier.position
	_press(KEY_R)
	assert(courier.root_left > 0.0)
	for frame in 8:
		await physics_frame
	assert(courier.position.is_equal_approx(courier_start))
	game._hit(courier, 1000)
	assert(game.pine_cargo == Session.PineCargo.CAUGHT)
	_defeat_oath_roster()
	var stones := game.progress.spirit_stones
	_at_pine(Data.PINE_WAGON)
	_press(KEY_F)
	assert(game.pine_cargo == Session.PineCargo.CLAIMED and game.progress.spirit_stones == stones + 32)
	_press(KEY_F)
	assert(game.progress.spirit_stones == stones + 32 and game.progress.pine_results == Data.PINE_RESCUED)
	_claim_pine()
	assert(game.progress.pine_results == (Data.PINE_RESCUED | Data.PINE_CARGO))
	assert(game.progress.oath_wins(Data.PINE_CAMP, "sealed") == 1 and game.progress.count("sealed_mantle") == 1)

	assert(_start_oath(Data.PINE_CAMP, "normal"))
	_at_pine(Data.PINE_WAGON)
	_press(KEY_F)
	_defeat_oath_roster()
	assert(game.pine_cargo == Session.PineCargo.CAUGHT)
	_claim_pine(32)
	assert(game.progress.realm_clears.get(Data.PINE_CAMP, 0) == 4)
	await _click_atlas("pine_town")
	assert(_check_pine_shop(true, true))
	var saved_stones := game.progress.spirit_stones

	root.remove_child(game)
	game.queue_free()
	_open_session()
	assert(game.progress.pine_results == (Data.PINE_RESCUED | Data.PINE_CARGO))
	assert(game.progress.count("pine_dew") == 1 and game.progress.count("ember_elixir") == 1)
	assert(game.progress.spirit_stones == saved_stones and game.progress.realm_clears.get(Data.PINE_CAMP, 0) == 4)
	assert(_check_pine_master_view(game.landscape.pine_master, false) and game.landscape.pine_master.settings == captive_appearance)
	_at(Data.Regions.PINE_MASTER_POINT)
	assert(game._prompt() == "F  与顾燧交谈")
	_press(KEY_F)
	assert(game.journal.page_title.text == "符师 · 顾燧")
	drill = _find_button(game.journal.page_content, "带替命符实战对练")
	assert(drill != null)
	drill.pressed.emit()
	assert(game.active_realm == Data.PINE_PRACTICE and game.pine_ward)
	defeated = game.progress.defeated
	_defeat_oath_roster()
	assert(game.progress.defeated == defeated and not game.progress.realm_clears.has(Data.PINE_PRACTICE))
	game._leave_trial()
	_at(Data.Regions.PINE_MASTER_POINT)
	_press(KEY_F)
	drill = _find_button(game.journal.page_content, "带替命符演练")
	assert(drill != null)
	drill.pressed.emit()
	assert(game.fire_drill and game.pine_ward and game.practice != null)
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.spirit_stones == saved_stones)
	root.remove_child(game)
	game.queue_free()
	return DirAccess.remove_absolute(path) == OK

func _check_open_pine_master() -> bool:
	_press(KEY_M)
	var search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(search != null)
	_filter_art(search, "顾燧")
	var hint := game.journal.page_content.find_child("AtlasHint_pine_town", true, false) as Label
	assert(hint != null and "药铺东北侧" in hint.text)
	assert(_click_named(game.journal.page_content, "AtlasDestination_pine_town"))
	assert(_click_named(game.journal.page_content, "AtlasDetailTravel"))
	search.text = ""
	assert(game.journal.active_page.is_empty() and game.landscape.region_at(game._location()) == "松岫镇")
	var point := Data.Regions.PINE_MASTER_POINT
	game._ground_teleport(point, 0.0)
	for frame in 24:
		await physics_frame
		if game.player.is_on_floor():
			break
	assert(game.player.is_on_floor())
	assert(game.landscape.nearest_actor(game._location()) == "pine_master" and game._prompt() == "F  联系顾燧")
	var items := game.progress.items.duplicate(true)
	var stones := game.progress.spirit_stones
	var xp := game.progress.xp
	var defeated := game.progress.defeated
	for caption: String in ["带替命符演练", "带替命符实战对练"]:
		_press(KEY_F)
		assert(game.journal.active_page == "dialogue" and game.journal.page_title.text == "顾燧 · 传讯")
		var action := _find_button(game.journal.page_content, caption)
		assert(action != null and not action.disabled, caption)
		action.pressed.emit()
		assert(game.active_realm == Data.PINE_PRACTICE and game.pine_ward)
		assert(game.fire_drill == (caption == "带替命符演练"))
		if game.fire_drill:
			assert(game.practice != null and is_instance_valid(game.realm_guardian))
		else:
			_defeat_oath_roster()
			assert(not is_instance_valid(game.oath_chest))
		game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.14, 0.0)
		_press(KEY_F)
		assert(not game.in_trial and game._location().distance_to(point) < 0.08)
		assert(game.progress.pine_results == 0 and game.progress.realm_clears.is_empty())
		assert(game.progress.items == items and game.progress.defeated == defeated)
		assert(game.progress.xp == xp and game.progress.spirit_stones == stones)
		await process_frame
	return _check_pine_master_view(game.landscape.pine_master, true)

func _check_pine_master_view(master: Avatar, projection: bool) -> bool:
	assert(master == game.landscape.pine_master and is_instance_valid(master))
	assert(game.landscape.find_children("GuSui", "Node3D", true, false).size() == 1)
	var point := Vector2(master.global_position.x, master.global_position.z)
	assert(point.is_equal_approx(Data.Regions.PINE_MASTER_POINT))
	assert(game.landscape.pine_master_is_projection() == projection)
	var label := game.landscape.find_child("PineMasterName", true, false) as Label3D
	var transmission := game.landscape.find_child("PineMasterTransmission", true, false) as Node3D
	assert(label != null and transmission != null and transmission.visible == projection)
	return label.text == ("顾燧 · 传讯" if projection else "顾燧")

func _at_pine(offset: Vector3) -> void:
	game._teleport(Data.TRIAL + offset + Vector3.UP * 0.24, 0.0)

func _claim_pine(cargo_reward := 0) -> void:
	assert(is_instance_valid(game.oath_chest))
	var initial := game.progress.spirit_stones
	var reward: int = Data.Realms.CLEAR_REWARDS[Data.PINE_CAMP].stones + cargo_reward
	var wish := game.progress.wish_book.target(Data.PINE_CAMP)
	var drop := Data.Wishes.roll(Data.PINE_CAMP, wish, game.realm_chest_seed)
	if game.progress.count(drop) > 0:
		reward += Data.Wishes.duplicate_stones(drop)
	_claim_oath_chest()
	assert(game.progress.spirit_stones == initial + reward)

func _check_pine_shop(stock_open: bool, purchase := false) -> bool:
	_press(KEY_H)
	assert(game.journal.active_page == "shop")
	if game.journal.shop_site != "pine_town":
		assert(_click_named(game.journal.page_content, "ShopTab_pine_town"))
	assert(game.journal.page_content.find_child("Buy_pill", true, false) is Button)
	for id in ["pine_dew", "ember_elixir"]:
		var listing := game.journal.page_content.find_child("Buy_" + id, true, false) as Button
		assert((listing != null) == stock_open, id)
		if purchase:
			var stones := game.progress.spirit_stones
			assert(_click_named(game.journal.page_content, "Buy_" + id))
			assert(game.progress.spirit_stones == stones - Data.Equipment.price(id))
	_press(KEY_ESCAPE)
	return true

func _check_open_arts() -> bool:
	_open_session()
	for id: String in Data.SKILLS:
		game.progress.learn(id)
	game.health = game.progress.max_health()
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.remaining_skill_points() == 3)
	_press(KEY_K)
	var content := game.journal.page_content
	assert(game.journal.active_page == "skills" and content.find_children("SkillSelect_*", "Button", true, false).size() == Data.SKILLS.size() and Data.SKILLS.has("gust"))
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	var filter := game.journal.find_child("SkillFilter", true, false) as OptionButton
	var points := game.journal.find_child("SkillPoints", true, false) as Label
	assert(search != null and filter != null and points != null and points.text.ends_with("3"))
	search.grab_focus()
	_press(KEY_M, "m")
	_press(KEY_1, "1")
	assert(game.journal.active_page == "skills" and search.text == "m1")
	assert(game.qi == 100.0 and game.cooldowns.is_empty())
	_filter_art(search, "")
	search.release_focus()
	for category in ["觉醒", "被动"]:
		for index in filter.item_count:
			if filter.get_item_metadata(index) == category:
				filter.select(index)
				filter.item_selected.emit(index)
				break
		assert(content.find_children("SkillSelect_*", "Button", true, false).size() == (10 if category == "觉醒" else Data.PASSIVE_IDS.size()), category)
	filter.select(0)
	filter.item_selected.emit(0)
	for entry in [["conductive_sigil", 0], ["white_vine", 1], ["scribes_heavenly_array", 2], ["hundred_script_thunder", 4]]:
		var id: String = entry[0]
		_filter_art(search, Data.SKILLS[id].name)
		assert(content.get_child_count() == 1 and content.find_child("Skill_" + id, true, false) != null, id)
		assert(_click_named(content, "Slot_%s_%d" % [id, entry[1]]))
		assert(game.progress.slots[entry[1]] == id)

	_filter_art(search, Data.SKILLS.rooted_breath.name)
	assert(content.find_child("Slot_rooted_breath_0", true, false) == null)
	assert(content.find_child("Passive_rooted_breath", true, false) == null)
	game.health = 43.0
	assert(game.progress.max_health() == 190)
	assert(_click_named(content, "Upgrade_rooted_breath"))
	assert(game.progress.max_health() == 194 and is_equal_approx(game.health, 43.0 * 194.0 / 190.0))
	assert(_click_named(content, "Refund_rooted_breath"))
	assert(game.progress.max_health() == 190 and is_equal_approx(game.health, 43.0))
	assert(game.progress.remaining_skill_points() == 3 and game.progress.skill_level("rooted_breath") == 1)

	_filter_art(search, Data.SKILLS.hundred_script_thunder.name)
	assert(_click_named(content, "Upgrade_hundred_script_thunder"))
	assert(points.text.ends_with("2"))
	assert(_click_named(content, "Upgrade_hundred_script_thunder"))
	assert(game.progress.skill_level("hundred_script_thunder") == 3 and points.text.ends_with("0"))
	var unaffordable := content.find_child("Upgrade_hundred_script_thunder", true, false) as Button
	assert(unaffordable != null and unaffordable.disabled)
	assert(_click_named(content, "Refund_hundred_script_thunder"))
	assert(game.progress.skill_level("hundred_script_thunder") == 2 and points.text.ends_with("2"))
	_filter_art(search, Data.SKILLS.talisman_mastery.name)
	assert(content.find_child("Passive_talisman_mastery", true, false) == null)
	_press(KEY_ESCAPE)
	_press(KEY_F1)
	var help := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(game.journal.active_page == "help" and help != null and help.has_focus())
	_filter_art(help, Data.SKILLS.white_vine.name)
	assert(content.get_child_count() == 1)
	assert(_has_label_text(content, Data.SKILLS.white_vine.name))
	_press(KEY_ESCAPE)

	await _click_atlas("practice")
	assert(game.enemies.size() == 3)
	var chain: Dictionary = Data.SKILLS.conductive_sigil
	game._teleport(Data.TRIAL + Vector3(-5.0, 0.23, 0.0), 0.0)
	for index in game.enemies.size():
		game.enemies[index].position = Data.TRIAL + Vector3(-3.0 + index * 2.0, 0, 0)
	_press(KEY_Q)
	for index in game.enemies.size():
		assert(game.enemies[index].health == 90 - roundi(float(chain.damage) * pow(chain.falloff, index)))
	assert(game.qi == 100.0 - chain.cost)
	var chained := game.enemies[0].health
	_press(KEY_Q)
	assert(game.enemies[0].health == chained and game.qi == 100.0 - chain.cost)

	var wave: Dictionary = Data.SKILLS.scribes_heavenly_array
	var target := game.enemies[0]
	var common_center := Data.TRIAL + Vector3(0, 0, -3.7)
	target.health = 90
	target.position = common_center
	game._teleport(common_center + Vector3(0, 0.24, -2.0), 0.0)
	_press(KEY_R)
	assert(target.health == 90 - wave.damage and game.cooldowns.has("scribes_heavenly_array"))
	for frame in 8:
		await physics_frame
	assert(target.health == 90 - wave.damage)
	for frame in ceili(float(wave.interval) * Engine.physics_ticks_per_second):
		await physics_frame
	assert(target.health == 90 - wave.damage * 2)
	await _click_atlas("trial")
	assert(game.active_realm == "trial" and game.enemies.size() == 3)
	var successor := game.enemies[2]
	var successor_hp := successor.health
	for frame in ceili(float(wave.interval) * Engine.physics_ticks_per_second) + 4:
		await physics_frame
	assert(successor.health == successor_hp)

	var vine: Dictionary = Data.SKILLS.white_vine
	target = game.enemies[0]
	target.position = Data.TRIAL + Vector3(-4.2, 0, -1.0)
	game._teleport(target.position + Vector3(0, 0.24, 5.0), 0.0)
	var target_health := target.health
	var rooted_at := target.position
	_press(KEY_E)
	assert(target.health == target_health - vine.damage and is_equal_approx(target.root_left, vine.duration))
	for frame in 9:
		await physics_frame
	assert(target.position.is_equal_approx(rooted_at) and target.root_left < vine.duration)

	assert(await _check_reactive_arts(search))
	await _click_atlas("practice")
	target = game.enemies[0]
	game._teleport(target.position + Vector3(0, 0.24, 2.0), 0.0)
	game.progress.adjust("sigil_sword", 1)
	game.progress.adjust("bamboo_flight", 1)
	var family_art: Dictionary = Data.SKILLS.hundred_script_thunder
	for weapon_id in ["bamboo_flight", "sigil_sword"]:
		_press(KEY_B)
		assert(_click_named(content, "BagItem_" + weapon_id))
		assert(_click_named(content, "Use_" + weapon_id))
		_press(KEY_ESCAPE)
		var weapon := Data.Equipment.weapon(weapon_id)
		var matches: bool = weapon.family == family_art.family
		var mastery_scale := 1.08
		var family_scale := 1.0 + Data.SKILL_FAMILY_BONUS if matches else 1.0
		target.health = 200
		game.basic_cooldown = 0.0
		game.cooldowns.clear()
		game.qi = 100.0
		_press(KEY_J)
		_press(KEY_2)
		var damage := roundi(float(weapon.damage) * mastery_scale)
		damage += roundi(float(family_art.damage) * weapon.skill_scale * mastery_scale * family_scale * (1.0 + Data.SKILL_LEVEL_BONUS))
		assert(target.health == 200 - damage, weapon_id)
	var saved := Progress.new(path)
	assert(saved.slots == game.progress.slots and is_equal_approx(saved.passive_bonus("mastery", "sigil_sword"), 8.0))
	assert(saved.skill_level("hundred_script_thunder") == 2 and saved.remaining_skill_points() == 2)
	assert(saved.held_weapon() == "sigil_sword" and saved.stage == Data.Quest.ARRIVAL)
	root.remove_child(game)
	game.queue_free()
	assert(DirAccess.remove_absolute(path) == OK)
	return true

func _check_reactive_arts(search: LineEdit) -> bool:
	_press(KEY_K)
	for entry in [["jade_mending", 3], ["bell_gust", 5], ["moss_cloak", 6]]:
		var id: String = entry[0]
		_filter_art(search, Data.SKILLS[id].name)
		assert(_click_named(game.journal.page_content, "Slot_%s_%d" % [id, entry[1]]))
	_press(KEY_ESCAPE)
	await _click_atlas("practice")
	var target := game.enemies[0]
	game._teleport(target.position + Vector3(0, 0.22, 2.0), 0.0)
	var far_target := game.enemies[1]
	var far_health := far_target.health
	var healed: float = Data.SKILLS.jade_mending.heal
	var shaken: int = Data.SKILLS.bell_gust.damage
	var initial_hp := target.health
	var half_health := float(game.progress.max_health()) * 0.5
	game.health = half_health + 21.0
	game.qi = 100.0
	game.cooldowns.clear()
	_press(KEY_1)
	_press(KEY_3)
	assert(game.health == half_health + 21.0 and target.health == initial_hp and game.qi == 100.0 and game.cooldowns.is_empty())
	game._enemy_strike(game.player.position, 1.0, 21, target)
	assert(game.health == half_health and not game.cooldowns.has("jade_mending"))
	assert(target.health == initial_hp - shaken and far_target.health == far_health and game.cooldowns.has("bell_gust"))
	game._enemy_strike(game.player.position, 1.0, 1, target)
	assert(game.health == half_health - 1.0 + healed and game.cooldowns.has("jade_mending"))
	game._enemy_strike(game.player.position, 1.0, 25, target)
	assert(game.health == half_health - 26.0 + healed and target.health == initial_hp - shaken)

	await _click_atlas("home")
	assert(game.enemies.is_empty())
	var field: Dictionary = Data.SKILLS.moss_cloak
	var origin := Vector2(game.player.position.x, game.player.position.z)
	game.health = 36.0
	game.qi = 100.0
	_press(KEY_4)
	assert(game.health == 36.0 and game.qi == 100.0 - field.cost)
	_at(origin + Vector2(field.radius + 1.0, 0))
	for frame in ceili(float(field.interval) * Engine.physics_ticks_per_second) + 2:
		await physics_frame
	assert(game.health == 36.0)
	_at(origin)
	for frame in ceili(float(field.interval) * Engine.physics_ticks_per_second):
		await physics_frame
	assert(game.health == 36.0 + field.heal)
	return true

func _filter_art(search: LineEdit, query: String) -> void:
	search.text = query
	search.text_changed.emit(query)

func _click_named(parent: Node, name: String) -> bool:
	var button := parent.find_child(name, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true

func _check_waypoints() -> bool:
	var sites := Data.atlas_sites()
	var aliases: Array = Data.Waypoints.ALIASES.values()
	var routes := Data.Waypoints.routes()
	assert(Data.Waypoints.SITES.size() == 21 and aliases.size() == 31 and routes.size() == 37)
	var road_keys := {}
	for edge in routes:
		assert(edge.size() == 2 and edge[0] != edge[1] and edge[0] in aliases and edge[1] in aliases)
		var ordered := edge.duplicate()
		ordered.sort()
		var key := "%s/%s" % ordered
		assert(not road_keys.has(key), key)
		road_keys[key] = true
	var reached := {"home": true}
	var frontier: Array[String] = ["home"]
	while not frontier.is_empty():
		for connection in Data.waypoint_links(frontier.pop_back()):
			if not reached.has(connection):
				reached[connection] = true
				frontier.append(connection)
	assert(reached.size() == 39)
	for id: String in aliases:
		assert(reached.has(id) and sites.has(id), id)

	_open_session()
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.waypoint_claims.is_empty())
	assert(Data.MAP_LIMIT >= 86)
	var outer_sites := 0
	for id: String in Data.Waypoints.SITES:
		await _click_atlas(id)
		var site: Dictionary = sites[id]
		var point: Vector2 = site.point
		if maxf(absf(point.x), absf(point.y)) > 62.0:
			outer_sites += 1
		assert(not game.in_trial and game._location().distance_to(point) < 2.5, id)
		for frame in 32:
			await physics_frame
			if frame > 0 and game.player.is_on_floor():
				break
		assert(game.player.is_on_floor(), id)
		assert(game.landscape.region_at(game._location()) == site.title, id)
		var actor: Avatar = game.landscape.waypoint_actors.get(id)
		assert(actor != null and actor.skeleton != null and actor.skeleton != game.character.skeleton, id)
		assert(actor.settings == Profile.seeded_character(id, site.appearance), id)
		_press(KEY_F)
		assert(game.journal.active_page == "dialogue" and site.actor in game.journal.page_title.text, id)
		_press(KEY_F)
	assert(outer_sites > 0 and game.progress.stage == Data.Quest.ARRIVAL)

	_press(KEY_M)
	var atlas_search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(atlas_search != null)
	atlas_search.grab_focus()
	_press(KEY_M, "m")
	_press(KEY_G, "g")
	assert(game.journal.active_page == "map" and atlas_search.text == "mg")
	var watch: Dictionary = sites.way_watch
	_filter_art(atlas_search, watch.actor)
	assert(_click_named(game.journal.page_content, "AtlasDestination_way_watch"))
	assert(_click_named(game.journal.page_content, "AtlasDetailTravel"))
	assert(game.journal.active_page.is_empty() and game._location().distance_to(watch.point) < 2.5)
	_press(KEY_F1)
	var help_search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	_filter_art(help_search, watch.title)
	assert(_has_label_text(game.journal.page_content, watch.title) and _has_label_text(game.journal.page_content, watch.actor))
	_press(KEY_ESCAPE)

	_press(KEY_F)
	var xp := game.progress.xp
	var stones := game.progress.spirit_stones
	var rubbing := _find_button(game.journal.page_content, "拓印题记")
	assert(rubbing != null)
	rubbing.pressed.emit()
	assert(game.progress.count("route_rubbing") == 1 and game.progress.xp == xp + 12)
	assert(game.progress.spirit_stones == stones + 24)
	assert(game.progress.waypoint_claims == ["way_watch"])
	assert(_find_button(game.journal.page_content, "拓印题记") == null)
	_press(KEY_F)

	await _click_atlas("way_pine_grove")
	_press(KEY_F)
	var gather := _find_button(game.journal.page_content, "采集篁叶")
	assert(gather != null)
	gather.pressed.emit()
	assert(game.progress.count("sage") == 2 and game.progress.waypoint_claims == ["way_watch", "way_pine_grove"])
	assert(_find_button(game.journal.page_content, "采集篁叶") == null)
	_press(KEY_F)

	await _click_atlas("way_snow_inn")
	game.health = 37.0
	game.qi = 42.0
	_press(KEY_F)
	var rest := _find_button(game.journal.page_content, "休息整顿")
	assert(rest != null)
	rest.pressed.emit()
	assert(game.health == game.progress.max_health() and game.qi == 100.0)
	assert(game.progress.waypoint_claims.size() == 2)
	_press(KEY_F)

	_press(KEY_M)
	atlas_search.grab_focus()
	_filter_art(atlas_search, "start")
	_press(KEY_ENTER)
	assert(_click_named(game.journal.page_content, "AtlasDetailTravel"))
	assert(game.journal.active_page.is_empty() and game._location().distance_to(sites.way_start.point) < 2.5)
	_press(KEY_F)
	var neighbor := _find_button(game.journal.page_content, "前往" + sites.way_orchard.title)
	assert(neighbor != null)
	neighbor.pressed.emit()
	assert(game.journal.active_page.is_empty() and game._location().distance_to(sites.way_orchard.point) < 2.5)
	var saved := Progress.new(path)
	assert(saved.waypoint_claims == ["way_watch", "way_pine_grove"] and saved.count("route_rubbing") == 1)
	assert(saved.count("sage") == 2 and saved.xp == xp + 12 and saved.stage == Data.Quest.ARRIVAL)
	assert(saved.spirit_stones == stones + 24)
	root.remove_child(game)
	game.queue_free()
	return DirAccess.remove_absolute(path) == OK

func _check_river_journey() -> bool:
	_open_session()
	assert(not game.progress.ferry_story_heard and not game.progress.road_rewarded)
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.road_event.phase == RoadEvent.Phase.WAITING)
	await _click_atlas("way_start")
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue")
	var listen := _find_button(game.journal.page_content, "听灯船的来历")
	assert(listen != null)
	listen.pressed.emit()
	assert(game.progress.ferry_story_heard and game.journal.active_page == "dialogue")
	_press(KEY_ESCAPE)
	_press(KEY_F)
	var south := _find_button(game.journal.page_content, "前往南岸渡口")
	assert(south != null and _find_button(game.journal.page_content, "前往西桥药车") != null)
	south.pressed.emit()
	assert(game.journal.active_page.is_empty() and game._location().is_equal_approx(Journey.FERRY_SOUTH))
	assert(await _land_on_surface())

	var boat := game.landscape.ferry_view.get_node("Boat") as Node3D
	var wake := boat.get_node("Wake") as Node3D
	assert(not wake.visible)
	_press(KEY_F)
	assert(game.ferry_side == 1 and is_zero_approx(game.ferry_elapsed) and wake.visible)
	var start := boat.position
	var qi := game.qi
	var health := game.health
	var medicine := game.progress.count("pill")
	_press(KEY_Q)
	_press(KEY_5)
	_press(KEY_F)
	game.journal.hotkeys[0].pressed.emit()
	assert(game.ferry_side == 1 and game.qi == qi and game.health == health)
	assert(game.progress.count("pill") == medicine and game.cooldowns.is_empty() and game.dash_left == 0.0)
	game._physics_process(Journey.FERRY_SECONDS * 0.5)
	assert(is_equal_approx(game.ferry_elapsed, 2.1) and game.ferry_side == 1 and wake.visible)
	assert(boat.position.z < start.z and boat.position.z > FerryView.berth(-1).y)
	assert(game.player.position.is_equal_approx(boat.position + Vector3.UP * FerryView.BOAT_DECK_HEIGHT))
	game._physics_process(Journey.FERRY_SECONDS * 0.5)
	assert(game.ferry_side == 0 and not wake.visible and game._location().is_equal_approx(Journey.FERRY_NORTH))
	assert(await _land_on_surface())
	_press(KEY_F)
	assert(game.ferry_side == -1 and wake.visible)
	game._physics_process(Journey.FERRY_SECONDS)
	assert(game.ferry_side == 0 and not wake.visible and game._location().is_equal_approx(Journey.FERRY_SOUTH))
	assert(await _land_on_surface())
	_press(KEY_F)
	assert(game.ferry_side == 1)
	await _click_atlas("home")
	assert(game.ferry_side == 0 and is_zero_approx(game.ferry_elapsed) and not wake.visible)

	assert(await _check_west_bridge())
	_press(KEY_F1)
	var help := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(help != null and game.journal.active_page == "help")
	for query in ["灯船", "西桥急铃"]:
		_filter_art(help, query)
		assert(_has_label_text(game.journal.page_content, query), query)
	_press(KEY_ESCAPE)
	_press(KEY_L)
	assert(game.journal.page_content.find_child("FerryJournal", true, false) != null)
	assert(game.journal.page_content.find_child("RoadEventJournal", true, false) != null)
	assert(_has_label_text(game.journal.page_content, "已听温澄"))
	assert(_click_named(game.journal.page_content, "JourneyStartButton"))
	_press(KEY_F)
	var cart_path := _find_button(game.journal.page_content, "前往西桥药车")
	assert(cart_path != null)
	cart_path.pressed.emit()
	assert(game._location().distance_to(Journey.ROAD_START) <= RoadEvent.ACTION_RADIUS)

	var cart := game.landscape.road_view.get_node("Cart") as Node3D
	var tracks := game.landscape.road_view.get_node("Tracks") as Node3D
	var sigil := game.landscape.road_view.get_node("Sigil") as Node3D
	var merchant := cart.get_node("Merchant") as Avatar
	assert(merchant != null and merchant.skeleton != game.character.skeleton)
	assert(cart.visible and tracks.visible and not sigil.visible)
	_press(KEY_F)
	assert(game.road_event.phase == RoadEvent.Phase.ESCORT and not tracks.visible)
	game._ground_teleport(Journey.ROAD_START + Vector2(12.0, 0.0), 0.0)
	game._tick_road(1.0)
	assert(game.road_event.cart == Journey.ROAD_START)
	game._ground_teleport(Journey.ROAD_TRACK, 0.0)
	_press(KEY_F)
	assert(game.road_event.phase == RoadEvent.Phase.ESCORT and not sigil.visible)

	game._ground_teleport(Journey.ROAD_START, 0.0)
	game._tick_road(1.0)
	assert(game.road_event.cart.distance_to(Journey.ROAD_AMBUSH) < Journey.ROAD_START.distance_to(Journey.ROAD_AMBUSH))
	assert(Vector2(cart.position.x, cart.position.z).is_equal_approx(game.road_event.cart))
	game._tick_road(1.0)
	assert(game.road_event.cart == Journey.ROAD_AMBUSH and game.enemies.size() == 2)
	assert(is_equal_approx(game.road_event.time_left, Journey.ROAD_SECONDS))
	game._tick_road(5.0)
	assert(game.road_event.time_left < Journey.ROAD_SECONDS and game.enemies.size() == 2)
	game._tick_road(Journey.ROAD_SECONDS)
	assert(game.road_event.phase == RoadEvent.Phase.WAITING and game.enemies.is_empty())
	assert(game.road_event.cart == Journey.ROAD_START and tracks.visible and not game.progress.road_rewarded)

	_press(KEY_F)
	game._tick_road(2.0)
	assert(game.enemies.size() == 2 and game.road_event.phase == RoadEvent.Phase.ESCORT)
	_defeat_oath_roster()
	assert(not game.progress.road_rewarded and not game.in_trial and not is_instance_valid(game.oath_chest))
	for step in 5:
		if game.progress.road_rewarded:
			break
		game._ground_teleport(game.road_event.cart, 0.0)
		game._tick_road(3.25)
	assert(_check_road_reward())
	assert(game.road_event.cart == Journey.ROAD_END and not cart.visible and not tracks.visible)
	_press(KEY_L)
	assert(_has_label_text(game.journal.page_content, "已领取 24 枚灵石和 24 点修为"))
	_press(KEY_ESCAPE)
	root.remove_child(game)
	game.queue_free()
	_open_session()
	assert(game.progress.ferry_story_heard and _check_road_reward())
	game._ground_teleport(Journey.ROAD_TRACK, 0.0)
	_press(KEY_F)
	assert(_check_road_reward() and game.enemies.is_empty())
	root.remove_child(game)
	game.queue_free()
	assert(DirAccess.remove_absolute(path) == OK)

	_open_session()
	game._ground_teleport(Journey.ROAD_TRACK, 0.0)
	_press(KEY_F)
	assert(game.road_event.phase == RoadEvent.Phase.TRACK and game.enemies.size() == 1)
	game._ground_teleport(Journey.ROAD_START, 0.0)
	_press(KEY_F)
	assert(game.road_event.phase == RoadEvent.Phase.TRACK and game.enemies.size() == 1)
	game._ground_teleport(Journey.ROAD_SIGIL, 0.0)
	_press(KEY_F)
	assert(not game.progress.road_rewarded)
	var wolf := game.enemies[0]
	assert(wolf.behavior == "road_wolf")
	var wolf_health := wolf.health
	_press(KEY_1)
	assert(wolf.health == wolf_health - 32)
	_defeat_oath_roster()
	assert(not game.progress.road_rewarded and game.enemies.is_empty())
	_press(KEY_F)
	assert(_check_road_reward())
	_press(KEY_F)
	var saved := Progress.new(path)
	assert(_check_road_reward() and saved.road_rewarded and not saved.ferry_story_heard)
	assert(saved.spirit_stones == Journey.ROAD_STONES and saved.xp == Journey.ROAD_XP)
	root.remove_child(game)
	game.queue_free()
	return DirAccess.remove_absolute(path) == OK

func _check_road_reward() -> bool:
	assert(game.road_event.phase == RoadEvent.Phase.DONE and game.progress.road_rewarded)
	assert(game.progress.spirit_stones == Journey.ROAD_STONES and game.progress.xp == Journey.ROAD_XP)
	assert(game.progress.realm_clears.is_empty() and game.progress.defeated == 0)
	assert(not game.in_trial and game.progress.stage == Data.Quest.ARRIVAL and not is_instance_valid(game.oath_chest))
	return true

func _land_on_surface() -> bool:
	for frame in 45:
		await physics_frame
		if frame > 0 and game.player.is_on_floor():
			return true
	return false

func _check_west_bridge() -> bool:
	var bridge := game.landscape.ferry_view.get_node("WestBridge") as Node3D
	assert(not bridge.find_children("*", "CollisionShape3D", true, false).is_empty())
	var center := Vector3(Journey.BRIDGE_X, Journey.bridge_height(Journey.BRIDGE_Z), Journey.BRIDGE_Z)
	game._teleport(center + Vector3.UP * 0.30, 0.0)
	assert(await _land_on_surface())
	assert(absf(game.player.position.y - center.y) < 0.12 and game.player.position.y > Journey.WATER_Y)
	_move_key(KEY_W, true)
	_move_key(KEY_SHIFT, true)
	for frame in 130:
		await physics_frame
		if game.player.position.z < Journey.BRIDGE_NORTH_Z - 0.15:
			break
	_move_key(KEY_W, false)
	_move_key(KEY_SHIFT, false)
	assert(game.player.position.z < Journey.BRIDGE_NORTH_Z - 0.15 and game.player.position.y > Journey.WATER_Y)
	return true

func _move_key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func _check_city_travel() -> bool:
	_open_session()
	var content := game.journal.page_content
	var sites := Data.atlas_sites()
	var progress := game.progress
	var items := progress.items.duplicate()
	assert(game.landscape.city_gates.size() == 9 and Data.Cities.SITES.size() == 9 and sites.size() == 52)
	var field := Vector2(73.0, 70.0)
	game._ground_teleport(field, 0.0)
	assert(game._city_origin().is_empty() and Data.nearest_city(field) == "way_south")
	_press(KEY_T)
	assert(game._location().is_equal_approx(Data.city_gate_point("way_south")) and game.player.is_on_floor())
	assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin == "way_south")
	assert((content.find_child("CityTravelConfirm", true, false) as Button).disabled)
	assert(_click_named(content, "CityRecallButton"))
	assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin == "way_south")
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

	for id: String in Data.Cities.SITES:
		var at_origin := game._city_origin()
		assert(not at_origin.is_empty(), id)
		_press(KEY_F)
		assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin == at_origin, id)
		var confirm := content.find_child("CityTravelConfirm", true, false) as Button
		assert(confirm != null and confirm.disabled and confirm.text == "已在此阵台", id)
		for destination: String in Data.Cities.SITES:
			assert(content.find_child("CityDestination_" + destination, true, false) is Button, destination)
		if id != at_origin:
			assert(_click_named(content, "CityDestination_" + id))
			confirm = content.find_child("CityTravelConfirm", true, false) as Button
			assert(confirm != null and not confirm.disabled and confirm.text == "传送至" + sites[id].title, id)
			confirm.pressed.emit()
			assert(game.journal.active_page.is_empty() and game._location().is_equal_approx(Data.city_gate_point(id)), id)
			assert(await _land_on_surface(), id)
		else:
			_press(KEY_ESCAPE)
		var gate := game.landscape.city_gates[id]
		assert(is_instance_valid(gate) and gate.has_node("Platform/PlatformGround"), id)
		assert(game._city_origin() == id and game.player.is_on_floor(), id)

	_press(KEY_F)
	assert(game.journal.city_travel_origin == "way_south")
	assert(_click_named(content, "CityDestination_snow"))
	var gate_position: Vector3 = game.landscape.city_gates.way_south.position
	game._teleport(gate_position + Vector3.UP * 3.5, 0.0)
	assert(game._city_origin().is_empty())
	assert(_click_named(content, "CityTravelConfirm"))
	assert(game.journal.active_page == "city_travel" and game.player.position.is_equal_approx(gate_position + Vector3.UP * 3.5))
	_press(KEY_ESCAPE)
	game._ground_teleport(field, 0.0)
	game.journal.city_travel_requested.emit("snow", "home")
	game.journal.city_travel_requested.emit("", "nonexistent_city")
	assert(game._location().is_equal_approx(field))

	_press(KEY_M)
	assert(_click_named(game.journal, "CityTravelButton"))
	assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin.is_empty())
	assert(_click_named(content, "CityDestination_forge"))
	var direct := content.find_child("CityTravelConfirm", true, false) as Button
	assert(direct != null and direct.text == "前往阵台" and not direct.disabled)
	direct.pressed.emit()
	assert(game._location().is_equal_approx(Data.city_gate_point("forge")))
	await _click_atlas("home")
	assert(game._location().distance_to(sites.home.point) < 2.5 and game._city_origin().is_empty())
	assert(not game._location().is_equal_approx(Data.city_gate_point("home")))

	await _click_atlas("trial")
	var position_before := game.player.position
	var enemies_before := game.enemies.size()
	_press(KEY_T)
	assert(game.in_trial and game.active_realm == "trial" and game.enemies.size() == enemies_before)
	assert(game.player.position.is_equal_approx(position_before) and game.journal.active_page.is_empty())
	await _click_atlas("way_start")
	game._ground_teleport(Journey.FERRY_SOUTH, 0.0)
	assert(await _land_on_surface())
	_press(KEY_F)
	assert(game.ferry_side == 1)
	position_before = game.player.position
	_press(KEY_T)
	assert(game.ferry_side == 1 and game.player.position.is_equal_approx(position_before) and game.journal.active_page.is_empty())
	_press(KEY_M)
	assert(_click_named(game.journal, "CityTravelButton") and _click_named(content, "CityRecallButton"))
	assert(game.ferry_side == 1 and game.journal.active_page == "city_travel")
	_press(KEY_ESCAPE)
	await _click_atlas("home")
	assert(game.ferry_side == 0)

	_press(KEY_M)
	_press(KEY_T)
	assert(game._city_origin() == "home" and game.journal.active_page == "city_travel")
	assert(game.journal.city_travel_origin == "home" and game.player.is_on_floor())
	assert(_click_named(content, "CityTrack_yunling_shrine"))
	assert(progress.travel_marker == "yunling_shrine" and game.journal.tracked_site.is_equal_approx(sites.yunling_shrine.point))
	assert(game._city_origin() == "home")
	assert(_click_named(content, "CityTrack_yunling_shrine"))
	assert(progress.travel_marker.is_empty() and game.journal.tracked_site == Vector2.INF)
	_press(KEY_ESCAPE)
	_press(KEY_M)
	await process_frame
	var chart := content.find_child("AtlasChart", true, false) as Atlas
	assert(chart != null and chart.tracked_site == Vector2.INF)
	var mark := InputEventMouseButton.new()
	mark.button_index = MOUSE_BUTTON_RIGHT
	mark.pressed = true
	mark.position = chart._project(sites.way_watch.point)
	chart._gui_input(mark)
	assert(progress.travel_marker == "way_watch" and game.journal.active_page == "map")
	chart = content.find_child("AtlasChart", true, false) as Atlas
	assert(chart.tracked_site.is_equal_approx(sites.way_watch.point))
	var atlas_search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	atlas_search.grab_focus()
	_press(KEY_T, "t")
	assert(atlas_search.text == "t" and game.journal.active_page == "map")
	_press(KEY_ESCAPE)
	_press(KEY_F1)
	var help := game.journal.find_child("HelpSearch", true, false) as LineEdit
	for query in ["城际传送", "回城", "回城同步", "设为路标"]:
		_filter_art(help, query)
		var topic := "九城传送" if query == "城际传送" else "回最近主城与路标"
		assert(_has_label_text(content, topic), query)
	_press(KEY_ESCAPE)
	assert(progress.stage == Data.Quest.ARRIVAL and progress.realm_clears.is_empty())
	assert(progress.spirit_stones == 0 and progress.xp == 0 and progress.items == items)
	var record := Profile.read_record(path)
	assert(int(record.get("version", 0)) >= 10 and record.get("travel_marker") == "way_watch")
	root.remove_child(game)
	game.queue_free()
	_open_session()
	assert(game.progress.travel_marker == "way_watch" and game.journal.tracked_site.is_equal_approx(sites.way_watch.point))
	assert(game.progress.stage == Data.Quest.ARRIVAL)
	root.remove_child(game)
	game.queue_free()
	return DirAccess.remove_absolute(path) == OK

func _check_open_world() -> bool:
	_open_session(false)
	for frame in 75:
		await physics_frame
	assert(game.progress.stage == Data.Quest.ARRIVAL)
	assert(game.health == game.progress.max_health() and game.weapon_combat_left == 0.0,
		"A fresh character entered patrol combat while standing at the starting point")
	assert(_check_shared_cast())
	assert(Data.atlas_sites().size() == 52 and Data.REALM_REWARD_ORDER.size() == 11)
	for id in Data.SKILLS:
		assert(game.progress.learned(id) == (id in Data.STARTER_ARTS))

	var help := game.journal.find_child("HelpButton", true, false) as Button
	assert(help != null)
	help.pressed.emit()
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null and search.has_focus())
	search.text = "芦灯驿"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.get_child_count() >= 1)
	search.text = "药雾坡"
	search.text_changed.emit(search.text)
	assert(_has_label_text(game.journal.page_content, "采集青露草"))
	search.text = "鼠标指针"
	search.text_changed.emit(search.text)
	assert(_has_label_text(game.journal.page_content, "按住 Alt 显示游戏光标"))
	_press(KEY_M)
	assert(game.journal.active_page == "help")
	search.text = "nothing_matches_this"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.get_child_count() == 1)
	assert(_has_label_text(game.journal.page_content, "没有找到相关条目"))
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

	_press(KEY_H)
	assert(game.journal.active_page == "shop")
	assert(game.journal.find_child("Buy_sigil_sword", true, false) is Button)
	_press(KEY_ESCAPE)

	var from := game.player.position
	_press(KEY_Q)
	for frame in 12:
		await physics_frame
	assert(game.player.position.distance_to(from) > 2.0)
	_press(KEY_E)
	assert(game.ward_health == 30.0)
	var shielded_health := game.health
	game._enemy_strike(game.player.position, 2.0, 20)
	assert(game.health == shielded_health and game.ward_health == 30.0)
	game.player.position = game._ground_landing_point(Data.HERBS[1])
	assert(not game._in_sect())
	game._enemy_strike(game.player.position, 2.0, 20)
	assert(game.health == shielded_health and game.ward_health == 10.0)

	await _click_atlas("herbs")
	assert(game.player.position.z > Data.HERBS[1].y)
	await _click_atlas("gate")
	_press(KEY_F)
	assert(game.active_realm == "trial" and game.progress.stage == Data.Quest.ARRIVAL)
	await _click_atlas("snow")
	_press(KEY_F)
	var action := _find_button(game.journal.page_content, "接取剿敌悬赏")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.bounty_start == 0)
	_press(KEY_F)
	await _click_atlas("trial")
	assert(game.in_trial and game.active_realm == "trial" and game.enemies.size() == 3)
	for foe in game.enemies.duplicate():
		game._hit(foe, 300)
	assert(game.progress.realm_clears.trial == 1 and game.progress.stage == Data.Quest.ARRIVAL)
	var combat_stones := game.progress.spirit_stones
	await _click_atlas("snow")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "结算悬赏（3 / 3）")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.spirit_stones == combat_stones + 18 and game.progress.bounty_start == -1)
	_press(KEY_F)

	await _click_atlas("ferry")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "接取驿信")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.count("letter") == 1)
	_press(KEY_F)
	await _click_atlas("marsh")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "交付驿信")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.deliveries == 1 and game.progress.count("letter") == 0)
	action = _find_button(game.journal.page_content, "买小还丹（8 灵石）")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.count("pill") == 3 and game.progress.spirit_stones == combat_stones + 20)
	action = _find_button(game.journal.page_content, "出售照脉灵砂（5 灵石）")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.count("stone") == 0 and game.progress.realm_clears.trial == 1)
	_press(KEY_F)
	await _click_atlas("forest")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "采篁叶")
	assert(action != null)
	action.pressed.emit()
	action = _find_button(game.journal.page_content, "炼小还丹（2 叶 · 3 灵石）")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.count("sage") == 0 and game.progress.count("pill") == 4)
	_press(KEY_F)

	for id in Data.Realms.SITES:
		if id == Data.PINE_CAMP:
			continue
		await _click_atlas(id)
		assert(game.active_realm == id and game.enemies.size() > 0 and game.realm_decoration != null)
		assert(not game.enemies[0].display_name.is_empty())
		for foe in game.enemies.duplicate():
			game._hit(foe, 1000)
		if Data.Wishes.TOKEN_NAMES.has(id):
			assert(is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has(id))
			_claim_oath_chest()
		await _click_atlas("home")
		assert(not game.in_trial and game.enemies.is_empty())
	assert(game.progress.realm_clears.size() == 10)
	await _click_atlas("trial")
	for foe in game.enemies.duplicate():
		game._hit(foe, 1000)
	assert(game.progress.realm_clears.trial == 2)
	for id in Data.Equipment.REWARD_WEAPONS:
		assert(game.progress.count(id) == 1)
	assert(await _check_gear_and_practice())
	assert(game.progress.stage == Data.Quest.ARRIVAL)

	for point: Vector2 in Data.HERBS:
		_at(point)
		_press(KEY_F)
	assert(game.progress.gathered.size() == 3 and game.progress.stage == Data.Quest.ARRIVAL)
	await _click_atlas("home")
	_press(KEY_F)
	assert(game.progress.stage == Data.Quest.REPORT)
	_press(KEY_F)
	_press(KEY_F)
	assert(game.progress.stage == Data.Quest.RETURN)
	_press(KEY_F)
	_press(KEY_F)
	assert(game.progress.stage == Data.Quest.COMPLETE)
	root.remove_child(game)
	game.queue_free()
	return true

func _check_shared_cast() -> bool:
	assert(game.landscape.actors.size() == Data.Regions.SITES.size())
	var cast := {"guide": {"avatar": game.landscape.guide, "appearance": Data.GUIDE_APPEARANCE, "point": Data.GUIDE}}
	for id: String in Data.Regions.SITES:
		var site: Dictionary = Data.Regions.SITES[id]
		assert(game.landscape.actors.has(id))
		cast[id] = {"avatar": game.landscape.actors[id], "appearance": site.appearance, "point": site.point}

	var player := game.character
	var rigs := {}
	rigs[player.skeleton] = true
	var faces := {}
	faces[_face_shape(player.settings)] = true
	for id: String in cast:
		var member: Dictionary = cast[id]
		var actor := member.avatar as Avatar
		assert(actor != null and actor.skeleton != null and actor.scale == player.scale, id)
		assert(actor.skeleton.find_bone("J_Bip_C_Head") >= 0 and not rigs.has(actor.skeleton), id)
		rigs[actor.skeleton] = true
		var expected := Profile.seeded_character(id, member.appearance)
		assert(actor.settings == expected and Profile.validate(actor.settings) == actor.settings, id)
		assert(actor.current_style == Profile.fit_style(expected), id)
		assert(Vector2(actor.global_position.x, actor.global_position.z).is_equal_approx(member.point), id)
		var shape := _face_shape(expected)
		assert(not faces.has(shape), id)
		faces[shape] = true
		assert(_has_deformed_face(actor), id)

	var first := Profile.seeded_character("cast_check_a", {"face_width": 130.0})
	assert(first.face_width == 100.0 and first == Profile.seeded_character("cast_check_a", {"face_width": 130.0}))
	assert(_face_shape(first) != _face_shape(Profile.seeded_character("cast_check_b", {"face_width": 130.0})))
	assert(player.settings == game.character_data)
	return true

func _face_shape(settings: Dictionary) -> Vector4:
	return Vector4(settings.face_width, settings.face_length, settings.jaw, settings.chin)

func _has_deformed_face(actor: Avatar) -> bool:
	for source: Dictionary in actor.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			if not role.contains("Face") or not role.ends_with("_SKIN"):
				continue
			var original: PackedVector3Array = source.arrays[i][Mesh.ARRAY_VERTEX]
			var rendered: PackedVector3Array = source.node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			assert(original.size() == rendered.size(), actor.settings.name)
			var changed := false
			for j in original.size():
				assert(rendered[j].distance_to(actor._deform(original[j], role)) < 0.00001, actor.settings.name)
				changed = changed or rendered[j].distance_to(original[j]) > 0.00001
			return changed
	return false

func _check_gear_and_practice() -> bool:
	await _click_atlas("forge")
	_press(KEY_F)
	var action := _find_button(game.journal.page_content, "查看炼器坊货单")
	assert(action != null)
	action.pressed.emit()
	assert(game.journal.active_page == "shop")
	var buy := game.journal.find_child("Buy_sigil_sword", true, false) as Button
	assert(buy != null)
	buy.pressed.emit()
	assert(game.progress.count("sigil_sword") == 1)
	buy = game.journal.find_child("Buy_sigil_sword", true, false) as Button
	assert(buy.disabled)
	game.journal.open_shop("marsh")
	buy = game.journal.find_child("Buy_herb", true, false) as Button
	assert(buy != null)
	buy.pressed.emit()
	_press(KEY_B)
	assert(_click_named(game.journal.page_content, "BagItem_sigil_sword"))
	var equip := game.journal.find_child("Use_sigil_sword", true, false) as Button
	assert(equip != null)
	equip.pressed.emit()
	assert(game.progress.held_weapon() == "sigil_sword")
	assert(_click_named(game.journal.page_content, "BagItem_bronze_oracle"))
	var slot := game.journal.find_child("Slot_bronze_oracle_1", true, false) as Button
	assert(slot != null)
	slot.pressed.emit()
	assert(_click_named(game.journal.page_content, "BagItem_herb"))
	slot = game.journal.find_child("Slot_herb_1", true, false) as Button
	assert(slot != null)
	slot.pressed.emit()
	_press(KEY_ESCAPE)
	_press(KEY_X)
	assert(game.progress.held_weapon() == "bronze_oracle" and is_instance_valid(game.held_prop))
	game.health -= 37
	var hurt_health := game.health
	var available_pills := game.progress.count("pill")
	_press(KEY_6)
	assert(game.progress.count("herb") == 0 and game.health == hurt_health + 20)
	_press(KEY_5)
	assert(game.progress.count("pill") == available_pills and game.medicine_cooldown > 0.0)

	await _click_atlas("archive")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "拓印古碑")
	assert(action != null)
	action.pressed.emit()
	assert(game.progress.count("rubbing") == 1)
	assert(_find_button(game.journal.page_content, "拓印古碑") == null)
	_press(KEY_F)
	await _click_atlas("tea")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "休息整顿")
	assert(action != null)
	action.pressed.emit()
	assert(game.health == game.progress.max_health() and game.medicine_cooldown == 0.0)
	_press(KEY_F)

	await _click_atlas("steppe")
	_press(KEY_F)
	action = _find_button(game.journal.page_content, "进入练功场")
	assert(action != null)
	action.pressed.emit()
	assert(game.active_realm == "practice" and game.enemies.size() == 3 and game.progress.practice_best_ms == 0)
	var defeated_before := game.progress.defeated
	var xp_before := game.progress.xp
	for frame in 8:
		await physics_frame
	var foe := game.enemies[0]
	game._teleport(foe.position + Vector3(0, 0.1, 3.2), 0.0)
	# Leave room to measure both hits at the earned rank before the dummy is defeated.
	foe.health = 200
	var before := foe.health
	var weapon := Data.Equipment.weapon("bronze_oracle")
	var damage_scale := (1.0 + float(Data.RANKS[game.progress.rank_index()].damage) / 100.0)
	var basic_damage := roundi(float(weapon.damage) * damage_scale)
	var spark_damage := roundi(float(Data.SKILLS.spark.damage) * float(weapon.skill_scale) * damage_scale)
	_press(KEY_J)
	assert(foe.health == before - basic_damage, "Practice basic expected %d, dealt %d with %s at rank %d" % [
		basic_damage, before - foe.health, game.progress.held_weapon(), game.progress.rank_index()])
	_press(KEY_1)
	assert(foe.health == before - basic_damage - spark_damage, "Practice art %s expected %d, dealt %d on %s (%d HP before)" % [
		game.progress.slots[3], spark_damage, before - basic_damage - foe.health, foe.display_name, before])
	for target in game.enemies.duplicate():
		game._hit(target, 1000)
	assert(game.progress.practice_best_ms > 0)
	assert(game.progress.defeated == defeated_before and game.progress.xp == xp_before)
	var record := game.progress.practice_best_ms
	await _click_atlas("practice")
	game.practice_elapsed = Data.PRACTICE_TIME
	await physics_frame
	await physics_frame
	assert(game.enemies.is_empty() and game.progress.practice_best_ms == record)
	await _click_atlas("home")
	return true

func _click_atlas(id: String) -> void:
	_press(KEY_M)
	await process_frame
	assert(game.journal.active_page == "map")
	var overworld := game.journal.find_child("RealmOverworldButton", true, false) as Button
	if is_instance_valid(overworld):
		overworld.pressed.emit()
	var mode := game.journal.atlas_inspect_button
	if mode.button_pressed:
		mode.button_pressed = false
		mode.pressed.emit()
	var chart := game.journal.page_content.find_child("AtlasChart", true, false) as Atlas
	assert(chart != null and chart.sites.has(id))
	var click := InputEventMouseButton.new()
	click.position = chart._project(chart.sites[id].point)
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	chart._gui_input(click)
	assert(game.journal.active_page.is_empty())

func _check_skill_keys() -> void:
	var keys: Array[Key] = [KEY_Q, KEY_E, KEY_R, KEY_1, KEY_2, KEY_3, KEY_4]
	assert(game.journal.hotkeys.size() == keys.size())
	for i in keys.size():
		var key_name := OS.get_keycode_string(keys[i])
		var badge := game.journal.hotkeys[i].find_child("Key", true, false) as Label
		assert(badge != null and badge.is_visible_in_tree() and badge.text == key_name)
		_press(KEY_K)
		assert(_click_named(game.journal.page_content, "SkillSelect_restore"))
		assert(_click_named(game.journal.page_content, "Slot_restore_%d" % i))
		_press(KEY_ESCAPE)
		game.health = 58
		game.qi = 100
		game.cooldowns.clear()
		_press(keys[i])
		assert(game.health == 96 and game.qi == 82)

func _open_session(persistent := true) -> void:
	game = Session.new()
	game.profile_path = profile_path if persistent else ""
	game.character_data = Profile.defaults()
	game.character_data.face_width = 76.0
	game.character_data.hair_color = "#9364a2"
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _at(place: Vector2) -> void:
	game._ground_teleport(place, 0.0)

func _press(key: Key, typed := "") -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	if not typed.is_empty():
		event.unicode = typed.unicode_at(0)
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func _find_button(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == text:
			return child
		var action := _find_button(child, text)
		if action != null:
			return action
	return null
