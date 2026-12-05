extends Node3D

signal cosmetic_earned(id: String)
signal content_ready
signal exit_requested

const District = preload("res://games/courier/world/district.gd")
const Rider = preload("res://games/courier/world/rider.gd")
const Neighbor = preload("res://games/courier/world/neighbor.gd")
const Interface = preload("res://games/courier/ui/interface.gd")
const RouteArrow = preload("res://games/courier/ui/route_arrow.gd")
const RouteMap = preload("res://games/courier/ui/route_map.gd")
const RideCamera = preload("res://games/courier/world/ride_camera.gd")
const RideMouse = preload("res://games/courier/gameplay/ride_mouse.gd")
const DispatchAudio = preload("res://games/courier/audio/dispatch_audio.gd")
const Book = preload("res://games/courier/domain/storybook.gd")
const LifeBook = preload("res://games/courier/domain/life_book.gd")
const LifePanel = preload("res://games/courier/ui/life_panel.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")

enum Phase { INTRO, PLAY, PAUSE, RESULT, RECORDS }

const DAY_SECONDS := 120.0
const ORDER_POINTS := 20
const REQUIRED_SCORE := 60
const INTERACTION_RADIUS := 3.1
const START_POSITION := Vector3(7.0, 0.0, 1.5)
const KEY_TURN_RATE := 2.0

var district := District.new()
var rider := Rider.new()
var neighbor := Neighbor.new()
var camera := RideCamera.new()
var ride_mouse := RideMouse.new()
var ui := Interface.new()
var life := LifeBook.new()
var records := LifePanel.new()
var arrow := RouteArrow.new()
var map := RouteMap.new()
var sound := DispatchAudio.new()
var rng := RandomNumberGenerator.new()
var appearance: Dictionary
var cover: LoadingScreen
var initialized := false
var save_path := ""
var legacy_path := ""

var phase := Phase.INTRO
var story_index := -1
var other_stories: Array[int] = []
var bike_index := 0
var player_name := "旅人"
var life_started := false
var replacing_profile := false
var records_page := ""
var records_return := Phase.PLAY
var result_data := {}
var unread := 0
var day := 1
var total := 0
var delivered := 0
var seconds_left := DAY_SECONDS
var carrying := false
var origin := -1
var destination := -1
var feedback := ""
var feedback_time := 0.0
var cursor_released := true
var intro_elapsed := 0.0
var next_hud_refresh := 0.0
var _manual_release := false
var _alt_mask := 0

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	rng.randomize()
	player_name = str(appearance.get("name", "旅人"))
	# Read input before the rider advances the physics body.
	process_physics_priority = -5
	add_child(district)
	await district.build(cover)
	if cover:
		await cover.stage(73, "正在准备共用角色和配送车辆")
	rider.appearance = appearance
	add_child(rider)
	add_child(neighbor)
	add_child(camera)
	camera.current = true
	camera.near = 0.12
	camera.far = 260.0
	var route_layer := CanvasLayer.new()
	route_layer.layer = 0
	add_child(route_layer)
	route_layer.add_child(arrow)
	map.grid = district.street_grid
	route_layer.add_child(map)
	if cover:
		await cover.stage(86, "正在载入家书和人生账本")
	add_child(ui)
	add_child(records)
	add_child(sound)
	ui.bike_selected.connect(_choose_bike)
	ui.start_pressed.connect(_begin_profile)
	ui.next_pressed.connect(_next_day)
	ui.retry_pressed.connect(_retry)
	ui.new_story_pressed.connect(_new_story)
	ui.resume_pressed.connect(_resume)
	ui.pause_pressed.connect(_pause_game)
	ui.leave_pressed.connect(exit_requested.emit)
	ui.finish_pressed.connect(_finish_if_ready)
	ui.life_pressed.connect(_open_records.bind("life"))
	ui.inbox_pressed.connect(_open_records.bind("inbox"))
	records.close_pressed.connect(_resume)
	records.page_changed.connect(_switch_records_page)
	records.borrow_pressed.connect(_borrow)
	records.pay_pressed.connect(_pay_bill)
	records.read_pressed.connect(_read_message)
	get_window().focus_exited.connect(_pause_game)
	if not _restore():
		story_index = rng.randi_range(0, Book.STORIES.size() - 1)
	_open_intro()
	initialized = true
	content_ready.emit()

func enable_play() -> void:
	cover = null
	set_process(true)
	set_physics_process(true)
	set_process_input(true)

func _open_intro() -> void:
	phase = Phase.INTRO
	_set_cursor_released(true)
	_set_navigation_visible(false)
	rider.position = Vector3.ZERO
	rider.rotation.y = 0.05
	rider.reset_physics_interpolation()
	_mark_stop(-1, false)
	rider.set_bike(bike_index)
	intro_elapsed = 0.0
	_intro_camera()
	var story: Dictionary = Book.STORIES[story_index].duplicate()
	if day > 1:
		var last_letter: String = story.letters[(day - 2) % story.letters.size()]
		story.intro = "%s 账本上已记下 %d 元。" % [last_letter, total]
	story["day"] = day
	story["total"] = total
	story["player_name"] = player_name
	story["bike_index"] = bike_index
	story["has_profile"] = life_started or day > 1
	story["replacing_profile"] = replacing_profile
	ui.show_intro(story)

func _choose_bike(index: int) -> void:
	if phase == Phase.INTRO and index >= 0 and index < Rider.BIKE_NAMES.size():
		bike_index = index
		rider.set_bike(index)

func _new_story() -> void:
	replacing_profile = replacing_profile or life_started or day > 1
	if other_stories.is_empty():
		for i in Book.STORIES.size():
			if i != story_index:
				other_stories.append(i)
	story_index = other_stories.pop_at(rng.randi_range(0, other_stories.size() - 1))
	day = 1
	total = 0
	life = LifeBook.new()
	life_started = false
	_open_intro()

func _begin_profile() -> void:
	if phase != Phase.INTRO:
		return
	replacing_profile = false
	if not life_started:
		# Older saves contain only earnings. Bring them into the opening account once.
		life.initialize(story_index, day, total)
		life_started = true
	_start_day()

func _start_day() -> void:
	if phase == Phase.PLAY:
		return
	phase = Phase.PLAY
	seconds_left = DAY_SECONDS
	delivered = 0
	carrying = false
	origin = -1
	destination = -1
	rider.stop_driving()
	rider.position = START_POSITION
	rider.rotation.y = -PI / 2.0
	rider.reset_physics_interpolation()
	camera.reset(rider)
	_set_navigation_visible(true)
	_new_order(true)
	_message("跟随小地图上的金色路线取餐", 4.0)
	life.advance_to(day)
	unread = life.unread_count()
	if not _save_progress(day):
		_message("本日档案尚未写入，下一次记账时会重试", 4.0)
	ui.show_play()
	_capture_for_ride()
	_update_hud()
	sound.hear("start")

func _retry() -> void:
	if phase == Phase.RESULT and delivered * ORDER_POINTS < REQUIRED_SCORE:
		_start_day()

func _next_day() -> void:
	if phase == Phase.RESULT and delivered * ORDER_POINTS >= REQUIRED_SCORE:
		day += 1
		_start_day()

func _new_order(first: bool) -> void:
	var shops: Array[int] = []
	var nearest := -1
	var nearest_distance := INF
	for i in district.stops.size():
		var stop: Dictionary = district.stops[i]
		if stop.kind != "shop" or i == origin:
			continue
		shops.append(i)
		var distance := rider.position.distance_to(stop.pos)
		if distance < nearest_distance:
			nearest = i
			nearest_distance = distance
	origin = nearest if first else shops[rng.randi_range(0, shops.size() - 1)]
	var homes: Array[int] = []
	var other_streets: Array[int] = []
	var alternatives: Array[int] = []
	for i in district.stops.size():
		var stop: Dictionary = district.stops[i]
		if stop.kind != "home":
			continue
		alternatives.append(i)
		if i != destination and Vector3(stop.pos).distance_to(district.stops[origin].pos) >= 15.0:
			homes.append(i)
			if stop.street != district.stops[origin].street and (not first or stop.street == 1):
				other_streets.append(i)
	if not other_streets.is_empty():
		homes = other_streets
	elif homes.is_empty():
		homes = alternatives
	destination = homes[rng.randi_range(0, homes.size() - 1)]
	carrying = false
	_mark_stop(origin, true)

func _mark_stop(index: int, pickup: bool) -> void:
	district.set_target(index, pickup)
	if index < 0:
		neighbor.hide()
	else:
		neighbor.show_at(district.stops[index], pickup, index)

func _target() -> Dictionary:
	return district.stops[destination if carrying else origin]

func _metres_to(stop: Dictionary) -> float:
	var delta_pos: Vector3 = rider.global_position - Vector3(stop.pos)
	return Vector2(delta_pos.x, delta_pos.z).length()

func _interact() -> void:
	if phase != Phase.PLAY:
		return
	if _metres_to(_target()) > INTERACTION_RADIUS:
		_message("再靠近一些，到标记旁按 E", 1.6)
	elif not carrying:
		carrying = true
		_mark_stop(destination, false)
		_message("已取餐，请送到%s" % district.stops[destination].name, 2.8)
		sound.hear("pickup")
	else:
		delivered += 1
		cosmetic_earned.emit("sand_pack")
		_new_order(false)
		if delivered * ORDER_POINTS == REQUIRED_SCORE:
			_message("已满 60 分，可以收工领钱了", 5.0)
		else:
			_message("餐已送到，今日评分 +20", 3.0)
		sound.hear("delivery")
	_update_hud()

func _finish_if_ready() -> void:
	if phase == Phase.PLAY and delivered * ORDER_POINTS >= REQUIRED_SCORE:
		_settle()

func _settle() -> void:
	if phase != Phase.PLAY:
		return
	_hold_ride(Phase.RESULT)
	_mark_stop(-1, false)
	var score := delivered * ORDER_POINTS
	var success := score >= REQUIRED_SCORE
	var story: Dictionary = Book.STORIES[story_index]
	var payout: int = story.amount if success else 0
	var note := "今天的送餐时间到了。歇一会儿，可以重新挑战这一天。"
	if success:
		cosmetic_earned.emit("ink_shoes")
		total += payout
		life.credit_pay(day, payout)
		note = story.letters[(day - 1) % story.letters.size()]
		if not _save_progress(day + 1):
			note += " 进度写入失败，本次游戏仍可继续。"
	sound.hear("paid" if success else "close")
	result_data = {
		"day": day, "score": score, "delivered": delivered, "amount": payout,
		"total": total, "success": success, "note": note, "need": story.need,
		"unread": unread
	}
	ui.show_result(result_data)

func _pause_game() -> void:
	if phase == Phase.PLAY:
		_hold_ride(Phase.PAUSE)
		_alt_mask = 0
		ui.show_pause()

func _hold_ride(next_phase: Phase) -> void:
	phase = next_phase
	_set_cursor_released(true)
	_set_navigation_visible(false)

func _set_navigation_visible(value: bool) -> void:
	arrow.visible = value
	map.visible = value

func _set_cursor_released(value: bool) -> void:
	cursor_released = value
	ride_mouse.set_released(value)
	ui.set_cursor_released(value)
	if value:
		rider.stop_driving()
	else:
		rider.active = true

func _capture_for_ride() -> void:
	_manual_release = false
	_alt_mask = 4 if Input.is_physical_key_pressed(KEY_ALT) else 0
	_set_cursor_released(_alt_mask != 0)

func _resume() -> void:
	if phase != Phase.PAUSE and phase != Phase.RECORDS:
		return
	if phase == Phase.RECORDS:
		records.dismiss()
		records_page = ""
		ui.visible = true
		if records_return == Phase.RESULT:
			phase = Phase.RESULT
			result_data["unread"] = unread
			ui.show_result(result_data)
			return
	phase = Phase.PLAY
	_set_navigation_visible(true)
	ui.show_play()
	_capture_for_ride()
	_update_hud()

func _open_records(page: String) -> void:
	if phase != Phase.PLAY and phase != Phase.RESULT:
		return
	records_return = phase
	_hold_ride(Phase.RECORDS)
	ui.visible = false
	_switch_records_page(page)

func _switch_records_page(page: String) -> void:
	if phase != Phase.RECORDS or page not in ["life", "inbox"]:
		return
	records_page = page
	_refresh_records()

func _refresh_records(notice: String = "") -> void:
	var data := life.snapshot(day)
	data["day"] = day
	data["player_name"] = player_name
	data["bike_name"] = Rider.BIKE_NAMES[bike_index]
	data["story_title"] = Book.STORIES[story_index].title
	records.show_page(records_page, data, notice)

func _borrow(amount: int) -> void:
	if phase == Phase.RECORDS:
		_commit_records(life.borrow(day, amount))

func _pay_bill(id: String) -> void:
	if phase == Phase.RECORDS:
		_commit_records(life.pay_bill(day, id))

func _read_message(id: String) -> void:
	if phase == Phase.RECORDS:
		life.read_message(id)
		_commit_records("")

func _commit_records(notice: String) -> void:
	unread = life.unread_count()
	var resume_day := day + 1 if records_return == Phase.RESULT and result_data.get("success", false) else day
	if not _save_progress(resume_day):
		notice += " 本次变动尚未存档。"
	_refresh_records(notice)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and phase == Phase.PLAY and not cursor_released:
		if event is InputEventMouseMotion:
			var motion := ride_mouse.motion_from_event(event)
			if not motion.is_zero_approx():
				camera.move_view(motion)
		get_viewport().set_input_as_handled()

func handle_key(event: InputEventKey) -> bool:
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_ALT and phase == Phase.PLAY:
		var mask := 1 if event.location == KEY_LOCATION_LEFT else (2 if event.location == KEY_LOCATION_RIGHT else 4)
		if event.pressed:
			_alt_mask |= mask
		else:
			_alt_mask &= ~(mask | 4)
		var released := _manual_release or _alt_mask != 0
		if released != cursor_released:
			_set_cursor_released(released)
		return true
	if not event.pressed or event.echo:
		return false
	match key:
		KEY_ESCAPE:
			if phase == Phase.PLAY:
				_pause_game()
			elif phase == Phase.PAUSE or phase == Phase.RECORDS:
				_resume()
			else:
				exit_requested.emit()
		KEY_E, KEY_F:
			if phase != Phase.PLAY or cursor_released:
				return false
			_interact()
		KEY_TAB, KEY_I, KEY_L, KEY_ENTER:
			if phase != Phase.PLAY:
				return false
			match key:
				KEY_TAB:
					_manual_release = not _manual_release
					_set_cursor_released(_manual_release or _alt_mask != 0)
				KEY_I: _open_records("inbox")
				KEY_L: _open_records("life")
				KEY_ENTER: _finish_if_ready()
		_:
			return false
	return true

func _physics_process(delta: float) -> void:
	if phase != Phase.PLAY or cursor_released:
		return
	var motion := ride_mouse.sample_window_motion(get_window(), delta)
	if not motion.is_zero_approx():
		camera.move_view(motion)
	var turn := int(_key(KEY_A, KEY_LEFT)) - int(_key(KEY_D, KEY_RIGHT))
	camera.turn(turn * KEY_TURN_RATE * delta)
	rider.throttle = float(int(_key(KEY_W, KEY_UP)) - int(_key(KEY_S, KEY_DOWN)))
	rider.steer_heading = camera.heading
	rider.boosting = Input.is_key_pressed(KEY_SHIFT)

func _key(letter: Key, alternative: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_key_pressed(alternative)

func _process(delta: float) -> void:
	if phase == Phase.INTRO:
		intro_elapsed += delta
		_intro_camera()
		return
	if phase != Phase.PLAY or cursor_released:
		return
	camera.follow(rider, delta)
	seconds_left = maxf(0.0, seconds_left - delta)
	if seconds_left <= 0:
		_settle()
		return
	feedback_time = maxf(0.0, feedback_time - delta)
	next_hud_refresh -= delta
	if next_hud_refresh <= 0.0:
		next_hud_refresh = 0.08
		_update_hud()

func _message(content: String, duration: float) -> void:
	feedback = content
	feedback_time = duration

func _update_hud() -> void:
	var stop := _target()
	var destination_position: Vector3 = stop.pos
	var player := Vector2(rider.position.x, rider.position.z)
	var target := Vector2(destination_position.x, destination_position.z)
	var path := district.street_grid.route(player, target, stop.road)
	var distance := 0.0
	var waypoint := target
	for i in range(1, path.size()):
		distance += path[i - 1].distance_to(path[i])
		if waypoint == target and path[i].distance_to(player) > 5.0:
			waypoint = path[i]
	var near := _metres_to(stop) <= INTERACTION_RADIUS
	ui.update_play({
		"day": day, "score": delivered * ORDER_POINTS, "seconds": ceili(seconds_left),
		"player_name": player_name, "unread": unread,
		"task": stop.name, "distance": roundi(distance), "near": near,
		"carrying": carrying, "delivered": delivered, "amount": Book.STORIES[story_index].amount,
		"feedback": feedback if feedback_time > 0.0 else ""
	})
	district.update_beacon_view(camera.global_position, near)
	arrow.visible = phase == Phase.PLAY and not near
	arrow.point_to(camera, Vector3(waypoint.x, 0.0, waypoint.y), roundi(distance), carrying)
	map.update_route(player, rider.rotation.y, target, path, carrying)

func _intro_camera() -> void:
	var drift := sin(intro_elapsed * 0.17) * 0.09
	var focus := rider.position + Vector3(0, 1.14, 0)
	var offset := Vector3(3.95 + drift, 0.52, 3.16)
	camera.fov = 38.0
	camera.position = focus + offset
	var right := Vector3.UP.cross(offset).normalized()
	camera.look_at(focus - right * 1.24)

func _save_progress(resume_day: int) -> bool:
	if save_path.is_empty():
		return true
	var config := ConfigFile.new()
	config.set_value("rider", "name", player_name)
	config.set_value("rider", "bike", bike_index)
	config.set_value("rider", "story", story_index)
	config.set_value("rider", "day", resume_day)
	config.set_value("rider", "total", total)
	config.set_value("life", "book", life.serialize())
	var writing := "%s.%d.tmp" % [save_path, OS.get_process_id()]
	if config.save(writing) != OK:
		return false
	var written := DirAccess.rename_absolute(writing, save_path) == OK
	if not written:
		DirAccess.remove_absolute(writing)
	return written

func _restore() -> bool:
	var config := ConfigFile.new()
	var migrate := not FileAccess.file_exists(save_path)
	var origin_path := legacy_path if migrate else save_path
	if origin_path.is_empty() or config.load(origin_path) != OK:
		return false
	var story_id = config.get_value("rider", "story", -1)
	var saved_day = config.get_value("rider", "day", 0)
	var saved_total = config.get_value("rider", "total", -1)
	if typeof(story_id) != TYPE_INT or typeof(saved_day) != TYPE_INT or typeof(saved_total) != TYPE_INT:
		return false
	if story_id < 0 or story_id >= Book.STORIES.size() or saved_day < 1 or saved_total < 0:
		return false
	if config.has_section_key("life", "book"):
		var saved_book = config.get_value("life", "book")
		if typeof(saved_book) != TYPE_DICTIONARY or not life.restore(saved_book):
			return false
		life_started = true
	var saved_bike = config.get_value("rider", "bike", 0)
	if typeof(saved_bike) == TYPE_INT and saved_bike >= 0 and saved_bike < Rider.BIKE_NAMES.size():
		bike_index = saved_bike
	story_index = story_id
	day = saved_day
	total = saved_total
	if migrate:
		if not life_started:
			life.initialize(story_index, day, total)
			life_started = true
		_save_progress(day)
	return true

func _exit_tree() -> void:
	ride_mouse.set_released(true)
