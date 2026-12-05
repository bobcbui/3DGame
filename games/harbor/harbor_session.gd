extends "res://scripts/exploration.gd"

const World := preload("res://games/harbor/harbor_world.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const Rival := preload("res://games/harbor/harbor_rival.gd")
const Radar := preload("res://games/harbor/harbor_radar.gd")

const CARD_COLOR := Color("#14252de9")
const MINT := Color("#92e4d7")
const IVORY := Color("#f8eddb")
const FADED := Color("#b6c9c7")
const GOLD := Color("#f1cc8d")
const SWIM_WALK_DEPTH := 0.82
const PUNCH_REACH := 2.02

var harbor: World
var cars: Array[Car] = []
var rivals: Array[Rival] = []
var driving: Car
var swimming := false
var health := 100.0

var _controls: Label
var _district: Label
var _action_key: Label
var _hint: Label
var _notice: Label
var _status: Label
var _prompt_panel: PanelContainer
var _health_bar: ProgressBar
var _meters: VBoxContainer
var _radar: Radar
var _menu: Control
var _resume: Button
var _splash: MeshInstance3D
var _splash_material: StandardMaterial3D
var _impact: Label3D
var _impact_time := 0.0
var _wake_phase := 0.0
var _notice_time := 0.0
var _camera_hold := 0.0
var _punch_left := 0.0
var _punch_cooldown := 0.0
var _safe_time := 0.0
var _interact_requested := false
var _captured := false
var _alt_pressed := false
var _window_focused := true

func _prepare_session() -> void:
	yaw = -2.03
	pitch = 0.29
	distance = 6.4
	_window_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()

func _create_world() -> Node3D:
	harbor = World.new()
	return harbor

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(34, "正在铺设街道和海岸")
	viewport.add_child(world)
	harbor.prepare_ground()
	await _initial_load_step(53, "正在布置海滨街区")
	harbor.build_districts()
	await _initial_load_step(68, "正在准备车辆与广场角色")
	var paint := [Color("#ed8844"), Color("#468e94")]
	for i in World.CAR_SPOTS.size():
		var car := Car.new()
		car.name = "HarborCar%d" % (i + 1)
		car.position = World.CAR_SPOTS[i]
		harbor.add_child(car)
		car.build(paint[i])
		cars.append(car)
	var presets := [
		Profile.seeded_character("harbor_cen", {"name": "阿岑", "outfit_color": "#a56052", "hair_color": "#806350"}),
		Profile.seeded_character("harbor_tang", {"name": "小唐", "outfit_color": "#497483"}),
	]
	for i in World.RIVAL_SPOTS.size():
		var rival := Rival.new()
		rival.name = "HarborRival%d" % (i + 1)
		harbor.add_child(rival)
		rival.setup(presets[i], World.RIVAL_SPOTS[i])
		rivals.append(rival)

func _spawn_position() -> Vector3:
	return World.SPAWN

func _movement_limit() -> float:
	return 80.0

func _movement_speed(running: bool) -> float:
	return 6.4 if running else 3.35

func _finish_session_setup() -> void:
	player.collision_mask |= Car.BODY_LAYER
	_build_feedback()
	_radar.buildings = harbor.buildings
	_refresh_readout()
	if not is_loading():
		_loading_visibility_changed()

func _loading_visibility_changed() -> void:
	_alt_pressed = Input.is_physical_key_pressed(KEY_ALT)
	_sync_pointer()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
		_alt_pressed = false
		if is_instance_valid(_menu):
			_sync_pointer()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true
		_alt_pressed = Input.is_physical_key_pressed(KEY_ALT)
		if is_instance_valid(_menu):
			_sync_pointer()

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(_menu) or not _window_focused:
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		match key:
			KEY_ALT:
				_alt_pressed = event.pressed or Input.is_physical_key_pressed(KEY_ALT)
				_sync_pointer()
				return
			KEY_ESCAPE:
				if event.pressed:
					_set_menu(not _menu.visible)
					get_viewport().set_input_as_handled()
				return
			KEY_F:
				if event.pressed and _captured:
					_interact_requested = true
					get_viewport().set_input_as_handled()
				return
	if not _captured:
		return
	if event is InputEventMouseMotion:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_start_punch()
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(3.4, distance - 0.42)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(9.2, distance + 0.42)
	elif not driving and not swimming:
		super._input(event)

func _world_camera_input(_event: InputEvent) -> void:
	pass

func _apply_mouse_look(motion: Vector2) -> void:
	if not motion.is_zero_approx():
		yaw = wrapf(yaw - motion.x * 0.0036, -PI, PI)
		pitch = clampf(pitch + motion.y * 0.0035, -0.12, 0.76)
		_camera_hold = 1.55

func _movement_axis() -> Vector2:
	return super._movement_axis() if _captured else Vector2.ZERO

func _sync_pointer() -> void:
	var lock := _window_focused and not _menu.visible and not _alt_pressed and not is_loading()
	if lock != _captured or (lock and Input.mouse_mode != _pointer_capture_mode()):
		_captured = lock
		_set_pointer_capture(lock)
	if not lock:
		_interact_requested = false
		jump_buffer = 0.0
		windup_left = 0.0
		jump_held = false

func _set_menu(open: bool) -> void:
	_menu.visible = open
	_sync_pointer()
	if open:
		_resume.grab_focus()
	else:
		_resume.release_focus()

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	if _menu.visible:
		return
	_notice_time = maxf(0.0, _notice_time - delta)
	_punch_cooldown = maxf(0.0, _punch_cooldown - delta)
	_safe_time = maxf(0.0, _safe_time - delta)
	if _safe_time <= 0.0:
		health = minf(100.0, health + 10.0 * delta)
	if _interact_requested:
		_interact_requested = false
		_interact()
	_step_cars(delta)
	if driving:
		player.position = driving.position
		_update_camera(delta)
	else:
		_update_water_state()
		if swimming:
			_swim(delta)
		else:
			super._physics_process(delta)
	_process_fight(delta)
	_update_feedback(delta)
	_refresh_readout()

func _step_cars(delta: float) -> void:
	for car in cars:
		if car == driving:
			var pedal := _drive_axis(KEY_W, KEY_S)
			var steer := _drive_axis(KEY_A, KEY_D)
			car.drive(delta, pedal, steer, _captured and Input.is_physical_key_pressed(KEY_SPACE))
			_camera_hold = maxf(0.0, _camera_hold - delta)
			if _camera_hold <= 0.0 and absf(car.speed) > 1.0:
				yaw = lerp_angle(yaw, car.rotation.y, 1.0 - exp(-2.65 * delta))
		else:
			car.drive(delta, 0.0, 0.0, true)

func _drive_axis(positive: Key, negative: Key) -> float:
	if not _captured:
		return 0.0
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _available_car() -> Car:
	var best: Car
	var nearest := 3.15
	for car in cars:
		var offset := car.position - player.position
		var local_offset := offset.rotated(Vector3.UP, -car.rotation.y)
		var gap := Vector2(maxf(0.0, absf(local_offset.x) - 0.69), maxf(0.0, absf(local_offset.z) - 1.73)).length()
		if gap < nearest and absf(offset.y) < 1.05:
			nearest = gap
			best = car
	return best

func _interact() -> void:
	if driving:
		if absf(driving.speed) > 2.0:
			_message("停车后再下车")
			return
		var landing := _exit_landing(driving)
		if not landing.is_finite():
			_message("车门旁空间不足，请换个位置停车")
			return
		player.position = landing
		player.velocity = Vector3.ZERO
		player.collision_layer = 1
		player.collision_mask = 1 | Car.BODY_LAYER
		character.rotation.y = driving.rotation.y + PI
		character.show()
		driving = null
		return
	if swimming:
		return
	var car := _available_car()
	if not car or not _route_clear(player.position + Vector3.UP * 0.85,
			car.position + Vector3.UP * 0.85, [player.get_rid(), car.get_rid()]):
		return
	driving = car
	cosmetic_earned.emit("cargo")
	player.velocity = Vector3.ZERO
	player.collision_layer = 0
	player.collision_mask = 0
	character.clear_combat_pose()
	character.hide()
	for mark in contact_marks:
		mark.hide()
	_punch_left = 0.0
	yaw = driving.rotation.y
	pitch = 0.30
	_camera_hold = 0.0

func _exit_landing(car: Car) -> Vector3:
	var space := harbor.get_world_3d().direct_space_state
	var excluded: Array[RID] = [player.get_rid(), car.get_rid()]
	var check := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.92
	check.shape = capsule
	check.exclude = excluded
	check.collision_mask = 1 | Car.BODY_LAYER
	for local in [Vector3(-1.70, 0, 0), Vector3(1.70, 0, 0), Vector3(0, 0, 3.25)]:
		var candidate: Vector3 = car.global_transform * local
		var ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 1.6, candidate - Vector3.UP * 1.2, 1, excluded)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.70 or hit.position.y < World.WATER_LEVEL - 0.35:
			continue
		var landing: Vector3 = hit.position + Vector3.UP * 0.06
		check.transform = Transform3D(Basis.IDENTITY, landing + Vector3.UP * 1.0)
		if space.intersect_shape(check, 1).is_empty() and _route_clear(car.position + Vector3.UP,
				landing + Vector3.UP, excluded):
			return landing
	return Vector3.INF

func _update_water_state() -> void:
	var depth := World.WATER_LEVEL - World.ground_height(player.position.z)
	var afloat := player.position.y <= World.WATER_LEVEL + 0.12 and depth > SWIM_WALK_DEPTH - (0.19 if swimming else 0.0)
	if afloat == swimming:
		return
	swimming = afloat
	if swimming:
		cosmetic_earned.emit("oval_teal")
	player.floor_snap_length = 0.0 if swimming else 0.20
	if swimming:
		_punch_left = 0.0
		jump_buffer = 0.0
		edge_grace = 0.0
		windup_left = 0.0
		character.clear_combat_pose()
		for mark in contact_marks:
			mark.hide()

func _swim(delta: float) -> void:
	var direction := _movement_direction(_movement_axis(), delta)
	var ahead := World.ground_height(player.position.z + direction.z * 0.72) + 0.12
	var surface := clampf(ahead, World.WATER_LEVEL - 0.98, World.WATER_LEVEL - 0.19)
	var drift := Vector2(player.velocity.x, player.velocity.z).move_toward(Vector2(direction.x, direction.z) * 3.25, delta * 11.0)
	player.velocity = Vector3(drift.x, clampf((surface - player.position.y) * 9.0, -3.6, 4.2), drift.y)
	player.move_and_slide()
	if drift.length_squared() > 0.016:
		character.rotation.y = lerp_angle(character.rotation.y, atan2(drift.x, drift.y), 1.0 - exp(-12.0 * delta))
	character.animate_swim(delta, drift.length(), World.WATER_LEVEL - World.ground_height(player.position.z))
	stamina = minf(100, stamina + 14.0 * delta)
	stamina_bar.value = stamina
	_update_camera(delta)

func _start_punch() -> void:
	if driving or swimming or _punch_cooldown > 0.0:
		return
	_punch_cooldown = 0.53
	_punch_left = 0.17
	character.rotation.y = yaw + PI
	character.play_combat_pose("punch")

func _process_fight(delta: float) -> void:
	if _punch_left > 0.0:
		_punch_left -= delta
		if _punch_left <= 0.0:
			_land_punch()
	for rival in rivals:
		if rival.tick(delta, player, not driving and not swimming):
			_safe_time = 4.0
			health = maxf(0.0, health - 15.0)
			character.play_combat_pose("flinch")
			_show_impact(player.position, "−15", Color("#ff9d88"))
			if health <= 0.0:
				_recover_player()
				break

func _land_punch() -> void:
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var target: Rival
	var reach := PUNCH_REACH
	for rival in rivals:
		var difference := rival.position - player.position
		var flat := Vector3(difference.x, 0, difference.z)
		if rival.health <= 0 or absf(difference.y) > 0.92 or flat.length() > reach or flat.normalized().dot(forward) < 0.63:
			continue
		if _route_clear(player.position + Vector3.UP * 1.1, rival.position + Vector3.UP * 1.1, [player.get_rid(), rival.get_rid()]):
			target = rival
			reach = flat.length()
	if target and target.take_hit(20, (target.position - player.position).normalized()):
		_safe_time = 4.0
		_show_impact(target.position, "−20", GOLD)
		if target.health == 0:
			_message("切磋获胜 · %s稍后重新上场" % target.display_name)
		else:
			_message("%s  ·  %d / %d" % [target.display_name, target.health, Rival.MAX_HEALTH])

func _route_clear(from: Vector3, to: Vector3, excluded: Array[RID]) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1 | Car.BODY_LAYER, excluded)
	return harbor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _recover_player() -> void:
	health = 100.0
	stamina = 100.0
	sprint_exhausted = false
	player.position = World.SPAWN + Vector3.UP * 0.2
	player.velocity = Vector3.ZERO
	character.clear_combat_pose()
	_punch_left = 0.0
	_message("你已在海滨街道休整")

func _update_camera(delta: float) -> void:
	if not driving:
		super._update_camera(delta)
		if swimming and camera.position.y < World.WATER_LEVEL + 0.38:
			camera.position.y = World.WATER_LEVEL + 0.38
			camera.look_at(player.position + Vector3.UP * 1.40)
		return
	var target := driving.position + Vector3.UP * 0.94
	var orbit := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var desired := target + orbit * (distance + 1.9 + absf(driving.speed) * 0.042)
	var ray := PhysicsRayQueryParameters3D.create(target, desired, 1 | Car.BODY_LAYER, [driving.get_rid(), player.get_rid()])
	var hit := harbor.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = hit.position + hit.normal * 0.32
	camera.position = camera.position.lerp(desired, 1.0 - exp(-8.0 * delta))
	camera.look_at(target)

func _build_feedback() -> void:
	var ripple := TorusMesh.new()
	ripple.inner_radius = 0.37
	ripple.outer_radius = 0.41
	ripple.rings = 24
	ripple.ring_segments = 6
	_splash_material = StandardMaterial3D.new()
	_splash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_splash = MeshInstance3D.new()
	_splash.mesh = ripple
	_splash.material_override = _splash_material
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_splash.hide()
	harbor.add_child(_splash)
	_impact = Label3D.new()
	_impact.font = preload("res://assets/ui_font.ttc")
	_impact.font_size = 54
	_impact.pixel_size = 0.006
	_impact.outline_size = 10
	_impact.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_impact.hide()
	harbor.add_child(_impact)

func _show_impact(point: Vector3, caption: String, color: Color) -> void:
	_impact.position = point + Vector3.UP * 1.86
	_impact.modulate = color
	_impact.text = caption
	_impact_time = 0.68
	_impact.show()

func _update_feedback(delta: float) -> void:
	_splash.visible = swimming
	if swimming:
		_wake_phase = fposmod(_wake_phase + delta * 1.35, 1.0)
		_splash.position = Vector3(player.position.x, World.WATER_LEVEL + 0.018, player.position.z)
		_splash.scale = Vector3.ONE * lerpf(0.78, 2.55, _wake_phase)
		_splash_material.albedo_color = Color(0.70, 0.97, 0.92, 0.67 * (1.0 - _wake_phase))
	if _impact_time > 0.0:
		_impact_time -= delta
		_impact.position.y += delta * 0.77
		_impact.modulate.a = clampf(_impact_time * 3.4, 0.0, 1.0)
		_impact.visible = _impact_time > 0.0

func _message(caption: String) -> void:
	_notice.text = caption
	_notice_time = 2.4

func _refresh_readout() -> void:
	var point := player.position
	var zone := "海滨街道"
	if point.z > 19.0:
		zone = "港湾水域" if swimming else "海滨沙滩"
	elif Rect2(-35, -7, 24, 14).has_point(Vector2(point.x, point.z)):
		zone = "码头广场"
	elif point.z < -23.0:
		zone = "北街区"
	_district.text = zone
	if driving:
		_status.text = "%d km/h" % roundi(absf(driving.speed) * 3.6)
	elif swimming:
		_status.text = "游泳"
	else:
		var ground_speed := Vector2(player.velocity.x, player.velocity.z).length()
		_status.text = "奔跑" if ground_speed > _movement_speed(false) + 0.1 else "步行"
	_health_bar.value = health
	_meters.visible = not driving
	_controls.text = "W / S 加速和倒车  ·  A / D 转向\n空格 手刹  ·  F 下车  ·  Alt 显示鼠标" if driving else (
		"WASD 游泳  ·  鼠标 转视角\n朝浅水区游即可上岸" if swimming else
		"WASD 移动  ·  Shift 奔跑  ·  空格 跳跃\nF 上车  ·  左键 出拳  ·  Alt 显示鼠标")
	var key := ""
	var prompt := ""
	if driving:
		var parked := absf(driving.speed) <= 2.0
		key = "F" if parked else "空格"
		prompt = "下车" if parked else "手刹"
	elif not swimming and _available_car() != null:
		key = "F"
		prompt = "驾驶车辆"
	elif zone == "码头广场":
		key = "左键"
		prompt = "与对手切磋"
	_action_key.text = key
	_hint.text = prompt
	_prompt_panel.visible = not prompt.is_empty()
	_notice.visible = _notice_time > 0.0
	aim_reticle.visible = _captured and not driving and not swimming and zone == "码头广场"
	_radar.point = Vector2(point.x, point.z)
	var heading := driving.rotation.y if driving else yaw
	_radar.forward = Vector2(-sin(heading), -cos(heading))
	_radar.driving = driving != null
	_radar.cars.clear()
	_radar.rivals.clear()
	for car in cars:
		if car != driving:
			_radar.cars.append(Vector2(car.position.x, car.position.z))
	for rival in rivals:
		if rival.health > 0:
			_radar.rivals.append(Vector2(rival.position.x, rival.position.z))
	_radar.queue_redraw()

func _hud() -> void:
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 5)
	info.add_child(label(world_title, 29, IVORY))
	_district = label("", 14, MINT)
	info.add_child(_district)
	_place(_card(info), Control.PRESET_TOP_LEFT, Vector2(24, 23), Vector2(175, 0))

	var map_panel := VBoxContainer.new()
	map_panel.add_theme_constant_override("separation", 7)
	_radar = Radar.new()
	map_panel.add_child(_radar)
	_place(_card(map_panel), Control.PRESET_TOP_RIGHT, Vector2(-222, 23), Vector2(198, 0))

	var keys := VBoxContainer.new()
	keys.add_theme_constant_override("separation", 5)
	_controls = label("", 14, IVORY)
	_controls.add_theme_constant_override("line_spacing", 6)
	keys.add_child(_controls)
	keys.add_child(label("Esc  菜单", 12, FADED))
	_place(_card(keys), Control.PRESET_BOTTOM_LEFT, Vector2(24, -120), Vector2(338, 0))

	var player_panel := VBoxContainer.new()
	player_panel.add_theme_constant_override("separation", 8)
	var nickname := label(str(character_data.get("name", "旅人")), 14, FADED)
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	player_panel.add_child(nickname)
	_status = label("", 25, IVORY)
	player_panel.add_child(_status)
	_meters = VBoxContainer.new()
	_meters.add_theme_constant_override("separation", 5)
	_health_bar = _meter(Color("#eaa999"))
	stamina_bar = _meter(MINT)
	_meters.add_child(_meter_row("生命", _health_bar))
	_meters.add_child(_meter_row("体力", stamina_bar))
	player_panel.add_child(_meters)
	_place(_card(player_panel), Control.PRESET_BOTTOM_RIGHT, Vector2(-225, -159), Vector2(201, 0))

	var action := HBoxContainer.new()
	action.add_theme_constant_override("separation", 10)
	action.alignment = BoxContainer.ALIGNMENT_CENTER
	var keycap := PanelContainer.new()
	var key_style := box(MINT, 5)
	key_style.set_content_margin_all(2.0)
	keycap.add_theme_stylebox_override("panel", key_style)
	keycap.custom_minimum_size.x = 38
	_action_key = label("", 16, CARD_COLOR)
	_action_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.add_child(_action_key)
	action.add_child(keycap)
	_hint = label("", 17, IVORY)
	action.add_child(_hint)
	_prompt_panel = _card(action)
	_place(_prompt_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-91, -92), Vector2(182, 0))
	_notice = label("", 16, GOLD)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_outline_color", CARD_COLOR)
	_notice.add_theme_constant_override("outline_size", 7)
	_place(_notice, Control.PRESET_CENTER_BOTTOM, Vector2(-235, -157), Vector2(470, 0))
	var crosshair := CenterContainer.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_reticle = Cursor.aim_reticle()
	add_child(crosshair)
	crosshair.add_child(aim_reticle)

	var dim := ColorRect.new()
	dim.color = Color("#0a1418b8")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_menu = dim
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 265
	actions.add_theme_constant_override("separation", 13)
	actions.add_child(label(world_title, 25, IVORY))
	_resume = button("继续游玩", "", _set_menu.bind(false), true)
	actions.add_child(_resume)
	var leave := button(exit_text, "chevron", _exit)
	leave.name = "HarborExitButton"
	actions.add_child(leave)
	center.add_child(_card(actions))
	dim.hide()

func _place(control: Control, preset: int, offset: Vector2, dimensions: Vector2) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(preset)
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + dimensions.x
	control.offset_bottom = offset.y + dimensions.y
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _card(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := box(CARD_COLOR, 10, Color("#48616a"))
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return panel

func _meter_row(title: String, bar: ProgressBar) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(label(title, 14, FADED))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var value := label(str(ceili(bar.value)), 14, IVORY)
	value.custom_minimum_size.x = 26
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	bar.value_changed.connect(func(amount: float): value.text = str(ceili(amount)))
	return row

func _meter(tint: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	var track := box(Color("#3e535b"), 4)
	var fill := box(tint, 4)
	track.set_content_margin_all(0)
	fill.set_content_margin_all(0)
	meter.add_theme_stylebox_override("background", track)
	meter.add_theme_stylebox_override("fill", fill)
	return meter

func _exit_tree() -> void:
	if _captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
