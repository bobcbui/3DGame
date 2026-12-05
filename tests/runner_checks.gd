extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Runner := preload("res://games/runner/runner_session.gd")
const Course := preload("res://games/runner/runner_course.gd")

var _profile_path := "user://runner_test_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(39.0).timeout.connect(func():
		push_error("Runner checks timed out")
		_clean()
		quit(1))
	call_deferred("_run")

func _run() -> void:
	var available := Profile.seeded_character("runner_checkpoint", {"name": "快跑旅人", "face_width": 61.0})
	assert(Profile.write(available, _profile_path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = _profile_path
	root.add_child(hub)
	var button := hub.screen.find_child("PlayRunner", true, false) as Button
	assert(is_instance_valid(button) and button.find_children("*", "Label", true, false).any(
		func(child: Node) -> bool: return child is Label and child.text == "萝莉快跑"))
	button.pressed.emit()
	var loader := hub.find_child("LoadingProgress", true, false) as ProgressBar
	assert(hub.screen.name == "Lobby" and is_instance_valid(loader))
	var stamps: Array[float] = []
	loader.value_changed.connect(func(value: float): stamps.append(value))
	await hub.game_entered
	var runner := hub.screen as Runner
	assert(stamps.size() >= 5 and stamps.back() == 100.0)
	assert(runner.character.settings == available and runner.phase == Runner.Phase.READY)
	assert(runner.readout.modal.visible and not runner.is_loading())
	await _frames(10)
	assert(is_zero_approx(runner.meters))
	print("MORPH_RUNNER_ENTRY_OK")

	_tap(KEY_ENTER)
	assert(runner.phase == Runner.Phase.COUNTDOWN)
	await _frames(6)
	_tap(KEY_ESCAPE)
	assert(runner.phase == Runner.Phase.PAUSED and runner.readout.modal.visible)
	var paused_count := runner._count_left
	await _frames(9)
	assert(is_equal_approx(paused_count, runner._count_left))
	_tap(KEY_ESCAPE)
	assert(runner.phase == Runner.Phase.COUNTDOWN)
	while runner.phase == Runner.Phase.COUNTDOWN:
		await physics_frame
	assert(runner.phase == Runner.Phase.RUNNING)
	await _at(runner, 8.0)
	assert(runner.coins == 3 and runner.score() > 75)
	_tap(KEY_ESCAPE)
	assert(runner.phase == Runner.Phase.PAUSED)
	var paused_meters := runner.meters
	await _frames(20)
	assert(is_equal_approx(paused_meters, runner.meters))
	runner.readout.primary.pressed.emit()

	await _at(runner, 12.8)
	assert(runner._upcoming_intro_hazard() == Course.Hazard.HURDLE and runner.readout._cue.is_visible_in_tree())
	_tap(KEY_SPACE)
	await _frames(12)
	assert(runner.altitude > 0.8)
	await _at(runner, 21.8)
	assert(runner.phase == Runner.Phase.RUNNING and is_zero_approx(runner.altitude), "Jump did not clear the first barrier")
	assert(runner._upcoming_intro_hazard() == Course.Hazard.ARCH)
	_tap(KEY_DOWN)
	await _frames(16)
	assert(not runner.readout._cue.visible)
	assert(runner.slide_left > 0.4 and runner._slide_pose > 0.9)
	await _at(runner, 29.2)
	assert(runner.phase == Runner.Phase.RUNNING and runner.slide_left == 0.0, "Slide did not clear the low gate")

	await _at(runner, 31.6)
	assert(runner._upcoming_intro_hazard() == Course.Hazard.GAP)
	assert(runner.course.crossed_hazard(34.1, 34.3, 0.0, 0.0, false) == Course.Hazard.GAP)
	assert(runner.course.crossed_hazard(34.1, 34.3, 0.0, 1.0, false) == Course.Hazard.CLEAR)
	_tap(KEY_UP)
	await _at(runner, 37.1)
	assert(runner.phase == Runner.Phase.RUNNING, "Jump did not clear the gap")
	_tap(KEY_D)
	await _frames(12)
	assert(runner.lane == 2 and is_equal_approx(runner.lateral, Course.STRIDE))
	assert(runner.speed > Runner.START_SPEED)
	print("MORPH_RUNNER_OBSTACLES_OK")

	await _at(runner, 46.0)
	assert(runner.phase == Runner.Phase.FINISHED and runner.last_hazard == Course.Hazard.ARCH)
	assert(runner.readout.modal.visible and runner.readout.modal_title.text == "刷新最高分")
	var record := runner.score()
	assert(record == runner.personal_best and record > 100)
	assert(Profile.Collection.owned(_profile_path, {}).has("jogger"))
	runner.course.sync(495.0, 0.20)
	assert(runner.course.chunks.size() == 6 and not runner.course.chunks.has(0))
	for row in range(6, 720):
		assert(Course.layout(row).has(Course.Hazard.CLEAR))
	print("MORPH_RUNNER_STREAM_OK")

	_tap(KEY_R)
	assert(runner.phase == Runner.Phase.COUNTDOWN and runner.meters == 0.0 and runner.coins == 0 and runner.lane == 1)
	assert(runner.course.chunks.has(0) and runner.personal_best == record)
	assert(not runner.course.chunks[0].coins[0].taken)
	_tap(KEY_ESCAPE)
	assert(runner.phase == Runner.Phase.PAUSED)
	var leave := runner.readout.find_child("RunnerExit", true, false) as Button
	leave.pressed.emit()
	await process_frame
	assert(hub.screen.name == "Lobby")
	(hub.screen.find_child("PlayRunner", true, false) as Button).pressed.emit()
	await hub.game_entered
	runner = hub.screen as Runner
	assert(runner.phase == Runner.Phase.READY and runner.personal_best == record)
	assert(runner.readout.record_text.text == "最高分  %d" % record and runner.character.settings == available)
	_tap(KEY_ESCAPE)
	assert(hub.screen.name == "Lobby")
	_clean()
	print("MORPH_RUNNER_CHECKS_OK")
	quit()

func _at(runner: Runner, meters: float) -> void:
	while runner.meters < meters and runner.phase == Runner.Phase.RUNNING:
		await physics_frame

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _tap(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(_profile_path)
	for path in [_profile_path, _profile_path.get_basename() + ".runner.cfg"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
