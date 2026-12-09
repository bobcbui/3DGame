extends SceneTree
## Run twice with -- host|guest <rendezvous directory> <loopback port> <run ID>.

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Road := preload("res://games/cultivation/cultivation_road_event.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Journey := Data.Journey
const WEAPON := "wish_kiln_pike"

var role := ""
var rendezvous := ""
var port := 0
var profile_path := ""
var save_path := ""
var prefs_path := ""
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
	coins = 29 if role == "host" else 71
	profile_path = "user://cultivation_road_party_check_%s_%s.json" % [args[3], role]
	save_path = profile_path.get_basename() + ".cultivation.json"
	prefs_path = profile_path.get_basename() + ".party.json"
	create_timer(84).timeout.connect(func():
		_remove_fixture()
		push_error("Cultivation road party %s checks did not complete" % role)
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
	print("MORPH_CULTIVATION_ROAD_PARTY_%s_OK" % role.to_upper())
	quit()

func _check_host() -> bool:
	game._ground_teleport(Data.city_gate_point("home"), 0.0)
	_press(KEY_P)
	_field("PartyPort", str(port))
	_click("PartyHostButton")
	assert(game.party.mode == "host")
	_mark("host_ready")
	assert(await _wait(_room_pair, "host did not receive the guest"))
	_press(KEY_ESCAPE)
	await _go_to(Journey.ROAD_START + Vector2(1.55, 0.0))
	_press(KEY_F)
	assert(await _wait(func(): return game.road_event.phase == Road.Phase.ESCORT, "F did not start host escort"))
	assert(_cart().visible and _cart().get_node("Merchant") is Avatar and not _sigil().visible)
	await _walk_to(Journey.ROAD_START + Vector2(7.45, 1.25), 0.18)
	assert(await _wait(func(): return game._location().distance_to(game.road_event.cart) > Road.ESCORT_RADIUS, "could not leave the escort radius"))
	var parked := game.road_event.cart
	await create_timer(0.65).timeout
	assert(game.road_event.cart.distance_to(parked) <= 0.14 and _road_wolves().is_empty())
	await _go_to(Journey.ROAD_TRACK + Vector2(0.35, 0.5))
	_press(KEY_F)
	_close_dialogue_if_open()
	assert(game.road_event.phase == Road.Phase.ESCORT and not _sigil().visible)
	assert(await _wait_mark("guest_tracking"))
	assert(not game.progress.ferry_story_heard and not game.progress.road_rewarded)
	await _go_to(Journey.ROAD_START)
	assert(await _wait(func(): return _road_wolves().size() == 2 and _road_rows().size() == 2, "escort ambush did not spawn two wolves"))
	assert(game.road_event.cart.distance_to(Journey.ROAD_AMBUSH) < 0.08 and game.road_event.time_left > 0.0)
	var before := _wolf_healths()
	assert(before == [_expected_road_wolf_health(), _expected_road_wolf_health()])
	_mark("host_ambush")
	assert(await _wait_mark("guest_cross_cast"))
	await create_timer(0.18).timeout
	assert(_wolf_healths() == before and game.road_event.phase == Road.Phase.ESCORT)
	assert(not game.progress.road_rewarded)
	assert(await _defeat_road_wolves())
	assert(not game.progress.road_rewarded)
	assert(await _follow_cart())
	assert(_check_reward())
	_mark("host_earned")
	assert(await _wait_mark("guest_earned"))
	assert(await _check_completed_after_transfer())
	_mark("host_done")
	assert(await _wait_mark("guest_done"))
	_press(KEY_P)
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline")
	return _check_reward()

func _check_guest() -> bool:
	assert(await _wait_mark("host_ready"))
	_press(KEY_P)
	_field("PartyAddress", "127.0.0.1:%d" % port)
	_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.mode == "guest" and _room_pair(), "guest room handshake failed"))
	_press(KEY_ESCAPE)
	assert(await _start_tracking())
	_press(KEY_M)
	game.journal.travel_requested.emit("home")
	assert(await _wait(func(): return game.road_event.phase == Road.Phase.WAITING and _road_wolves().is_empty(), "transfer did not reset unearned tracking"))
	assert(_reward_is_untouched() and not _sigil().visible)
	assert(await _start_tracking())
	await _go_to(Journey.ROAD_SIGIL)
	_press(KEY_F)
	await create_timer(0.22).timeout
	assert(game.road_event.phase == Road.Phase.TRACK and _road_wolves().size() == 1 and _reward_is_untouched())
	_mark("guest_tracking")
	assert(await _wait_mark("host_ambush"))
	assert(game.road_event.phase == Road.Phase.TRACK and _road_rows().size() == 1 and _road_wolves().size() == 1)
	assert(game.road_event.cart.distance_to(Journey.ROAD_START) < 0.1 and _sigil().visible)
	await _go_to(Journey.ROAD_AMBUSH + Vector2(0.0, 1.25))
	assert(_road_rows().size() == 1 and _road_wolves().size() == 1)
	_press(KEY_1)
	assert(await _wait(func(): return float(game.wild.frame.get("actor", {}).get("cooldowns", {}).get("spark", 0.0)) > 0.0,
		"guest ability did not actually fire near the private ambush"))
	_mark("guest_cross_cast")
	assert(await _defeat_road_wolves())
	assert(_reward_is_untouched() and _sigil().visible)
	await _go_to(Journey.ROAD_SIGIL)
	_press(KEY_F)
	assert(await _wait(func(): return game.progress.road_rewarded and game.road_event.phase == Road.Phase.DONE, "F did not settle guest sigil route"))
	assert(_check_reward())
	_mark("guest_earned")
	assert(await _wait_mark("host_earned"))
	assert(await _check_completed_after_transfer())
	_mark("guest_done")
	assert(await _wait_mark("host_done"))
	assert(await _wait(func(): return game.party.mode == "offline", "room did not close"))
	return _check_reward()

func _start_tracking() -> bool:
	await _go_to(Journey.ROAD_TRACK)
	var prompt := game._prompt()
	_press(KEY_F)
	await create_timer(0.24).timeout
	var started := await _wait(func(): return game.road_event.phase == Road.Phase.TRACK and _road_wolves().size() == 1 \
		and _road_rows().size() == 1, "F did not start tracking (prompt %s, at %s, page %s, phase %d, rows %d, mirrors %d)" % [
			prompt, game.player.position, game.journal.active_page, game.road_event.phase, _road_rows().size(), _road_wolves().size()])
	if not started:
		push_error("ROAD_TRACK_DIAGNOSTIC role=%s prompt='%s' location=%s surface=%.3f water=%.3f phase=%d rows=%d wolves=%d shared=%s stamp=%d" % [
			role, prompt, game._location(), game.landscape.road_height_at(game.player.position.x, game.player.position.z),
			game._water_depth, game.road_event.phase, _road_rows().size(), _road_wolves().size(), game._road_shared, game.wild._road_stamp])
		return false
	var sigil_visible := _sigil().visible
	var road_wolf_ready := not _road_wolves().is_empty() and _road_wolves()[0].road_wolf != null
	var health_ok := _wolf_healths() == [_expected_road_wolf_health()]
	if not sigil_visible or not road_wolf_ready or not health_ok:
		push_error("ROAD_TRACK_SYNC_DIAGNOSTIC role=%s phase=%d sigil=%s wolf_count=%d road_wolf=%s health=%s expected=%d row_count=%d shared=%s" % [
			role, game.road_event.phase, sigil_visible, _road_wolves().size(), road_wolf_ready,
			_wolf_healths(), _expected_road_wolf_health(), _road_rows().size(), game._road_shared])
		return false
	return not game.progress.ferry_story_heard

func _follow_cart() -> bool:
	var deadline := Time.get_ticks_msec() + 25000
	var followed_steps := 0
	while not game.progress.road_rewarded and Time.get_ticks_msec() < deadline:
		if game.road_event.phase == Road.Phase.DONE:
			await physics_frame
			continue
		assert(game.road_event.phase == Road.Phase.ESCORT)
		var trail := game.road_event.cart + Vector2(0.0, 1.75)
		if game._location().distance_to(trail) > 0.2:
			_step_toward(trail)
			followed_steps += 1
		await physics_frame
	assert(game.progress.road_rewarded and followed_steps >= 30)
	assert(await _wait(func(): return game.road_event.phase == Road.Phase.DONE \
		and game.road_event.cart.distance_to(Journey.ROAD_END) < 0.1, "escort did not settle at the north bank"))
	return true

func _defeat_road_wolves() -> bool:
	var deadline := Time.get_ticks_msec() + 14500
	while not _road_wolves().is_empty() and Time.get_ticks_msec() < deadline:
		var target := _road_wolves()[0]
		var spot := Vector2(target.position.x, target.position.z)
		if game._location().distance_to(spot) > 4.4:
			var approach := spot
			if role == "host" and _inside_bridge_span(approach):
				approach.x = Journey.BRIDGE_X
			_step_toward(approach)
			await physics_frame
			continue
		if game.health < game.progress.max_health() * 0.66:
			_press(KEY_5)
		# Match pursuit targeting so an attack cannot select a nearby patrol after a wolf falls.
		var target_id := int(target.get_meta("pursuit_key", 0))
		assert(target_id > 0)
		game.wild.attack_selected(target_id)
		await create_timer(0.65).timeout
	assert(_road_wolves().is_empty() and _road_rows().is_empty(), "the owner's targeted attacks did not defeat the road wolves")
	return true

func _inside_bridge_span(point: Vector2) -> bool:
	return point.y >= Journey.BRIDGE_NORTH_Z and point.y <= Journey.BRIDGE_SOUTH_Z

func _reward_is_untouched() -> bool:
	return not game.progress.road_rewarded and game.progress.spirit_stones == coins and game.progress.xp == 840

func _check_reward() -> bool:
	assert(game.road_event.phase == Road.Phase.DONE and game.progress.road_rewarded and _road_wolves().is_empty())
	assert(game.progress.spirit_stones == coins + Journey.ROAD_STONES and game.progress.xp == 840 + Journey.ROAD_XP,
		"%s road reward balance: stones=%d, xp=%d, patrols=%d, visits=%s" % [role, game.progress.spirit_stones,
			game.progress.xp, game.progress.station_book.foes_defeated, game.progress.regions_seen])
	assert(not game.progress.ferry_story_heard and game.progress.defeated == 0 and game.progress.station_book.foes_defeated == 0)
	var saved := Progress.new(save_path)
	assert(saved.road_rewarded and saved.spirit_stones == game.progress.spirit_stones and saved.xp == game.progress.xp)
	return true

func _check_completed_after_transfer() -> bool:
	_press(KEY_M)
	game.journal.travel_requested.emit("home")
	assert(await _wait(func(): return game.road_event.phase == Road.Phase.DONE and _road_rows().is_empty(), "transfer changed the permanent route state"))
	await _go_to(Journey.ROAD_TRACK)
	_press(KEY_F)
	_close_dialogue_if_open()
	await create_timer(0.2).timeout
	assert(not _cart().visible and not _sigil().visible)
	return _check_reward()

func _go_to(point: Vector2) -> void:
	if game._location().distance_to(point) > 11.0:
		game._ground_teleport(Journey.ROAD_START, 0.0)
		assert(await _wait(func(): return game._location().distance_to(Journey.ROAD_START) < 0.35 and _pose_matches(),
			"outdoor authority did not accept the West Bridge road entrance"))
	await _walk_to(point, 0.20)
	assert(await _wait(func(): return game._location().distance_to(point) < 0.35 and _pose_matches(),
		"outdoor party authority did not follow the player to the landmark"))

func _pose_matches() -> bool:
	var authoritative: Variant = game.wild.frame.get("actor", {}).get("point")
	return game.wild.attached and authoritative is Vector3 \
		and Vector2(authoritative.x, authoritative.z).distance_to(game._location()) < 0.48

func _walk_to(point: Vector2, radius: float) -> void:
	var deadline := Time.get_ticks_msec() + 5800
	while game._location().distance_to(point) > radius and Time.get_ticks_msec() < deadline:
		_step_toward(point)
		await physics_frame
	assert(game._location().distance_to(point) <= radius, "%s could not walk from %s to %s" % [role, game._location(), point])

func _step_toward(point: Vector2) -> void:
	var next := game._location().move_toward(point, 0.087)
	game.player.position.x = next.x
	game.player.position.z = next.y

func _road_rows() -> Array:
	return game.wild.frame.get("road", {}).get("wolves", [])

func _road_wolves() -> Array[Enemy]:
	var wolves: Array[Enemy] = []
	for enemy: Enemy in game.shared_road_wolves.values():
		wolves.append(enemy)
	return wolves

func _wolf_healths() -> Array[int]:
	var values: Array[int] = []
	var mirror: Array[int] = []
	for row: Dictionary in _road_rows():
		values.append(int(row.health))
	for enemy in _road_wolves():
		mirror.append(enemy.health)
	values.sort()
	mirror.sort()
	assert(values == mirror)
	return values

func _expected_road_wolf_health() -> int:
	var level := mini(game.progress.rank_index() + 1, 6)
	return roundi(float(Road.WOLF_SPEC.health) * (1.0 + 0.24 * (level - 1)))

func _cart() -> Node3D:
	return game.landscape.road_view.get_node("Cart") as Node3D

func _sigil() -> Node3D:
	return game.landscape.road_view.get_node("Sigil") as Node3D

func _room_pair() -> bool:
	return game.party.members.size() == 2 and game.party.remotes.size() == 1

func _open_session() -> void:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 15, "items": {"pill": 8, WEAPON: 1},
		"spirit_stones": coins, "xp": 840, "weapon_slots": [WEAPON, "", ""], "active_weapon_slot": 0}, save_path) == OK)
	game = Session.new()
	game.name = "RoadPartyTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "过桥护送" if role == "host" else "寻踪法师"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _wait(check: Callable, message: String, seconds := 13.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	if not check.call():
		push_error("WAIT_DIAGNOSTIC role=%s %s" % [role, message])
		return false
	return true

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "timed out waiting for " + name, 38.0)

func _mark(name: String) -> void:
	assert(Profile.write_record({}, rendezvous.path_join(name + ".json")) == OK)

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

func _close_dialogue_if_open() -> void:
	if game.journal.active_page == "dialogue":
		_press(KEY_ESCAPE)

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
