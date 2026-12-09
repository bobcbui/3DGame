extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const REALM := "sand"
const START := Vector2(18, 15)
const WALK_TO := Vector2(18, 11)
const FAR_WAYPOINT := Vector2(-56, -55)
const FOCUS := Vector3(0, 0.24, 1.8)

func _initialize() -> void:
	create_timer(45.0, true, false, true).timeout.connect(func():
		push_error("Cultivation live HUD checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	var solo := _mount("独行试客")
	assert(_check_help(solo))
	assert(await _check_minimap(solo))
	assert(await _check_solo_boss(solo))
	solo.queue_free()
	await solo.tree_exited
	assert(await _check_room_hud())
	print("MORPH_CULTIVATION_LIVE_HUD_OK")
	quit()

func _check_help(game: Session) -> bool:
	_check_shortcut_hint_skin(game)
	_press(game, KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	var titles := {"小地图": "行旅小地图", "首领血条": "首领气血与蓄势"}
	for query: String in titles:
		search.text = query
		search.text_changed.emit(query)
		assert(game.journal.page_content.find_children("*", "Label", true, false).any(
			func(label: Label): return str(titles[query]) in label.text), "Help did not find " + query)
	_press(game, KEY_ESCAPE)
	return game.journal.active_page.is_empty()

func _check_shortcut_hint_skin(game: Session) -> void:
	var states := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]
	var probe: Button = game.journal._shortcut("快捷键检查", "M", "map", Callable())
	assert(probe.flat, "Cultivation shortcut button is not flat")
	for state: String in states:
		assert(probe.get_theme_stylebox(state) is StyleBoxEmpty, "Cultivation shortcut has a visible surface: " + state)
	assert(probe.find_children("*", "Label", true, false).any(func(node: Label): return node.text == "M"))
	probe.free()
	assert(game.journal._keycap("M") is Label, "Cultivation key hint is not plain text")
	for controls: Array[Button] in [game.journal.weapon_keys, game.journal.medicine_keys]:
		for index in controls.size():
			assert(controls[index].flat, "Combat loadout hotkey is not flat: " + controls[index].name)
			for state: String in states:
				assert(controls[index].get_theme_stylebox(state) is StyleBoxEmpty,
					"Combat loadout hotkey has a visible surface: " + controls[index].name + " / " + state)

func _check_minimap(game: Session) -> bool:
	assert(not game.in_trial and game.progress.realm_clears.is_empty())
	var map = game.journal.minimap
	assert(map is Button and map.name == "LiveMinimap" and map.is_visible_in_tree())
	assert(not game.journal.boss_hud.visible)
	game.pitch = 0.54
	game.distance = 10.0
	game._ground_teleport(START, 0.0)
	assert(await _wait(func(): return game.player.is_on_floor() and map.player_point.distance_to(START) < 0.1,
		"Minimap center did not update to the actual ground position"))
	assert(_check_side_menu_layout(game))
	assert(root.get_visible_rect().encloses(map.get_global_rect()))
	var map_center: Vector2 = map.get_global_rect().get_center()
	var before := game._location()
	_hold_key(KEY_ALT, true)
	_mouse_click(map_center)
	_hold_key(KEY_ALT, false)
	assert(game.journal.active_page == "map" and game._location().is_equal_approx(before))
	_press(game, KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

	game.journal.point_marker_requested.emit(WALK_TO)
	assert(await _wait(func(): return map.waypoint.is_equal_approx(WALK_TO), "The nearby waypoint did not reach the minimap"))
	assert(map.waypoint_in_bounds())
	assert(absf(map.waypoint_distance() - before.distance_to(WALK_TO)) < 0.08)
	var first_pixel: Vector2 = map.waypoint_pixel()
	assert(first_pixel.is_finite() and first_pixel.is_equal_approx(map.project(WALK_TO)))
	_hold_key(KEY_W, true)
	assert(await _wait(func(): return game._location().distance_to(before) > 1.5, "Player did not walk toward the marked place"))
	assert(map.player_point.distance_to(game._location()) < 0.12)
	assert(map.waypoint_pixel().distance_to(first_pixel) > 1.0 and map.waypoint_distance() < before.distance_to(WALK_TO))
	assert(await _wait(func(): return not game.progress.marker_position().is_finite(), "Walking into the marker did not clear it"))
	_hold_key(KEY_W, false)
	assert(not map.waypoint.is_equal_approx(WALK_TO), "The minimap kept a completed waypoint")

	game.journal.point_marker_requested.emit(FAR_WAYPOINT)
	assert(await _wait(func(): return map.waypoint.is_equal_approx(FAR_WAYPOINT), "The distant waypoint did not reach the minimap"))
	assert(not map.waypoint_in_bounds())
	var map_rect := Rect2(Vector2.ZERO, map.size)
	var edge: Vector2 = map.waypoint_pixel()
	assert(edge.is_finite() and map_rect.has_point(edge))
	var center: Vector2 = map.project(map.player_point)
	assert(center.direction_to(edge).dot(center.direction_to(map.project(FAR_WAYPOINT))) > 0.95)
	assert(edge.distance_to(center) < map.project(FAR_WAYPOINT).distance_to(center))
	game.journal.marker_clear_requested.emit()
	return true

func _check_side_menu_layout(game: Session) -> bool:
	var hud := game.journal
	var tips := hud.controls_hint.get_global_rect()
	var help := (hud.find_child("HelpButton", true, false) as Control).get_global_rect()
	var minimap := hud.minimap.get_global_rect()
	var tracker := hud.tracker_card.get_global_rect()
	var grid := (hud.find_child("IslandShortcutGrid", true, false) as Control).get_global_rect()
	var actions := (hud.find_child("IslandFieldActions", true, false) as Control).get_global_rect()
	assert(is_equal_approx(tips.size.x, help.size.x) and is_equal_approx(tips.size.y, grid.size.y))
	assert(is_equal_approx(minimap.size.x, help.size.x) and is_equal_approx(minimap.end.x, help.end.x))
	assert(is_equal_approx(tracker.size.x, minimap.size.x) and is_equal_approx(tracker.position.x, minimap.position.x))
	assert(is_equal_approx(tips.position.y, grid.position.y) and is_equal_approx(actions.end.y, help.end.y))
	assert(hud.find_child("StaminaMeter", true, false) == null and hud.qi_meter.is_visible_in_tree())
	return true

func _check_solo_boss(game: Session) -> bool:
	game.set_physics_process(false)
	var gate := _gate()
	game._ground_teleport(gate, 0.46)
	assert(_enter_sand(game))
	var guardian := game.realm_guardian
	assert(is_instance_valid(guardian) and game.journal.boss_hud.is_visible_in_tree())
	assert(not game.journal.minimap.visible)
	var maximum := guardian.health
	assert(_check_health(game, maximum, maximum, 1))
	assert(not _cast_row(game).visible)
	for foe: Enemy in game.enemies.duplicate():
		if foe != guardian:
			game._hit(foe, 9999)
	guardian.position = Data.TRIAL
	game._teleport(Data.TRIAL + FOCUS, 0.0)
	assert(game.progress.assign("gust", 0))

	guardian.tick(0.56, game.player.position)
	game._refresh_hud()
	var first_rite: String = Rites.spec(REALM, 1).name
	assert(guardian.rite_phase == 1 and _check_cast(game, first_rite))
	var initial_progress := _bar(game, "BossCastProgress").value
	guardian.tick(0.27, game.player.position)
	game._refresh_hud()
	assert(_bar(game, "BossCastProgress").value > initial_progress + 0.1)
	game._hit(guardian, ceili(maximum * 0.5))
	game._refresh_hud()
	var half := guardian.health
	assert(_check_health(game, half, maximum, 2) and _check_cast(game, first_rite))
	var trail := _bar(game, "BossHealthTrail")
	assert(trail.value > float(half))
	var trailing := trail.value
	await create_timer(0.44).timeout
	assert(trail.value < trailing and trail.value >= half)

	_press(game, KEY_Q)
	game._refresh_hud()
	assert(guardian.windup == 0.0 and guardian.rite_phase == 0 and not _cast_row(game).visible)
	guardian.tick(2.10, game.player.position)
	game._refresh_hud()
	assert(guardian.rite_phase == 2 and _check_cast(game, Rites.spec(REALM, 2).name))
	game._hit(guardian, 9999)
	assert(is_instance_valid(game.oath_chest) and not game.journal.boss_hud.visible and not game.journal.minimap.visible)
	game._teleport(game.oath_chest.position + Vector3.UP * 0.22, 0.0)
	_press(game, KEY_F)
	assert(not game.in_trial and game.journal.minimap.visible and not game.journal.boss_hud.visible)
	assert(game._location().is_equal_approx(gate))
	assert(_enter_sand(game))
	assert(game.journal.boss_hud.visible and not game.journal.minimap.visible)
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.22, 0.0)
	_press(game, KEY_F)
	assert(not game.in_trial and game.journal.minimap.visible and not game.journal.boss_hud.visible)
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and not game.journal.minimap.visible and not game.journal.boss_hud.visible)
	return true

func _check_room_hud() -> bool:
	var guest := _mount("客方司图")
	var host := _mount("房主司图", true)
	host._ground_teleport(_gate(), 0.0)
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return (guest.party.mode == "guest" and host.party.members.size() == 2
		and guest.journal.minimap.party_points.size() == 1 and host.journal.minimap.party_points.size() == 1),
		"Ground minimaps did not show the connected companion"))
	var guest_id := guest.party.multiplayer.get_unique_id()
	guest._ground_teleport(_gate() + Vector2(0.55, -0.10), 0.28)
	assert(_enter_sand(host) and _enter_sand(guest))
	assert(await _wait(func(): return (host.coop.run_id > 0 and guest.coop.run_id == host.coop.run_id
		and host.coop_teammates.has(guest_id) and guest.coop_teammates.has(1)), "Shared arena did not arrive on both players"))
	assert(not host.journal.minimap.visible and not guest.journal.minimap.visible)
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	var authority := arena._guardian
	var maximum := authority.health
	assert(_check_health(host, maximum, maximum, 1) and _check_health(guest, maximum, maximum, 1))
	for foe: Enemy in arena.combat_enemies():
		if foe != authority:
			arena.hit_enemy(foe, 9999, 1)
	arena.hit_enemy(authority, ceili(maximum * 0.5), 1)
	authority.position = Data.TRIAL_ENTRY + Vector3.FORWARD * 2.4
	authority.cancel_attack()
	authority.recovery = 0.0
	authority.rite_left = 0.025
	var rite: String = Rites.spec(REALM, 2).name
	assert(await _wait(func(): return (_cast_row(guest).visible and _cast_row(host).visible
		and _label(guest, "BossCastTitle").text == rite and _label(host, "BossCastTitle").text == rite
		and _bar(guest, "BossCastProgress").value > 0.1), "Guest did not display the authoritative phase-two cast"))
	assert(_check_health(host, authority.health, maximum, 2) and _check_health(guest, authority.health, maximum, 2))
	assert(_check_cast(host, rite) and _check_cast(guest, rite))
	authority.interrupt_attack()
	assert(await _wait(func(): return not _cast_row(guest).visible and not _cast_row(host).visible,
		"Interrupted cast survived on a connected player's HUD"))
	arena.hit_enemy(authority, 9999, 1)
	assert(await _wait(func(): return not guest.journal.boss_hud.visible and not host.journal.boss_hud.visible,
		"An empty shared arena kept a boss panel"))
	host.party.leave_game()
	assert(await _wait(func(): return not guest.in_trial and guest.party.mode == "offline", "Guest stayed inside the closed room"))
	assert(guest.journal.minimap.visible and guest.journal.minimap.party_points.is_empty())
	guest.queue_free()
	host.queue_free()
	await process_frame
	await process_frame
	return true

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _gate() -> Vector2:
	return Data.site(REALM).point + Vector2(0.0, 0.9)

func _enter_sand(game: Session) -> bool:
	_press(game, KEY_F)
	assert(game.journal.active_page == "realm_wishes" and game.journal.wish_realm == REALM)
	var button := game.journal.find_child("RealmMode_sand_normal", true, false) as Button
	assert(button != null and not button.disabled)
	button.pressed.emit()
	return true

func _check_health(game: Session, hp: int, capacity: int, phase: int) -> bool:
	var hud := game.journal.boss_hud
	assert(hud.name == "BossStatus" and hud.visible and hud.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(_label(game, "BossTitle").text == str(game.realm_guardian.boss_status().title))
	assert(_label(game, "BossPhase").text == ("第一阶段" if phase == 1 else "第二阶段"))
	assert(_label(game, "BossHealthText").text == "%d / %d" % [hp, capacity])
	var current := _bar(game, "BossHealthBar")
	assert(current.value == hp and current.max_value == capacity)
	return true

func _check_cast(game: Session, title: String) -> bool:
	assert(_cast_row(game).visible and _label(game, "BossCastTitle").text == title)
	assert(_bar(game, "BossCastProgress").value >= 0.0 and _bar(game, "BossCastProgress").value < 1.0)
	return true

func _cast_row(game: Session) -> Control:
	var row := game.journal.boss_hud.find_child("BossCastRow", true, false) as Control
	assert(row != null)
	return row

func _label(game: Session, identifier: String) -> Label:
	var node := game.journal.boss_hud.find_child(identifier, true, false) as Label
	assert(node != null, identifier)
	return node

func _bar(game: Session, identifier: String) -> ProgressBar:
	var node := game.journal.boss_hud.find_child(identifier, true, false) as ProgressBar
	assert(node != null, identifier)
	return node

func _mouse_click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)

func _press(game: Session, key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		if game.is_visible_in_tree():
			root.push_input(event, true)
		else:
			game._input(event)

func _port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(check: Callable, failure: String) -> bool:
	for frame in 240:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _hold_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
