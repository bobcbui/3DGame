extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const BLADE_BAR := ["wave", "barrier", "dash", "spark", "restore", "seal", "fan"]
const SPEAR_BAR := ["spear_hook", "dash", "hushbell", "spark", "barrier", "springwell", "fan"]
const EDITED_BAR := ["wave", "barrier", "gust", "restore", "fold", "seal", "fan"]
const HP := 500

var profile_path := "user://cultivation_skill_bar_check_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func():
		_remove_files()
		push_error("Cultivation skill bar checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	var known := {}
	for id: String in Data.SKILLS:
		known[id] = 1
	assert(Profile.write_record({
		"format": Progress.FORMAT, "version": Progress.SAVE_VERSION, "skill_levels": known,
		"weapon_slots": ["blade", "red_spear", ""], "active_weapon_slot": 0,
		"items": {"blade": 1, "red_spear": 1, "pill": 3}, "slots": BLADE_BAR,
		"weapon_art_loadouts": {"blade": BLADE_BAR, "red_spear": SPEAR_BAR},
	}, save_path) == OK)
	await _mount()
	assert(game.progress.held_weapon() == "blade" and game.progress.slots == BLADE_BAR)
	assert(await _check_preparation())
	assert(await _check_isolated_loadouts())
	assert(await _check_aim())
	game._leave_trial()
	assert(await _check_skill_schools())
	await _unmount()
	_remove_files()
	print("MORPH_CULTIVATION_SKILL_BAR_CONTROLS_OK")
	quit()

func _check_preparation() -> bool:
	_press(KEY_K)
	await _click(_button("SkillShortcut_2"))
	assert(game.journal.active_page == "skills" and game.progress.slots == BLADE_BAR)
	assert(root.gui_get_focus_owner() == _control("SkillShortcut_2"))
	assert(_button("SkillShortcut_2").button_pressed and "预选 R" in _status())
	_press(KEY_1)
	assert(game.progress.slots == BLADE_BAR)

	await _search("gust")
	var quick := _button("SkillQuickEquip_gust")
	assert(quick.text == "装入预选键" and "R" in quick.tooltip_text)
	await _click(quick)
	var equipped := BLADE_BAR.duplicate()
	equipped[2] = "gust"
	assert(game.progress.slots == equipped and not _button("SkillShortcut_2").button_pressed)
	_close()

	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	await _search("fold")
	await _click(_button("SkillSelect_fold"))
	assert(Data.SKILLS.fold.name in _status())
	var field := _control("SkillSearch") as LineEdit
	await _click(field)
	assert(field.has_focus())
	field.caret_column = field.text.length()
	var prior_text := field.text
	_press(KEY_R, "r".unicode_at(0))
	assert(field.text == prior_text + "r" and game.progress.slots == equipped)

	await _search("fold")
	await _click(_button("SkillSelect_fold"))
	var qi := game.qi
	_press(KEY_1)
	equipped[3] = "fold"
	assert(game.progress.slots == equipped and game.qi == qi and not game.cooldowns.has("fold"))
	_press(KEY_R)
	var exchanged := equipped.duplicate()
	exchanged[2] = "fold"
	exchanged[3] = "gust"
	assert(game.progress.slots == exchanged and game.qi == qi and not game.cooldowns.has("fold"))
	var direct_swap := _button("Slot_fold_3")
	assert(direct_swap.text == "互换 1")
	await _click(direct_swap)
	assert(game.progress.slots == equipped)
	_close()

	_press(KEY_K)
	await _click(_button("SkillShortcut_4"))
	await _search("fold")
	var preselected_swap := _button("SkillQuickEquip_fold")
	assert(preselected_swap.text == "与预选键互换" and "2" in preselected_swap.tooltip_text)
	await _click(preselected_swap)
	equipped[3] = "restore"
	equipped[4] = "fold"
	assert(game.progress.slots == equipped)
	await _click(_button("SkillShortcut_2"), MOUSE_BUTTON_RIGHT)
	assert(game.progress.slots == equipped)
	await _click(_button("SkillShortcut_5"), MOUSE_BUTTON_RIGHT)
	assert(game.progress.slots == EDITED_BAR)
	_close()
	return true

func _check_isolated_loadouts() -> bool:
	_press(KEY_X)
	assert(game.progress.held_weapon() == "red_spear" and game.progress.slots == SPEAR_BAR)
	_press(KEY_Z)
	assert(game.progress.held_weapon() == "blade" and game.progress.slots == EDITED_BAR)

	await _unmount()
	await _mount()
	assert(game.progress.held_weapon() == "blade" and game.progress.slots == EDITED_BAR)
	_press(KEY_X)
	assert(game.progress.slots == SPEAR_BAR)
	_press(KEY_Z)
	assert(game.progress.slots == EDITED_BAR)

	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	_press(KEY_U)
	await _click(_button("PracticeModeSandbox"))
	assert(game.practice != null and not game.practice.slots[0].is_empty())
	_close()
	var before := FileAccess.get_file_as_string(save_path)
	assert(not before.is_empty())
	_press(KEY_K)
	await _click(_button("SkillShortcut_0"), MOUSE_BUTTON_RIGHT)
	assert(not game.practice.slots[0].is_empty() and game.progress.slots == EDITED_BAR)
	await _click(_button("SkillSchoolsButton"))
	await _click(_button("SkillSchoolFamily_spear"))
	await _click(_button("SkillSchoolArt_sun_lance"))
	_press(KEY_Q)
	assert(game.practice.slots[0] == "sun_lance" and game.progress.slots == EDITED_BAR)
	assert(FileAccess.get_file_as_string(save_path) == before)
	_close()

	_press(KEY_U)
	await _click(_button("PracticeModeTimed"))
	assert(game.practice == null and game._effective_skill_slots() == EDITED_BAR)
	_close()
	return true

func _check_aim() -> bool:
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game.distance = 7.65
	_place(Vector3(0, 0, 3.4))
	var first := Vector3(2.8, 0, -1.0)
	var second := Vector3(-2.8, 0, -1.0)
	var chosen := _spawn(first, "右侧试靶")
	var other := _spawn(second, "左侧试靶")
	await physics_frame
	await physics_frame
	assert(_point_at(Data.TRIAL + first))

	var heading := game.yaw
	_press(KEY_K)
	await _click(_control("SkillSearch"))
	assert(game.yaw == heading and chosen.health == HP and other.health == HP)
	_close()
	var start := game._location()
	await _click(game.journal.hotkeys[0])
	var damage := roundi(float(Data.SKILLS.wave.damage) * game._spell_damage_scale())
	assert(chosen.health == HP - damage and other.health == HP)
	assert(game._location().distance_to(start) < 0.05)

	game.cooldowns.erase("wave")
	game.qi = 100.0
	assert(_point_at(Data.TRIAL + second))
	_press(KEY_Q)
	assert(chosen.health == HP - damage and other.health == HP - damage)

	game.cooldowns.erase("wave")
	game.qi = 100.0
	var offset := _planar(chosen.global_position) - game._location()
	game.yaw = atan2(-offset.x, -offset.y)
	game.pitch = -0.13
	game._update_camera(1.0)
	var ground := _planar(game._camera_spell_target())
	assert(ground.distance_to(game._location()) > Data.SKILLS.wave.reach)
	var assisted := game._camera_spell_target(Data.SKILLS.wave)
	assert(_planar(assisted).is_equal_approx(_planar(chosen.global_position)))
	await _click(game.journal.hotkeys[0])
	assert(chosen.health == HP - damage * 2 and other.health == HP - damage)
	return true

func _check_skill_schools() -> bool:
	_press(KEY_K)
	assert(_control("SkillSearch").is_visible_in_tree())
	await _click(_button("SkillSchoolsButton"))
	assert(not _control("SkillSearch").is_visible_in_tree())
	assert(_button("SkillSchoolFamily_talisman").button_pressed)
	assert("当前手持符剑" in (_control("SkillSchoolStatus") as Label).text)
	for family: String in Data.Equipment.FAMILY_NAMES:
		var tab := "SkillSchoolFamily_" + family
		await _click(_button(tab))
		assert(_button(tab).button_pressed)
		for id: String in Data.Equipment.signature_arts(family) + [family + "_mastery"]:
			assert(_button("SkillSchoolArt_" + id).is_visible_in_tree() and game.progress.learned(id))

	await _click(_button("SkillSchoolArt_moon_confluence"))
	assert(_control("SkillGrowth_moon_confluence").is_visible_in_tree())
	assert(_button("SkillSchoolArt_moon_confluence").button_pressed)
	_press(KEY_4)
	assert(game.progress.slots[6] == "moon_confluence" and not game.cooldowns.has("moon_confluence"))
	assert(_button("SkillSchoolArt_moon_confluence").button_pressed, "equipping reset the school selection")
	await _click(_button("SkillSchoolArt_tide_mastery"))
	var saved_slots := game.progress.slots.duplicate()
	assert(game.journal.find_child("SkillSelect_tide_mastery", true, false) == null)
	_press(KEY_R)
	assert(game.progress.slots == saved_slots)
	await _click(_button("Upgrade_tide_mastery"))
	assert(game.progress.skill_level("tide_mastery") == 2)
	assert("Lv.2" in _button("SkillSchoolArt_tide_mastery").text)

	await _click(_button("SkillSchoolsButton"))
	assert(_control("SkillSearch").is_visible_in_tree())
	await _search("fold")
	assert(_control("Skill_fold").is_visible_in_tree())
	_close()
	await _click(_button("HelpButton"))
	assert(game.journal.active_page == "help")
	var search := _control("HelpSearch") as LineEdit
	search.text = "技能树"
	search.text_changed.emit(search.text)
	var rows := game.journal.page_content.find_children("*", "Label", true, false)
	assert(rows.any(func(label: Label): return label.text.begins_with("法器术法谱")))
	_close()
	return true

func _point_at(point: Vector3) -> bool:
	var offset := point - (game.player.position + Vector3.UP * 1.4)
	var direction := Vector2(offset.x, offset.z)
	game.yaw = atan2(-direction.x, -direction.y)
	game.pitch = atan2(-offset.y, direction.length())
	game._update_camera(1.0)
	var traced := game._camera_spell_target()
	return traced.is_finite() and _planar(traced).distance_to(_planar(point)) < 0.08

func _place(offset: Vector3) -> void:
	game._teleport(Data.TRIAL + offset + Vector3.UP * 0.15, 0.0)

func _spawn(offset: Vector3, title: String) -> Enemy:
	return game._spawn_foe({"offset": offset, "guardian": false,
		"health": HP, "behavior": "practice", "display_name": title})

func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _mount() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "快捷术法试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path == save_path)
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	await process_frame

func _unmount() -> void:
	game.queue_free()
	await game.tree_exited

func _remove_files() -> void:
	for suffix: String in [".cultivation.json", ".cultivation.settings.cfg", ".cultivation.party.json"]:
		var path := profile_path.get_basename() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _search(id: String) -> void:
	var field := _control("SkillSearch") as LineEdit
	field.text = Data.SKILLS[id].name
	field.text_changed.emit(field.text)
	await process_frame
	await process_frame

func _status() -> String:
	return (_control("SkillSelectionStatus") as Label).text

func _control(id: String) -> Control:
	var control := game.journal.find_child(id, true, false) as Control
	assert(is_instance_valid(control), id)
	return control

func _button(id: String) -> Button:
	return _control(id) as Button

func _close() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _press(key: Key, unicode := 0) -> void:
	for down: bool in [true, false]:
		_key_state(key, down, unicode)

func _key_state(key: Key, down: bool, unicode := 0) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.unicode = unicode if down else 0
	event.pressed = down
	root.push_input(event, true)

func _motion(pixel: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	root.push_input(event, true)

func _click(control: Control, button := MOUSE_BUTTON_LEFT) -> void:
	var name_hint := str(control.name)
	await process_frame
	await process_frame
	assert(is_instance_valid(control), name_hint + " was replaced before it could be clicked")
	assert(control.is_visible_in_tree(), name_hint + " is hidden on " + game.journal.active_page)
	var release_cursor := game.journal.active_page.is_empty()
	if release_cursor:
		_key_state(KEY_ALT, true)
	var pixel := control.get_global_rect().get_center()
	_motion(pixel)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = button
		event.button_mask = (1 << (button - 1)) if down else 0
		event.pressed = down
		root.push_input(event, true)
	if release_cursor:
		_key_state(KEY_ALT, false)
	await process_frame
