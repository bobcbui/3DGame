extends SceneTree

const City := preload("res://games/harbor/harbor_session.gd")
const Map := City.World.Map
var game: City
var keys := {}

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func(): quit(1))
	check.call_deferred()

func check() -> void:
	game = preload("res://games/harbor/game.tscn").instantiate()
	game.profile_path = ""
	root.add_child(game)
	for i in 6: await physics_frame
	assert(game.player.is_on_floor())
	game._show_map(true)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game._chart._project(Map.LANDMARKS.island_light.point, game._chart.map_rect())
	game._chart._gui_input(click)
	assert(game.navigation.target == "island_light" and not game._chart.route.is_empty())
	game._show_map(false)
	var highway: PackedVector2Array = game.navigation.path(Map.JUNCTIONS.main, false)
	assert(Map.BRIDGE_START in highway and Map.BRIDGE_END in highway)
	var detour := game.navigation.path(Map.JUNCTIONS.reed_e, false)
	assert(detour[0].is_equal_approx(Map.JUNCTIONS.reed_e) and detour[-1].is_equal_approx(highway[-1]))
	assert(detour != highway and Map.BRIDGE_START in detour)
	var channel: PackedVector2Array = game.navigation.path(Map.DOCKS.harbor.berth, true)
	assert(channel[-1].is_equal_approx(Map.DOCKS.island.berth))
	assert(Map.BRIDGE_END not in channel)
	var world := game.harbor
	var pos := Vector2(Map.BRIDGE_X, 59)
	assert(Map.depth(pos) > 3.5 and Map.road_height(pos) > 4.0)
	var car := game.cars[0]
	car.position = Vector3(0,.16,-94)
	car.rotation.y = PI
	game.player.position = car.position + Vector3(2.1, .035, .12)
	game._interact()
	assert(game.driving == car)
	var run_gates: Array = City.Progress.CHALLENGES.bay_run.gates
	car.position = Vector3(run_gates[0].x, .08, run_gates[0].y)
	game.activities.request(game)
	assert(game.activities.local_run.get("gate") == 1)
	car.position = Vector3(run_gates[-1].x, .8, run_gates[-1].y)
	for i in 3: await physics_frame
	assert(game.activities.running[1].gate == 1 and game.progress.best.is_empty())
	game.activities.request(game)
	assert(game.activities.local_run.is_empty() and game.activities.running.is_empty())
	car.position = Vector3(0,.16,-94)
	var waypoints := ["c_north","c_mid","w_mid","bay_mid","bay_w","bay_s","w_coast","c_coast",
		"e_coast","bridge","island_entry","island_village","island_park","island_hill","island_w",
		"island_quay","island_entry","bridge","reed_w","reed_s","reed_bend","reed_e","reed_n","reed_gate","bridge_road","e_mid"]
	var passed := {}
	for id: String in waypoints:
		await arrive(car, Map.JUNCTIONS[id], 1.75, 10.5)
		passed[Map.region(Map.xz(car.position))] = true
		if id == "island_village":
			assert(car.position.z > 104 and car.position.y > .40 and not game.swimming)
	var expected := ["city", "harbor", "bay", "island", "wetland", "airfield"]
	assert(passed.size() == expected.size(), str(passed))
	for id: String in expected:
		assert(passed.has(Map.REGIONS[id].title), str(passed))
	assert(world == game.harbor)
	print("HARBOR_ROAD_ROUTE_OK ", passed.keys())
	await brake(car)
	game._interact()
	assert(game.driving == null)
	var start: Dictionary = Map.DOCKS.harbor
	var end: Dictionary = Map.DOCKS.island
	game.player.position = start.landing
	game.player.velocity = Vector3.ZERO
	game._interact()
	assert(game.boating == game.boats[0])
	var boat := game.boating
	await physics_frame
	assert(game._radar.sea_route)
	assert(game._radar.route[-1].is_equal_approx(Map.DOCKS.island.berth))
	await arrive(boat, Vector2(34, 61), 1.7, 8.7)
	await arrive(boat, Vector2(42, 82), 1.7, 8.2)
	await arrive(boat, Vector2(44, 101), 1.5, 4.1)
	await brake(boat)
	assert(game._dock_for(boat).is_equal_approx(end.landing), str(boat.position))
	game._interact()
	assert(game.boating == null and game.player.position.is_equal_approx(end.landing))
	for i in 5: await physics_frame
	assert(game.player.is_on_floor() and not game.swimming and world == game.harbor)
	game._interact()
	var returning := game.boating
	assert(is_instance_valid(returning))
	assert(game.navigation.choose(Map.LANDMARKS.harbor_square.point) == "harbor_square")
	set_key(KEY_S, true)
	for frame in 240:
		if returning.position.z < 94.0:
			break
		await physics_frame
	await brake(returning)
	await arrive(returning, Vector2(41,82), 2.0, 6.8)
	await arrive(returning, Vector2(56,57), 2.0, 8.0)
	await arrive(returning, Vector2(Map.BRIDGE_X,57), 1.5, 6.0)
	assert(returning.position.y < Map.deck(57) - 4.0)
	var rerouted := game.navigation.path(Map.xz(returning.position), true)
	assert(rerouted.size() > 2 and rerouted[0].distance_to(Map.xz(returning.position)) < 2.0)
	assert(rerouted[-1].is_equal_approx(Map.DOCKS.harbor.berth))
	await arrive(returning, Vector2(81,58), 1.8, 8.1)
	await arrive(returning, Vector2(82,64), 2.0, 4.1)
	await arrive(returning, Vector2(71,62), 2.0, 6.4)
	await arrive(returning, Vector2(56,59), 1.8, 7.0)
	await arrive(returning, Vector2(34,60), 1.8, 8.2)
	await arrive(returning, Vector2(29,51), 1.4, 4.6)
	await arrive(returning, start.berth, 1.0, 3.3)
	await brake(returning)
	game._interact()
	assert(game.boating == null and game.player.position.is_equal_approx(start.landing))
	print("HARBOR_WATER_ROUTE_OK island and harbor landings, bridge underpass and navigation")
	quit()

func arrive(vehicle: CharacterBody3D, target: Vector2, radius: float, pace: float) -> void:
	for frame in 1450:
		var path := target - Map.xz(vehicle.position)
		if path.length() <= radius:
			break
		var wanted := atan2(-path.x, -path.y)
		var angle := angle_difference(vehicle.rotation.y, wanted)
		set_key(KEY_A, angle > .055)
		set_key(KEY_D, angle < -.055)
		var slowing := absf(angle) > .65 and float(vehicle.speed) > 2.5
		var limit := minf(pace, maxf(2.5, path.length() * 1.3))
		set_key(KEY_W, not slowing and vehicle.speed < limit)
		set_key(KEY_SPACE, slowing)
		await physics_frame
	if Map.xz(vehicle.position).distance_to(target) > radius:
		push_error("could not reach %s from %s, heading %f and speed %f" % [target, vehicle.position, vehicle.rotation.y, vehicle.speed])
		quit(1)
		await process_frame

func brake(vehicle: CharacterBody3D) -> void:
	for key: Key in [KEY_W, KEY_S, KEY_A, KEY_D]:
		set_key(key, false)
	set_key(KEY_SPACE, true)
	for frame in 140:
		if absf(vehicle.speed) < .12:
			break
		await physics_frame
	set_key(KEY_SPACE, false)

func set_key(code: Key, pressed: bool) -> void:
	if bool(keys.get(code, false)) == pressed:
		return
	keys[code] = pressed
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
