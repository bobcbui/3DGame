extends SceneTree
## Run both roles independently with -- host|guest <rendezvous directory> <loopback port> <run ID>.

const AvatarView := preload("res://games/cultivation/cultivation_party_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const FerryView := preload("res://games/cultivation/cultivation_ferry_view.gd")
const Journey := Data.Journey
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")

var role := ""
var rendezvous := ""
var port := 0
var profile_path := ""
var save_path := ""
var prefs_path := ""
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
	profile_path = "user://cultivation_ferry_party_check_%s_%s.json" % [args[3], role]
	save_path = profile_path.get_basename() + ".cultivation.json"
	prefs_path = profile_path.get_basename() + ".party.json"
	create_timer(65).timeout.connect(func():
		_remove_fixture()
		push_error("Cultivation ferry party %s checks did not complete" % role)
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_seed_fixture())
	_open_session()
	if role == "host":
		assert(await _check_host())
	else:
		assert(await _check_guest())
	var saved := Progress.new(save_path)
	assert(saved.spirit_stones == (17 if role == "host" else 38) and saved.xp == (28 if role == "host" else 56))
	assert(saved.realm_clears.is_empty() and not saved.ferry_story_heard and not saved.road_rewarded)
	_remove_fixture()
	print("MORPH_CULTIVATION_FERRY_PARTY_%s_OK" % role.to_upper())
	quit()

func _check_host() -> bool:
	game._ground_teleport(Data.city_gate_point("home"), 0.12)
	_press(KEY_P)
	_line("PartyPort", str(port))
	_click("PartyHostButton")
	assert(game.party.mode == "host")
	_mark("host_ready")
	assert(await _wait(func(): return _remote() != null and _remote().visible, "host did not see the guest"))
	_press(KEY_ESCAPE)
	assert(await _at_bank(1))
	assert(await _cannot_request_opposite_bank(1))
	_mark("host_at_bank")
	assert(await _wait_mark("guest_at_bank"))
	var traveler_id: int = game.party.remotes.keys()[0]
	assert(await _wait(func(): return game.wild._arena.actors.has(traveler_id), "guest wild actor was missing"))
	var traveler = game.wild._arena.actors[traveler_id]
	traveler.defer_recovery()
	_mark("host_set_guest_recovery")
	assert(await _wait_mark("guest_combat_denied"))
	assert(game.wild._arena.actors.get(traveler_id) == traveler and traveler.recovery_left > 0.0,
		"a denied request discarded the authoritative combat state")
	traveler.recovery_left = 0.0
	var host = game.wild._arena.actors[1]
	host.defer_recovery()
	game.party.board_ferry(1)
	assert(game.ferry_side == 0 and not game.party.ferry_pending and "脱离战斗" in game.journal.notice_label.text)
	host.recovery_left = 0.0
	var peer: AvatarView = _remote()
	_press(KEY_F)
	assert(await _wait(func(): return game.ferry_side == 1, "host F did not board"))
	_mark("host_boarded")
	assert(await _wait_mark("guest_boarded"))
	assert(await _check_crossing(1, peer))
	_mark("host_saw_first_landing")
	assert(await _wait_mark("guest_saw_first_landing"))
	assert(await _wait(func(): return not _remote().visible, "guest was not hidden in practice"))
	_mark("host_saw_guest_in_practice")
	assert(await _wait_mark("guest_second_passage"))
	assert(await _wait(func(): return _remote_ferry_side() == 1 and is_instance_valid(_remote_boat()), "host did not see guest second ride"))
	assert(game.ferry_side == 0 and _remote().visible)
	assert(await _wait(game.player.is_on_floor, "host did not stand on the new bank"))
	_press(KEY_F)
	assert(await _wait(func(): return game.ferry_side == -1 and game.ferry_elapsed > 0.3, "host second ride did not start"))
	_press(KEY_P)
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline" and game.party.remotes.is_empty() and _boats_are_clear())
	assert(game.ferry_side == -1 and _wake(_local_boat()).visible)
	_mark("host_closed_on_water")
	assert(await _wait_mark("guest_restored"))
	assert(await _wait(func(): return game.ferry_side == 0, "host ferry stopped after closing the room"))
	assert(game._location().distance_to(Journey.FERRY_SOUTH) < 0.12 and not _wake(_local_boat()).visible)
	return true

func _check_guest() -> bool:
	assert(await _wait_mark("host_ready"))
	game._ground_teleport(Data.city_gate_point("way_east"), -0.66)
	var prejoin := game.player.position
	var prejoin_yaw := game.yaw
	_press(KEY_P)
	_line("PartyAddress", "127.0.0.1:%d" % port)
	_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.mode == "guest" and _remote() != null and _remote().visible, "guest room handshake failed"))
	_press(KEY_ESCAPE)
	assert(await _at_bank(-1))
	assert(await _cannot_request_opposite_bank(-1))
	assert(await _cannot_board_above_dock(-1))
	_mark("guest_at_bank")
	assert(await _wait_mark("host_set_guest_recovery"))
	assert(await _wait(func(): return game.recovery_left > 0.0, "guest did not receive the host recovery clock"))
	_press(KEY_F)
	assert(not game.party.ferry_pending and "脱离战斗" in game.journal.notice_label.text)
	# Exercise the room's decision with a locally stale recovery value.
	game.recovery_left = 0.0
	game.party.board_ferry(-1)
	assert(game.party.ferry_pending)
	assert(await _wait(func(): return not game.party.ferry_pending, "combat request received no response"))
	assert(game.ferry_side == 0 and game.wild.attached and "脱离战斗" in game.journal.notice_label.text)
	_mark("guest_combat_denied")
	assert(await _wait_mark("host_boarded"))
	assert(await _wait(func(): return game.recovery_left <= 0.0, "guest did not see combat recovery expire"))
	var peer: AvatarView = _remote()
	_press(KEY_F)
	assert(await _wait(func(): return game.ferry_side == -1, "guest F did not board"))
	_mark("guest_boarded")
	assert(await _check_crossing(-1, peer))
	_mark("guest_saw_first_landing")
	assert(await _wait_mark("host_saw_first_landing"))
	game._travel("practice")
	assert(game.in_trial and game.active_realm == "practice")
	assert(await _wait_mark("host_saw_guest_in_practice"))
	# Simulate the reliable boarding request arriving before the next unreliable ground pose.
	game.party.set_process(false)
	game._leave_trial()
	assert(await _wait(game.player.is_on_floor, "guest did not return to the bank"))
	var dock := game.player.position
	var spirit := game.qi
	_press(KEY_F)
	assert(game.party.ferry_pending)
	_press(KEY_Q)
	game._physics_process(1.0 / 60.0)
	assert(game.dash_left == 0.0 and game.qi == spirit and game.player.position == dock)
	assert(await _wait(func(): return game.ferry_side == 1, "boarding depended on the next ground pose"))
	game.party.set_process(true)
	assert(await _wait(func(): return game.ferry_side == 1 and game.ferry_elapsed > 0.75, "guest second ride did not start"))
	_mark("guest_second_passage")
	assert(await _wait_mark("host_closed_on_water"))
	assert(await _wait(func(): return game.party.mode == "offline" and game.ferry_side == 0, "guest remained on the water after the room closed"))
	assert(game._location().distance_to(Vector2(prejoin.x, prejoin.z)) < 0.12 and is_equal_approx(game.yaw, prejoin_yaw))
	assert(game.party.remotes.is_empty() and _boats_are_clear() and not _wake(_local_boat()).visible)
	_mark("guest_restored")
	return await _check_solo_ferry()

func _check_crossing(side: int, peer: AvatarView) -> bool:
	assert(await _wait(func(): return game.ferry_side == side and game.ferry_elapsed > 0.95 \
		and _remote_ferry_side() == -side and is_instance_valid(_remote_boat()), "boats were not visible together at mid-crossing"))
	var boat := _local_boat()
	var other_boat := _remote_boat()
	assert(boat != other_boat and _wake(boat).visible and _wake(other_boat).visible)
	assert(peer == _remote() and peer.visible and peer.name_tag != null and peer._visual_speed < 0.08)
	var own_id := game.party.multiplayer.get_unique_id()
	assert(game.party.ferry_rides.has(own_id) and int(game.party.ferry_rides[own_id].lane) != int(_remote_ferry().lane))
	assert(absf(boat.global_position.x - other_boat.global_position.x) > 0.85)
	assert(game.player.global_position.distance_to(boat.global_position + Vector3.UP * FerryView.BOAT_DECK_HEIGHT) < 0.2)
	assert(peer.global_position.distance_to(other_boat.global_position + Vector3.UP * FerryView.BOAT_DECK_HEIGHT) < 0.26)
	assert(is_equal_approx(other_boat.global_position.y, Journey.WATER_Y))
	var first_elapsed := _remote_ferry_elapsed()
	var other_start_z := other_boat.global_position.z
	assert(await _wait(func(): return _remote_ferry_elapsed() > first_elapsed + 0.35, "remote ferry elapsed did not advance"))
	assert(_remote_ferry_side() == -side and _remote() == peer and peer.visible and peer._visual_speed < 0.08)
	assert((other_boat.global_position.z - other_start_z) * side > 0.09)
	var health := game.health
	var spirit := game.qi
	var pills := game.progress.count("pill")
	_press(KEY_Q)
	_press(KEY_5)
	assert(game.health == health and game.qi == spirit and game.progress.count("pill") == pills and game.dash_left == 0.0)
	assert(await _wait(func(): return game.ferry_side == 0 and _remote_ferry_side() == 0 and _boats_are_clear(), "ferry did not finish both riders"))
	assert(not _wake(boat).visible and game._location().distance_to(Journey.landing(-side)) < 0.12)
	assert(await _wait(func(): return _remote() == peer and peer.visible \
		and Vector2(peer.global_position.x, peer.global_position.z).distance_to(Journey.landing(side)) < 0.2, "remote avatar did not alight on the other bank"))
	return true

func _check_solo_ferry() -> bool:
	assert(game.party.mode == "offline")
	var help := game.journal.find_child("HelpButton", true, false) as Button
	assert(help != null and help.is_visible_in_tree())
	help.pressed.emit()
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null and search.is_visible_in_tree())
	search.text = "脱战登船"
	search.text_changed.emit(search.text)
	var entries := game.journal.page_content.find_children("*", "Label", true, false)
	assert(entries.any(func(entry: Label) -> bool: return "回钟渡 · 灯船" in entry.text))
	_press(KEY_ESCAPE)
	assert(await _at_bank(1))
	game.recovery_left = 0.35
	_press(KEY_F)
	assert(game.ferry_side == 0 and "脱离战斗" in game.journal.notice_label.text)
	assert(await _wait(func(): return game.recovery_left <= 0.0, "solo player did not leave combat recovery"))
	_press(KEY_F)
	assert(game.ferry_side == 1 and is_zero_approx(game.ferry_elapsed))
	var boat := _local_boat()
	game._physics_process(Journey.FERRY_SECONDS * 0.5)
	assert(game.ferry_side == 1 and is_equal_approx(game.ferry_elapsed, 2.1) and _wake(boat).visible)
	assert(game.player.position.is_equal_approx(boat.position + Vector3.UP * FerryView.BOAT_DECK_HEIGHT))
	game._physics_process(Journey.FERRY_SECONDS * 0.5)
	assert(game.ferry_side == 0 and game._location().is_equal_approx(Journey.landing(-1)) and not _wake(boat).visible)
	return true

func _at_bank(side: int) -> bool:
	game._ground_teleport(Journey.landing(side), 0.0)
	assert(await _wait(game.player.is_on_floor, "did not reach a solid dock"))
	assert(Journey.ferry_side(game._location()) == side and "灯船" in game._prompt())
	await create_timer(0.12).timeout
	return true

func _cannot_request_opposite_bank(side: int) -> bool:
	game.party.board_ferry(-side)
	assert(await _wait(func(): return not game.party.ferry_pending, "wrong-bank request received no response"))
	assert(game.ferry_side == 0 and not game.party.ferry_rides.has(game.party.multiplayer.get_unique_id()))
	assert(Journey.ferry_side(game._location()) == side)
	return true

func _cannot_board_above_dock(side: int) -> bool:
	var point := game.player.position
	game.player.position.y += 0.84
	game.party.board_ferry(side)
	game.player.position = point
	assert(await _wait(func(): return not game.party.ferry_pending, "airborne request received no response"))
	assert(game.ferry_side == 0 and not game.party.ferry_rides.has(game.party.multiplayer.get_unique_id()))
	return true

func _local_boat() -> Node3D:
	return game.landscape.ferry_view.get_node("Boat") as Node3D

func _remote_boat() -> Node3D:
	if game.party.remotes.size() != 1:
		return null
	var peer: int = game.party.remotes.keys()[0]
	return FerryView.get_passenger_boat(game.landscape.ferry_view, peer)

func _boats_are_clear() -> bool:
	if not game.party.ferry_rides.is_empty():
		return false
	var views: Dictionary = game.landscape.ferry_view.get_meta(FerryView.RIDE_META, {})
	for view: Dictionary in views.values():
		if not view.local:
			return false
	return true

func _remote_ferry_side() -> int:
	return int(_remote_ferry().get("side", 0))

func _remote_ferry_elapsed() -> float:
	return float(_remote_ferry().get("elapsed", 0.0))

func _remote_ferry() -> Dictionary:
	if game.party.remotes.size() != 1:
		return {}
	var peer: int = game.party.remotes.keys()[0]
	return game.party.ferry_rides.get(peer, {})

func _wake(boat: Node3D) -> Node3D:
	var wake := boat.find_child("Wake", true, false) as Node3D
	assert(wake != null)
	return wake

func _remote() -> AvatarView:
	return game.party.remotes.values()[0] if game.party.remotes.size() == 1 else null

func _seed_fixture() -> bool:
	return Profile.write_record({"format": Progress.FORMAT, "version": 15, "items": {"pill": 2},
		"spirit_stones": 17 if role == "host" else 38, "xp": 28 if role == "host" else 56}, save_path) == OK

func _open_session() -> void:
	game = Session.new()
	game.name = "FerryPartyTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "渡河房主" if role == "host" else "北岸访客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _wait(check: Callable, message: String, seconds := 10.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), "%s: %s" % [role, message])
	return true

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "timed out waiting for " + name, 16.0)

func _mark(name: String) -> void:
	assert(Profile.write_record({}, rendezvous.path_join(name + ".json")) == OK)

func _remove_fixture() -> void:
	for path: String in [save_path, prefs_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _line(name: String, text: String) -> void:
	var field := game.journal.page_content.find_child(name, true, false) as LineEdit
	assert(field != null and field.is_visible_in_tree())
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
