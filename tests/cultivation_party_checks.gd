extends SceneTree
## Run twice with -- host|guest <rendezvous directory> <loopback port> <run ID>.
## Once host_can_stop.json appears, the runner stops its host process to exercise a lost connection.

const AvatarView := preload("res://games/cultivation/cultivation_party_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const HOST_NAME := "寒舟房主"
const GUEST_NAME := "竹溪来客"
const CROSS_CITY := "forge"

var role := ""
var rendezvous := ""
var port := 0
var endpoint := ""
var profile_path := ""
var save_path := ""
var prefs_path := ""
var game: Session

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 4 or arguments[0] not in ["host", "guest"] or not arguments[3].is_valid_identifier():
		push_error("Pass host|guest, an isolated rendezvous directory, a loopback port and a unique run identifier")
		quit(1)
		return
	role = arguments[0]
	rendezvous = arguments[1]
	port = arguments[2].to_int()
	endpoint = "127.0.0.1:%d" % port
	profile_path = "user://cultivation_party_check_%s_%s.json" % [arguments[3], role]
	save_path = profile_path.get_basename() + ".cultivation.json"
	prefs_path = profile_path.get_basename() + ".party.json"
	create_timer(75).timeout.connect(func():
		_remove_fixture()
		push_error("Cultivation party %s checks did not complete" % role)
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	_open_session()
	assert(game.party != null and game.party.get_multiplayer() != root.get_multiplayer())
	assert(root.get_multiplayer().multiplayer_peer is OfflineMultiplayerPeer)
	assert(game.party.mode == "offline" and game.party.remotes.is_empty())
	if role == "host":
		assert(await _check_host())
	else:
		assert(await _check_guest())
		_remove_fixture()
		print("MORPH_CULTIVATION_PARTY_GUEST_OK")
		quit()

func _check_host() -> bool:
	game._ground_teleport(Data.city_gate_point("home"), 0.38)
	_open_party()
	_line("PartyPort", str(port))
	_click("PartyHostButton")
	assert(game.party.mode == "host" and game.party.status().members.size() == 1)
	assert(game.journal.party_count_label.visible and "1 人" in game.journal.party_count_label.text)
	assert(_has_label("房主") and _has_label(HOST_NAME))
	_mark("host_ready", _local_point())
	assert(await _wait(_room_full, "host did not see visiting avatar"))
	assert(_has_label(GUEST_NAME) and _has_label("房间成员 · 2 人"))
	assert(_assert_peer(GUEST_NAME, 72.0, "hair"))
	assert(await _wait_mark("guest_joined"))
	_close_page()
	await _move_and_report("host_moved", Vector2(0.0, 1.8))
	game.journal.wardrobe_apply_requested.emit({"robe": "cloud_robe"})
	assert(await _observe_peer_motion("guest_moved"))
	assert(await _wait(func(): return _remote().dresser.views.has("back"), "guest outfit update did not reach host"))
	assert(not _remote().dresser.views.has("hair"))
	var accepted_position := _remote()._target_position
	assert(await _wait_mark("guest_unsupported_warp"))
	await create_timer(0.25).timeout
	assert(_remote()._target_position.distance_to(accepted_position) < 0.35)
	assert(_remote()._target_position.distance_to(_read_point("guest_unsupported_warp")) > 20.0)
	_mark("host_rejected_warp", {"x": accepted_position.x, "y": accepted_position.y, "z": accepted_position.z})
	assert(await _wait_mark("guest_city_recall"))
	var recall := _read_point("guest_city_recall")
	assert(await _wait(func(): return _remote().global_position.distance_to(recall) < 0.36,
		"host did not see the recalled guest at the confirmed city"))
	_mark("host_saw_recall")
	assert(await _wait_mark("guest_city_arrival"))
	var city_arrival := _read_point("guest_city_arrival")
	assert(await _wait(func(): return _remote()._target_position.distance_to(city_arrival) < 0.5, "host rejected city transfer"))
	assert(_remote().global_position.distance_to(city_arrival) < 0.5)
	_mark("host_saw_arrival")
	assert(await _wait_mark("guest_inside_realm"))
	assert(await _wait(func(): return not _remote().visible, "guest in private realm remained visible"))
	assert(game.party.status().members.size() == 2)
	_mark("host_saw_hidden")
	assert(await _wait_mark("guest_outside_realm"))
	assert(await _wait(_room_full, "guest avatar did not return from private realm"))
	var departed_guest: WeakRef = weakref(_remote())
	_mark("host_saw_return")
	assert(await _wait_mark("guest_left"))
	assert(await _wait(_empty_host, "host retained a guest avatar or roster after departure"))
	assert(await _wait(func(): return departed_guest.get_ref() == null, "departed guest node was not removed"))
	var host_city := Data.nearest_city(game._location())
	var revision := game.party.teleport_revision()
	_press(KEY_T)
	assert(not game.party.city_travel_pending and game.party.teleport_revision() == revision + 1)
	assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin == host_city)
	_mark("host_saw_leave")
	assert(await _wait_mark("guest_rejoined"))
	assert(await _wait(_room_full, "host never saw returning guest"))
	_open_party()
	_click("PartyLeaveButton")
	assert(game.party.mode == "offline" and game.party.remotes.is_empty() and not game.journal.party_count_label.visible)
	_mark("host_closed")
	assert(await _wait_mark("guest_returned_after_close"))
	_click("PartyHostButton")
	assert(game.party.mode == "host")
	_mark("host_reopened", _local_point())
	assert(await _wait_mark("guest_joined_for_lost_host"))
	assert(await _wait(_room_full, "final handshaking failed before forced host stop"))
	assert(_assert_isolated_files())
	_remove_fixture()
	print("MORPH_CULTIVATION_PARTY_HOST_OK")
	_mark("host_can_stop")
	return true

func _check_guest() -> bool:
	assert(await _wait_mark("host_ready"))
	game._ground_teleport(Data.city_gate_point("way_east"), -0.62)
	_open_party()
	_line("PartyAddress", "127.0.0.1:0")
	_click("PartyJoinButton")
	assert(game.party.mode == "offline" and not FileAccess.file_exists(prefs_path))
	var origin := game.player.position
	var facing := game.yaw
	assert(origin.distance_to(_read_point("host_ready")) > 20.0)
	_join_host()
	assert(await _wait(_room_full, "guest did not see the host avatar"))
	assert(game.player.position.distance_to(_read_point("host_ready")) < 4.0)
	assert(_assert_peer(HOST_NAME, 34.0, "head") and _has_label("房主") and _has_label(GUEST_NAME))
	_mark("guest_joined")
	_close_page()
	assert(await _observe_peer_motion("host_moved"))
	assert(await _wait(func(): return _remote().dresser.views.has("robe"), "host outfit update did not reach guest"))
	assert(not _remote().dresser.views.has("head"))
	await _move_and_report("guest_moved", Vector2(-1.8, 0.0))
	game.journal.wardrobe_apply_requested.emit({"back": "herbal_gourd"})
	var unauthorized := _unsupported_landing()
	assert(unauthorized.is_finite())
	game._ground_teleport(unauthorized, 0.0)
	_mark("guest_unsupported_warp", _local_point())
	assert(await _wait_mark("host_rejected_warp"))
	var accepted := _read_point("host_rejected_warp")
	var nearest := Data.nearest_city(Vector2(accepted.x, accepted.z))
	assert(nearest != CROSS_CITY and nearest != Data.nearest_city(unauthorized))
	var unconfirmed := game.player.position
	var recall_scope := game.party.teleport_revision()
	_press(KEY_T)
	assert(game.party.city_travel_pending and game.journal.active_page.is_empty() and game.player.position == unconfirmed)
	assert(not game.party.request_city_travel("", ""), "duplicate recall was sent while waiting")
	assert(await _wait(func(): return not game.party.city_travel_pending and game._city_origin() == nearest,
		"recall did not use the host's last accepted location"))
	assert(game.journal.active_page == "city_travel" and game.journal.city_travel_origin == nearest)
	assert(game.party.teleport_revision() == recall_scope + 1)
	_mark("guest_city_recall", _local_point())
	assert(await _wait_mark("host_saw_recall"))
	assert(game.party.request_city_travel("way_east", CROSS_CITY))
	assert(await _wait(func(): return not game.party.city_travel_pending, "invalid source gate received no refusal"))
	assert(game._city_origin() == nearest and game.journal.active_page == "city_travel")
	assert("对应的主城阵台" in game.journal.notice_label.text and game.party.teleport_revision() == recall_scope + 1)
	_click("CityDestination_" + CROSS_CITY)
	_click("CityTravelConfirm")
	var confirm := game.journal.page_content.find_child("CityTravelConfirm", true, false) as Button
	assert(game.party.city_travel_pending and game._city_origin() == nearest and game.journal.active_page == "city_travel")
	assert(confirm.disabled and "等待房主" in confirm.text, "the chooser did not show the pending trip")
	assert(await _wait(func(): return not game.party.city_travel_pending and game._city_origin() == CROSS_CITY,
		"the guest did not receive the confirmed crossing"))
	assert(game.journal.active_page.is_empty() and game._city_origin() == CROSS_CITY)
	assert(game.party.teleport_revision() == recall_scope + 2)
	_mark("guest_city_arrival", _local_point())
	assert(await _wait_mark("host_saw_arrival"))
	game.journal.travel_requested.emit("trial")
	assert(game.in_trial and game.active_realm == "trial")
	_mark("guest_inside_realm")
	assert(await _wait(func(): return not _remote().visible, "host avatar entered the guest's private realm"))
	assert(await _wait_mark("host_saw_hidden"))
	_press(KEY_T)
	assert(game.in_trial and not game.party.city_travel_pending and "先离开秘境" in game.journal.notice_label.text)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game._city_origin() == CROSS_CITY)
	_mark("guest_outside_realm")
	assert(await _wait_mark("host_saw_return"))
	_open_party()
	var departed_host: WeakRef = weakref(_remote())
	_click("PartyLeaveButton")
	assert(_returned_to(origin, facing))
	assert(await _wait(func(): return departed_host.get_ref() == null, "former host avatar node was not removed"))
	_mark("guest_left")
	assert(await _wait_mark("host_saw_leave"))
	_join_host()
	assert(await _wait(_room_full, "second guest connection failed"))
	_mark("guest_rejoined")
	assert(await _wait_mark("host_closed"))
	assert(await _wait(func(): return _returned_to(origin, facing), "closed host did not restore guest position"))
	_mark("guest_returned_after_close")
	assert(await _wait_mark("host_reopened"))
	_join_host()
	assert(await _wait(_room_full, "third guest connection failed"))
	_mark("guest_joined_for_lost_host")
	assert(await _wait_mark("host_can_stop"))
	assert(await _wait(func(): return _returned_to(origin, facing), "lost host did not restore guest position", 18.0))
	assert("返回" in game.party.message or "房主" in game.party.message)
	return _assert_isolated_files()

func _assert_peer(nickname: String, face_width: float, slot: String) -> bool:
	var peer := _remote()
	assert(peer != null and peer.avatar.skeleton != game.character.skeleton)
	assert(peer.name_tag.text == nickname and float(peer.avatar.settings.face_width) == face_width)
	assert(peer.dresser.views.has(slot) and peer.dresser.views[slot].get_parent() == peer.avatar.skeleton)
	var rows: Array = game.party.status().members
	assert(rows.size() == 2 and rows[0].host == true and rows[1].host == false)
	assert(rows[0].name == HOST_NAME and rows[1].name == GUEST_NAME)
	return true

func _move_and_report(mark: String, shift: Vector2) -> void:
	assert(await _wait_mark(mark + "_watching"))
	var start := game._location()
	for step: int in range(1, 33):
		var position := start + shift * float(step) / 32.0
		game.player.position.x = position.x
		game.player.position.z = position.y
		await physics_frame
	assert(game._location().distance_to(start) > 1.2)
	_mark(mark, _local_point())
	assert(await _wait_mark(mark + "_observed"))

func _observe_peer_motion(mark: String) -> bool:
	var peer := _remote()
	var start := peer.global_position
	var smoothed := false
	var peak_lag := 0.0
	_mark(mark + "_watching")
	var deadline := Time.get_ticks_msec() + 9500
	while not (_exists(mark) and smoothed) and Time.get_ticks_msec() < deadline:
		var distance := peer.global_position.distance_to(peer._target_position)
		peak_lag = maxf(peak_lag, distance)
		if distance > 0.008 and peer.global_position.distance_to(start) > 0.1:
			smoothed = true
		await process_frame
	assert(_exists(mark) and smoothed, "%s peer did not move through intermediate rendered poses (peak lag %.3f)" % [role, peak_lag])
	var point := _read_point(mark)
	assert(await _wait(func(): return peer.global_position.distance_to(point) < 0.18, "remote position never settled"))
	_mark(mark + "_observed")
	return true

func _unsupported_landing() -> Vector2:
	for candidate: Vector2 in [Vector2(-82, -82), Vector2(-79, 81), Vector2(82, -80), Vector2(81, 78)]:
		var height := game.landscape.road_height_at(candidate.x, candidate.y)
		if not game._party_transfer_allowed(Vector3(candidate.x, height + 0.28, candidate.y)):
			return candidate
	return Vector2.INF

func _assert_isolated_files() -> bool:
	var local_save := Profile.read_record(save_path)
	var prefs := Profile.read_record(prefs_path)
	assert(local_save.format == Progress.FORMAT and prefs.format == "morph-cultivation-party")
	assert(local_save.spirit_stones == (47 if role == "host" else 92) and local_save.xp == (23 if role == "host" else 61))
	assert(local_save.realm_clears.is_empty() and local_save.chapter_book.records.is_empty())
	assert(local_save.wish_outfits == ({"robe": "cloud_robe"} if role == "host" else {"back": "herbal_gourd"}))
	assert(not local_save.has("address") and not local_save.has("members"))
	assert(not prefs.has("wish_outfits") and not prefs.has("spirit_stones"))
	assert(int(prefs.port) == port if role == "host" else prefs.address == endpoint)
	assert(root.get_multiplayer().multiplayer_peer is OfflineMultiplayerPeer)
	return true

func _open_session() -> void:
	game = Session.new()
	game.name = "PartyTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": HOST_NAME if role == "host" else GUEST_NAME,
		"face_width": 34.0 if role == "host" else 72.0, "hair_color": "#402860" if role == "host" else "#3e6262"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.progress.spirit_stones = 47 if role == "host" else 92
	game.progress.xp = 23 if role == "host" else 61
	game.journal.wardrobe_apply_requested.emit({"head": "jade_pin"} if role == "host" else {"hair": "silver_flow"})

func _open_party() -> void:
	_press(KEY_P)
	assert(game.journal.active_page == "party")

func _join_host() -> void:
	_line("PartyAddress", endpoint)
	_click("PartyJoinButton")
	assert(game.party.mode == "connecting")

func _room_full() -> bool:
	var peer := _remote()
	return game.party.status().members.size() == 2 and is_instance_valid(peer) and peer.visible

func _empty_host() -> bool:
	return game.party.mode == "host" and game.party.status().members.size() == 1 and game.party.remotes.is_empty()

func _returned_to(origin: Vector3, facing: float) -> bool:
	return game.party.mode == "offline" and game.party.remotes.is_empty() and game.party.status().members.is_empty() \
		and not game.journal.party_count_label.visible and game.player.position.distance_to(origin) < 0.1 and is_equal_approx(game.yaw, facing)

func _remote() -> AvatarView:
	return game.party.remotes.values()[0] if game.party.remotes.size() == 1 else null

func _wait(check: Callable, message: String, seconds := 9.5) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), message)
	return true

func _wait_mark(name: String) -> bool:
	return await _wait(_exists.bind(name), "%s timed out waiting for %s" % [role, name])

func _exists(name: String) -> bool:
	return FileAccess.file_exists(rendezvous.path_join(name + ".json"))

func _local_point() -> Dictionary:
	return {"x": game.player.position.x, "y": game.player.position.y, "z": game.player.position.z}

func _read_point(marker: String) -> Vector3:
	var point := Profile.read_record(rendezvous.path_join(marker + ".json"))
	return Vector3(float(point.x), float(point.y), float(point.z))

func _mark(name: String, data := {}) -> void:
	assert(Profile.write_record(data, rendezvous.path_join(name + ".json")) == OK)

func _remove_fixture() -> void:
	for path: String in [save_path, prefs_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _close_page() -> void:
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _line(name: String, value: String) -> void:
	var field := game.journal.page_content.find_child(name, true, false) as LineEdit
	assert(field != null and field.is_visible_in_tree())
	field.text = value
	field.text_changed.emit(value)

func _click(name: String) -> void:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and button.is_visible_in_tree() and not button.disabled, "Cannot click " + name)
	button.pressed.emit()

func _has_label(text: String) -> bool:
	for child: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if child.is_visible_in_tree() and text in child.text:
			return true
	return false

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
