extends SceneTree
## Run two Godot processes with -- host|guest <rendezvous directory> <loopback port> <run ID>.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const StationBook := preload("res://games/cultivation/cultivation_station_book.gd")
const STATION := "way_start"
const OTHER_CAMP := "station_camp_05"
const SHARED_MEMBER := 1
const SPECTATOR_MEMBER := 0
const STARTING_XP := 0

var role := ""
var rendezvous := ""
var port := 0
var profile_path := ""
var save_path := ""
var prefs_path := ""
var camp := ""
var coins := 0
var game: Session

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[0] not in ["host", "guest"] or not args[3].is_valid_identifier():
		push_error("Pass host|guest, an isolated rendezvous directory, a loopback port and a unique run identifier")
		quit(1)
		return
	role = args[0]
	rendezvous = args[1]
	port = args[2].to_int()
	coins = 51 if role == "host" else 72
	profile_path = "user://cultivation_wild_party_check_%s_%s.json" % [args[3], role]
	save_path = profile_path.get_basename() + ".cultivation.json"
	prefs_path = profile_path.get_basename() + ".party.json"
	create_timer(75).timeout.connect(func():
		_remove_fixture()
		push_error("Cultivation wild party %s checks did not complete" % role)
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	_open_session()
	if role == "host":
		assert(await _check_host())
	else:
		assert(await _check_guest())
	_remove_fixture()
	print("MORPH_CULTIVATION_WILD_PARTY_%s_OK" % role.to_upper())
	quit()

func _check_host() -> bool:
	game._ground_teleport(Data.city_gate_point("home"), 0.0)
	_press(KEY_P)
	_field("PartyPort", str(port))
	_click("PartyHostButton")
	assert(game.party.mode == "host")
	_mark("host_ready")
	assert(await _wait(_room_pair, "host did not receive guest"))
	_press(KEY_ESCAPE)
	assert(_start_personal_order())
	assert(await _check_far_camp())
	assert(await _travel_to_ordered_camp())
	assert(await _wait_mark("guest_saw_other_camp_isolation"))
	var initial := _combat_health(camp, SHARED_MEMBER)
	var id := _combat_id(camp, SHARED_MEMBER)
	assert(initial == _canon_health(camp, SHARED_MEMBER) and initial > 50 and initial <= 68)
	assert(await _strike(camp, SHARED_MEMBER, KEY_J, initial - 18))
	assert(_combat_id(camp, SHARED_MEMBER) == id and game.progress.station_book.foes_defeated == 0)
	_mark("host_wounded", {"camp": camp, "id": id, "remaining": initial - 18})
	assert(await _wait_mark("guest_wounded"))
	assert(await _wait(func(): return _combat_health(camp, SHARED_MEMBER) == initial - 50, "host never saw guest skill damage"))
	assert(_combat_id(camp, SHARED_MEMBER) == id)
	_mark("host_saw_guest_hit")
	assert(await _wait_mark("guest_finished_shared"))
	assert(await _wait(func(): return game.progress.station_book.foes_defeated == 1, "assisting host received no contribution credit"))
	assert(await _wait(func(): return _member(camp, SHARED_MEMBER) == null, "defeated member remained visible"))
	assert(_check_credit(1, 1, 0))
	assert(_check_chapter_credit(false))
	_mark("host_shared_credit")
	assert(await _wait_mark("guest_finished_solo"))
	assert(await _wait(func(): return _member(camp, SPECTATOR_MEMBER) == null, "spectator host still sees the solo kill alive"))
	await create_timer(0.45).timeout
	assert(_check_credit(1, 1, 0))
	assert(_check_chapter_credit(false))
	_talk(STATION)
	assert(_action("结算驿站巡猎") == null)
	_press(KEY_ESCAPE)
	_mark("host_spectator_unchanged")
	assert(await _wait_mark("guest_saved"))
	_press(KEY_P)
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline" and _check_credit(1, 1, 0))
	_press(KEY_L)
	_click("QuestCategory_行旅")
	_click("StationContractTravelButton")
	assert(await _wait(func(): return not game.wild.attached and game.station_patrols.shared_enemies.is_empty() \
		and _solo_has_member(SPECTATOR_MEMBER), "personal remaining camp member did not return offline"))
	return not _solo_has_member(SHARED_MEMBER)

func _check_guest() -> bool:
	assert(await _wait_mark("host_ready"))
	_press(KEY_P)
	_field("PartyAddress", "127.0.0.1:%d" % port)
	_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.mode == "guest" and _room_pair(), "guest handshake failed"))
	_press(KEY_ESCAPE)
	assert(_start_personal_order())
	assert(await _travel_to_ordered_camp())
	var initial := _combat_health(camp, SHARED_MEMBER)
	assert(initial == _canon_health(camp, SHARED_MEMBER))
	_mark("guest_ordered", {"camp": camp})
	assert(await _wait_mark("host_hit_other_camp"))
	assert(await _wait(func(): return _combat_health(camp, SHARED_MEMBER) == initial \
		and _row(OTHER_CAMP, SHARED_MEMBER).is_empty(), "isolated camp damage affected guest camp HP"))
	assert(_check_credit(0, 0, 0))
	_mark("guest_saw_other_camp_isolation")
	assert(await _wait_mark("host_wounded"))
	var wound := _read("host_wounded")
	assert(wound.camp == camp)
	assert(await _wait(func(): return _combat_health(camp, SHARED_MEMBER) == int(wound.remaining), "guest never saw host basic attack"))
	assert(_combat_id(camp, SHARED_MEMBER) == wound.id)
	assert(await _strike(camp, SHARED_MEMBER, KEY_1, initial - 50))
	_mark("guest_wounded")
	assert(await _wait_mark("host_saw_guest_hit"))
	assert(await _strike(camp, SHARED_MEMBER, KEY_J, 0))
	assert(await _wait(func(): return game.progress.station_book.foes_defeated == 1, "guest received no shared kill credit"))
	assert(_check_credit(1, 1, 0))
	assert(_check_chapter_credit(false))
	_mark("guest_finished_shared")
	assert(await _wait_mark("host_shared_credit"))
	assert(await _kill_other_member())
	assert(await _wait(func(): return game.progress.station_book.foes_defeated == 2, "guest received no solo kill credit"))
	assert(_check_credit(2, 2, 0))
	assert(_check_chapter_credit(true))
	_mark("guest_finished_solo")
	assert(await _wait_mark("host_spectator_unchanged"))
	_talk(STATION)
	var settle := _action("结算驿站巡猎")
	assert(settle != null and not settle.disabled)
	settle.pressed.emit()
	assert(_check_credit(2, 0, 1))
	_mark("guest_saved")
	assert(await _wait(func(): return game.party.mode == "offline", "host did not close the room"))
	return _check_credit(2, 0, 1)

func _check_far_camp() -> bool:
	assert(await _wait_mark("guest_ordered"))
	assert(_read("guest_ordered").camp == camp and OTHER_CAMP != camp)
	var point: Vector2 = Data.Stations.CAMPS[OTHER_CAMP].point
	game._ground_teleport(point + Vector2(0, 3.6), 0.0)
	assert(await _wait(func(): return _combat_health(OTHER_CAMP, SHARED_MEMBER) > 0, "isolated camp did not stream"))
	assert(_row(camp, SHARED_MEMBER).is_empty())
	var initial := _combat_health(OTHER_CAMP, SHARED_MEMBER)
	assert(initial == _canon_health(OTHER_CAMP, SHARED_MEMBER))
	assert(await _strike(OTHER_CAMP, SHARED_MEMBER, KEY_J, initial - 18))
	assert(_check_credit(0, 0, 0))
	_mark("host_hit_other_camp")
	return true

func _kill_other_member() -> bool:
	var deadline := Time.get_ticks_msec() + 6500
	while _member(camp, SPECTATOR_MEMBER) != null and Time.get_ticks_msec() < deadline:
		assert(await _approach(camp, SPECTATOR_MEMBER, 2.95))
		if game.health < game.progress.max_health() * 0.60:
			_press(KEY_5)
		_press(KEY_J)
		_press(KEY_1)
		await create_timer(0.56).timeout
	assert(_member(camp, SPECTATOR_MEMBER) == null)
	return true

func _start_personal_order() -> bool:
	assert(game.progress.station_book.bounty_station.is_empty())
	_talk(STATION)
	var accept := _action("揭下巡猎悬赏")
	assert(accept != null and not accept.disabled)
	accept.pressed.emit()
	camp = game.progress.station_book.bounty_camp
	assert(Data.Stations.CAMPS.has(camp) and game.progress.station_book.bounty_station == STATION)
	return true

func _travel_to_ordered_camp() -> bool:
	_press(KEY_L)
	assert(game.journal.active_page == "quest")
	_click("QuestCategory_行旅")
	_click("StationContractTravelButton")
	assert(game.journal.active_page.is_empty())
	return await _wait(func(): return game.wild.attached and _combat_health(camp, SHARED_MEMBER) > 0 \
		and _combat_health(camp, SPECTATOR_MEMBER) > 0, "ordered camp did not stream both shared members")

func _check_credit(foes: int, bounty_kills: int, turn_ins: int) -> bool:
	var book := game.progress.station_book
	assert(book.foes_defeated == foes and book.bounty_kills == bounty_kills and book.bounties == turn_ins)
	assert(game.progress.spirit_stones == coins + StationBook.PATROL_FOE_STONES * foes + StationBook.BOUNTY_STONES * turn_ins)
	assert(game.progress.xp == STARTING_XP + StationBook.PATROL_FOE_XP * foes + StationBook.BOUNTY_XP * turn_ins)
	if bounty_kills > 0:
		assert(book.bounty_member_defeated(camp, SHARED_MEMBER))
		assert(book.bounty_member_defeated(camp, SPECTATOR_MEMBER) == (bounty_kills == 2))
	var saved := Progress.new(save_path)
	assert(saved.station_book.foes_defeated == foes and saved.station_book.bounty_kills == bounty_kills and saved.station_book.bounties == turn_ins)
	assert(saved.spirit_stones == game.progress.spirit_stones and saved.xp == game.progress.xp)
	return true

func _check_chapter_credit(advanced: bool) -> bool:
	var saved := Progress.new(save_path)
	var expected_step := 3 if advanced else 2
	var expected_count := 0 if advanced else 1
	for record: Progress in [game.progress, saved]:
		assert(record.chapter_book.tracked == "echo_01")
		assert(record.chapter_book.step_index("echo_01") == expected_step)
		assert(record.chapter_book.step_count("echo_01") == expected_count)
		assert(record.commission_facts().defeat == (2 if advanced else 1))
	return true

func _strike(site: String, member: int, key: Key, expected: int) -> bool:
	var reach := 2.95 if key == KEY_J else 7.95
	assert(await _wait(func(): return _attack_ready(key), "authoritative attack cooldown did not finish"))
	assert(await _approach(site, member, reach))
	await create_timer(0.16).timeout
	assert(await _approach(site, member, reach))
	_press(key)
	return await _wait(func(): return _combat_health(site, member) == expected,
		"%s did not leave %s member %d at %d shared HP" % [OS.get_keycode_string(key), site, member, expected])

func _attack_ready(key: Key) -> bool:
	var actor: Dictionary = game.wild.frame.get("actor", {})
	if actor.is_empty():
		return false
	return float(actor.basic_cooldown) <= 0.0 if key == KEY_J else float(actor.cooldowns.get("spark", 0.0)) <= 0.0

func _approach(site: String, member: int, reach: float) -> bool:
	var deadline := Time.get_ticks_msec() + 5500
	while Time.get_ticks_msec() < deadline:
		var enemy := _member(site, member)
		if not is_instance_valid(enemy):
			return false
		if _closest_replica(reach) == enemy:
			return true
		var target := Vector2(enemy.position.x, enemy.position.z)
		var point := game._location().move_toward(target, 0.088)
		game.player.position.x = point.x
		game.player.position.z = point.y
		await physics_frame
	return false

func _closest_replica(reach: float) -> Enemy:
	var nearest: Enemy
	var distance := reach * reach
	for enemy: Enemy in game.station_patrols.shared_enemies:
		var candidate := game._location().distance_squared_to(Vector2(enemy.position.x, enemy.position.z))
		if candidate < distance:
			nearest = enemy
			distance = candidate
	return nearest

func _canon_health(site: String, member: int) -> int:
	return int(Data.Stations.CAMPS[site].enemies[member].health)

func _combat_health(site: String, member: int) -> int:
	var record := _row(site, member)
	var enemy := _member(site, member)
	if record.is_empty():
		return 0 if not is_instance_valid(enemy) else -1
	if not is_instance_valid(enemy) or int(record.health) != enemy.health:
		return -1
	return enemy.health

func _combat_id(site: String, member: int) -> String:
	var record := _row(site, member)
	var enemy := _member(site, member)
	var id: String = record.get("target_id", "")
	assert(not id.is_empty() and is_instance_valid(enemy) and enemy.get_meta("shared_id") == id)
	return id

func _row(site: String, member: int) -> Dictionary:
	for entry: Dictionary in game.wild.frame.get("enemies", []):
		if entry.camp == site and int(entry.member) == member:
			return entry
	return {}

func _member(site: String, member: int) -> Enemy:
	for enemy: Enemy in game.station_patrols.shared_enemies:
		if is_instance_valid(enemy) and enemy.station_camp == site and enemy.station_member == member:
			return enemy
	return null

func _solo_has_member(member: int) -> bool:
	for enemy: Enemy in game.station_patrols.enemies:
		if enemy.station_camp == camp and enemy.station_member == member:
			return true
	return false

func _room_pair() -> bool:
	return game.party.members.size() == 2 and game.party.remotes.size() == 1

func _open_session() -> void:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": Progress.SAVE_VERSION, "items": {"pill": 8},
		"spirit_stones": coins, "xp": STARTING_XP,
		"chapter_book": {"tracked": "echo_01", "records": {"echo_01": {"step": 2}}}}, save_path) == OK)
	game = Session.new()
	game.name = "WildPartyTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "渡野巡者" if role == "host" else "青谷来客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _talk(site: String) -> void:
	game.journal.travel_requested.emit(site)
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue", "Missing station dialogue at " + site)

func _action(caption: String) -> Button:
	for node: Button in game.journal.page_content.find_children("*", "Button", true, false):
		if node.text == caption:
			return node
	return null

func _wait(check: Callable, message: String, seconds := 11.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), "%s: %s" % [role, message])
	return true

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "timed out waiting for " + name, 19.0)

func _read(name: String) -> Dictionary:
	return Profile.read_record(rendezvous.path_join(name + ".json"))

func _mark(name: String, data := {}) -> void:
	assert(Profile.write_record(data, rendezvous.path_join(name + ".json")) == OK)

func _remove_fixture() -> void:
	for path: String in [save_path, prefs_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _field(name: String, text: String) -> void:
	var field := game.journal.page_content.find_child(name, true, false) as LineEdit
	assert(field != null)
	field.text = text
	field.text_changed.emit(text)

func _click(name: String) -> void:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and button.is_visible_in_tree() and not button.disabled, "Cannot click " + name)
	button.pressed.emit()

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
