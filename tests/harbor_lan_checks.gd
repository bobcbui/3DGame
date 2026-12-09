extends SceneTree

const City := preload("res://games/harbor/harbor_session.gd")
const Map := City.World.Map
var game: City
var role: String
var folder: String
var port: int
var profile: String
var keys := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() == 3)
	role = args[0]
	folder = args[1]
	port = int(args[2])
	profile = folder.path_join(role + ".json")
	create_timer(105.0).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	spawn()
	match role:
		"host": await host_flow()
		"driver": await driver_flow()
		"observer": await observer_flow()
	print("HARBOR_LAN_OK ", role)
	quit()

func spawn() -> void:
	game = preload("res://games/harbor/game.tscn").instantiate()
	game.profile_path = profile
	game.character_data = game.Profile.defaults()
	game.character_data.name = {"host":"晴湾", "driver":"蓝汐", "observer":"阿潮"}[role]
	if role == "driver":
		game.character_data.hair_color = "#735878"
	root.add_child(game)

func mark(key: String) -> void:
	var file := FileAccess.open(folder.path_join(key), FileAccess.WRITE)
	assert(file != null)
	file.store_string("ok")
	file.close()

func marked(key: String) -> bool:
	return FileAccess.file_exists(folder.path_join(key))

func until(check: Callable, title: String, timeout := 14.0) -> void:
	var remaining := timeout
	while not check.call() and remaining > 0.0:
		remaining -= .06
		await create_timer(.06).timeout
	if not check.call():
		push_error(title)
		quit(1)
		await process_frame

func stand_near(at: Vector3) -> void:
	game.player.position = at
	game.player.velocity = Vector3.ZERO
	var peer := game.room.local_peer()
	await until(func():
		var walk: Array = game.room.positions.get(peer, [])
		return not walk.is_empty() and at.distance_to(walk[0]) < .75, "host synchronized the walking player")

func host_flow() -> void:
	var car := game.cars[0]
	var start: Vector2 = City.Progress.CHALLENGES.bay_run.gates[0]
	car.position = Vector3(start.x, Map.road_height(start) + .09, start.y)
	car.rotation.y = -PI * .5
	assert(game.room.host(port).is_empty())
	var invite := FileAccess.open(folder.path_join("address"), FileAccess.WRITE)
	invite.store_string(game.room.address)
	invite.close()
	print("Harbor invite ", game.room.address)
	mark("open")
	await until(func(): return not game.activities.running.is_empty(), "authority began the first road attempt")
	mark("trial_started")
	await until(func(): return game.activities.running.is_empty() and game.room.members.size() == 1, "driver disconnect canceled their unfinished challenge")
	mark("trial_canceled")
	await until(func(): return game.room.driver_of(String(car.name)) > 1, "visitor driver entered car")
	game.player.position = car.position + Vector3(2.0,.10,.10)
	game._interact()
	await until(func(): return game._passenger == car, "host entered passenger seat")
	for i in 12: await physics_frame
	assert(not car._windows.is_empty() and car._cabin_occupied and game.character.visible)
	var driver_id := game.room.driver_of(String(car.name))
	assert(game._visitors.has(driver_id) and game._visitors[driver_id].visible)
	assert(car.to_local(game.character.global_position).x > .25 and car.to_local(game._visitors[driver_id].global_position).x < -.25)
	mark("car_passenger")
	await until(func(): return car.position.z > 48.0 and game.player.position.distance_to(car.position) < .8, "driven car carried the host up bridge", 38.0)
	mark("car_moving")
	await until(func(): return marked("road_record"), "driver finished the road challenge")
	assert(not game.progress.best.has("bay_run"))
	await until(func(): return game._passenger == null and game.room.members.size() == 1, "driver disconnected from car")
	assert(game.player.position.distance_to(Map.safe_position("island")) < 1.0)
	mark("car_safe")
	var boat := game.boats[0]
	await until(func(): return game.room.driver_of(String(boat.name)) > 1, "visitor driver entered boat")
	game.player.position = Map.DOCKS.harbor.landing
	game._interact()
	await until(func(): return game._passenger == boat, "host entered boat passenger seat")
	for i in 3: await physics_frame
	var avatar := game.character
	var rig: Skeleton3D = avatar.motion.rig
	var hips := boat.to_local(rig.to_global(rig.get_bone_global_pose(avatar.motion.pelvis).origin))
	assert(hips.distance_to(City.Boat.PASSENGER) < .05)
	mark("boat_passenger")
	await until(func(): return marked("observer_rejected"), "seat competition")
	assert(game.room.seats[String(boat.name)][1] == 1 and game.room.driver_of(String(boat.name)) != 1)
	mark("boat_ready")
	await until(func(): return boat.position.z > 79 and game.player.position.distance_to(boat.position) < .8, "host followed the boat", 24.0)
	mark("boat_moving")
	await until(func(): return marked("personal_record"), "guest completion")
	assert(not game.progress.best.has("tide_run"))
	await until(func(): return game._passenger == null, "driver disconnected from boat")
	assert(game.player.position.distance_to(Map.safe_position("island_dock")) < 1.6)
	mark("boat_safe")
	await until(func(): return marked("reopened"), "driver saved score and respawned")
	var second := game.cars[1]
	game.player.position = second.position + Vector3(2.1,.08,.10)
	game._interact()
	await until(func(): return game.driving == second, "host took the wheel for simultaneous boarding")
	mark("contest_open")
	await until(func(): return marked("ready_driver") and marked("ready_observer"), "both candidates ready at the passenger door")
	var release := FileAccess.open(folder.path_join("seat_time"), FileAccess.WRITE)
	release.store_double(Time.get_unix_time_from_system() + .65)
	release.close()
	await until(func(): return marked("done_driver") and marked("done_observer"), "host replied to both seat requests")
	assert(marked("won_driver") != marked("won_observer"))
	var allocation: Array = game.room.seats[String(second.name)]
	assert(allocation[0] == 1 and allocation[1] > 1)
	mark("seat_settled")
	game.room.leave()
	for i in 30: await physics_frame
	var checkpoint := game.progress.safe
	var discoveries := game.progress.landmarks.duplicate()
	game.free()
	spawn()
	assert(game.progress.best.is_empty() and game.progress.landmarks == discoveries)
	assert(game.player.position.distance_to(Map.safe_position(checkpoint)) < 1.0)

func driver_flow() -> void:
	await until(func(): return marked("open"), "host started room")
	var endpoint := FileAccess.get_file_as_string(folder.path_join("address"))
	assert(game.room.join(endpoint).is_empty())
	await until(func(): return game.room.mode == City.Room.Mode.GUEST and not game.room.frames.is_empty(), "received room and vehicles")
	var car := game.cars[0]
	await until(func(): return car.position.x < -130.0, "visitor received initial vehicle pose")
	await stand_near(car.position + Vector3(0,.08,-1.8))
	game._interact()
	await until(func(): return game.driving == car, "guest received car driving seat")
	game.activities.request(game)
	await until(func(): return marked("trial_started"), "first road attempt started")
	game.room.leave()
	await until(func(): return marked("trial_canceled"), "unfinished race ended with disconnect")
	assert(game.progress.best.is_empty() and game.activities.local_run.is_empty())
	assert(game.room.join(endpoint).is_empty())
	await until(func(): return game.room.mode == City.Room.Mode.GUEST and not game.room.frames.is_empty(), "rejoined to restart the road race")
	await stand_near(car.position + Vector3(0,.08,-1.8))
	game._interact()
	await until(func(): return game.driving == car, "reclaimed driving seat")
	await until(func(): return marked("car_passenger"), "host seated")
	game.activities.request(game)
	await until(func(): return game.activities.local_run.get("id") == "bay_run", "host confirmed road challenge")
	var course: Array = City.Progress.CHALLENGES.bay_run.gates
	for index in range(1, course.size()):
		await arrive(car, course[index], 3.2, 11.9)
	await until(func(): return int(game.progress.best.get("bay_run",0)) > 0, "driver earned a road time")
	await until(func(): return marked("car_moving"), "host saw real bridge movement")
	mark("road_record")
	for code: Key in [KEY_W,KEY_A,KEY_D,KEY_SPACE]:
		set_key(code, false)
	game.room.leave()
	await until(func(): return marked("car_safe"), "passenger rescued on land")
	assert(game.room.join(endpoint).is_empty())
	await until(func(): return game.room.mode == City.Room.Mode.GUEST, "joined again after car disconnect")
	var boat := game.boats[0]
	await stand_near(Map.DOCKS.harbor.landing)
	game._interact()
	await until(func(): return game.boating == boat, "guest received fleet boat")
	await until(func(): return marked("boat_ready"), "host seated and competition rejected")
	await arrive(boat, Vector2(29.5,53), 2.5, 7.7)
	game.activities.request(game)
	await until(func(): return not game.activities.local_run.is_empty(), "host confirmed boat challenge")
	for point: Vector2 in [Vector2(34,61),Vector2(40,75),Vector2(43,89),Vector2(44,99)]:
		await arrive(boat, point, 2.25, 7.7)
	for code: Key in [KEY_W,KEY_A,KEY_D]:
		set_key(code, false)
	await until(func(): return int(game.progress.best.get("tide_run",0)) > 0, "driver earned a timed result")
	await until(func(): return marked("boat_moving"), "host saw real boat movement")
	mark("personal_record")
	game.room.leave()
	await until(func(): return marked("boat_safe"), "passenger rescued on water")
	var time: int = game.progress.best.tide_run
	var road_time: int = game.progress.best.bay_run
	game.player.position = Vector3(108,.8,151)
	for i in 42: await physics_frame
	assert(game.progress.landmarks.has("island_light"))
	game.free()
	spawn()
	assert(game.progress.best.tide_run == time and game.progress.best.bay_run == road_time)
	assert(game.progress.landmarks.has("island_light"))
	assert(game.player.position.distance_to(Map.safe_position("island")) < 1.0)
	mark("reopened")
	assert(game.room.join(endpoint).is_empty())
	await until(func(): return game.room.mode == City.Room.Mode.GUEST, "driver rejoined last room")
	await compete_for_last_seat()

func observer_flow() -> void:
	await until(func(): return marked("boat_passenger"), "both boat seats occupied", 57.0)
	var endpoint := FileAccess.get_file_as_string(folder.path_join("address"))
	assert(game.room.join(endpoint).is_empty())
	await until(func(): return game.room.mode == City.Room.Mode.GUEST, "observer joined")
	await stand_near(Map.DOCKS.harbor.landing)
	game.room.interact(String(game.boats[0].name))
	await create_timer(.34).timeout
	assert(game.room.assignment(game.room.local_peer()).is_empty())
	assert(game._notice.text.contains("已经坐满"))
	mark("observer_rejected")
	await until(func(): return marked("reopened"), "same room saw final rescue", 35.0)
	await compete_for_last_seat()

func compete_for_last_seat() -> void:
	await until(func(): return marked("contest_open"), "host car is ready")
	var second := game.cars[1]
	await stand_near(second.position + Vector3(-2.1, .08, .10))
	game._notice.text = ""
	mark("ready_" + role)
	await until(func(): return marked("seat_time"), "shared boarding signal")
	var release := FileAccess.open(folder.path_join("seat_time"), FileAccess.READ)
	var when := release.get_double()
	release.close()
	while Time.get_unix_time_from_system() < when:
		await process_frame
	game.room.interact(String(second.name))
	await until(func(): return game._passenger == second or game._notice.text.contains("已经坐满"), "received unique seat outcome")
	if game._passenger == second:
		mark("won_" + role)
	else:
		assert(game.room.assignment(game.room.local_peer()).is_empty())
	mark("done_" + role)
	await until(func(): return marked("seat_settled"), "both clients reconciled the same seat")

func arrive(vehicle: CharacterBody3D, wanted: Vector2, radius: float, pace: float) -> void:
	for frame in 1020:
		var to := wanted - Map.xz(vehicle.position)
		if to.length() < radius:
			return
		var turn := angle_difference(vehicle.rotation.y, atan2(-to.x, -to.y))
		set_key(KEY_A, turn > .08)
		set_key(KEY_D, turn < -.08)
		var slowing: bool = vehicle is City.Car and absf(turn) > .65 and float(vehicle.speed) > 2.5
		set_key(KEY_W, not slowing and vehicle.speed < minf(pace, maxf(2.8, to.length() * 1.22)))
		set_key(KEY_SPACE, slowing)
		await physics_frame
	push_error("%s did not reach %s from %s" % [vehicle.name, wanted, vehicle.position])
	quit(1)
	await process_frame

func set_key(code: Key, pressed: bool) -> void:
	if bool(keys.get(code,false)) == pressed:
		return
	keys[code] = pressed
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
