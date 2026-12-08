extends SceneTree
## godot --headless --script res://tests/town_checks.gd

const Sim := preload("res://games/town/town_sim.gd")
const Session := preload("res://games/town/town_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Hub := preload("res://game.tscn")

var _fixture := "user://town_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(30.0).timeout.connect(func():
		push_error("Town checks timed out")
		_clean()
		quit(1))
	_run.call_deferred()

func _run() -> void:
	_check_rules()
	assert(Profile.write(Profile.defaults(), _fixture) == OK)
	var hub := Hub.instantiate()
	hub.profile_path = _fixture
	root.add_child(hub)
	await process_frame
	var entry := hub.screen.find_child("PlayTown", true, false) as Button
	assert(is_instance_valid(entry) and entry.accessibility_name == "小镇天际线")
	entry.pressed.emit()
	await hub.game_entered
	var town := hub.screen as Session
	assert(is_instance_valid(town) and not town.is_loading())
	town._set_speed(0)
	for i in 2:
		await process_frame
	var start := Vector2i(13, 10)
	var end := Vector2i(10, 10)
	var from := town.camera.unproject_position(Session.Town.lot_center(start))
	var to := town.camera.unproject_position(Session.Town.lot_center(end))
	var balance := town.sim.funds
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = from
	root.push_input(down, true)
	var drag := InputEventMouseMotion.new()
	drag.position = to
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	assert(town.sim.lot_at(end) == Sim.Lot.EMPTY)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = to
	root.push_input(up, true)
	assert(town.sim.lot_at(end) == Sim.Lot.ROAD and town.sim.funds == balance - 4 * Sim.COST[Sim.Lot.ROAD])
	var house := Vector2i(12, 11)
	var housing_tool := town.find_child("Tool2", true, false) as Button
	housing_tool.pressed.emit()
	down.position = town.camera.unproject_position(Session.Town.lot_center(house))
	up.position = down.position
	root.push_input(down, true)
	root.push_input(up, true)
	assert(town.sim.lot_at(house) == Sim.Lot.HOME)
	var month_before := town.sim.month
	town._process(Session.MONTH_SECONDS)
	assert(town.sim.month == month_before)
	town._set_speed(4)
	town._process(Session.MONTH_SECONDS / 4.0)
	assert(town.sim.month == month_before + 1)
	var saved := town.sim.snapshot()
	town._leave()
	await process_frame
	assert(hub.screen.name == "Lobby")
	entry = hub.screen.find_child("PlayTown", true, false) as Button
	entry.pressed.emit()
	await hub.game_entered
	town = hub.screen as Session
	assert(town.sim.snapshot() == saved)
	town._leave()
	await process_frame
	_clean()
	print("TOWN_CHECKS_OK rules, city growth, lobby, drag placement, speed controls and save reload")
	quit()

func _check_rules() -> void:
	var city := Sim.new()
	var funds := city.funds
	assert(not city.edit([Vector2i(13, 10), Vector2i(0, 10)], Sim.Lot.ROAD).error.is_empty())
	assert(city.funds == funds and city.lot_at(Vector2i(13, 10)) == Sim.Lot.EMPTY)
	assert(not city.edit([Sim.ENTRY], Sim.Lot.REMOVE).error.is_empty())
	city.edit([Vector2i(20, 10)], Sim.Lot.REMOVE)
	assert(not city.road_access(Vector2i(18, 11)))
	city.edit([Vector2i(20, 10)], Sim.Lot.ROAD)
	assert(city.road_access(Vector2i(18, 11)))
	var roads: Array[Vector2i] = []
	for x in range(8, 14):
		roads.append(Vector2i(x, 10))
	assert(city.edit(roads, Sim.Lot.ROAD).error.is_empty())
	var home := Vector2i(8, 11)
	city.edit([home], Sim.Lot.HOME)
	city.advance_month()
	assert(city.development[Sim.index(home)] == 0)
	city.edit([Vector2i(11, 9)], Sim.Lot.SERVICES)
	city.edit([Vector2i(12, 9)], Sim.Lot.PARK)
	var homes: Array[Vector2i] = []
	for x in range(9, 17):
		homes.append(Vector2i(x, 11))
	city.edit(homes, Sim.Lot.HOME)
	city.edit([Vector2i(24, 9), Vector2i(23, 11), Vector2i(24, 11)], Sim.Lot.WORKSHOP)
	for i in 18:
		city.advance_month()
	assert(city.development[Sim.index(home)] > 0)
	assert(city.residents >= 80 and city.milestone >= 80 and city.income > city.upkeep)
	var record := city.snapshot()
	var restored := Sim.new()
	assert(restored.restore(record) and restored.snapshot() == record)
	record.lots[0] = {}
	assert(not restored.restore(record))

func _clean() -> void:
	for path in [_fixture, "user://" + _fixture.get_file().get_basename() + ".town.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
