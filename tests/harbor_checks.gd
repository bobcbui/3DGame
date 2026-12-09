extends SceneTree
const Inventory := preload("res://scripts/lobby_inventory.gd")

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const City := preload("res://games/harbor/harbor_session.gd")

var _profile_path := "user://harbor_test_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(55.0).timeout.connect(func():
		push_error("Harbor flow timed out")
		_clean()
		quit(1))
	call_deferred("_run")

func _run() -> void:
	var saved := Profile.seeded_character("harbor_walkthrough", {"name": "海滨旅人", "face_width": 68.0})
	assert(Profile.write(saved, _profile_path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = _profile_path
	root.add_child(hub)
	await process_frame
	var start := hub.screen.find_child("PlayHarbor", true, false) as Button
	assert(is_instance_valid(start) and start.find_children("*", "Label", true, false).any(
		func(child: Node) -> bool: return child is Label and child.text == "潮汐港"))
	start.pressed.emit()
	var meter := hub.find_child("LoadingProgress", true, false) as ProgressBar
	assert(hub.screen.name == "Lobby" and is_instance_valid(meter))
	var values: Array[float] = []
	meter.value_changed.connect(func(value: float): values.append(value))
	await hub.game_entered
	var city := hub.screen as City
	assert(is_instance_valid(city) and city.player.is_on_floor() and city.character.settings == Profile.validate(saved))
	assert(values.size() >= 5 and values.back() == 100 and not city.is_loading())
	assert(city.cars.size() == 2 and city.rivals.size() == 2 and city._radar.visible)
	assert(not city._radar.buildings.is_empty() and city._radar.buildings == city.harbor.buildings)
	print("MORPH_HARBOR_ENTRY_OK")

	await _drive(city)
	assert(City.SpaceInventory.new(_profile_path).count(City.SpaceInventory.TOURING) == 1)
	await _swim(city)
	await _fight(city)
	_tap(KEY_ESCAPE)
	assert(city._menu.visible and not city._captured)
	_tap(KEY_ESCAPE)
	assert(not city._menu.visible and city._captured)
	_tap(KEY_ESCAPE)
	var exit := city._menu.find_child("HarborExitButton", true, false) as Button
	exit.pressed.emit()
	await process_frame
	assert(hub.screen.name == "Lobby" and hub.lobby_avatar.settings == Profile.validate(saved))
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = 1
	var bag := hub.screen.find_child("Inventory", true, false) as Inventory
	bag.find_child("BagItem_cargo", true, false).pressed.emit()
	bag.action.pressed.emit()
	assert(tabs.current_tab == 2 and hub.lobby_avatar.settings.wardrobe.pants == "cargo")
	tabs.current_tab = 0
	assert(Profile.read(_profile_path).wardrobe.pants == "cargo")
	_clean()
	print("MORPH_HARBOR_CHECKS_OK")
	quit()

func _drive(city: City) -> void:
	city.player.position = Vector3(-5.4, 0.08, 4.8)
	_tap(KEY_F)
	await _frames(4)
	var car = city.driving
	assert(is_instance_valid(car) and not city.character.visible and city.player.collision_layer == 0)
	assert(car.front_wheels.size() == 2 and car.rollers.size() == 4 and car.brake_lamps.size() == 2)
	var origin: Vector3 = car.position
	_key(KEY_W, true)
	await _frames(68)
	assert(car.speed > 5.5 and car.position.z < origin.z - 3.0)
	_tap(KEY_F)
	await _frames(2)
	assert(city.driving == car)
	var heading: float = car.rotation.y
	_key(KEY_D, true)
	await _frames(28)
	_key(KEY_D, false)
	_key(KEY_W, false)
	assert(car.rotation.y < heading - 0.34)
	_key(KEY_SPACE, true)
	await _frames(42)
	for lamp: MeshInstance3D in car.brake_lamps:
		assert(lamp.material_override == car._stop_lamp)
	_key(KEY_SPACE, false)
	await _frames(2)
	for lamp: MeshInstance3D in car.brake_lamps:
		assert(lamp.material_override == car._tail_lamp)
	assert(absf(car.speed) < 0.2)
	var stopped: Vector3 = car.position
	_key(KEY_S, true)
	await _frames(26)
	assert(car.speed < -2.0 and (car.position - stopped).dot(car.basis.z) > 0.35)
	_key(KEY_S, false)
	car.position = Vector3(1.0, 0.03, 16.5)
	car.rotation.y = PI
	car.speed = 0.0
	_key(KEY_W, true)
	await _frames(120)
	_key(KEY_W, false)
	assert(car.position.z > 20.3 and car.position.z < 22.0 and absf(car.speed) < 0.7,
		"shore barrier: car=%s speed=%f floor=%s" % [car.position, car.speed, car.is_on_floor()])
	_tap(KEY_F)
	await _frames(9)
	assert(city.driving == null and city.player.collision_layer == 1 and city.character.visible and city.player.is_on_floor())
	print("MORPH_HARBOR_DRIVE_OK")

func _swim(city: City) -> void:
	city.player.position = Vector3(8.0, 0.08, 18.1)
	city.yaw = PI
	_key(KEY_W, true)
	var passed_shallows := false
	for frame in 370:
		await physics_frame
		if city.player.position.z > 27.0 and not city.swimming and city.player.is_on_floor():
			passed_shallows = true
		if city.swimming and city.player.position.z > 33.25:
			break
	_key(KEY_W, false)
	assert(passed_shallows and city.swimming and city.player.position.z > 33.25 and city._splash.visible,
		"swim: player=%s swim=%s shallow=%s drive=%s" % [city.player.position, city.swimming, passed_shallows, city.driving != null])
	assert(city.camera.position.y > City.World.WATER_LEVEL)
	assert(Profile.Collection.owned(_profile_path, {}).has_all(["cargo", "oval_teal"]))
	city.yaw = 0.0
	_click()
	await _frames(4)
	assert(city._punch_cooldown == 0.0)
	_key(KEY_W, true)
	for frame in 380:
		await physics_frame
		if city.player.position.z < 25.0 and city.player.is_on_floor():
			break
	_key(KEY_W, false)
	assert(not city.swimming and city.player.position.z < 25.0 and city.player.is_on_floor())
	print("MORPH_HARBOR_SWIM_OK")

func _fight(city: City) -> void:
	var rival = city.rivals[0]
	var other = city.rivals[1]
	city.player.position = rival.position + Vector3(1.43, 0.06, 0.0)
	city.player.velocity = Vector3.ZERO
	city.yaw = PI * 0.5
	await _frames(4)
	_click()
	await _frames(15)
	assert(rival.health == 40 and city._impact.visible and other.health == 60)
	for frame in 155:
		await physics_frame
		if city.health < 100.0:
			break
	assert(city.health < 100.0 and rival.hostile)
	for hit in 2:
		await _frames(33)
		city.player.position = rival.position + Vector3(1.35, 0.04, 0.0)
		city.yaw = PI * 0.5
		_click()
		await _frames(16)
	assert(rival.health == 0 and city._notice.text.contains("切磋获胜"))
	city.player.position = city._spawn_position()
	await physics_frame
	print("MORPH_HARBOR_FIGHT_OK")

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(_profile_path)
	for suffix: String in [".harbor.json", ".space.json"]:
		var sidecar := _profile_path.get_basename() + suffix
		if FileAccess.file_exists(sidecar):
			DirAccess.remove_absolute(sidecar)
	if FileAccess.file_exists(_profile_path):
		DirAccess.remove_absolute(_profile_path)
