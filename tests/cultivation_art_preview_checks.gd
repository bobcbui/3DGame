extends SceneTree

const ArtPreview := preload("res://games/cultivation/cultivation_art_preview.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const TARGET_HEALTH := 900

var game: Session

func _initialize() -> void:
	create_timer(48.0, true, false, true).timeout.connect(func():
		push_error("Cultivation art preview checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "术法试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	await process_frame
	assert(_check_catalog())
	assert(_check_levels())
	assert(_check_cooldowns_and_runtime())
	assert(_check_equipment_and_cap())
	assert(_check_help())
	game.queue_free()
	await game.tree_exited
	print("MORPH_CULTIVATION_ART_PREVIEW_OK")
	quit()

func _check_catalog() -> bool:
	for id: String in Data.SKILLS:
		if not game.progress.learned(id):
			assert(game.progress.learn(id), "Could not seed preview skill " + id)
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	assert(not Data.SKILLS.is_empty())
	assert(ArtPreview.rows("missing_test_art", 2).is_empty())
	for id: String in Data.SKILLS:
		var current := _rows(id, 1)
		var capped := _rows(id, Data.MAX_SKILL_LEVEL)
		assert(not current.is_empty() and current.keys() == capped.keys(), "Incomplete preview for " + id)
		_filter(id)
		assert(_growth(id).visible, "Missing K stat preview for " + id)
	assert(_rows("spark", 1)["伤害"] == "32 点" and _rows("spark", 2)["伤害"] == "36 点")
	assert(_rows("restore", 1)["治疗"] == "38 点" and _rows("restore", 2)["治疗"] == "43 点")
	assert(_rows("barrier", 1)["吸收上限"] == "30 点" and _rows("barrier", 2)["吸收上限"] == "34 点")
	assert(_rows("dash", 1)["最大位移"] == "3.96 米" and _rows("dash", 2)["最大位移"] == "4.4352 米")
	assert(_rows("dash", 1)["冷却"] == "2.8 秒（固定）")
	assert(_rows("dash", 1)["冷却"] == _rows("dash", 5)["冷却"])
	assert(_rows("hearth", 1)["每个命中目标回复"] == "9 点（固定）")
	assert(_rows("hearth", 5)["每个命中目标回复"] == "9 点（固定）")
	assert("27 点" in _rows("hearth", 5)["最高回复"])
	assert(_contains_stat("rooted_breath", 1, "30") and _contains_stat("rooted_breath", 2, "34"))
	assert(_contains_stat("iron_body", 1, "60") and _contains_stat("iron_body", 2, "67"))
	var passive := _rows("tide_mastery", 1)
	var improved_passive := _rows("tide_mastery", 2)
	assert(is_equal_approx(str(passive["精通加成"]).trim_suffix("%").to_float(), 8.0))
	assert(is_equal_approx(str(improved_passive["精通加成"]).trim_suffix("%").to_float(), 8.96))
	assert("当前法器不匹配" in passive["生效法器"])
	var guard := _rows("guard", 5)
	assert(str(guard["伤害减免"]).get_slice("%", 0).to_float() == 75.0)
	assert(guard["持续时间"] == "2.8 秒（固定）")
	assert(_contains_stat("springwell", 2, "13 点") and _contains_stat("springwell", 2, "4 轮"))
	assert(_contains_stat("sun_lance", 1, "131 点"))
	assert(_contains_stat("mirrorleaf", 5, "5.04 米"))
	assert(_contains_stat("hushbell", 5, "0.72") and _contains_stat("hushbell", 5, "3.15"))
	assert(_contains_stat("sandseal", 5, "0.65 秒"))
	assert(_rows("moon_confluence", 5)["生效轮数"] == "2 轮（固定）")
	return true

func _check_levels() -> bool:
	var points := game.progress.remaining_skill_points()
	assert(points == 3)
	_filter("spark")
	assert("32" in _growth("spark").text and "36" in _growth("spark").text and "→" in _growth("spark").text)
	assert(not _button("Upgrade_spark").disabled and _button("Refund_spark").disabled)
	_button("Upgrade_spark").pressed.emit()
	assert(game.progress.skill_level("spark") == 2 and game.progress.remaining_skill_points() == points - 1)
	assert("36" in _growth("spark").text and "40" in _growth("spark").text)
	_button("Refund_spark").pressed.emit()
	assert(game.progress.skill_level("spark") == 1 and game.progress.remaining_skill_points() == points)
	assert("32" in _growth("spark").text and "36" in _growth("spark").text)
	_button("Upgrade_spark").pressed.emit()
	_button("Slot_spark_2").pressed.emit()
	_filter("restore")
	_button("Upgrade_restore").pressed.emit()
	_button("Slot_restore_3").pressed.emit()
	_filter("barrier")
	_button("Upgrade_barrier").pressed.emit()
	assert(game.progress.remaining_skill_points() == 0 and _button("Upgrade_barrier").disabled)
	assert("34" in _growth("barrier").text)
	_filter("starfall")
	_button("StarForm_focus").pressed.emit()
	assert(game.progress.star_form == "focus" and _button("StarForm_focus").button_pressed)
	assert(_rows("starfall", 1)["每轮伤害"] == "49 点" and "49" in _growth("starfall").text)
	assert(_rows("starfall", 1)["阵形"] == "聚星（固定）" and _contains_stat("starfall", 1, "2.1 米"))
	_button("StarForm_shower").pressed.emit()
	assert(game.progress.star_form == "shower" and _button("StarForm_shower").button_pressed)
	assert(_rows("starfall", 1)["每轮伤害"] == "29 点" and "29" in _growth("starfall").text)
	assert(_contains_stat("starfall", 1, "6.3 米"))
	_button("StarForm_focus").pressed.emit()
	_button("Slot_starfall_4").pressed.emit()
	_press(KEY_ESCAPE)
	return true

func _check_cooldowns_and_runtime() -> bool:
	var target := _open_target()
	var qi := game.qi
	_press(KEY_R)
	var spark := _rows("spark", 2)
	assert(target.health == TARGET_HEALTH - _numeric(spark["伤害"]))
	assert(is_equal_approx(game.cooldowns.spark, _numeric(spark["冷却"])))
	assert(qi - game.qi == Data.SKILLS.spark.cost)
	game.health = 10.0
	_press(KEY_1)
	assert(game.health == 10.0 + _numeric(_rows("restore", 2)["治疗"]))
	_press(KEY_E)
	assert(game.ward_health == _numeric(_rows("barrier", 2)["吸收上限"]))
	var before := target.health
	game.qi = 100.0
	game._cast_slot(4, target.position)
	var star := _rows("starfall", 1)
	assert(target.health == before and is_equal_approx(game.spells.field_snapshot()[0].radius, 2.1))
	game.spells.tick(game, 0.55)
	var damage := _numeric(star["每轮伤害"])
	assert(target.health == before - damage)
	game.spells.tick(game, 0.52)
	assert(target.health == before - damage * 2)
	game.spells.tick(game, 0.52)
	assert(target.health == before - damage * 3)
	game.qi = 100.0
	game._cast_slot(0, target.position)
	assert(is_equal_approx(game.dash_speed * game.dash_left, _numeric(_rows("dash", 1)["最大位移"])))
	game._leave_trial()
	return true

func _check_equipment_and_cap() -> bool:
	game.progress.xp = Data.RANKS[2].xp
	game.progress.items.falling_tide = 1
	assert(game.progress.assign_weapon("falling_tide", 0))
	assert(game.progress.set_weapon_rune("falling_tide", "stacked"))
	_press(KEY_Z)
	assert(game._effective_weapon() == "falling_tide" and game._tide_rune() == "stacked")
	_press(KEY_K)
	_filter("tide_echo")
	var tide := _rows("tide_echo", 1)
	# Level-one matching art, rank two and the automatic Tide mastery.
	var expected_hit := roundi(30.0 * 1.12 * 1.22 * 1.10 * 1.08)
	assert(tide["每轮伤害"] == "%d 点" % expected_hit)
	assert(_contains_stat("tide_echo", 1, "叠浪") and _contains_stat("tide_echo", 1, "2.52 米"))
	assert(_contains_stat("tide_echo", 1, "0.26 秒"))
	assert(("%d 点" % expected_hit) in _growth("tide_echo").text and "叠浪" in _growth("tide_echo").text)
	_button("Slot_tide_echo_5").pressed.emit()
	_filter("restore")
	assert("43" in _growth("restore").text, "Weapon and rank should affect damage only")
	_press(KEY_ESCAPE)
	var target := _open_target()
	game.qi = 100.0
	game._cast_slot(5, target.position)
	assert(target.health == TARGET_HEALTH - expected_hit)
	assert(is_equal_approx(game.spells.field_snapshot()[0].radius, _numeric(tide["作用半径"])))
	game.spells.tick(game, 0.25)
	assert(target.health == TARGET_HEALTH - expected_hit)
	game.spells.tick(game, 0.01)
	assert(target.health == TARGET_HEALTH - expected_hit * 2)
	game._leave_trial()
	game._tick_recovery(game.recovery_left)
	game.progress.xp = Data.RANKS[-1].xp
	_press(KEY_K)
	_filter("spark")
	for expected in range(3, 6):
		assert(not _button("Upgrade_spark").disabled)
		_button("Upgrade_spark").pressed.emit()
		assert(game.progress.skill_level("spark") == expected)
	assert(_button("Upgrade_spark").disabled and not _button("Refund_spark").disabled)
	var capped := _growth("spark").text
	assert("5 / 5" in capped and "已满" in capped and not "→" in capped)
	var points := game.progress.remaining_skill_points()
	game.journal.proficiency_requested.emit("spark", true)
	assert(game.progress.remaining_skill_points() == points and game.progress.skill_level("spark") == Data.MAX_SKILL_LEVEL)
	_button("Refund_spark").pressed.emit()
	assert(game.progress.skill_level("spark") == 4 and game.progress.remaining_skill_points() == points + 4)
	assert("→" in _growth("spark").text)
	_press(KEY_ESCAPE)
	return true

func _open_target() -> Enemy:
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game._teleport(Data.TRIAL + Vector3(0, 0, 2.2), 0.0)
	return game._spawn_foe({"offset": Vector3.ZERO, "health": TARGET_HEALTH, "guardian": false,
		"behavior": "practice", "display_name": "数值校验靶"})

func _check_help() -> bool:
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "升级预览"
	search.text_changed.emit(search.text)
	var labels := game.journal.page_content.find_children("*", "Label", true, false)
	assert(labels.any(func(label: Label) -> bool: return "术法成长" in label.text))
	_press(KEY_F1)
	return game.journal.active_page.is_empty()

func _rows(id: String, level: int) -> Dictionary:
	var values := {}
	var context := {"weapon": game._effective_weapon(), "damage_scale": game._spell_damage_scale(),
		"star_form": game.progress.star_form, "tide_rune": game._tide_rune()}
	for row: Dictionary in ArtPreview.rows(id, level, context):
		assert(not row.label.is_empty() and not row.value.is_empty() and not values.has(row.label), "Invalid row " + id)
		values[row.label] = row.value
	return values

func _contains_stat(id: String, level: int, value: String) -> bool:
	return _rows(id, level).values().any(func(actual: String) -> bool: return value in actual)

func _filter(id: String) -> void:
	var search := game.journal.skill_search
	search.text = Data.SKILLS[id].name
	search.text_changed.emit(search.text)

func _growth(id: String) -> Label:
	var label := game.journal.page_content.find_child("SkillGrowth_" + id, true, false) as Label
	assert(label != null, "Missing growth label for " + id)
	return label

func _button(name: String) -> Button:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null, "Missing button " + name)
	return button

func _numeric(value: String) -> float:
	return value.get_slice(" ", 0).to_float()

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
