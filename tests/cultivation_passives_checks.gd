extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const TALISMAN := "sigil_sword"
const FLYING := "bamboo_flight"
const TEST_ART := "hundred_script_thunder"
const TARGET_HEALTH := 800
const CHECKPOINT := Vector2(18.0, 15.0)

var profile_path := "user://cultivation_passives_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func():
		_clean_fixture()
		push_error("Cultivation passives checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = _mount("", "被动试客")
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	await process_frame
	assert(_check_fresh_and_growth())
	assert(_check_live_weapon_switches())
	assert(_check_sandbox())
	game.queue_free()
	await game.tree_exited
	assert(await _check_legacy())
	assert(await _check_room())
	_clean_fixture()
	print("MORPH_CULTIVATION_PASSIVES_OK")
	quit()

func _check_fresh_and_growth() -> bool:
	assert(not game.progress.learned("iron_body") and game.progress.passive_bonus("health") == 0)
	_learn_passives(game)
	assert(game.health == 190.0 and game.progress.max_health() == 190 and game.progress.passive_bonus("health") == 90.0)
	assert(game.progress.passive_bonus("mastery") == 0.0)
	for weapon: String in [TALISMAN, FLYING, "red_spear", "ridge_saber", "falling_tide"]:
		assert(game.progress.passive_bonus("mastery", weapon) == 8.0, "Missing native mastery for " + weapon)
	_press(KEY_K)
	var summary := _label("SkillPassiveSummary")
	assert("气血上限 +90" in summary.text and "法器专精 +0%" in summary.text)
	game.health = 95.0
	_filter("rooted_breath")
	assert(_control("Passive_rooted_breath") == null and _control("Slot_rooted_breath_0") == null)
	_button("Upgrade_rooted_breath").pressed.emit()
	assert(game.progress.max_health() == 194 and is_equal_approx(game.health, 97.0))
	_filter("iron_body")
	assert(_label("SkillGrowth_iron_body").text.contains("60") and _control("Passive_iron_body") == null)
	_button("Upgrade_iron_body").pressed.emit()
	assert(game.progress.max_health() == 201 and is_equal_approx(game.health, 100.5))
	assert("气血上限 +101" in _label("SkillPassiveSummary").text)
	game.journal.slot_requested.emit("iron_body", -1)
	game.journal.slot_requested.emit("rooted_breath", 0)
	assert(game.progress.slots[0] == "dash" and game.progress.max_health() == 201)
	_filter("rooted_breath")
	_button("Refund_rooted_breath").pressed.emit()
	assert(game.progress.max_health() == 197 and is_equal_approx(game.health, 98.5))
	_filter("iron_body")
	_button("Refund_iron_body").pressed.emit()
	assert(game.progress.max_health() == 190 and is_equal_approx(game.health, 95.0))
	assert(game.progress.remaining_skill_points() == 3)
	_filter("talisman_mastery")
	_button("Upgrade_talisman_mastery").pressed.emit()
	assert(game.progress.passive_bonus("mastery") == 0.0)
	assert(is_equal_approx(game.progress.passive_bonus("mastery", TALISMAN), 8.96))
	assert(game.progress.passive_bonus("mastery", FLYING) == 8.0)
	assert("当前法器不匹配" in _label("SkillGrowth_talisman_mastery").text)
	_press(KEY_ESCAPE)
	_press(KEY_F1)
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "常驻被动"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return "常驻被动" in label.text))
	search.text = "退点"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return "术法精通与退点" in label.text))
	_press(KEY_F1)
	return game.journal.active_page.is_empty()

func _learn_passives(member: Session) -> void:
	for id in Data.PASSIVE_IDS:
		member.progress.learn(id)
	member.progress.learn(TEST_ART)
	member.health = member.progress.max_health()

func _check_live_weapon_switches() -> bool:
	_prepare(game)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null)
	var target := _solo_target()
	assert(_check_strikes(target, "", 1.0))
	assert(game.weapon_combat_left > 0.0)
	_press(KEY_Z)
	assert(game.progress.held_weapon() == TALISMAN)
	assert(_check_strikes(target, TALISMAN, 1.0896))
	_press(KEY_X)
	assert(game.progress.held_weapon() == FLYING)
	assert(_check_strikes(target, FLYING, 1.08))
	_press(KEY_K)
	_filter("flying_mastery")
	assert("当前已生效" in _label("SkillGrowth_flying_mastery").text)
	assert("法器专精 +8%" in _label("SkillPassiveSummary").text)
	_filter("talisman_mastery")
	assert("当前法器不匹配" in _label("SkillGrowth_talisman_mastery").text)
	assert(_control("Passive_talisman_mastery") == null)
	_press(KEY_ESCAPE)
	game._leave_trial()
	return true

func _check_strikes(target: Enemy, id: String, mastery_scale: float) -> bool:
	var weapon := Data.Equipment.weapon(id)
	var family_scale := 1.12 if id == TALISMAN else 1.0
	var basic := roundi(float(weapon.damage) * mastery_scale)
	var art := roundi(float(Data.SKILLS[TEST_ART].damage) * float(weapon.skill_scale) * mastery_scale * family_scale)
	target.health = TARGET_HEALTH
	game.basic_cooldown = 0.0
	game.cooldowns.clear()
	game.qi = 100.0
	_press(KEY_J)
	assert(target.health == TARGET_HEALTH - basic)
	_press(KEY_1)
	return target.health == TARGET_HEALTH - basic - art

func _check_sandbox() -> bool:
	assert(game.progress.change_skill_level("iron_body", true))
	game.health = 73.875
	var live_levels := game.progress.skill_levels.duplicate()
	game.journal.travel_requested.emit("practice")
	_press(KEY_U)
	_button("PracticeModeSandbox").pressed.emit()
	assert(game.practice != null and game.practice.max_health() == 297 and game.health == 297.0)
	assert(game.practice.skill_level("iron_body") == 2 and game.practice.skill_level("rooted_breath") == 1)
	assert(is_equal_approx(game.practice.passive_bonus("mastery", TALISMAN), 8.96))
	assert(is_equal_approx(game.practice.passive_bonus("mastery", FLYING), 8.96))
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	_press(KEY_K)
	assert("气血上限 +97" in _label("SkillPassiveSummary").text)
	_filter("iron_body")
	assert(_control("Passive_iron_body") == null and _control("Upgrade_iron_body") == null)
	_press(KEY_ESCAPE)
	game.health = 10.0
	_press(KEY_U)
	_button("PracticeModeTimed").pressed.emit()
	assert(game.practice == null and is_equal_approx(game.health, 73.875))
	assert(game.progress.skill_levels == live_levels and game.progress.max_health() == 197)
	game._leave_trial()
	return true

func _check_legacy() -> bool:
	var old := {"format": Progress.FORMAT, "version": 19, "xp": 64,
		"skill_levels": {"rooted_breath": 3, "talisman_mastery": 2},
		"passive_art": "rooted_breath", "journey_checkpoint": {"point": [CHECKPOINT.x, CHECKPOINT.y], "health": 78.5}}
	assert(Profile.write_record(old, save_path) == OK)
	game = _mount(profile_path, "旧存档试客")
	game.set_physics_process(false)
	game.set_process(false)
	assert(game.progress.max_health() == 217 and is_equal_approx(game.health, 108.5))
	assert(game._location().distance_to(CHECKPOINT) < 0.02)
	assert(game._save_journey() == OK)
	var saved := Profile.read_record(save_path)
	assert(int(saved.version) >= 20 and not saved.has("passive_art"))
	assert(int(saved.skill_levels.rooted_breath) == 3 and int(saved.skill_levels.talisman_mastery) == 2)
	assert(is_equal_approx(float(saved.journey_checkpoint.health), 108.5))
	game.queue_free()
	await game.tree_exited
	var loaded := Progress.new(save_path)
	assert(is_equal_approx(loaded.journey_checkpoint.health, 108.5))
	old.passive_art = "talisman_mastery"
	old.journey_checkpoint.health = 60.0
	assert(Profile.write_record(old, save_path) == OK)
	loaded = Progress.new(save_path)
	assert(loaded.max_health() == 217 and is_equal_approx(loaded.journey_checkpoint.health, 108.5))
	_clean_fixture()
	return true

func _check_room() -> bool:
	_clean_fixture()
	game = _mount(profile_path, "被动访客")
	var host := _mount("", "被动房主")
	host.hide()
	host.set_process_input(false)
	host._ground_teleport(CHECKPOINT, 0.0)
	_learn_passives(game)
	_learn_passives(host)
	_prepare(game)
	for id: String in ["rooted_breath", "iron_body", "talisman_mastery"]:
		assert(game.progress.change_skill_level(id, true))
	game.health = 201.0
	_press(KEY_Z)
	await physics_frame
	var port := _port()
	assert(host.party.host_game(port) == OK and game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest" and not game.wild.frame.get("actor", {}).is_empty()),
		"Guest registration failed: party %s (%s), wild attached %s, actors %s, point %s" % [
			game.party.mode, game.party.message, game.wild.attached, host.wild._members.keys(), game._location()])
	assert(game.wild.frame.actor.max_health == 201 and game.wild.frame.actor.health == 201.0)
	host._change_skill_level("rooted_breath", true)
	assert(host.progress.skill_level("rooted_breath") == 2 and host.wild._arena.actors[1].health_cap == 194)
	host._change_skill_level("rooted_breath", false)
	assert(host.progress.skill_level("rooted_breath") == 1 and host.wild._arena.actors[1].health_cap == 190)
	var member := game.party.multiplayer.get_unique_id()
	assert(await _check_room_proficiency(host, member))
	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop_trial))
	_press(KEY_G)
	_button("RealmMode_sand_normal").pressed.emit()
	assert(await _wait(func(): return game.coop_trial and game.coop.run_id == host.coop.run_id))
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	var fighter: Arena.Fighter = arena.actors[member]
	assert(fighter.health_cap == 201 and fighter.health == 201.0)
	assert(fighter.weapon_id == TALISMAN and fighter.mastery == 8.0)
	game._change_skill_level("iron_body", false)
	assert(game.progress.skill_level("iron_body") == 2 and "脱战" in game.journal.notice_label.text)
	game._change_skill_level("talisman_mastery", true)
	assert(game._pending_proficiency > 0 and game.progress.skill_level("talisman_mastery") == 1)
	assert(await _wait(func(): return game.progress.skill_level("talisman_mastery") == 2 \
		and is_equal_approx(fighter.mastery, 8.96)), "The shared instance ignored confirmed proficiency")
	_press(KEY_X)
	assert(await _wait(func(): return game.progress.held_weapon() == FLYING and fighter.weapon_id == FLYING))
	assert(fighter.health_cap == 201 and fighter.health == 201.0 and fighter.mastery == 8.0)
	assert(await _wait(func(): return game.player.is_on_floor() and not fighter.airborne))
	var target := arena.combat_enemies()[0]
	for foe: Enemy in arena.combat_enemies():
		foe.behavior = "practice"
	target.position = fighter.position + Vector3(0, 0, -1.15)
	target.center = target.position
	target.health = TARGET_HEALTH
	await physics_frame
	_press(KEY_J)
	assert(await _wait(func(): return target.health == TARGET_HEALTH - 17), "Host did not apply flying mastery to the hit")
	_press(KEY_Z)
	assert(await _wait(func(): return game.progress.held_weapon() == TALISMAN and fighter.weapon_id == TALISMAN))
	assert(is_equal_approx(fighter.mastery, 8.96))
	game._leave_trial()
	assert(await _wait(func(): return not game.coop_trial and host.wild._arena.actors.has(member) \
		and is_equal_approx(host.wild._arena.actors[member].mastery, 8.96)), "World proficiency did not survive instance exit")
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline"))
	host.queue_free()
	game.queue_free()
	await process_frame
	await process_frame
	return true

func _check_room_proficiency(host: Session, member: int) -> bool:
	var hunter: Arena.Fighter = host.wild._arena.actors[member]
	var saved_levels: Dictionary = Profile.read_record(save_path).skill_levels
	assert(game.progress.remaining_skill_points() == 0)
	game._change_skill_level("hundred_script_thunder", true)
	assert(game._pending_proficiency > 0 and game.progress.skill_level("hundred_script_thunder") == 1)
	assert(await _wait(func(): return game._pending_proficiency == 0), "The over-budget request did not resolve")
	assert("未确认" in game.journal.notice_label.text and Profile.read_record(save_path).skill_levels == saved_levels)
	hunter.defer_recovery()
	assert(await _wait(func(): return game.recovery_left > 0.0), "Guest did not receive the recovery timer")
	_press(KEY_K)
	_filter("iron_body")
	assert((_control("Refund_iron_body") as Button).disabled)
	game.recovery_left = 0.0
	game._change_skill_level("iron_body", false)
	assert(game._pending_proficiency > 0 and game.journal.proficiency_pending)
	assert(await _wait(func(): return game._pending_proficiency == 0), "The stale refund did not resolve")
	assert(hunter.health_cap == 201 and game.progress.skill_level("iron_body") == 2)
	assert("未确认" in game.journal.notice_label.text and Profile.read_record(save_path).skill_levels == saved_levels)
	hunter.recovery_left = 0.0
	hunter.health = 100.5
	assert(await _wait(func(): return game.recovery_left <= 0.0 and game.health < 103.0))
	game._proficiency_ticket += 1
	game._pending_proficiency = game._proficiency_ticket
	assert(game.party.request_proficiency(game._proficiency_ticket, "iron_body", 1, false))
	assert(await _wait(func(): return game._pending_proficiency == 0))
	assert("未确认" in game.journal.notice_label.text and game.progress.skill_level("iron_body") == 2)
	var ratio := hunter.health / hunter.health_cap
	game._change_skill_level("iron_body", false)
	assert(game._pending_proficiency > 0 and game.progress.skill_level("iron_body") == 2)
	assert(Profile.read_record(save_path).skill_levels == saved_levels)
	assert(await _wait(func(): return game.progress.skill_level("iron_body") == 1 and hunter.health_cap == 194))
	assert(absf(hunter.health / 194.0 - ratio) < 0.008 and int(Profile.read_record(save_path).skill_levels.get("iron_body", 0)) == 1)
	game._change_skill_level("iron_body", true)
	assert(await _wait(func(): return game.progress.skill_level("iron_body") == 2 and hunter.health_cap == 201))
	assert(Profile.read_record(save_path).skill_levels == saved_levels and absf(hunter.health / 201.0 - ratio) < 0.015)
	game._change_skill_level("talisman_mastery", false)
	assert(await _wait(func(): return game.progress.skill_level("talisman_mastery") == 1 and hunter.mastery == 8.0))
	game._change_skill_level(TEST_ART, true)
	assert(await _wait(func(): return game.progress.skill_level(TEST_ART) == 2 and hunter.levels.get(TEST_ART) == 2))
	game._change_skill_level(TEST_ART, false)
	assert(await _wait(func(): return game.progress.skill_level(TEST_ART) == 1 and hunter.levels.get(TEST_ART) == 1))
	hunter.health = 201.0
	assert(await _wait(func(): return game.health == 201.0))
	_press(KEY_K)
	return game.journal.active_page.is_empty()

func _prepare(session: Session) -> void:
	session.progress.adjust(TALISMAN, 1)
	session.progress.adjust(FLYING, 1)
	assert(session.progress.assign_weapon(TALISMAN, 0) and session.progress.assign_weapon(FLYING, 1))
	assert(session.progress.assign(TEST_ART, 3))

func _solo_target() -> Enemy:
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()
	game._teleport(Data.TRIAL + Vector3(0, 0, 2), 0.0)
	return game._spawn_foe({"offset": Vector3(0, 0, 1.1), "guardian": false,
		"health": TARGET_HEALTH, "behavior": "practice", "display_name": "被动校验靶"})

func _mount(path: String, title: String) -> Session:
	var session := Session.new()
	session.profile_path = path
	session.character_data = Profile.validate({"name": title})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path == ("" if path.is_empty() else save_path))
	assert(path.is_empty() == session.settings.settings_path.is_empty())
	return session

func _clean_fixture() -> void:
	for suffix: String in [".cultivation.json", ".cultivation.settings.cfg", ".cultivation.party.json"]:
		var path := profile_path.get_basename() + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(condition: Callable) -> bool:
	for frame in 230:
		if condition.call():
			return true
		await physics_frame
	return false

func _filter(id: String) -> void:
	var search := game.journal.skill_search
	search.text = Data.SKILLS[id].name
	search.text_changed.emit(search.text)

func _control(name: String) -> Control:
	return game.journal.find_child(name, true, false) as Control

func _button(name: String) -> Button:
	var button := _control(name) as Button
	assert(button != null and not button.disabled, "Missing or disabled " + name)
	return button

func _label(name: String) -> Label:
	var label := _control(name) as Label
	assert(label != null, "Missing " + name)
	return label

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)
