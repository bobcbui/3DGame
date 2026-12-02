extends "res://scripts/exploration.gd"

const CargoShip := preload("res://games/shooter/cargo_ship.gd")
const LowerBody := preload("res://games/shooter/shooter_lower_body.gd")
const Viewmodel := preload("res://games/shooter/shooter_viewmodel.gd")
const Target := preload("res://games/shooter/shooter_target.gd")
const MAGAZINE_CAPACITY := 24
const SHOT_INTERVAL := 0.135
const RELOAD_TIME := 1.16
const WALK_PACE := 3.55
const AIM_PACE := 2.20
const GROUND_ACCELERATION := 32.0
const GROUND_BRAKING := 40.0
const HIP_FOV := 72.0
const AIM_FOV := 56.0
const HIP_SENSITIVITY := 0.003
const HIP_PROJECTION := tan(deg_to_rad(HIP_FOV * 0.5))
const HIP_KICK := 0.011
const AIM_KICK := 0.006
const KICK_LIMIT := 0.024
const HIT_FEEDBACK_TIME := 0.21
const SHOT_RANGE := 96.0
const WEAPON_CLEARANCE := 1.10
const DOWNWARD_EYE_LEAN := 0.44
const WORLD_GEOMETRY_LAYER := 1
const HUD_BASE := Color(0.08, 0.15, 0.18, 0.89)
const HUD_EDGE := Color("59757b")
const HUD_TEAL := Color("b1d4d1")
const HUD_GOLD := Color("f9c978")

enum Cue { FIRE, HIT, EMPTY }

var viewmodel: Viewmodel
var lower_body: Array[MeshInstance3D] = []
var rounds := MAGAZINE_CAPACITY
var reserve_rounds := 96
var reload_left := 0.0
var target_hits := 0
var aiming := false
var pointer_captured := false

var _trigger_held := false
var _shot_queued := false
var _shot_left := 0.0
var _hit_left := 0.0
var _view_kick := 0.0
var _aim_feedback: AimFeedback
var _ammo: Label
var _status: Label
var _reload_progress: ProgressBar
var _targets_hit: Label
var _release_hint: PanelContainer
var _pointer_actions: HBoxContainer
var _fire_cue: AudioStreamPlayer
var _hit_cue: AudioStreamPlayer
var _empty_cue: AudioStreamPlayer

func _create_world() -> Node3D:
	var ship := CargoShip.new()
	var targets := Node3D.new()
	targets.name = "TrainingTargets"
	ship.add_child(targets)
	var sites := [Vector3(2, 1.55, 10.6), Vector3(-2.85, 1.68, 3.85), Vector3(4.6, 1.96, -11.0)]
	for slot in sites.size():
		var target := Target.new()
		target.name = "Target%02d" % (slot + 1)
		target.position = sites[slot]
		targets.add_child(target)
	return ship

func _spawn_position() -> Vector3:
	return CargoShip.SPAWN_POSITION

func _hud() -> void:
	character.motion.idle_foot_offset = Vector2(0.087, 0.26)
	lower_body = LowerBody.mount(character)
	viewmodel = Viewmodel.new()
	viewmodel.name = "FirstPersonViewmodel"
	add_child(viewmodel)
	viewmodel.equip(character.settings)
	_fire_cue = _make_cue(Cue.FIRE)
	_hit_cue = _make_cue(Cue.HIT)
	_empty_cue = _make_cue(Cue.EMPTY)
	_empty_cue.name = "EmptyClick"

	var title := _card()
	var title_rows := VBoxContainer.new()
	title_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_rows.add_child(label(world_title, 25))
	_targets_hit = label("", 13, HUD_TEAL)
	title_rows.add_child(_targets_hit)
	title.add_child(title_rows)
	_place(title, Vector2.ZERO, Vector2(30, 28), Vector2(176, 70))

	_release_hint = _card()
	_release_hint.name = "ShooterReleaseHint"
	var hint := label("Esc  释放鼠标", 13, HUD_TEAL)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_release_hint.add_child(hint)
	_place(_release_hint, Vector2.RIGHT, Vector2(-162, 28), Vector2(132, 40))

	_pointer_actions = HBoxContainer.new()
	_pointer_actions.add_theme_constant_override("separation", 8)
	_pointer_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var resume := button("继续射击", "frame", _set_pointer_capture.bind(true), true)
	resume.name = "ShooterResumeButton"
	resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pointer_actions.add_child(resume)
	var exit_button := button(exit_text, "chevron", _exit, true)
	exit_button.name = "ShooterExitButton"
	exit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pointer_actions.add_child(exit_button)
	_place(_pointer_actions, Vector2.RIGHT, Vector2(-300, 28), Vector2(270, 40))

	var controls := _card()
	var movement := VBoxContainer.new()
	movement.mouse_filter = Control.MOUSE_FILTER_IGNORE
	movement.add_theme_constant_override("separation", 5)
	movement.add_child(label("WASD 移动    Shift 冲刺    空格跳跃", 14))
	movement.add_child(label("左键射击    按住右键瞄准    R 换弹", 14, HUD_TEAL))
	stamina_bar = _meter("SprintStamina", Color("83bcae"))
	stamina_bar.value = 100.0
	movement.add_child(stamina_bar)
	controls.add_child(movement)
	_place(controls, Vector2.DOWN, Vector2(30, -114), Vector2(306, 84))

	var ammo_panel := _card()
	var ammo_column := VBoxContainer.new()
	ammo_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_column.add_theme_constant_override("separation", 1)
	ammo_column.add_child(label("训练卡宾", 13, HUD_TEAL))
	_ammo = display_label("", 30)
	_ammo.name = "Ammunition"
	ammo_column.add_child(_ammo)
	_status = label("", 13, HUD_GOLD)
	_status.name = "WeaponStatus"
	ammo_column.add_child(_status)
	_reload_progress = _meter("ReloadProgress", HUD_GOLD)
	ammo_column.add_child(_reload_progress)
	ammo_panel.add_child(ammo_column)
	_place(ammo_panel, Vector2.RIGHT, Vector2(-206, 79), Vector2(176, 103))

	var crosshair := CenterContainer.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aim_feedback = AimFeedback.new()
	aim_reticle = _aim_feedback
	crosshair.add_child(_aim_feedback)
	add_child(crosshair)
	_update_ammo()

func _meter(label_name: String, tint: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.name = label_name
	meter.show_percentage = false
	meter.custom_minimum_size.y = 4.0
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := box(Color("283e45"), 2)
	background.set_content_margin_all(0.0)
	meter.add_theme_stylebox_override("background", background)
	var fill := box(tint, 2)
	fill.set_content_margin_all(0.0)
	meter.add_theme_stylebox_override("fill", fill)
	return meter

func _card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", box(HUD_BASE, 8, HUD_EDGE))
	return panel

func _place(control: Control, anchor: Vector2, origin: Vector2, extent: Vector2) -> void:
	add_child(control)
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = origin.x
	control.offset_top = origin.y
	control.offset_right = origin.x + extent.x
	control.offset_bottom = origin.y + extent.y

func _set_pointer_capture(captured: bool) -> void:
	pointer_captured = captured
	super._set_pointer_capture(captured)
	if not captured:
		_trigger_held = false
		_shot_queued = false
		aiming = false
		_view_kick = 0.0
		_hit_left = 0.0
		if is_instance_valid(camera):
			_update_look()
		if is_instance_valid(_aim_feedback):
			_aim_feedback.reset()
		jump_buffer = 0.0
		jump_held = false
		windup_left = 0.0
		if is_instance_valid(player):
			player.velocity.x = 0.0
			player.velocity.z = 0.0
	if is_instance_valid(_release_hint):
		_release_hint.visible = captured
		_pointer_actions.visible = not captured
	if is_instance_valid(_status):
		_update_ammo()

func _input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventKey:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				if pointer_captured:
					_set_pointer_capture(false)
				else:
					_exit()
			return
		if not pointer_captured and (key == KEY_SPACE or event.physical_keycode == KEY_SPACE):
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _capture_on_click(event: InputEvent) -> void:
	if not pointer_captured:
		super._capture_on_click(event)

func _first_person_input(event: InputEvent) -> void:
	if not pointer_captured:
		return
	if event is InputEventMouseMotion:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_trigger_held = event.pressed and reload_left <= 0.0
				if _trigger_held:
					_shot_queued = true
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				aiming = event.pressed
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_R:
			_start_reload()
			get_viewport().set_input_as_handled()

func _apply_mouse_look(motion: Vector2) -> void:
	# Keep small corrections near the sight consistent on screen as the lens zooms.
	var sensitivity := HIP_SENSITIVITY * tan(deg_to_rad(camera.fov * 0.5)) / HIP_PROJECTION
	yaw = wrapf(yaw - motion.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - motion.y * sensitivity, -1.45, 1.45)
	_update_look()
	viewmodel.look_moved(motion)

func _movement_direction(axis: Vector2, delta: float) -> Vector3:
	return super._movement_direction(axis, delta) if pointer_captured else Vector3.ZERO

func _can_sprint() -> bool:
	return pointer_captured and not aiming and reload_left <= 0.0 and _shot_left <= 0.0 \
		and not (_trigger_held or _shot_queued)

func _movement_speed(running: bool) -> float:
	if aiming and reload_left <= 0.0:
		return AIM_PACE
	return RUN_SPEED if running else WALK_PACE

func _movement_acceleration(directed: bool) -> float:
	if not player.is_on_floor():
		return super._movement_acceleration(directed)
	return GROUND_ACCELERATION if directed else GROUND_BRAKING

func _update_camera(delta: float) -> void:
	super._update_camera(delta)
	var lean := smoothstep(0.63, 1.30, -pitch) * DOWNWARD_EYE_LEAN
	if lean > 0.0:
		var origin := camera.global_position
		var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		var clearance := camera.near + 0.04
		var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * (lean + clearance), WORLD_GEOMETRY_LAYER)
		query.exclude = [player.get_rid()]
		var cover := player.get_world_3d().direct_space_state.intersect_ray(query)
		if not cover.is_empty():
			lean = maxf(0.0, origin.distance_to(cover.position) - clearance)
		camera.global_position += forward * lean
	_update_look()

func _update_look() -> void:
	camera.rotation = Vector3(clampf(pitch + _view_kick, -1.45, 1.45), yaw, 0.0)

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	_view_kick *= exp(-delta * 21.0)
	super._physics_process(delta)
	_step_weapon(delta)
	var movement := player.get_real_velocity()
	var horizontal := Vector2(movement.x, movement.z).length()
	var zoom := aiming and reload_left <= 0.0
	var reloading := 1.0 - reload_left / RELOAD_TIME if reload_left > 0.0 else 0.0
	_reload_progress.value = reloading * 100.0
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and not sprint_exhausted \
		and _can_sprint() and horizontal > WALK_PACE + 0.9
	viewmodel.animate(delta, horizontal, player.is_on_floor(), sprinting, zoom, reloading, _weapon_obstruction(), -pitch)
	camera.fov = lerpf(HIP_FOV, AIM_FOV, viewmodel.aim_weight)
	var hip_opacity := (1.0 - smoothstep(0.34, 0.985, viewmodel.aim_weight)) * (0.45 if reload_left > 0.0 else 1.0)
	var hit_opacity := smoothstep(0.0, HIT_FEEDBACK_TIME * 0.67, _hit_left)
	var movement_gap := clampf(horizontal / RUN_SPEED, 0.0, 1.0) * 4.0
	var recoil_gap := clampf(_view_kick / HIP_KICK, 0.0, 1.0) * 4.0
	_aim_feedback.update_feedback(delta, movement_gap + recoil_gap, hip_opacity, hit_opacity)

func _step_weapon(delta: float) -> void:
	_shot_left = maxf(0.0, _shot_left - delta)
	_hit_left = maxf(0.0, _hit_left - delta)
	if reload_left > 0.0:
		reload_left = maxf(0.0, reload_left - delta)
		if reload_left == 0.0:
			var moved := mini(MAGAZINE_CAPACITY - rounds, reserve_rounds)
			rounds += moved
			reserve_rounds -= moved
			_update_ammo()
		return
	if pointer_captured and (_shot_queued or _trigger_held) and _shot_left == 0.0:
		var pressed := _shot_queued
		_shot_queued = false
		if rounds > 0:
			_fire()
		elif reserve_rounds > 0:
			_start_reload()
		else:
			if pressed:
				_empty_cue.play()
			_trigger_held = false

func _fire() -> void:
	rounds -= 1
	_shot_left = SHOT_INTERVAL
	viewmodel.fire()
	_fire_cue.play()
	var hit := _trace_sight(SHOT_RANGE, WORLD_GEOMETRY_LAYER | Target.COLLISION_LAYER)
	var target := hit.get("collider") as Target
	if target != null and target.hit():
		target_hits += 1
		_hit_left = HIT_FEEDBACK_TIME
		_hit_cue.play()
	# The shot uses the sight line the player saw before this kick.
	_view_kick = minf(_view_kick + lerpf(HIP_KICK, AIM_KICK, viewmodel.aim_weight), KICK_LIMIT)
	_update_look()
	_update_ammo()

func _trace_sight(distance: float, layers: int) -> Dictionary:
	var origin := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * distance, layers)
	ray.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(ray)

func _weapon_obstruction() -> float:
	var hit := _trace_sight(WEAPON_CLEARANCE, WORLD_GEOMETRY_LAYER)
	if hit.is_empty():
		return 0.0
	return 1.0 - smoothstep(0.52, WEAPON_CLEARANCE, camera.global_position.distance_to(hit.position))

func _start_reload() -> void:
	if reload_left > 0.0 or rounds == MAGAZINE_CAPACITY or reserve_rounds <= 0:
		return
	reload_left = RELOAD_TIME
	_shot_queued = false
	_trigger_held = false
	_update_ammo()

func _update_ammo() -> void:
	_ammo.text = "%02d / %02d" % [rounds, reserve_rounds]
	_ammo.add_theme_color_override("font_color", HUD_GOLD if rounds <= 4 else INK)
	_targets_hit.text = "靶牌命中  %02d" % target_hits
	_reload_progress.visible = reload_left > 0.0
	if not pointer_captured:
		_status.text = "左键锁定视角"
	elif reload_left > 0.0:
		_status.text = "正在换弹"
	elif rounds == 0 and reserve_rounds == 0:
		_status.text = "弹药已耗尽"
	elif rounds == 0:
		_status.text = "弹匣已空 · R 换弹"
	else:
		_status.text = "R 换弹" if reserve_rounds > 0 else "无备用弹药"

func _make_cue(cue: Cue) -> AudioStreamPlayer:
	var sample_rate := 16000
	var samples: int = [990, 1280, 740][cue]
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 417
	for sample in samples:
		var seconds := float(sample) / float(sample_rate)
		var noise := rng.randf_range(-1.0, 1.0)
		var strength := 0.0
		match cue:
			Cue.FIRE:
				strength = (noise * 0.62 + sin(TAU * seconds * 117.0) * 0.38) * exp(-seconds * 72.0)
			Cue.HIT:
				strength = sin(TAU * seconds * 890.0) * exp(-seconds * 45.0) * 0.42
			Cue.EMPTY:
				strength = (noise * 0.30 + sin(TAU * seconds * 640.0) * 0.70) * exp(-seconds * 180.0)
		pcm.encode_s16(sample * 2, roundi(strength * 25500.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = pcm
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = -12.0 if cue == Cue.FIRE else -14.0
	add_child(audio)
	return audio

class AimFeedback extends TextureRect:
	const BASE_GAP := 5.0
	const TICK_LENGTH := 5.0
	const INK := Color("f6f6e8")
	const EDGE := Color("15272c")
	const HIT := Color("ffcc79")
	const AXES := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	const CORNERS := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var gap := BASE_GAP
	var hit_flash := 0.0
	var _hip_opacity := 1.0

	func _init() -> void:
		name = "GameAimReticle"
		custom_minimum_size = Vector2(44.0, 44.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func update_feedback(delta: float, extra_gap: float, hip_opacity: float, hit_opacity: float) -> void:
		var updated_gap := lerpf(gap, BASE_GAP + extra_gap, 1.0 - exp(-delta * 22.0))
		_set_feedback(updated_gap, hip_opacity, hit_opacity)

	func reset() -> void:
		_set_feedback(BASE_GAP, 1.0, 0.0)

	func _set_feedback(updated_gap: float, hip_opacity: float, hit_opacity: float) -> void:
		if is_equal_approx(gap, updated_gap) and _hip_opacity == hip_opacity and hit_flash == hit_opacity:
			return
		gap = updated_gap
		_hip_opacity = hip_opacity
		hit_flash = hit_opacity
		modulate.a = maxf(hip_opacity, hit_opacity)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		if _hip_opacity > 0.0:
			var opacity := _hip_opacity / modulate.a
			draw_circle(center, 2.0, Color(EDGE, opacity), true, -1.0, true)
			draw_circle(center, 0.9, Color(INK, opacity), true, -1.0, true)
			for axis: Vector2 in AXES:
				var start := center + axis * gap
				_tick(start, start + axis * TICK_LENGTH, INK, opacity)
		if hit_flash > 0.0:
			for corner: Vector2 in CORNERS:
				_tick(center + corner * 5.0, center + corner * 10.0, HIT, hit_flash / modulate.a)

	func _tick(start: Vector2, finish: Vector2, color: Color, opacity: float) -> void:
		draw_line(start, finish, Color(EDGE, opacity * 0.92), 3.3, true)
		draw_line(start, finish, Color(color, opacity), 1.55, true)
