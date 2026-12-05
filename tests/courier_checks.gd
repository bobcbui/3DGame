extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Port := preload("res://games/courier/courier_session.gd")
const Delivery := preload("res://games/courier/gameplay/main.gd")

var save := "user://courier_test_%d.json" % OS.get_process_id()
var legacy := save.get_basename() + ".old.cfg"
var imported := save.get_basename() + ".imported.cfg"
var progress_path := save.get_basename() + ".courier.cfg"

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func():
		push_error("Courier checks timed out")
		_clean()
		quit(1))
	call_deferred("_check")

func _check() -> void:
	var look := Profile.seeded_character("courier_test", {"name": "桂花街配送员", "jaw": 32.0, "hair_color": "#ad91b2"})
	assert(Profile.write(look, save) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = save
	root.add_child(hub)
	var button := hub.screen.find_child("PlayCourier", true, false) as Button
	assert(is_instance_valid(button) and button.find_children("*", "Label", true, false).any(
		func(child: Node) -> bool: return child is Label and child.text == "超级小妹"))
	button.pressed.emit()
	var meter := hub.find_child("LoadingProgress", true, false) as ProgressBar
	assert(is_instance_valid(meter) and hub.screen.name == "Lobby")
	var updates: Array[float] = []
	meter.value_changed.connect(func(value: float): updates.append(value))
	await hub.game_entered
	var port := hub.screen as Port
	var delivery := port.courier
	assert(updates.size() >= 6 and updates.back() == 100.0 and not port.is_loading())
	assert(delivery.phase == Delivery.Phase.INTRO and delivery.player_name == look.name)
	assert(delivery.ui.player_identity.text == look.name and delivery.rider.avatar.settings == look)
	assert(delivery.district.stops.size() > 8 and delivery.district.street_grid.STREETS.size() == 3,
		"stops %d, streets %d" % [delivery.district.stops.size(), delivery.district.street_grid.STREETS.size()])
	if OS.has_feature("windows") and OS.has_feature("x86_64") and OS.has_feature("single"):
		assert(ClassDB.class_exists(&"StreetKernels") and delivery.sound.use_native)
	print("MORPH_COURIER_ENTRY_OK")

	delivery.ui.bikes[2].pressed.emit()
	assert(delivery.rider.bike_index == 2)
	delivery.ui.start_button.pressed.emit()
	assert(delivery.phase == Delivery.Phase.PLAY and not delivery.cursor_released and delivery.life_started)
	assert(delivery.map.visible and not delivery.map.route.is_empty() and delivery.neighbor.avatar is MorphAvatar)
	var location := delivery.rider.position
	_physical(KEY_W, true)
	await _frames(50)
	_physical(KEY_W, false)
	assert(delivery.rider.position.distance_to(location) > 1.6 and delivery.seconds_left < 120.0)
	_key(KEY_ALT, true)
	var time := delivery.seconds_left
	await _frames(14)
	assert(delivery.cursor_released and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and delivery.seconds_left == time)
	_key(KEY_ALT, false)
	assert(not delivery.cursor_released)
	_key(KEY_ESCAPE)
	assert(delivery.phase == Delivery.Phase.PAUSE)
	_key(KEY_ESCAPE)
	assert(delivery.phase == Delivery.Phase.PLAY)

	delivery.rider.position = delivery._target().pos
	delivery.rider.rotation.y = 0.0
	delivery.rider.reset_physics_interpolation()
	delivery.camera.reset(delivery.rider)
	delivery._update_hud()
	assert(delivery.camera._length < 2.1 and delivery.camera._length > 1.0, "面馆雨棚前应留出镜头空间")
	assert(delivery.ui.interact.visible and delivery.ui.action_text.text == "领取餐品")
	assert(not delivery.arrow.visible and not delivery.district._floating.visible and delivery.district._ring.is_visible_in_tree())
	delivery.camera.turn(PI)
	delivery.camera.follow(delivery.rider, 1.0)
	assert(delivery.camera._length > 4.8, "镜头转向街道后应恢复跟随距离")
	for order in 3:
		var shop_profile := delivery.neighbor.avatar.settings.duplicate()
		delivery.rider.position = delivery.district.stops[delivery.origin].pos
		_key(KEY_E)
		delivery._update_hud()
		assert(delivery.ui.hud_phase.text == "送达顾客" and delivery.district._floating.visible and delivery.arrow.visible)
		assert(delivery.carrying and not delivery.neighbor.avatar.settings == shop_profile)
		assert(delivery.neighbor.avatar.settings.name.ends_with("住户"))
		delivery.rider.position = delivery.district.stops[delivery.destination].pos
		_key(KEY_F)
		assert(not delivery.carrying and delivery.delivered == order + 1)
	_key(KEY_ENTER)
	assert(delivery.phase == Delivery.Phase.RESULT and delivery.result_data.success and delivery.result_data.score == 60)
	assert(delivery.total == delivery.result_data.amount and delivery.total > 0)
	assert(Profile.Collection.owned(save, {}).has_all(["ink_shoes", "sand_pack"]))
	delivery.ui.life_pressed.emit()
	assert(delivery.phase == Delivery.Phase.RECORDS and delivery.records_page == "life")
	delivery.records.page_changed.emit("inbox")
	assert(delivery.records_page == "inbox")
	delivery.records.close_pressed.emit()
	assert(delivery.phase == Delivery.Phase.RESULT)
	_key(KEY_ESCAPE)
	assert(hub.screen.name == "Lobby" and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	print("MORPH_COURIER_DELIVERY_OK")

	button = hub.screen.find_child("PlayCourier", true, false) as Button
	button.pressed.emit()
	await hub.game_entered
	port = hub.screen as Port
	delivery = port.courier
	assert(delivery.day == 2 and delivery.total > 0 and delivery.bike_index == 2 and delivery.player_name == look.name)
	delivery.ui.start_button.pressed.emit()
	delivery.seconds_left = 0.01
	await _frames(4)
	assert(delivery.phase == Delivery.Phase.RESULT and not delivery.result_data.success)
	delivery.ui.retry_pressed.emit()
	assert(delivery.phase == Delivery.Phase.PLAY and delivery.day == 2)
	_key(KEY_ESCAPE)
	var exit := delivery.ui.modal.find_child("CourierExit", true, false) as Button
	exit.pressed.emit()
	assert(hub.screen.name == "Lobby")
	await process_frame
	await _verify_legacy(look)
	_clean()
	print("MORPH_COURIER_CHECKS_OK")
	quit()

func _verify_legacy(appearance: Dictionary) -> void:
	var book := Delivery.LifeBook.new()
	book.initialize(1, 3, 320)
	var config := ConfigFile.new()
	config.set_value("rider", "name", "原项目昵称")
	config.set_value("rider", "bike", 1)
	config.set_value("rider", "story", 1)
	config.set_value("rider", "jacket", 2)
	config.set_value("rider", "day", 3)
	config.set_value("rider", "total", 320)
	config.set_value("life", "book", book.serialize())
	assert(config.save(legacy) == OK)
	var contents := FileAccess.get_file_as_string(legacy)
	var delivery := Delivery.new()
	delivery.appearance = appearance
	delivery.save_path = imported
	delivery.legacy_path = legacy
	root.add_child(delivery)
	assert(delivery.initialized and delivery.day == 3 and delivery.total == 320 and delivery.bike_index == 1)
	assert(delivery.player_name == appearance.name and delivery.life.serialize() == book.serialize())
	assert(FileAccess.file_exists(imported) and FileAccess.get_file_as_string(legacy) == contents)
	delivery.queue_free()
	await process_frame
	print("MORPH_COURIER_LEGACY_OK")

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _key(code: Key, down := true) -> void:
	var event := _event(code, down)
	root.push_input(event, true)

func _physical(code: Key, down: bool) -> void:
	Input.parse_input_event(_event(code, down))
	Input.flush_buffered_events()

func _event(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(save)
	for path in [save, progress_path, legacy, imported]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
