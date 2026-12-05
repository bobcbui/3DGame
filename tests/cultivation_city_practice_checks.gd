extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const REAL_WEAPON := "deep_moon"
const STEP := 1.0 / 60.0

var game: Session
var saved_build: Dictionary
var saved_vitals: Dictionary
var pine_origin: Vector2
var rune_save_path := "user://cultivation_city_rune_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(55.0).timeout.connect(func():
		if FileAccess.file_exists(rune_save_path):
			DirAccess.remove_absolute(rune_save_path)
		push_error("Cultivation city practice checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "试法访客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	game.journal.practice_reset_requested.emit("fire")
	assert(not game.in_trial and game.practice == null)
	assert(_check_first_apothecary_visit())
	assert(await _check_fire_timing())
	assert(_check_sandbox_switch())
	assert(await _check_city_tables())
	assert(_check_city_rune_preview())
	assert(_check_real_gust())
	print("MORPH_CULTIVATION_CITY_PRACTICE_OK")
	quit()

func _check_first_apothecary_visit() -> bool:
	assert(game.progress.stage == Data.Quest.ARRIVAL and game.progress.pine_results == 0)
	assert(game.progress.realm_clears.is_empty())
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	var search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(search != null)
	search.text = Data.site("pine_town").title
	search.text_changed.emit(search.text)
	_click("AtlasDestination_pine_town")
	_click("AtlasDetailTravel")
	assert(not game.in_trial and game.landscape.nearest_actor(game._location()) == "pine_town")
	pine_origin = game._location()
	_open_apothecary_demo(true)
	var instructor := _instructor()
	assert(instructor.behavior == "pine_fire" and is_instance_valid(instructor.station_beast))
	assert(instructor.species == "wolf")
	assert(game.practice.slots[0] == "gust" and Data.SKILLS.gust.name in game.journal.hotkeys[0].tooltip_text)
	assert(game._effective_weapon() != REAL_WEAPON and game.health == game.practice.max_health())
	assert(_real_build() == saved_build, "Entering fire changed real state %s -> %s" % [saved_build, _real_build()])
	assert(game.oath_id.is_empty() and not game.coop_trial, "Fire entered a challenge or a room")
	assert(game.outside_realm.is_equal_approx(pine_origin))
	return true

func _check_fire_timing() -> bool:
	var instructor := _instructor()
	var origin := instructor.position
	var maximum := float(Data.SKILLS.gust.radius)
	var trigger := float(Rites.spec("pine_fire", 1).trigger)
	assert(maximum > 0.0 and trigger > maximum)
	var near_distance := maximum * 0.60
	var far_distance := (maximum + trigger) * 0.50
	_stand_at_range(instructor, near_distance)
	assert(instructor.rite_phase == 0 and instructor.windup == 0.0)
	_press(KEY_Q)
	assert(game.cooldowns.get("gust", 0.0) > 0.0 and game.fire_interrupts == 0)
	assert(instructor.position.is_equal_approx(origin), "The tutor moved on a practice hit")
	_restart_fire()

	instructor = _instructor()
	var captured := _stand_at_range(instructor, far_distance)
	await _wait_for_windup(instructor)
	var locked := instructor._active_hazards.duplicate(true)
	assert(locked.size() == 1 and locked[0].shape == "disk")
	assert(_horizontal(locked[0].origin).is_equal_approx(_horizontal(captured)))
	_press(KEY_Q)
	assert(game.cooldowns.get("gust", 0.0) > 0.0 and game.fire_interrupts == 0 and instructor.windup > 0.0)
	var escape := captured + Vector3.RIGHT * 1.55
	game._teleport(escape, 0.0)
	assert(not instructor.hits_hazards(locked, escape))
	_advance(0.08)
	assert(instructor._active_hazards == locked and instructor.windup > 0.0)
	var hp := game.health
	_advance(instructor.windup + 0.035)
	assert(instructor.rite_afterglow > 0.0 and game.health == hp and game.fire_interrupts == 0)
	_restart_fire()

	instructor = _instructor()
	origin = instructor.position
	_stand_at_range(instructor, near_distance)
	await _wait_for_windup(instructor)
	var before_pause := instructor.windup
	_open_controls()
	_advance(0.20)
	assert(instructor.windup == before_pause)
	_click("PracticeResumeFire")
	assert(game.journal.active_page.is_empty())
	var maximum_health := instructor.health
	_press(KEY_Q)
	assert(game.fire_interrupts == 1 and game._practice_state().fire_interrupts == 1)
	assert(instructor.windup == 0.0 and instructor.rite_phase == 0 and instructor._active_hazards.is_empty())
	assert(instructor.health == maximum_health and instructor.position.is_equal_approx(origin))
	game._hit(instructor, 99999)
	assert(instructor in game.enemies and instructor.health == maximum_health and game.oath_chest == null)
	await _wait_for_windup(instructor, 180)
	assert(game.fire_interrupts == 1 and game.cooldowns.get("gust", 0.0) == 0.0)
	_open_controls()
	var status := game.journal.find_child("PracticeFireStatus", true, false) as Label
	assert(status != null and status.is_visible_in_tree() and "1" in status.text)
	_close_page()
	_restart_fire()

	instructor = _instructor()
	_stand_at_range(instructor, near_distance)
	await _wait_for_windup(instructor)
	assert(instructor.hits_hazards(instructor._active_hazards, game.player.position))
	hp = game.health
	_advance(instructor.windup + 0.035)
	assert(game.health < hp and game.fire_interrupts == 0 and game.fire_drill)
	_press(KEY_5)
	assert(_real_build() == saved_build)
	_exit_to(pine_origin)
	assert(_real_state_restored())
	return true

func _check_sandbox_switch() -> bool:
	_open_apothecary_demo()
	_open_controls()
	_click("PracticeModeSandbox")
	_close_page()
	assert(game.in_trial and game.active_realm == "practice" and not game.fire_drill and game.practice != null)
	assert(game.enemies.size() == 3 and game.realm_guardian == null)
	assert(game.practice.slots[0] != "gust")
	assert(game._practice_state().fire_available)
	_open_controls()
	_click("PracticeModeFire")
	_close_page()
	assert(_instructor() in game.enemies and game.fire_interrupts == 0)
	_exit_to(pine_origin)
	assert(_real_state_restored())
	return true

func _check_city_tables() -> bool:
	assert(Data.Cities.SITES.size() == 9 and game.landscape.city_practice.size() == 9)
	var visited := {}
	for id: String in Data.Cities.SITES:
		var point: Vector2 = Data.Cities.practice_point(id)
		var table: Node3D = game.landscape.city_practice[id]
		assert(point.is_finite() and not visited.has(point), id)
		assert(is_instance_valid(table) and table.is_visible_in_tree(), id)
		assert(_horizontal(table.global_position).distance_to(point) < 0.25, id)
		visited[point] = true
		game._ground_teleport(point, 0.0)
		assert(game.ward_health == 0.0 and game.ward_left == 0.0 and game.spells.guard_left == 0.0)
		game.ward_health = 12.0 + visited.size()
		game.ward_left = 2.21
		game.spells.guard_left = 1.42
		saved_vitals = _vitals()
		assert("试法台" in game._prompt(), "Missing trial prompt at " + id)
		_press(KEY_F)
		assert(game.in_trial and game.active_realm == "practice" and game.practice != null, id)
		assert(not game.fire_drill and game._practice_state().fire_available == (id == "pine_town"), id)
		assert(game.enemies.size() == 3 and game.journal.active_page.is_empty(), id)
		_open_controls()
		assert(_button("PracticeModeSandbox").button_pressed, id)
		if id != "pine_town":
			game.journal.practice_reset_requested.emit("fire")
			assert(not game.fire_drill and game.practice != null and game.active_realm == "practice", id)
		_close_page()
		_exit_to(point)
		assert(_real_state_restored(), id)
		await process_frame
	return true

func _check_city_rune_preview() -> bool:
	var origin := Data.Cities.practice_point("home")
	game._ground_teleport(origin, 0.0)
	saved_vitals = _vitals()
	game.progress.path = rune_save_path
	assert(game.progress.save() == OK)
	var before := Profile.read_record(rune_save_path)
	_press(KEY_F)
	_open_controls()
	assert(_rune_confirm().disabled)
	var unavailable := game.journal.find_child("PracticePanelRune_returning", true, false) as Button
	assert(unavailable.disabled)
	var borrowed := Data.FieldArts.PRACTICE_TIDE_WEAPON
	_borrow_practice_weapon(0, borrowed)
	_click("PracticePanelRune_returning")
	assert(game.journal.active_page.is_empty() and game._effective_weapon() == borrowed)
	var water := _tide_field()
	assert(water.rune == "returning" and is_equal_approx(float(water.duration), 7.0))
	assert(game.practice.snapshot().rows.tide_echo.casts == 1 and game.practice.snapshot().rows.tide_echo.hits > 0)
	_open_controls()
	assert(_rune_confirm().disabled and _button("PracticePanelRune_returning").button_pressed)
	game.journal.practice_rune_confirm_requested.emit()
	assert(Profile.read_record(rune_save_path) == before and game.progress.count(borrowed) == 0)
	_borrow_practice_weapon(1, REAL_WEAPON)
	_click("PracticePanelRune_stacked")
	var marked := _tide_field()
	assert(marked.rune == "stacked" and marked.id != water.id and game.progress.weapon_rune(REAL_WEAPON) == "returning")
	assert(is_equal_approx(float(marked.radius), float(Data.FieldArts.TIDE_ECHO.radius) * 0.75))
	_advance(0.28)
	assert(_tide_field().pulses == 2 and Profile.read_record(rune_save_path) == before)
	_open_controls()
	_borrow_practice_weapon(0, borrowed)
	assert(_button("PracticePanelRune_returning").button_pressed and _rune_confirm().disabled)
	_borrow_practice_weapon(1, REAL_WEAPON)
	assert(_button("PracticePanelRune_stacked").button_pressed)
	_click("PracticePanelConfirmRune")
	assert(_rune_confirm().disabled and game.progress.weapon_rune(REAL_WEAPON) == "stacked")
	var saved := Profile.read_record(rune_save_path)
	assert(saved.weapon_runes == {REAL_WEAPON: "stacked"} and saved.items == before.items and saved.slots == before.slots)
	_click("PracticeExitButton")
	assert(game._location().is_equal_approx(origin) and _vitals() == saved_vitals)
	assert(game.practice == null and game._practice_rune_previews.is_empty() and game._tide_rune() == "stacked")
	game.progress.path = ""
	assert(DirAccess.remove_absolute(rune_save_path) == OK)
	return true

func _borrow_practice_weapon(slot: int, id: String) -> void:
	var option := game.journal.find_child("PracticeWeapon_%d" % slot, true, false) as OptionButton
	for index in option.item_count:
		if option.get_item_metadata(index) == id:
			option.item_selected.emit(index)
			return
	assert(false, "Missing practice weapon " + id)

func _rune_confirm() -> Button:
	return game.journal.find_child("PracticePanelConfirmRune", true, false) as Button

func _tide_field() -> Dictionary:
	var tides := game.spells.field_snapshot().filter(func(row: Dictionary) -> bool: return row.kind == "tide_pool")
	assert(tides.size() == 1)
	return tides[0]

func _check_real_gust() -> bool:
	_press(KEY_G)
	_click("RealmSelect_sand")
	_click("RealmMode_sand_normal")
	assert(game.active_realm == "sand" and game.practice == null)
	var guardian := game.realm_guardian
	for foe: Enemy in game.enemies.duplicate():
		if foe != guardian:
			game._hit(foe, 9999)
	guardian.position = Data.TRIAL
	var origin := guardian.position
	var player := _stand_at_range(guardian, 2.02)
	guardian.tick(0.56, player)
	assert(guardian.rite_phase == 1 and guardian.windup > 0.0)
	_press(KEY_K)
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	assert(search != null)
	search.text = Data.SKILLS.gust.name
	search.text_changed.emit(search.text)
	_click("Slot_gust_0")
	_close_page()
	var hp := guardian.health
	# Real rank-one damage and the equipped Tide sword's level-one mastery.
	var damage := roundi(22.0 * float(Data.Equipment.weapon(REAL_WEAPON).skill_scale) * 1.05 * 1.08)
	_press(KEY_Q)
	assert(guardian.health == hp - damage and guardian.health > 0)
	assert(guardian.rite_phase == 0 and guardian.windup == 0.0 and guardian._active_hazards.is_empty())
	var back := _horizontal(origin - player).normalized()
	assert(_horizontal(guardian.position).distance_to(_horizontal(origin) + back * 1.8) < 0.025)
	assert(is_equal_approx(game.cooldowns.get("gust", 0.0), 9.0))
	return true

func _restart_fire() -> void:
	var old := _instructor()
	_open_controls()
	_click("PracticeRestartFire")
	_close_page()
	var replacement := _instructor()
	assert(replacement != old and old.is_queued_for_deletion())
	assert(game.fire_interrupts == 0 and replacement.windup == 0.0 and game.cooldowns.is_empty())

func _open_apothecary_demo(seed_real_build := false) -> void:
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue")
	var demo := _label_button("开始火印演练")
	var sparring := _label_button("火印实战对练")
	assert(demo != null and sparring != null and demo != sparring)
	if seed_real_build:
		_seed_real_state()
	demo.pressed.emit()
	assert(game.journal.active_page.is_empty())

func _instructor() -> Enemy:
	assert(game.in_trial and game.active_realm == Data.PINE_PRACTICE
		and game.fire_drill and game.practice != null)
	var instructor := game.realm_guardian
	assert(is_instance_valid(instructor) and instructor.encounter == "fire_drill"
		and instructor.guardian and instructor in game.enemies)
	return instructor

func _wait_for_windup(instructor: Enemy, frame_limit := 100) -> void:
	for frame in frame_limit:
		game._physics_process(STEP)
		if instructor.rite_phase > 0 and instructor.windup > 0.0:
			break
	assert(instructor.rite_phase == 1 and instructor.windup > 0.0 and instructor.rite_afterglow == 0.0,
		"Fire warning failed at %.2f m" % game._location().distance_to(_horizontal(instructor.position)))
	await process_frame

func _stand_at_range(instructor: Enemy, reach: float) -> Vector3:
	var offset := _horizontal(Data.TRIAL - instructor.position).normalized()
	if offset.is_zero_approx():
		offset = Vector2.DOWN
	var point := Vector3(instructor.position.x, Data.TRIAL.y + 0.12, instructor.position.z)
	point += Vector3(offset.x, 0.0, offset.y) * reach
	game._teleport(point, 0.0)
	return point

func _seed_real_state() -> void:
	game.progress.adjust(REAL_WEAPON, 1)
	game.progress.assign_weapon(REAL_WEAPON, 1)
	game.progress.activate_weapon_slot(1)
	game.progress.set_weapon_rune(REAL_WEAPON, "returning")
	game.progress.learn("tide_mastery")
	game.progress.learn("tide_echo")
	assert(game.progress.assign("tide_echo", 0))
	game.progress.xp = 86
	game.progress.spirit_stones = 57
	game.health = 79.0
	game.qi = 63.0
	game.cooldowns = {"tide_echo": 4.0}
	game.basic_cooldown = 0.33
	game.medicine_cooldown = 2.5
	game.ward_health = 11.0
	game.ward_left = 3.2
	game.spells.guard_left = 1.17
	game._refresh_hud()
	saved_build = _real_build()
	saved_vitals = _vitals()

func _real_build() -> Dictionary:
	var progress := game.progress
	return {"stage": progress.stage, "xp": progress.xp, "rank": progress.rank(), "coins": progress.spirit_stones,
		"items": progress.items.duplicate(true), "held": progress.held_weapon(), "weapons": progress.weapon_slots.duplicate(),
		"skills": progress.slots.duplicate(), "runes": progress.weapon_runes.duplicate(), "defeats": progress.defeated,
		"pine": progress.pine_results, "clears": progress.realm_clears.duplicate(), "oaths": progress.oath_clears.duplicate(true),
		"record": progress.practice_best_ms}

func _vitals() -> Dictionary:
	return {"health": game.health, "qi": game.qi, "ward": game.ward_health,
		"ward_left": game.ward_left, "guard_left": game.spells.guard_left, "cooldowns": game.cooldowns.duplicate(),
		"basic": game.basic_cooldown, "medicine": game.medicine_cooldown}

func _real_state_restored() -> bool:
	return _real_build() == saved_build and _vitals() == saved_vitals and game._effective_weapon() == REAL_WEAPON \
		and game._tide_rune() == "returning" and Data.SKILLS.tide_echo.name in game.journal.hotkeys[0].tooltip_text

func _exit_to(origin: Vector2) -> void:
	game.player.position = Data.TRIAL_EXIT + Vector3.UP * 0.12
	game.player.velocity = Vector3.ZERO
	_press(KEY_F)
	assert(not game.in_trial and game.practice == null and not game.fire_drill)
	assert(game._location().is_equal_approx(origin))

func _advance(seconds: float) -> void:
	var left := seconds
	while left > 0.00001:
		var delta := minf(STEP, left)
		game._physics_process(delta)
		left -= delta

func _open_controls() -> void:
	_press(KEY_U)
	assert(game.journal.active_page == "practice")

func _close_page() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

static func _horizontal(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _label_button(caption: String) -> Button:
	for node: Button in game.journal.page_content.find_children("*", "Button", true, false):
		if node.text == caption and node.is_visible_in_tree() and not node.disabled:
			return node
	return null

func _button(id: String) -> Button:
	var button := game.journal.page_content.find_child(id, true, false) as Button
	assert(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Missing button " + id)
	return button

func _click(id: String) -> void:
	_button(id).pressed.emit()

func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		root.push_input(event)
