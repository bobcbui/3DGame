extends "res://scripts/exploration.gd"

enum Phase { READY, COUNTDOWN, RUNNING, PAUSED, FINISHED }

const Course := preload("res://games/runner/runner_course.gd")
const Track := preload("res://games/runner/runner_track.gd")
const Readout := preload("res://games/runner/runner_hud.gd")
const START_SPEED := 8.3
const TOP_SPEED := 16.2
const SIDE_SPEED := 20.5
const JUMP_UP := 6.85
const GRAVITY := 15.8
const SLIDE_TIME := 0.77
const COIN_SCORE := 25

var course: Track
var readout: Readout
var phase := Phase.READY
var covered_phase := Phase.RUNNING
var meters := 0.0
var speed := START_SPEED
var lane := 1
var lateral := 0.0
var altitude := 0.0
var vertical_speed := 0.0
var slide_left := 0.0
var coins := 0
var personal_best := 0
var last_hazard := Course.Hazard.CLEAR

var _score_path := ""
var _count_left := 0.0
var _start_note_left := 0.0
var _slide_lock := 0.0
var _slide_buffer := 0.0
var _slide_pose := 0.0
var _fall_time := 0.0
var _focused := true
var _coin_cue: AudioStreamPlayer
var _crash_cue: AudioStreamPlayer

func _prepare_session() -> void:
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	if not profile_path.is_empty():
		_score_path = profile_path.get_basename() + ".runner.cfg"
		var record := ConfigFile.new()
		if record.load(_score_path) == OK:
			personal_best = maxi(0, int(record.get_value("record", "score", 0)))

func _create_world() -> Node3D:
	course = Track.new()
	return course

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(40, "正在布置云海和遗迹")
	viewport.add_child(world)
	course.prepare_environment()
	await _initial_load_step(55, "正在铺设三条赛道")
	course.prime()
	await _initial_load_step(68, "正在摆放障碍和金币")
	course.sync(0.0, 0.0)

func _spawn_position() -> Vector3:
	return Vector3(0.0, 0.06, 0.0)

func _build_foot_contacts(_world: Node3D) -> void:
	pass

func _hud() -> void:
	readout = Readout.new()
	readout.name = "RunnerHUD"
	add_child(readout)
	readout.build(world_title, str(character_data.get("name", "旅人")), exit_text)
	readout.action_requested.connect(_advance_menu)
	readout.leave_requested.connect(_exit)
	_coin_cue = _build_cue([698.0, 880.0, 1174.7], 0.15, -13.0)
	_crash_cue = _build_cue([196.0, 130.8], 0.26, -15.0)
	_refresh()
	readout.show_card("云桥遗迹", "自动奔跑。避开矮栏、低门和断桥，沿路收集金币。", "开始跑酷")

func _world_camera_input(_event: InputEvent) -> void:
	pass

func _loading_visibility_changed() -> void:
	_update_pointer()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		if is_instance_valid(readout):
			if phase in [Phase.RUNNING, Phase.COUNTDOWN] and not is_loading():
				_pause()
			_update_pointer()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		if is_instance_valid(readout):
			_update_pointer()

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(readout) or not _focused or not event is InputEventKey:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_ALT:
		_update_pointer(event.pressed or Input.is_physical_key_pressed(KEY_ALT))
		return
	if not event.pressed or event.echo:
		return
	if key == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		match phase:
			Phase.RUNNING, Phase.COUNTDOWN:
				_pause()
			Phase.PAUSED:
				_resume()
			_:
				_exit()
		return
	if phase != Phase.RUNNING:
		if key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and phase in [Phase.READY, Phase.FINISHED, Phase.PAUSED] \
				or key == KEY_R and phase == Phase.FINISHED:
			_advance_menu()
			get_viewport().set_input_as_handled()
		return
	match key:
		KEY_A, KEY_LEFT:
			lane = maxi(0, lane - 1)
		KEY_D, KEY_RIGHT:
			lane = mini(Course.LANES - 1, lane + 1)
		KEY_W, KEY_UP, KEY_SPACE:
			_jump()
		KEY_S, KEY_DOWN, KEY_CTRL:
			_request_slide()
		_:
			return
	get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	match phase:
		Phase.COUNTDOWN:
			_count_left = maxf(_count_left - delta, 0.0)
			if _count_left <= 0.0:
				phase = Phase.RUNNING
				_start_note_left = 0.55
				readout.show_count("跑！")
			else:
				readout.show_count(str(ceili(_count_left)))
			course.sync(0.0, delta)
			character.animate(delta, 0.0, true)
		Phase.RUNNING:
			_run_frame(delta)
		Phase.READY:
			course.sync(0.0, delta)
			character.animate(delta, 0.0, true)
		Phase.FINISHED:
			if _fall_time > 0.0:
				_fall_time = maxf(_fall_time - delta, 0.0)
				if last_hazard == Course.Hazard.GAP:
					player.position.y -= delta * (3.4 + (0.37 - _fall_time) * 8.0)
				character.rotation.z = move_toward(character.rotation.z, -0.31, 1.7 * delta)
	readout.step(delta)

func _run_frame(delta: float) -> void:
	if _start_note_left > 0.0:
		_start_note_left = maxf(_start_note_left - delta, 0.0)
		if _start_note_left <= 0.0:
			readout.show_count("")
	var previous := meters
	speed = minf(START_SPEED + previous * 0.020, TOP_SPEED)
	meters += speed * delta
	var past_lane := lateral
	lateral = move_toward(lateral, Course.lane_center(lane), SIDE_SPEED * delta)
	_step_actions(delta)
	player.position = Vector3(lateral, altitude, 0.0)
	course.sync(meters, delta)
	var hit := course.crossed_hazard(previous, meters, lateral, altitude, slide_left > 0.0)
	if hit != Course.Hazard.CLEAR:
		_finish(hit)
		return
	var gained := course.collect(previous, meters, lateral, altitude)
	if gained > 0:
		coins += gained
		_coin_cue.play()
		readout.coin_feedback(gained)
	var sideways := clampf((lateral - past_lane) / delta * 0.016, -0.25, 0.25)
	var facing := PI - Course.facing(meters) - sideways
	character.rotation.y = lerp_angle(character.rotation.y, facing, minf(delta * 10.0, 1.0))
	_slide_pose = move_toward(_slide_pose, 1.0 if slide_left > 0.0 else 0.0, 14.0 * delta)
	if _slide_pose > 0.0:
		character.motion.slide(delta, _slide_pose)
	else:
		character.animate(delta, minf(8.7, speed), is_zero_approx(altitude), vertical_speed, -sideways * 6.0)
	_update_camera(delta)
	_refresh()

func _jump() -> void:
	if altitude <= 0.0 and slide_left <= 0.0 and vertical_speed <= 0.0:
		vertical_speed = JUMP_UP

func _request_slide() -> void:
	if _slide_lock > 0.0:
		return
	if altitude > 0.0:
		vertical_speed = minf(vertical_speed, -10.5)
		_slide_buffer = 0.22
	else:
		_start_slide()

func _start_slide() -> void:
	slide_left = SLIDE_TIME
	_slide_lock = SLIDE_TIME + 0.12
	_slide_buffer = 0.0

func _step_actions(delta: float) -> void:
	if altitude > 0.0 or not is_zero_approx(vertical_speed):
		vertical_speed -= GRAVITY * delta
		altitude = maxf(altitude + vertical_speed * delta, 0.0)
		if altitude <= 0.0:
			vertical_speed = 0.0
			if _slide_buffer > 0.0:
				_start_slide()
	slide_left = maxf(0.0, slide_left - delta)
	_slide_lock = maxf(0.0, _slide_lock - delta)
	_slide_buffer = maxf(0.0, _slide_buffer - delta)

func _advance_menu() -> void:
	if phase == Phase.PAUSED:
		_resume()
	elif phase in [Phase.READY, Phase.FINISHED]:
		if phase == Phase.FINISHED:
			course.reset()
		meters = 0.0
		speed = START_SPEED
		lane = 1
		lateral = 0.0
		altitude = 0.0
		vertical_speed = 0.0
		slide_left = 0.0
		_slide_lock = 0.0
		_slide_buffer = 0.0
		_slide_pose = 0.0
		_start_note_left = 0.0
		_fall_time = 0.0
		coins = 0
		last_hazard = Course.Hazard.CLEAR
		player.position = Vector3.ZERO
		character.rotation = Vector3(0.0, PI - Course.facing(0.0), 0.0)
		phase = Phase.COUNTDOWN
		_count_left = 3.0
		readout.close_card()
		readout.show_count("3")
		_update_camera(1.0)
		_update_pointer()
		_refresh()

func _pause() -> void:
	covered_phase = phase
	phase = Phase.PAUSED
	readout.show_count("")
	readout.show_card("已暂停", "已跑 %d 米，收集 %d 枚金币。" % [floori(meters), coins], "继续奔跑")
	_update_pointer()

func _resume() -> void:
	phase = covered_phase
	readout.close_card()
	if phase == Phase.COUNTDOWN:
		readout.show_count(str(ceili(_count_left)))
	_update_pointer()

func _finish(hazard: int) -> void:
	last_hazard = hazard
	phase = Phase.FINISHED
	_fall_time = 0.37
	var new_record := _save_best()
	if score() >= Profile.Collection.RUN_BRONZE:
		cosmetic_earned.emit("jogger")
	if score() >= Profile.Collection.RUN_GOLD:
		cosmetic_earned.emit("amber_shoes")
		var collection:=preload("res://scripts/cosmetic_collection.gd")
		collection.grant(profile_path,"weapon_skin_runner")
		cosmetic_earned.emit("weapon_skin_runner")
	var reason: String = {
		Course.Hazard.HURDLE: "撞到了矮栏",
		Course.Hazard.ARCH: "撞到了低门",
		Course.Hazard.GAP: "踩到了断桥",
	}[hazard]
	var summary := "%s\n%d 米 · %d 枚金币 · %d 分" % [reason, floori(meters), coins, score()]
	if score() >= Profile.Collection.RUN_GOLD:
		summary += "\n获得武器涂装：远行琥珀"
	_crash_cue.play()
	readout.show_count("")
	readout.show_card("刷新最高分" if new_record else "本轮结束", summary, "再跑一次", false)
	_update_pointer()
	_refresh()

func score() -> int:
	return floori(meters) + coins * COIN_SCORE

func _refresh() -> void:
	readout.show_intro_action(_upcoming_intro_hazard())
	readout.report(meters, speed if phase == Phase.RUNNING else 0.0, coins, score(), maxi(score(), personal_best))

func _upcoming_intro_hazard() -> int:
	var row := floori(meters / Course.ROW_LENGTH + 0.5)
	if phase != Phase.RUNNING or row < 1 or row > 3:
		return Course.Hazard.CLEAR
	var distance := Course.row_location(row) - meters
	# Leave enough airtime or slide travel to clear the far edge if the cue is followed immediately.
	if distance > speed * 0.65 or distance < 0.4:
		return Course.Hazard.CLEAR
	var hazard: int = Course.INTRO_LAYOUTS[row][lane]
	if (hazard == Course.Hazard.ARCH and slide_left > 0.0) or (hazard != Course.Hazard.ARCH and altitude > 0.1):
		return Course.Hazard.CLEAR
	return hazard

func _save_best() -> bool:
	var result := score()
	if result <= personal_best:
		return false
	personal_best = result
	if _score_path.is_empty():
		return true
	var record := ConfigFile.new()
	if record.load(_score_path) == OK and int(record.get_value("record", "score", 0)) >= result:
		personal_best = int(record.get_value("record", "score", 0))
		return false
	record.set_value("record", "score", result)
	var temporary := "%s.%d.tmp" % [_score_path, OS.get_process_id()]
	if record.save(temporary) == OK and DirAccess.rename_absolute(temporary, _score_path) != OK:
		DirAccess.remove_absolute(temporary)
	return true

func _update_camera(delta: float) -> void:
	var curve := Course.curve(meters + 12.0) - Course.curve(meters)
	var target := Vector3(lateral * 0.36 + curve * 0.65, 1.03 + altitude * 0.16, -6.4)
	var mount := Vector3(lateral * 0.51 - curve * 0.26, 3.43 + altitude * 0.30, 5.45)
	camera.position = camera.position.lerp(mount, 1.0 - exp(-8.0 * delta))
	camera.look_at(target)

func _update_pointer(alt := false) -> void:
	var moving := phase in [Phase.COUNTDOWN, Phase.RUNNING] and _focused and not is_loading()
	var show_pointer := alt or Input.is_physical_key_pressed(KEY_ALT)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if moving and not show_pointer else Input.MOUSE_MODE_VISIBLE

func _build_cue(notes: Array[float], duration: float, volume: float) -> AudioStreamPlayer:
	const SAMPLE_RATE := 16000
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = SAMPLE_RATE
	var buffer := PackedByteArray()
	var samples := roundi(SAMPLE_RATE * duration)
	buffer.resize(samples * 2)
	var note_phase := 0.0
	for frame in samples:
		var ratio := float(frame) / samples
		var pitch_hz := notes[mini(notes.size() - 1, floori(ratio * notes.size()))]
		note_phase += TAU * pitch_hz / SAMPLE_RATE
		var envelope := smoothstep(0.0, 0.08, ratio) * (1.0 - smoothstep(0.32, 1.0, ratio))
		var pulse := (sin(note_phase) * 0.75 + sin(note_phase * 2.0) * 0.19) * envelope
		buffer.encode_s16(frame * 2, roundi(pulse * 22000.0))
	wave.data = buffer
	var cue := AudioStreamPlayer.new()
	cue.stream = wave
	cue.volume_db = volume
	add_child(cue)
	return cue

func _exit() -> void:
	_save_best()
	super._exit()

func _exit_tree() -> void:
	if is_instance_valid(readout):
		_save_best()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
