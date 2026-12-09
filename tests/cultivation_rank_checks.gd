extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const TITLES := ["炼气初期", "炼气中期", "炼气后期", "筑基初期", "筑基后期", "金丹初成"]
const THRESHOLDS := [0, 60, 150, 290, 490, 800]
const HEALTH := [100, 120, 134, 154, 176, 200]
const DAMAGE := [0, 5, 10, 16, 23, 30]
const WEAPON := "red_spear"
const ART := "spear_thrust"
const PASSIVE := "spear_mastery"
const TARGET_HP := 500

var game: Session
var profile_path := "user://cultivation_rank_check_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var legacy_path := profile_path.get_basename() + ".legacy.json"

func _initialize() -> void:
	create_timer(48.0, true, false, true).timeout.connect(func():
		_remove_fixtures()
		push_error("Cultivation rank checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_check_boundaries_and_legacy())
	game = _mount(profile_path, "境界试客")
	await process_frame
	await process_frame
	assert(await _check_hud_and_open_content())
	game.set_physics_process(false)
	game.set_process(false)
	assert(await _check_promotion())
	assert(_check_solo_damage_and_support())
	game.queue_free()
	await game.tree_exited
	_remove_fixtures()
	assert(await _check_authority())
	print("MORPH_CULTIVATION_RANK_OK")
	quit()

func _check_boundaries_and_legacy() -> bool:
	assert(Data.RANKS.size() == THRESHOLDS.size())
	var progress := Progress.new("")
	for rank in THRESHOLDS.size():
		assert(Data.RANKS[rank].xp == THRESHOLDS[rank] and Data.RANKS[rank].damage == DAMAGE[rank])
		assert(is_equal_approx(Data.rank_damage_scale(rank), 1.0 + float(DAMAGE[rank]) / 100.0))
		progress.xp = THRESHOLDS[rank]
		assert(_check_summary(progress, rank))
		if rank < THRESHOLDS.size() - 1:
			progress.xp = THRESHOLDS[rank + 1] - 1
			assert(_check_summary(progress, rank))
			assert(progress.rank_summary().remaining == 1)
	progress.xp = 1007
	assert(_check_summary(progress, THRESHOLDS.size() - 1))

	assert(Profile.write_record({"format": Progress.FORMAT, "version": 18, "xp": 489,
		"items": {WEAPON: 1}, "slots": [ART, "", "", "", "", "", ""]}, legacy_path) == OK)
	var older := Progress.new(legacy_path)
	assert(older.xp == 489 and older.slots[0] == ART and older.count(WEAPON) == 1)
	assert(_check_summary(older, 3, Data.health_cap(3, older.skill_levels)))
	older.xp = 947
	assert(older.save() == OK)
	var resaved := Progress.new(legacy_path)
	assert(resaved.xp == 947 and _check_summary(resaved, 5, Data.health_cap(5, resaved.skill_levels)))
	return true

func _check_summary(progress: Progress, rank: int, expected_health := -1) -> bool:
	var summary := progress.rank_summary()
	var capped := rank == THRESHOLDS.size() - 1
	var required: int = 0 if capped else THRESHOLDS[rank + 1] - THRESHOLDS[rank]
	var current: int = 0 if capped else progress.xp - THRESHOLDS[rank]
	var health: int = HEALTH[rank] if expected_health < 0 else expected_health
	assert(progress.rank_index() == rank and progress.rank() == TITLES[rank] and progress.max_health() == health)
	assert(summary.index == rank and summary.title == TITLES[rank] and summary.capped == capped)
	assert(summary.health_bonus == HEALTH[rank] - HEALTH[0] and summary.damage_bonus == DAMAGE[rank])
	assert(summary.current == current and summary.required == required and summary.remaining == required - current)
	assert(summary.next_title == ("" if capped else TITLES[rank + 1]))
	return true

func _check_hud_and_open_content() -> bool:
	assert(game.progress.xp == 0 and game.progress.rank_index() == 0)
	var details := _control("CultivationRankDetails")
	var rank_button := _control("CultivationRankButton") as Button
	assert(not details.is_visible_in_tree())
	await _click(rank_button)
	assert(details.is_visible_in_tree() and game.journal.active_page.is_empty())
	assert("0 / 60" in _line("RankProgress") and "气血上限 +0" in _line("RankBonuses"))
	assert("伤害 +0%" in _line("RankBonuses") and "60 修为" in _line("RankNext") and TITLES[1] in _line("RankNext"))
	await _click(rank_button)
	assert(not details.is_visible_in_tree())

	for art: String in Data.SKILLS:
		assert(game.progress.learned(art) == (art in Data.STARTER_ARTS), "%s starter availability was wrong" % art)
	assert(game.progress.learn("storm_canon"))
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	var search := _control("SkillSearch") as LineEdit
	search.text = Data.SKILLS.storm_canon.name
	search.text_changed.emit(search.text)
	await process_frame
	var assignment := _control("Slot_storm_canon_0") as Button
	assert(assignment != null and not assignment.disabled and assignment.is_visible_in_tree())
	assignment.pressed.emit()
	assert(game.progress.slots[0] == "storm_canon")
	_press(KEY_ESCAPE)

	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	for realm: String in Data.Wishes.TOKEN_NAMES:
		var entry := _control("RealmMode_%s_normal" % realm) as Button
		assert(entry != null and not entry.disabled, "%s was locked at rank zero" % realm)
	_press(KEY_ESCAPE)
	return true

func _check_promotion() -> bool:
	game.progress.xp = 59
	game.health = 42.0
	game._refresh_hud()
	var rank_button := _control("CultivationRankButton") as Button
	await _click(rank_button)
	assert("59 / 60" in _line("RankProgress") and "再得 1 修为" in _line("RankNext"))
	await _click(rank_button)
	game._ground_teleport(Data.site("forest").point, 0.0)
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue" and "forest" in game.progress.regions_seen)
	assert(game.progress.xp == 71 and game.progress.rank_index() == 1 and game.health == 62.0)
	_press(KEY_ESCAPE)
	await _click(rank_button)
	assert("11 / 90" in _line("RankProgress") and "79 修为" in _line("RankNext"))
	assert("气血上限 +20" in _line("RankBonuses") and "伤害 +5%" in _line("RankBonuses"))
	assert(TITLES[2] in _line("RankNext"))
	game.progress.xp = 800
	game._refresh_hud()
	assert("修为已圆满" in _line("RankProgress") and "已至最高境界" in _line("RankNext"))
	assert("气血上限 +100" in _line("RankBonuses") and "伤害 +30%" in _line("RankBonuses"))
	await _click(rank_button)
	return true

func _check_solo_damage_and_support() -> bool:
	_prepare_spear(game)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game._teleport(Data.TRIAL + Vector3(0, 0.24, 2.5), 0.0)
	var target := game._spawn_foe({"offset": Vector3(0, 0, 0.8), "guardian": false,
		"display_name": "境界测试木靶", "health": TARGET_HP, "behavior": "practice"})
	for rank in THRESHOLDS.size():
		game.progress.xp = THRESHOLDS[rank]
		target.health = TARGET_HP
		game.basic_cooldown = 0.0
		game.cooldowns.clear()
		game.qi = 100.0
		_press(KEY_J)
		var basic := _basic_damage(rank)
		assert(target.health == TARGET_HP - basic,
			"Rank %d basic damage was %d, expected %d" % [rank, TARGET_HP - target.health, basic])
		game._cast_slot(0, target.position)
		var art := _art_damage(rank)
		assert(target.health == TARGET_HP - basic - art,
			"Rank %d art damage was %d, expected %d" % [rank, TARGET_HP - basic - target.health, art])

	game.cooldowns.clear()
	game.qi = 100.0
	game.health = 30.0
	_press(KEY_E)
	assert(game.health == 68.0, "Rank multiplied restore healing")
	_press(KEY_R)
	assert(game.health == 103.0 and game.spells.guard_left > 0.0, "Rank changed guard healing")
	assert(game.spells.guarded_damage(100.0) == 25.0)
	_press(KEY_1)
	assert(game.ward_health == 30.0, "Rank changed protective ward capacity")
	return true

func _check_authority() -> bool:
	game = _mount("", "RankGuest")
	game.progress.xp = THRESHOLDS[4]
	_prepare_spear(game)
	game.health = HEALTH[4]
	var host := _mount("", "RankHost")
	host.hide()
	host.set_process_input(false)
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	assert(host.party.host_game(port) == OK and game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest", "guest did not connect"))
	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop.run_id > 0, "host did not enter the shared realm"))
	_press(KEY_G)
	(_control("RealmMode_sand_normal") as Button).pressed.emit()
	assert(await _wait(func(): return game.coop_trial and game.coop.run_id == host.coop.run_id,
		"guest did not enter the host's shared realm"))
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	var id := game.party.multiplayer.get_unique_id()
	var fighter: Arena.Fighter = arena.actors[id]
	assert(fighter.max_health() == HEALTH[4] and (arena.actors[1] as Arena.Fighter).max_health() == HEALTH[0])
	var target: Enemy = arena.combat_enemies()[0]
	target.position = fighter.position + Vector3.FORWARD * 1.4
	target.center = target.position
	target.health = TARGET_HP
	target.behavior = "practice"
	_press(KEY_J)
	assert(await _wait(func(): return target.health < TARGET_HP, "host did not process guest's basic attack"))
	assert(target.health == TARGET_HP - _basic_damage(4))
	game._cast_slot(0, target.position)
	assert(await _wait(func(): return target.health < TARGET_HP - _basic_damage(4), "host did not process guest's art"))
	assert(target.health == TARGET_HP - _basic_damage(4) - _art_damage(4))
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline" and not game.coop_trial, "guest did not release the arena"))
	game.queue_free()
	await game.tree_exited
	host.queue_free()
	await host.tree_exited
	await process_frame
	return true

func _prepare_spear(session: Session) -> void:
	var progress := session.progress
	progress.items[WEAPON] = 1
	progress.weapon_slots[0] = WEAPON
	session._select_weapon(0)
	assert(progress.held_weapon() == WEAPON)
	for pair: Array in [[ART, 0], ["restore", 1], ["guard", 2], ["barrier", 3]]:
		if not progress.learned(pair[0]):
			assert(progress.learn(pair[0]))
		assert(progress.assign(pair[0], pair[1]))
	if not progress.learned(PASSIVE):
		assert(progress.learn(PASSIVE))
	assert(progress.change_skill_level(ART, true) and progress.change_skill_level(PASSIVE, true))
	assert(progress.skill_level(ART) == 2 and progress.skill_level(PASSIVE) == 2)
	session._refresh_hud()

func _basic_damage(rank: int) -> int:
	var rank_scale := 1.0 + float(DAMAGE[rank]) / 100.0
	return roundi(float(Data.Equipment.weapon(WEAPON).damage) * _mastery() * rank_scale)

func _art_damage(rank: int) -> int:
	var rank_scale := 1.0 + float(DAMAGE[rank]) / 100.0
	var strength := float(Data.SKILLS[ART].damage) * float(Data.Equipment.weapon(WEAPON).skill_scale)
	return roundi(strength * _mastery() * rank_scale * (1.0 + Data.SKILL_LEVEL_BONUS) * (1.0 + Data.SKILL_FAMILY_BONUS))

func _mastery() -> float:
	return 1.0 + float(Data.SKILLS[PASSIVE].bonus) * (1.0 + Data.SKILL_LEVEL_BONUS) / 100.0

func _mount(path: String, title: String) -> Session:
	var session := Session.new()
	session.name = title
	session.profile_path = path
	session.character_data = Profile.validate({"name": title})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path == ("" if path.is_empty() else path.get_basename() + ".cultivation.json"))
	assert(session.settings.settings_path == ("" if path.is_empty() else path.get_basename() + ".cultivation.settings.cfg"))
	return session

func _remove_fixtures() -> void:
	for path: String in [legacy_path, profile_path.get_basename() + ".cultivation.json",
		profile_path.get_basename() + ".cultivation.settings.cfg", profile_path.get_basename() + ".party.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _control(node_name: String) -> Control:
	var control := game.journal.find_child(node_name, true, false) as Control
	assert(is_instance_valid(control), node_name)
	return control

func _line(node_name: String) -> String:
	return (_control(node_name) as Label).text

func _wait(check: Callable, failure: String) -> bool:
	for frame in 180:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		_key_event(key, down)

func _key_event(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	root.push_input(event, true)

func _click(control: Control) -> void:
	await process_frame
	await process_frame
	assert(control.is_visible_in_tree(), str(control.name))
	_key_event(KEY_ALT, true)
	var pixel := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	motion.alt_pressed = true
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pixel
		event.global_position = pixel
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.alt_pressed = true
		root.push_input(event, true)
	_key_event(KEY_ALT, false)
	await process_frame
