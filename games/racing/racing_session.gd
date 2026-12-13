extends "res://scripts/exploration.gd"

enum Phase { READY, COUNTDOWN, RUNNING, PAUSED, FINISHED }

const Track := preload("res://games/racing/racing_track.gd")
const Kart := preload("res://games/racing/racing_kart.gd")
const Dash := preload("res://games/racing/racing_hud.gd")
const LAP_COUNT := 3
const GRID_POINT := -7.0
const TOP_SPEED := 28.5
const BOOST_SPEED := 39.0
const BOOST_COST := 48.0
const BOOST_SECONDS := 2.15
const RAIL := Track.HALF_WIDTH - Track.BARRIER_MARGIN

class Rival extends RefCounted:
	var vehicle: Kart
	var driver: MorphAvatar
	var progress := 0.0
	var lateral := 0.0
	var home_lane := 0.0
	var pace := 0.0
	var speed := 0.0
	var finish := 0.0

var track: Track
var racing_hud: Dash
var kart: Kart
var rivals: Array[Rival] = []
var phase := Phase.READY
var earned_place := 0
var lap := 1
var progress := GRID_POINT
var lateral := 0.0
var race_speed := 0.0
var reserve := 0.0
var boost_left := 0.0
var drifting := false
var elapsed := 0.0
var best_time := 0.0
var quickest_lap := 0.0

var _lateral_rate := 0.0
var _steering_pose := 0.0
var _contact := 0.0
var _lap_start := 0.0
var _count_left := 0.0
var _start_flash := 0.0
var _covered_phase := Phase.RUNNING
var _score_path := ""
var _focused := true
var _motor: AudioStreamPlayer

func _prepare_session() -> void:
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	if not profile_path.is_empty():
		_score_path = profile_path.get_basename() + ".racing.cfg"
		var file := ConfigFile.new()
		if file.load(_score_path) == OK:
			best_time = _time_value(file)

func _create_world() -> Node3D:
	track = Track.new()
	return track

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(40, "正在准备极光环湾赛道")
	viewport.add_child(world)
	track.prepare_route()
	track.build_road()
	await _initial_load_step(58, "正在布置海湾、看台与路标")
	track.decorate()
	await _initial_load_step(70, "正在准备赛车和三位对手")
	_build_rivals()

func _spawn_position() -> Vector3:
	return track.point(GRID_POINT, 0.0, 0.055)

func _build_foot_contacts(_world: Node3D) -> void:
	pass

func _hud() -> void:
	racing_hud = Dash.new()
	add_child(racing_hud)
	racing_hud.build(world_title, str(character_data.get("name", "车手")), exit_text, track.map_outline(), BOOST_COST)
	racing_hud.action_requested.connect(_menu_action)
	racing_hud.leave_requested.connect(_exit)
	_motor = _motor_audio()

func _finish_session_setup() -> void:
	kart = Kart.new()
	kart.name = "PlayerKart"
	player.add_child(kart)
	kart.build(Color("#33c9d3"))
	_reset_grid()
	_update_camera(1.0)
	_update_hud()
	racing_hud.show_menu("极光环湾", "与三位车手竞速三圈。弯道漂移积攒氮气，出弯时加速。", "开始比赛")

func _build_rivals() -> void:
	var profiles := [
		Profile.seeded_character("aurora_lane", {"name": "青岑", "hair_color": "#698895", "outfit_color": "#528a92"}),
		Profile.seeded_character("aurora_sunset", {"name": "晚枫", "hair_color": "#98696d", "outfit_color": "#af7152"}),
		Profile.seeded_character("aurora_pier", {"name": "松雨", "hair_color": "#9795bc", "outfit_color": "#716690"}),
	]
	var colors := [Color("#57c5c7"), Color("#c497eb"), Color("#eccc67")]
	var lanes := [-2.73, 2.72, -2.40]
	var speeds := [23.5, 24.9, 25.8]
	for i in profiles.size():
		var rival := Rival.new()
		rival.vehicle = Kart.new()
		rival.vehicle.name = "RivalKart%d" % (i + 1)
		track.add_child(rival.vehicle)
		rival.vehicle.build(colors[i])
		rival.driver = _spawn_avatar(rival.vehicle, profiles[i], PI)
		rival.home_lane = lanes[i]
		rival.pace = speeds[i]
		rivals.append(rival)

func _world_camera_input(_event: InputEvent) -> void:
	pass

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		if is_instance_valid(racing_hud):
			if phase in [Phase.COUNTDOWN, Phase.RUNNING] and not is_loading():
				_pause()
			_update_pointer()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		if is_instance_valid(racing_hud):
			_update_pointer()

func _loading_visibility_changed() -> void:
	_update_pointer()

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(racing_hud) or not _focused or not event is InputEventKey:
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
			Phase.COUNTDOWN, Phase.RUNNING:
				_pause()
			Phase.PAUSED:
				_resume()
			_:
				_exit()
		return
	if phase == Phase.RUNNING:
		match key:
			KEY_SPACE:
				_try_boost()
			KEY_R:
				lateral = 0.0
				_lateral_rate = 0.0
				race_speed = minf(race_speed, 7.0)
			_:
				return
		get_viewport().set_input_as_handled()
	elif phase in [Phase.READY, Phase.PAUSED, Phase.FINISHED] \
			and (key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or (phase == Phase.FINISHED and key == KEY_R)):
		get_viewport().set_input_as_handled()
		_menu_action()

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	if phase == Phase.COUNTDOWN:
		_count_left = maxf(0.0, _count_left - delta)
		track.show_start_signal(ceili(_count_left))
		if _count_left == 0.0:
			phase = Phase.RUNNING
			_start_flash = 0.58
			racing_hud.show_count("出发！")
			_motor.stream_paused = false
		else:
			racing_hud.show_count(str(ceili(_count_left)))
	elif phase == Phase.RUNNING:
		_run(delta)

func _run(delta: float) -> void:
	if _start_flash > 0.0:
		_start_flash = maxf(0, _start_flash - delta)
		if _start_flash <= 0.0:
			racing_hud.show_count("")
	elapsed += delta
	_contact = maxf(0.0, _contact - delta)
	boost_left = maxf(0.0, boost_left - delta)
	var throttle := _held(KEY_W, KEY_UP)
	var braking := _held(KEY_S, KEY_DOWN)
	var steer := float(_held(KEY_D, KEY_RIGHT)) - float(_held(KEY_A, KEY_LEFT))
	drifting = race_speed > 10.8 and absf(steer) > 0.2 and Input.is_physical_key_pressed(KEY_SHIFT) and not braking
	_step_player(delta, throttle, braking, steer)
	_step_rivals(delta)
	_resolve_contacts(delta)
	var past := progress
	var offset_loss := minf(0.16, absf(_lateral_rate) * 0.013)
	progress += race_speed * (1.0 - offset_loss) * delta
	var complete := _track_lap(past, delta)
	player.position = track.point(progress, lateral, 0.033)
	_steering_pose = lerpf(_steering_pose, steer * (0.54 if drifting else 0.19), minf(1.0, delta * (5.5 if drifting else 9.0)))
	player.rotation.y = track.yaw_at(progress) - _steering_pose
	kart.rotation.z = lerpf(kart.rotation.z, steer * (-0.10 if drifting else -0.044), minf(1.0, delta * 8.0))
	kart.step(delta, race_speed, steer, drifting, boost_left > 0.0 and not complete)
	kart.place_driver(character, delta)
	_motor.pitch_scale = 0.65 + race_speed / 26.1
	_motor.volume_db = lerpf(-38.0, -23.0 if throttle else -29.0, minf(1.0, 0.18 + race_speed / 31.0))
	_update_camera(delta)
	if complete:
		_finish()
	_update_hud()

func _step_player(delta: float, throttle: bool, braking: bool, steer: float) -> void:
	var power := 0.0
	var strength := 3.9
	if braking:
		strength = 23.0
	elif boost_left > 0.0:
		power = BOOST_SPEED
		strength = 18.0
	elif throttle:
		power = TOP_SPEED - (3.5 if drifting else 0.0)
		strength = 10.4 if race_speed < power else 6.3
	race_speed = move_toward(race_speed, power, strength * delta)
	var bend := track.curvature(progress + 2.9)
	var outer := clampf(-bend * race_speed * race_speed * (0.116 if drifting else 0.154), -5.2, 5.2)
	var steering_speed := minf(race_speed / 13.0, 1.0) * (8.1 if drifting else 6.7)
	_lateral_rate = move_toward(_lateral_rate, steer * steering_speed + outer, delta * (14.6 if drifting else 26.0))
	var desired := lateral + _lateral_rate * delta
	lateral = clampf(desired, -RAIL, RAIL)
	if not is_equal_approx(desired, lateral):
		_lateral_rate = 0.0
		race_speed = move_toward(race_speed, 6.8, 35.0 * delta)
		_contact = 0.46
	elif drifting:
		reserve = minf(100.0, reserve + delta * (29.0 + absf(bend) * 118.0))
	else:
		reserve = minf(100.0, reserve + delta * (1.08 if race_speed > 14.0 else 0.0))

func _try_boost() -> void:
	if reserve >= BOOST_COST and boost_left <= 0.0 and race_speed > 4.0:
		reserve -= BOOST_COST
		boost_left = BOOST_SECONDS

func _step_rivals(delta: float) -> void:
	for i in rivals.size():
		var rival := rivals[i]
		if rival.finish > 0.0:
			rival.speed = move_toward(rival.speed, 0.0, 5.7 * delta)
			rival.progress += rival.speed * delta
			rival.lateral = move_toward(rival.lateral, signf(rival.home_lane) * 4.65, delta * 2.9)
			_place_rival(rival, rival.progress, delta)
			continue
		var bend := track.curvature(rival.progress + 5.0)
		var pace := rival.pace - minf(7.1, absf(bend) * 94.0)
		rival.speed = move_toward(rival.speed, pace, delta * (7.6 + i * 0.65))
		var past := rival.progress
		rival.progress += rival.speed * delta
		rival.lateral = move_toward(rival.lateral, rival.home_lane + sin(elapsed * 0.55 + i * 2) * 0.88 + bend * 6.0, delta * 2.4)
		var end_distance := track.length * LAP_COUNT
		if rival.progress >= end_distance:
			rival.finish = _stamp(past, rival.progress, end_distance, delta)
		_place_rival(rival, rival.progress, delta)

func _place_rival(rival: Rival, at: float, delta: float) -> void:
	rival.vehicle.position = track.point(at, rival.lateral, 0.035)
	rival.vehicle.rotation.y = track.yaw_at(at)
	rival.vehicle.step(delta, rival.speed, clampf(track.curvature(at) * 9.0, -0.55, 0.55), false, false)
	rival.vehicle.place_driver(rival.driver, delta)

func _resolve_contacts(delta: float) -> void:
	for rival in rivals:
		if rival.finish > 0.0 or absf(wrapf(rival.progress - progress, -track.length / 2.0, track.length / 2.0)) > 2.81:
			continue
		var clearance := lateral - rival.lateral
		if absf(clearance) < 1.53:
			var shove := signf(clearance) if absf(clearance) > 0.055 else 1.0
			lateral = clampf(lateral + shove * delta * 3.45, -RAIL, RAIL)
			race_speed = move_toward(race_speed, minf(race_speed, rival.speed * 0.84), 10.0 * delta)
			_contact = 0.41

func _track_lap(past: float, delta: float) -> bool:
	var before := floori(past / track.length)
	var after := floori(progress / track.length)
	if after <= before:
		return false
	var moment := _stamp(past, progress, after * track.length, delta)
	if after == 0:
		_lap_start = moment
		return false
	var split := moment - _lap_start
	quickest_lap = split if quickest_lap <= 0.0 else minf(quickest_lap, split)
	_lap_start = moment
	lap = mini(after + 1, LAP_COUNT)
	if after < LAP_COUNT:
		return false
	elapsed = moment
	progress = track.length * LAP_COUNT
	return true

func _stamp(past: float, current: float, target: float, delta: float) -> float:
	return elapsed - delta + delta * clampf(inverse_lerp(past, current, target), 0.0, 1.0)

func _held(first: Key, second: Key) -> bool:
	return Input.is_physical_key_pressed(first) or Input.is_physical_key_pressed(second)

func _reset_grid() -> void:
	progress = GRID_POINT
	lateral = 0.0
	race_speed = 0.0
	reserve = 8.0
	boost_left = 0.0
	drifting = false
	elapsed = 0.0
	lap = 1
	earned_place = 0
	quickest_lap = 0.0
	_lateral_rate = 0.0
	_steering_pose = 0.0
	_lap_start = 0.0
	_contact = 0.0
	_start_flash = 0.0
	player.position = track.point(progress, lateral, 0.055)
	player.rotation.y = track.yaw_at(progress)
	kart.rotation.z = 0.0
	kart.step(0.0, 0.0, 0.0, false, false)
	kart.place_driver(character)
	for i in rivals.size():
		var rival := rivals[i]
		rival.progress = -3.5 if i < 2 else -10.6
		rival.lateral = rival.home_lane
		rival.finish = 0.0
		rival.speed = 0.0
		_place_rival(rival, rival.progress, 0.0)

func _menu_action() -> void:
	if phase == Phase.PAUSED:
		_resume()
	elif phase in [Phase.READY, Phase.FINISHED]:
		_reset_grid()
		phase = Phase.COUNTDOWN
		_count_left = 3.0
		track.show_start_signal(3)
		racing_hud.hide_menu()
		racing_hud.show_count("3")
		_update_pointer()
		_update_camera(1.0)
		_update_hud()

func _pause() -> void:
	_covered_phase = phase
	phase = Phase.PAUSED
	_motor.stream_paused = true
	racing_hud.show_count("")
	racing_hud.show_menu("比赛暂停", "第 %d 圈 · 当前第 %d 名" % [lap, _standing()], "继续比赛")
	_update_pointer()

func _resume() -> void:
	phase = _covered_phase
	racing_hud.hide_menu()
	if phase == Phase.COUNTDOWN:
		racing_hud.show_count(str(ceili(_count_left)))
	else:
		_motor.stream_paused = false
	_update_pointer()

func _finish() -> void:
	phase = Phase.FINISHED
	earned_place = _standing()
	_motor.stream_paused = true
	var new_record := _save_result()
	cosmetic_earned.emit("mint_jacket")
	var collection:=preload("res://scripts/cosmetic_collection.gd")
	collection.grant(profile_path,"weapon_skin_rally")
	cosmetic_earned.emit("weapon_skin_rally")
	var share := preload("res://scripts/space_inventory.gd")
	var unlocked := share.new(profile_path).award_once("racing_finished", {share.SPRINT: 1})
	if earned_place == 1:
		cosmetic_earned.emit("round_gold")
	racing_hud.show_count("")
	racing_hud.show_menu("刷新最快纪录" if new_record else "比赛结束",
		"第 %d / 4 名  ·  总成绩 %s\n最快单圈 %s%s%s" % [earned_place, Dash.time_text(elapsed), Dash.time_text(quickest_lap),
		"\n已解锁我的空间竞速卡丁车" if unlocked else "",
		"\n获得武器涂装：赛道夕照"], "再跑一场", false)
	_update_pointer()

func _standing() -> int:
	var place := 1
	for rival in rivals:
		if phase == Phase.FINISHED:
			if rival.finish > 0.0 and rival.finish < elapsed:
				place += 1
		elif rival.progress > progress:
			place += 1
	return place

func _update_hud() -> void:
	var callout := "氮气  %d%%" % roundi(reserve)
	if boost_left > 0.0:
		callout = "氮气冲刺"
	elif _contact > 0.0:
		callout = "碰撞减速"
	elif drifting:
		callout = "漂移充能  %d%%" % roundi(reserve)
	elif reserve >= BOOST_COST:
		callout = "空格  ·  氮气就绪"
	racing_hud.show_race(lap, LAP_COUNT, earned_place if phase == Phase.FINISHED else _standing(),
		elapsed, best_time, race_speed, reserve, callout)
	var points := PackedVector2Array([Vector2(player.position.x, player.position.z)])
	for rival in rivals:
		points.append(Vector2(rival.vehicle.position.x, rival.vehicle.position.z))
	racing_hud.update_map(points)

func _update_camera(delta: float) -> void:
	var forward := track.forward(progress + 1.6)
	var target := player.position + forward * 5.6 + Vector3.UP * 0.94
	var mount := player.position - forward * (6.3 + race_speed * 0.047) + Vector3.UP * 3.45
	camera.position = camera.position.lerp(mount, 1.0 - exp(-7.2 * delta))
	camera.look_at(target)
	camera.fov = lerpf(camera.fov, 72.0 if boost_left > 0.0 else 58.0 + minf(5.0, race_speed * 0.16), minf(1.0, delta * 4.0))

func _update_pointer(alt := false) -> void:
	var playing := phase in [Phase.COUNTDOWN, Phase.RUNNING] and _focused and not is_loading()
	var show_pointer := alt or Input.is_physical_key_pressed(KEY_ALT)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if playing and not show_pointer else Input.MOUSE_MODE_VISIBLE

func _time_value(file: ConfigFile) -> float:
	var value: Variant = file.get_value("record", "seconds", 0.0)
	return maxf(0.0, float(value)) if (value is float or value is int) and is_finite(float(value)) else 0.0

func _save_result() -> bool:
	if elapsed <= 0.0 or (best_time > 0.0 and best_time <= elapsed):
		return false
	best_time = elapsed
	if _score_path.is_empty():
		return true
	var file := ConfigFile.new()
	if file.load(_score_path) == OK:
		var record := _time_value(file)
		if record > 0.0 and record <= elapsed:
			best_time = record
			return false
	file.set_value("record", "seconds", elapsed)
	var temporary := "%s.%d.tmp" % [_score_path, OS.get_process_id()]
	if file.save(temporary) == OK and DirAccess.rename_absolute(temporary, _score_path) != OK:
		DirAccess.remove_absolute(temporary)
	return true

func _motor_audio() -> AudioStreamPlayer:
	const HZ := 16000
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = HZ
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = HZ / 2
	var data := PackedByteArray()
	data.resize(HZ)
	for frame in range(HZ / 2):
		var angle := float(frame) * TAU * 52.0 / HZ
		var sound := sin(angle) * 0.47 + sin(angle * 2.0) * 0.26 + sin(angle * 3.0) * 0.14 + sin(angle * 5.0) * 0.07
		data.encode_s16(frame * 2, roundi(sound * 18000.0))
	wave.data = data
	var audio := AudioStreamPlayer.new()
	audio.stream = wave
	audio.volume_db = -38.0
	add_child(audio)
	audio.play()
	audio.stream_paused = true
	return audio

func _exit_tree() -> void:
	if is_instance_valid(racing_hud):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
