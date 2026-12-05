extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Racing := preload("res://games/racing/racing_session.gd")

var _path := "user://racing_test_%d.json" % OS.get_process_id()
var _steer := 0

func _initialize() -> void:
	create_timer(128.0).timeout.connect(func():
		push_error("Racing checks timed out")
		_clean()
		quit(1))
	call_deferred("_play")

func _play() -> void:
	var profile := Profile.seeded_character("aurora_test", {"name": "环湾车手", "jaw": 73.0})
	assert(Profile.write(profile, _path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = _path
	root.add_child(hub)
	var entry := hub.screen.find_child("PlayRacing", true, false) as Button
	assert(is_instance_valid(entry) and entry.find_children("*", "Label", true, false).any(
		func(child: Node) -> bool: return child is Label and child.text == "速度与萝莉"))
	entry.pressed.emit()
	var meter := hub.find_child("LoadingProgress", true, false) as ProgressBar
	assert(is_instance_valid(meter) and hub.screen.name == "Lobby")
	var values: Array[float] = []
	meter.value_changed.connect(func(value: float): values.append(value))
	await hub.game_entered
	var race := hub.screen as Racing
	assert(race.character.settings == profile and race.kart.visible and race.rivals.size() == 3)
	assert(values.size() >= 5 and values.back() == 100.0 and not race.is_loading())
	assert(race.track.length > 390.0 and race.track.center(0.0).distance_to(race.track.center(race.track.length)) < 0.01)
	assert(race.character.position.y > 0.3 and race.phase == Racing.Phase.READY)
	print("MORPH_RACING_ENTRY_OK")

	_tap(KEY_ENTER)
	await _frames(10)
	_tap(KEY_ESCAPE)
	assert(race.track._signal_lamps.size() == 3 and race.track._signal_phase == 3)
	var count := race._count_left
	await _frames(12)
	assert(race.phase == Racing.Phase.PAUSED and count == race._count_left)
	_tap(KEY_ESCAPE)
	while race.phase == Racing.Phase.COUNTDOWN:
		await physics_frame
	assert(race.phase == Racing.Phase.RUNNING and race.reserve < Racing.BOOST_COST)
	for lamp in race.track._signal_lamps:
		assert(lamp.material_override == race.track._signal_green)
	_key(KEY_W, true)
	await _frames(87)
	assert(race.race_speed > 13.0 and race.rivals[0].progress > 1.0)

	_key(KEY_SHIFT, true)
	var turning := 1
	for frame in 340:
		if race.lateral > 2.05:
			turning = -1
		elif race.lateral < -2.05:
			turning = 1
		_set_steer(turning)
		await physics_frame
		if race.reserve >= Racing.BOOST_COST + 3.0:
			break
	assert(race.drifting and race.reserve >= Racing.BOOST_COST)
	_key(KEY_SHIFT, false)
	_set_steer(0)
	var stored := race.reserve
	_tap(KEY_SPACE)
	assert(race.boost_left > 2.0 and absf(race.reserve - (stored - Racing.BOOST_COST)) < 0.15)
	for frame in 99:
		_center(race)
		await physics_frame
		if race.race_speed > Racing.TOP_SPEED + 3.8:
			break
	assert(race.race_speed > Racing.TOP_SPEED + 3.8 and race.kart.jets[0].visible,
		"boost reached %.1f m/s at %.1f m, lateral %.2f, remaining %.2f s" % [race.race_speed, race.progress, race.lateral, race.boost_left])
	var fast := race.race_speed
	_key(KEY_S, true)
	await _frames(23)
	_key(KEY_S, false)
	assert(race.race_speed < fast - 6.0)
	_set_steer(1)
	for frame in 100:
		await physics_frame
		if race._contact > 0.0 and is_equal_approx(race.lateral, Racing.RAIL):
			break
	assert(race._contact > 0.0 and is_equal_approx(race.lateral, Racing.RAIL), "side rail did not limit the kart")
	_set_steer(0)
	print("MORPH_RACING_DRIFT_OK")

	var saw_second := false
	var saw_third := false
	for frame in 5400:
		_center(race)
		await physics_frame
		saw_second = saw_second or race.lap == 2
		saw_third = saw_third or race.lap == 3
		if race.phase != Racing.Phase.RUNNING:
			break
	_set_steer(0)
	_key(KEY_W, false)
	assert(saw_second and saw_third and race.phase == Racing.Phase.FINISHED,
		"race ended at %.1f/%.1f m, time %.1f s" % [race.progress, race.track.length * 3.0, race.elapsed])
	assert(race.elapsed > 36.0 and race.elapsed < 90.0 and race.quickest_lap > 10.0)
	assert(race.earned_place in [1, 2, 3, 4] and race.racing_hud.modal.visible and is_equal_approx(race.elapsed, race.best_time))
	var best := race.best_time
	assert(Profile.Collection.owned(_path, {}).has("mint_jacket"))
	assert(Profile.Collection.owned(_path, {}).has("round_gold") == (race.earned_place == 1))
	print("MORPH_RACING_FINISH_OK")

	_tap(KEY_R)
	assert(race.phase == Racing.Phase.COUNTDOWN and race.lap == 1 and race.progress == Racing.GRID_POINT
		and race.race_speed == 0.0 and race.earned_place == 0 and race.best_time == best)
	_tap(KEY_ESCAPE)
	(race.racing_hud.find_child("RacingExit", true, false) as Button).pressed.emit()
	await process_frame
	assert(hub.screen.name == "Lobby")
	(hub.screen.find_child("PlayRacing", true, false) as Button).pressed.emit()
	await hub.game_entered
	race = hub.screen as Racing
	assert(race.phase == Racing.Phase.READY and is_equal_approx(race.best_time, best) and race.character.settings == profile)
	_tap(KEY_ESCAPE)
	assert(hub.screen.name == "Lobby")
	_clean()
	print("MORPH_RACING_CHECKS_OK")
	quit()

func _center(race: Racing) -> void:
	var candidate := -race.lateral * 0.94 + clampf(race.track.curvature(race.progress + 2.9) * race.race_speed * race.race_speed * 0.154, -5.0, 5.0)
	_set_steer(1 if candidate > 1.48 else (-1 if candidate < -1.48 else 0))

func _set_steer(value: int) -> void:
	if value == _steer:
		return
	if _steer != 0:
		_key(KEY_D if _steer > 0 else KEY_A, false)
	if value != 0:
		_key(KEY_D if value > 0 else KEY_A, true)
	_steer = value

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(_path)
	for path in [_path, _path.get_basename() + ".racing.cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
