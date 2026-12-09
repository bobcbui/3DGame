extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const REAL_WEAPON := "deep_moon"
const LOAN := "reed_rapier"
const LEGACY_BAR := ["dash", "tide_echo", "restore", "spark", "seal", "", ""]
const REAL_BAR := ["dash", "tide_echo", "restore", "spark", "seal", "barrier", "fan"]
const TEST_BAR := ["starfall", "spark", "bell_gust", "barrier", "jade_mending", "white_vine", "ground_pulse"]
const BEST_TIME := 1774
# Maximum practice rank and the borrowed flying sword's level-two mastery.
const PRACTICE_DAMAGE_SCALE := 1.30 * (1.0 + 0.08 * 1.12)

var profile_path := "user://cultivation_practice_sandbox_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session
var original: Dictionary
var real_vitals: Dictionary

func _initialize() -> void:
	create_timer(45.0).timeout.connect(func():
		if is_instance_valid(game) and game.get_parent() == root:
			root.remove_child(game)
			game.queue_free()
		_remove_save()
		push_error("Cultivation practice sandbox checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_seed_v18())
	_open_session()
	assert(_check_initial_state())
	await _enter_practice()
	assert(_check_timed())
	_set_real_vitals()
	if DisplayServer.get_name() != "headless":
		assert(await _open_controls_with_mouse())
	_switch_mode("sandbox")
	assert(_check_temporary_setup())
	assert(_check_delayed_stats())
	assert(_check_combo_and_reset())
	assert(_check_reactions())
	assert(_check_star_trial())
	assert(await _check_restore_modes())
	assert(await _check_reload())
	game.queue_free()
	await game.tree_exited
	_remove_save()
	print("MORPH_CULTIVATION_PRACTICE_SANDBOX_OK")
	quit()

func _seed_v18() -> bool:
	return Profile.write_record({"format": Progress.FORMAT, "version": 18, "xp": 86, "spirit_stones": 312,
		"items": {REAL_WEAPON: 1, "blade": 1, "pill": 3}, "weapon_slots": ["blade", REAL_WEAPON, ""],
		"active_weapon_slot": 1, "medicine_slots": ["pill", "", ""], "slots": LEGACY_BAR,
		"weapon_runes": {REAL_WEAPON: "returning"}, "star_form": "focus", "practice_best_ms": BEST_TIME}, save_path) == OK

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "练武试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)

func _check_initial_state() -> bool:
	if not _real_loadout("focus"):
		push_error("PRACTICE_MIGRATION_DIAGNOSTIC weapon=%s slots=%s skills=%s medicines=%s rune=%s star=%s xp=%d stones=%d best=%d" % [
			game.progress.held_weapon(), game.progress.weapon_slots, game.progress.slots,
			game.progress.medicine_slots, game.progress.weapon_rune(REAL_WEAPON), game.progress.star_form,
			game.progress.xp, game.progress.spirit_stones, game.progress.practice_best_ms])
		quit(1)
		return false
	assert(game.practice == null and not game.in_trial)
	assert(not game.journal.practice_readout.visible)
	_press(KEY_X)
	original = Profile.read_record(save_path)
	assert(int(original.version) == Progress.SAVE_VERSION)
	_press(KEY_U)
	assert(game.journal.active_page.is_empty())
	game.journal.practice_mode_requested.emit("sandbox")
	game.journal.practice_weapon_requested.emit(1, LOAN)
	game.journal.practice_skill_requested.emit(0, "starfall")
	game.journal.practice_star_requested.emit("shower")
	game.journal.practice_star_confirm_requested.emit()
	assert(not game.in_trial and game.practice == null and _real_loadout("focus"))
	assert(Profile.read_record(save_path) == original)
	_click("HelpButton")
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null and search.is_visible_in_tree())
	search.text = "实时连段"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(entry: Label) -> bool: return "右上角实时显示连段" in entry.text))
	_close()
	return true

func _enter_practice() -> void:
	_press(KEY_M)
	var field := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(field != null and game.journal.active_page == "map")
	field.text = Data.site("practice").title
	field.text_changed.emit(field.text)
	_click("AtlasDestination_practice")
	_click("AtlasDetailTravel")
	var deadline := Time.get_ticks_msec() + 8000
	while not game.in_trial and Time.get_ticks_msec() < deadline:
		await process_frame
	if not game.in_trial or game.active_realm != "practice":
		push_error("PRACTICE_ENTRY_DIAGNOSTIC active=%s realm=%s page=%s loading=%s map_loading=%s queued=%s city_pending=%s ferry_serial=%d ferry_pending=%s party=%s travel_connections=%d" % [
			game.in_trial, game.active_realm, game.journal.active_page, game.is_loading(), game.map_loading_enabled,
			game.is_queued_for_deletion(), game.party.city_travel_pending, game._ferry_serial,
			game.party.ferry_pending, game.party.mode, game.journal.travel_requested.get_connections().size()])
		quit(1)
		return

func _check_timed() -> bool:
	assert(game.in_trial and game.active_realm == "practice" and game.practice == null)
	assert(not game.journal.practice_readout.visible)
	assert(game.enemies.size() == 3 and game.practice_elapsed == 0.0)
	for foe: Enemy in game.enemies:
		assert(foe.health == 90 and foe.behavior == "practice")
	assert(game._effective_weapon() == REAL_WEAPON and game._tide_rune() == "returning")
	assert(game.progress.practice_best_ms == BEST_TIME)
	return true

func _check_temporary_setup() -> bool:
	assert(game.practice != null and game.enemies.size() == 3)
	assert(_counts(game.practice.snapshot(), 0, 0, 0))
	assert(not game.journal.practice_readout.visible)
	for foe: Enemy in game.enemies:
		assert(foe.behavior == "practice")
	_open_controls()
	_pick("PracticeWeapon_1", LOAN)
	for index in TEST_BAR.size():
		_pick("PracticeSkill_%d" % index, TEST_BAR[index])
	_pick("PracticeSkill_1", TEST_BAR[0])
	assert(game.practice.slots.slice(0, 2) == [TEST_BAR[1], TEST_BAR[0]])
	var first := game.journal.find_child("PracticeSkill_0", true, false) as OptionButton
	assert(first.get_item_metadata(first.selected) == TEST_BAR[1])
	_pick("PracticeSkill_0", TEST_BAR[0])
	assert(game.practice.slots == TEST_BAR and game.progress.slots == REAL_BAR)
	game.journal.practice_weapon_requested.emit(-1, "red_spear")
	game.journal.practice_skill_requested.emit(8, "moon_confluence")
	_close()
	_press(KEY_X)
	assert(game._effective_weapon() == LOAN and game.progress.count(LOAN) == 0)
	assert(game.practice.skill_level("flying_mastery") == 2)
	for index in TEST_BAR.size():
		assert(Data.SKILLS[TEST_BAR[index]].name in game.journal.hotkeys[index].tooltip_text)
	_press(KEY_K)
	var field := game.journal.find_child("SkillSearch", true, false) as LineEdit
	field.text = Data.SKILLS.moon_confluence.name
	field.text_changed.emit(field.text)
	_click("Slot_moon_confluence_6")
	_close()
	assert(Data.SKILLS.moon_confluence.name in game.journal.hotkeys[6].tooltip_text)
	_open_controls()
	_pick("PracticeSkill_6", "ground_pulse")
	_close()
	_press(KEY_Z)
	assert(game._effective_weapon() != LOAN and Data.SKILLS.starfall.name not in game.journal.hotkeys[0].tooltip_text)
	_press(KEY_X)
	assert(game._effective_weapon() == LOAN and Data.SKILLS.starfall.name in game.journal.hotkeys[0].tooltip_text)
	assert(_real_loadout("focus") and Profile.read_record(save_path) == original)
	assert(is_equal_approx(game.qi, 100.0) and game.cooldowns.is_empty())
	return true

func _check_delayed_stats() -> bool:
	var foe := _stand_near_first_target()
	var health_before := foe.health
	var basic_damage := roundi(float(Data.Equipment.weapon(LOAN).damage) * PRACTICE_DAMAGE_SCALE)
	var scale := float(Data.Equipment.weapon(LOAN).skill_scale) * PRACTICE_DAMAGE_SCALE
	var spark_damage := roundi(float(Data.SKILLS.spark.damage) * scale)
	assert(game.practice.skill_level("starfall") == 3)
	var star_damage := roundi(float(Data.SKILLS.starfall.damage) * 1.24 * scale * float(Data.FieldArts.FORMS.focus.multiplier))
	_press(KEY_J)
	game._cast_slot(0, foe.position)
	_press(KEY_E)
	var record := game.practice.snapshot()
	assert(_row_matches(record, "@" + LOAN, 1, 1, basic_damage))
	assert(_row_matches(record, "starfall", 1, 0, 0))
	assert(_row_matches(record, "spark", 1, 1, spark_damage))
	assert(_counts(record, 3, 2, basic_damage + spark_damage))
	assert(foe.health == health_before)
	assert(_check_live_combo(2, basic_damage + spark_damage))
	assert(_check_live_line(0, Data.SKILLS.spark.name, 1, spark_damage))
	assert(_check_live_line(1, Data.SKILLS.starfall.name, 0, 0))
	assert(_check_live_line(2, str(Data.Equipment.weapon(LOAN).name) + " · 普攻", 1, basic_damage))
	_open_controls()
	assert(not game.journal.practice_readout.visible)
	assert(_check_source_cells("basic_" + LOAN, str(Data.Equipment.weapon(LOAN).name), 1, basic_damage))
	assert(_check_source_cells("starfall", Data.SKILLS.starfall.name, 0, 0))
	assert(_check_source_cells("spark", Data.SKILLS.spark.name, 1, spark_damage))
	assert(not _label("PracticeSourcesEmpty").visible)
	_close()
	assert(game.journal.practice_readout.visible)
	_advance(0.53)
	assert(_row_matches(game.practice.snapshot(), "starfall", 1, 0, 0))
	_advance(1.10)
	record = game.practice.snapshot()
	assert(_row_matches(record, "starfall", 1, 3, star_damage * 3))
	assert(_counts(record, 3, 5, basic_damage + spark_damage + star_damage * 3))
	assert(foe.health == health_before and _counts(record.combo, 3, 5, int(record.damage)))
	assert(_check_live_combo(5, int(record.damage)))
	assert(_check_live_line(1, Data.SKILLS.starfall.name, 3, star_damage * 3))
	_open_controls()
	var stats := _label("PracticeStats")
	var combo := _label("PracticeCombo")
	var sequence := _label("PracticeSequence")
	assert(stats.is_visible_in_tree() and "3 次出手" in stats.text and "%d 伤害" % int(record.damage) in stats.text)
	assert(combo.is_visible_in_tree() and "5 命中" in combo.text)
	assert(sequence.is_visible_in_tree() and Data.SKILLS.starfall.name in sequence.text)
	assert(_check_source_cells("starfall", Data.SKILLS.starfall.name, 3, star_damage * 3))
	assert(_check_source_cells("spark", Data.SKILLS.spark.name, 1, spark_damage))
	_click("PracticeResetCooldowns")
	assert(game.basic_cooldown == 0.0 and game.cooldowns.is_empty())
	assert(_counts(game.practice.snapshot(), 3, 5, int(record.damage)) and Profile.read_record(save_path) == original)
	assert(_check_source_cells("starfall", Data.SKILLS.starfall.name, 3, star_damage * 3))
	_close()
	return true

func _check_combo_and_reset() -> bool:
	var old_target: Enemy = game.enemies[0]
	_open_controls()
	_click("PracticeResetRound")
	assert(_label("PracticeSourcesEmpty").is_visible_in_tree())
	var old_row := game.journal.find_child("PracticeRound_starfall", true, false) as Label
	assert(old_row == null or not old_row.is_visible_in_tree())
	_close()
	assert(game.enemies.size() == 3 and _counts(game.practice.snapshot(), 0, 0, 0))
	assert(not game.journal.practice_readout.visible)
	assert(game.enemies[0] != old_target)
	assert(game.health == game.practice.max_health() and is_equal_approx(game.qi, 100.0))
	assert(game.cooldowns.is_empty() and game.spells.field_snapshot().is_empty())
	assert(game._effective_weapon() == LOAN)
	_stand_near_first_target()
	var hit := roundi(float(Data.Equipment.weapon(LOAN).damage) * PRACTICE_DAMAGE_SCALE)
	_press(KEY_J)
	_advance(2.9)
	_press(KEY_J)
	var record := game.practice.snapshot()
	assert(_counts(record, 2, 2, hit * 2) and _counts(record.combo, 2, 2, hit * 2))
	assert(record.combo.sequence == ["@" + LOAN, "@" + LOAN])
	_advance(3.1)
	_press(KEY_J)
	record = game.practice.snapshot()
	assert(_counts(record, 3, 3, hit * 3) and _counts(record.combo, 1, 1, hit))
	assert(record.combo.sequence == ["@" + LOAN])
	assert(_check_live_combo(1, hit))
	assert(not _label("PracticeLiveSource1").is_visible_in_tree())
	_advance(3.1)
	_press(KEY_E)
	var spark_damage := roundi(float(Data.SKILLS.spark.damage) * float(Data.Equipment.weapon(LOAN).skill_scale)
		* PRACTICE_DAMAGE_SCALE)
	_open_controls()
	assert(_check_source_cells("basic_" + LOAN, str(Data.Equipment.weapon(LOAN).name), 3, hit * 3, false))
	assert(_check_source_cells("spark", Data.SKILLS.spark.name, 1, spark_damage))
	_close()
	assert(game.practice_elapsed == 0.0 and game.progress.practice_best_ms == BEST_TIME)
	return true

func _check_reactions() -> bool:
	_reset_round()
	var foe := _stand_near_first_target()
	var before := foe.health
	var old_health := float(game.practice.max_health()) * 0.5 + 12.0
	game.health = old_health
	game._refresh_hud()
	_press(KEY_R)
	assert(_counts(game.practice.snapshot(), 0, 0, 0) and game.health == old_health)
	_open_controls()
	_click("PracticeCounter")
	_close()
	var hit := roundi(float(Data.SKILLS.bell_gust.damage) * float(Data.Equipment.weapon(LOAN).skill_scale)
		* PRACTICE_DAMAGE_SCALE)
	var record := game.practice.snapshot()
	assert(is_equal_approx(game.health, old_health - 42.0 + float(Data.SKILLS.jade_mending.heal)))
	assert(foe.health == before and _row_matches(record, "bell_gust", 1, 1, hit))
	assert(_row_matches(record, "jade_mending", 1, 0, 0))
	assert(_real_loadout("focus") and Profile.read_record(save_path) == original)
	return true

func _check_star_trial() -> bool:
	_reset_round()
	_open_controls()
	var confirm := _button("PracticeConfirmStar")
	assert(confirm == null or confirm.disabled)
	game.journal.practice_star_confirm_requested.emit()
	assert(_real_loadout("focus") and Profile.read_record(save_path) == original)
	_click("PracticeStar_shower")
	assert(game.journal.active_page.is_empty() and _has_star_field("shower"))
	assert(_real_loadout("focus") and Profile.read_record(save_path) == original)
	_open_controls()
	_click("PracticeConfirmStar")
	var expected := original.duplicate(true)
	expected.star_form = "shower"
	var confirmed := Profile.read_record(save_path)
	var checkpoint: Dictionary = confirmed.journey_checkpoint
	assert(checkpoint.point == original.journey_checkpoint.point and checkpoint.facing == original.journey_checkpoint.facing)
	for key: String in ["health", "qi", "basic_cooldown", "medicine_cooldown", "recovery_left"]:
		assert(is_equal_approx(float(checkpoint[key]), float(real_vitals[key])), key)
	assert(checkpoint.cooldowns == real_vitals.cooldowns)
	expected.journey_checkpoint = checkpoint
	assert(_real_loadout("shower") and confirmed == expected)
	_open_controls()
	_click("PracticeStar_standard")
	assert(game.journal.active_page.is_empty() and _has_star_field(""))
	assert(_real_loadout("shower") and Profile.read_record(save_path) == expected)
	original = expected
	return true

func _check_restore_modes() -> bool:
	_switch_mode("timed")
	assert(_check_timed() and _real_loadout("shower"))
	assert(game.spells.field_snapshot().is_empty() and _vital_state() == real_vitals)
	assert(Profile.read_record(save_path) == original)
	_switch_mode("sandbox")
	assert(game.practice != null and _counts(game.practice.snapshot(), 0, 0, 0))
	_open_controls()
	_pick("PracticeWeapon_1", LOAN)
	_pick("PracticeSkill_0", "storm_canon")
	_close()
	_press(KEY_X)
	assert(game._effective_weapon() == LOAN and Data.SKILLS.storm_canon.name in game.journal.hotkeys[0].tooltip_text)
	game.journal.travel_requested.emit("home")
	assert(not game.in_trial and game.practice == null and _real_loadout("shower"))
	assert(not game.journal.practice_readout.visible)
	assert(game._effective_weapon() == REAL_WEAPON and game._tide_rune() == "returning")
	assert(Data.SKILLS.dash.name in game.journal.hotkeys[0].tooltip_text)
	assert(game.spells.field_snapshot().is_empty() and Profile.read_record(save_path) == original)
	var traveled_vitals := real_vitals.duplicate()
	traveled_vitals.merge({"ward_health": 0.0, "ward_left": 0.0, "guard_left": 0.0}, true)
	assert(_vital_state() == traveled_vitals)

	var entrance := Data.Cities.practice_point("home")
	var facing := 0.48
	game._ground_teleport(entrance, facing)
	game.ward_health = 17.0
	game.ward_left = 2.36
	game.spells.guard_left = 1.21
	var entrance_vitals := _vital_state()
	_press(KEY_F)
	assert(game.in_trial and game.practice_city == "home" and game.practice != null)
	assert(game.outside_realm.is_equal_approx(entrance))
	_open_controls()
	_pick("PracticeWeapon_1", LOAN)
	_pick("PracticeSkill_0", "storm_canon")
	var exit_button := _button("PracticeExitButton")
	assert(exit_button != null and exit_button.text == "离开试法台")
	if DisplayServer.get_name() == "headless":
		_click("PracticeExitButton")
	else:
		await process_frame
		await process_frame
		_click_with_mouse(exit_button)
	assert(not game.in_trial and game.practice == null and game.journal.active_page.is_empty())
	assert(game._location().is_equal_approx(entrance) and is_equal_approx(game.yaw, facing))
	assert(_real_loadout("shower") and _vital_state() == entrance_vitals)
	assert(game._tide_rune() == "returning" and game.spells.field_snapshot().is_empty())
	original = _check_saved_at(entrance, facing)
	_enter_practice()
	assert(_check_timed())
	return true

func _check_reload() -> bool:
	var previous := game
	var return_point := previous.outside_realm
	var return_facing := previous._outside_facing
	previous.queue_free()
	await previous.tree_exited
	_open_session()
	assert(not game.in_trial and game.practice == null and _real_loadout("shower"))
	assert(not _check_saved_at(return_point, return_facing).is_empty())
	assert(game._location().is_equal_approx(return_point) and is_equal_approx(game.yaw, return_facing))
	return true

func _check_saved_at(point: Vector2, facing: float) -> Dictionary:
	var saved := Profile.read_record(save_path)
	var checkpoint: Dictionary = saved.journey_checkpoint
	var saved_point := Vector2(checkpoint.point[0], checkpoint.point[1])
	assert(saved_point.is_equal_approx(point) and is_equal_approx(float(checkpoint.facing), facing))
	var expected := original.duplicate(true)
	expected.journey_checkpoint.point = checkpoint.point
	expected.journey_checkpoint.facing = checkpoint.facing
	assert(saved == expected, "Leaving practice changed saved data beyond the entrance location")
	return saved

func _real_loadout(form: String) -> bool:
	return game.progress.held_weapon() == REAL_WEAPON and game.progress.weapon_slots == ["blade", REAL_WEAPON, ""] \
		and game.progress.slots == REAL_BAR and game.progress.medicine_slots == ["pill", "", ""] \
		and game.progress.weapon_rune(REAL_WEAPON) == "returning" and game.progress.star_form == form \
		and game.progress.xp == 86 and game.progress.spirit_stones == 312 and game.progress.practice_best_ms == BEST_TIME

func _counts(record: Dictionary, casts: int, hits: int, damage: int) -> bool:
	return record.get("casts") == casts and record.get("hits") == hits and is_equal_approx(float(record.get("damage", -1)), damage)

func _row_matches(record: Dictionary, id: String, casts: int, hits: int, damage: int) -> bool:
	return _counts(record.rows.get(id, {}), casts, hits, damage)

func _check_live_combo(hits: int, damage: int) -> bool:
	assert(game.journal.practice_readout.is_visible_in_tree())
	assert(game.journal.practice_readout.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	return _label("PracticeLiveCombo").text == "连段 · %d 命中 · %d 伤害" % [hits, damage]

func _check_live_line(index: int, title: String, hits: int, damage: int) -> bool:
	var source := _label("PracticeLiveSource%d" % index)
	var result := _label("PracticeLiveResult%d" % index)
	return source.is_visible_in_tree() and source.text == title and result.text == "%d 命中 / %d" % [hits, damage]

func _check_source_cells(id: String, caption: String, hits: int, damage: int, in_combo := true) -> bool:
	var source := _label("PracticeSource_" + id)
	assert(source.is_visible_in_tree() and caption in source.text)
	if id.begins_with("basic_"):
		assert("普攻" in source.text)
	var result := "%d / %d" % [hits, damage]
	assert(_label("PracticeRound_" + id).text == result)
	assert(_label("PracticeCombo_" + id).text == (result if in_combo else "—"))
	return true

func _set_real_vitals() -> void:
	game.health = 82.5
	game.qi = 66.0
	game.basic_cooldown = 0.39
	game.medicine_cooldown = 2.7
	game.cooldowns = {"tide_echo": 3.4}
	game.ward_health = 11.0
	game.ward_left = 3.7
	game.spells.guard_left = 1.43
	game.recovery_left = 3.4
	real_vitals = _vital_state()

func _vital_state() -> Dictionary:
	return {"health": game.health, "qi": game.qi,
		"basic_cooldown": game.basic_cooldown, "medicine_cooldown": game.medicine_cooldown,
		"cooldowns": game.cooldowns.duplicate(), "ward_health": game.ward_health, "ward_left": game.ward_left,
		"guard_left": game.spells.guard_left, "recovery_left": game.recovery_left}

func _has_star_field(form: String) -> bool:
	for field: Dictionary in game.spells.field_snapshot():
		if field.get("kind") == "starfall" and field.get("form") == form:
			return true
	return false

func _reset_round() -> void:
	_open_controls()
	_click("PracticeResetRound")
	_close()

func _stand_near_first_target() -> Enemy:
	var target: Enemy = game.enemies[0]
	game._teleport(target.position + Vector3(0, 0.12, 1.05), 0.0)
	return target

func _advance(seconds: float) -> void:
	var remaining := seconds
	while remaining > 0.0001:
		var step := minf(0.05, remaining)
		game._physics_process(step)
		remaining -= step

func _open_controls() -> void:
	if game.journal.active_page != "practice":
		_close()
		_press(KEY_U)
	assert(game.journal.active_page == "practice" and game.journal.find_child("PracticePanel", true, false) != null)

func _switch_mode(mode: String) -> void:
	_open_controls()
	_click("PracticeModeSandbox" if mode == "sandbox" else "PracticeModeTimed")
	_close()

func _open_controls_with_mouse() -> bool:
	await process_frame
	_click_with_mouse(_button("PracticePanelButton"))
	await process_frame
	return game.journal.active_page == "practice"

func _click_with_mouse(button: Button) -> void:
	assert(button != null and button.is_visible_in_tree() and not button.disabled)
	var center := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = center
		event.global_position = center
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		root.push_input(event, true)

func _pick(name: String, id: String) -> void:
	var options := game.journal.find_child(name, true, false) as OptionButton
	assert(options != null and options.is_visible_in_tree())
	for index in options.item_count:
		if options.get_item_metadata(index) == id:
			options.select(index)
			options.item_selected.emit(index)
			return
	assert(false, "No %s option in %s" % [id, name])

func _label(name: String) -> Label:
	var label := game.journal.find_child(name, true, false) as Label
	assert(label != null)
	return label

func _button(name: String) -> Button:
	return game.journal.find_child(name, true, false) as Button

func _click(name: String) -> void:
	var button := _button(name)
	assert(button != null and button.is_visible_in_tree() and not button.disabled, "Cannot click " + name)
	button.pressed.emit()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _close() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _remove_save() -> void:
	var stem := profile_path.get_basename()
	for path: String in [save_path, stem + ".party.json", stem + ".cultivation.settings.cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
