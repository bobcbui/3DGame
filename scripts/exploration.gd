extends "res://scripts/game_session.gd"
## Shared avatar, camera, and movement for game sessions and the movement preview.

signal jumped

const Profile := preload("res://scripts/character_profile.gd")
const RiggedAvatar = Characters.Rig
const Cursor := preload("res://scripts/game_cursor.gd")
const WindowMouseLook := preload("res://scripts/window_mouse_look.gd")
const LOCAL_AVATAR_LAYER := 2
const Locomotion := preload("res://engine/character/locomotion.gd")
const WALK_SPEED := Locomotion.WALK_SPEED
const RUN_SPEED := Locomotion.RUN_SPEED
const JUMP_WINDUP := Locomotion.JUMP_WINDUP
const LEDGE_GRACE := 0.085
@export var detailed_characters := true
@export var first_person := false
@export var world_title := ""
@export var world_subtitle := ""

var player: CharacterBody3D
var character: RiggedAvatar
var camera: Camera3D
var viewport: SubViewport
var world_cursor: Control
var aim_reticle: TextureRect
var yaw := 0.0
var pitch := 0.18
var distance := 5.5
var rotating := false:
	set(value):
		rotating = value
		if not first_person:
			Cursor.set_viewport_shape(world_cursor, Control.CURSOR_DRAG if value else Control.CURSOR_CROSS)
var stamina := 100.0
var sprint_exhausted := false
var jump_buffer := 0.0
var edge_grace := 0.0
var windup_left := 0.0
var jump_held := false
var stamina_bar: ProgressBar
var contact_marks: Array[MeshInstance3D] = []
var foot_bones: Array[int] = []
var _contact_skeleton: Skeleton3D
var _mouse_look := WindowMouseLook.new()

func _ready() -> void:
	var staged := is_loading()
	var was_processing := is_processing()
	if staged:
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
	await _initial_load_step(27, "正在创建游戏场景")
	character_data = characters.player_profile(character_data, profile_path)
	_prepare_session()
	_build_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var world_surface := SubViewportContainer.new()
	world_surface.name = "WorldViewportContainer"
	world_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_surface.stretch = true
	if first_person:
		world_surface.gui_input.connect(_capture_on_click)
	else:
		world_surface.gui_input.connect(_world_camera_input)
	add_child(world_surface)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1440, 960)
	viewport.msaa_3d = Viewport.MSAA_2X
	world_surface.add_child(viewport)
	world_cursor = Cursor.add_viewport_surface(viewport, Control.CURSOR_CROSS)
	var world := _create_world()
	await _attach_initial_world(world)
	await _initial_load_step(78, "正在准备角色与出生点")
	player = CharacterBody3D.new()
	player.floor_snap_length = 0.20
	player.position = _spawn_position()
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27 * (1.0 + (float(character_data.get("body_build", 50.0)) - 50.0) * 0.002)
	capsule.height = 1.95 * Profile.height_factor(character_data)
	collision.shape = capsule
	collision.position.y = 0.025 + capsule.height * 0.5
	player.add_child(collision)
	world.add_child(player)
	character = _spawn_avatar(player, character_data, PI, _local_avatar_mask())
	if not first_person:
		_build_foot_contacts(world)
	camera = Camera3D.new()
	camera.fov = 72 if first_person else 55
	camera.far = 340 if first_person else 160
	world.add_child(camera)
	if first_person:
		camera.set_cull_mask_value(LOCAL_AVATAR_LAYER, false)
		pitch = 0.0
	await _initial_load_step(88, "正在初始化游戏界面")
	_hud()
	if first_person and not staged:
		_set_pointer_capture(true)
	_update_camera(1.0)
	_finish_session_setup()
	if staged:
		set_process(was_processing)
		set_physics_process(true)
		set_process_input(true)
	initial_content_built = true
	initial_content_ready.emit()

func _prepare_session() -> void:
	pass

func _spawn_avatar(parent: Node3D, data: Dictionary, facing: float, layer_mask := 1) -> RiggedAvatar:
	return characters.spawn(parent, data, facing, layer_mask, detailed_characters, parent == player)

func _local_avatar_mask() -> int:
	return (1 << (LOCAL_AVATAR_LAYER - 1)) if first_person else 1

func _finish_session_setup() -> void:
	pass

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(44, "正在生成地图与碰撞")
	viewport.add_child(world)

func _initial_load_step(percent: float, detail: String) -> void:
	if is_loading():
		await loading_screen.stage(percent, detail)

func is_loading() -> bool:
	return is_instance_valid(loading_screen)

func reveal_loaded_world() -> void:
	var cover := loading_screen
	await cover.stage(94, "正在准备落点与首帧画面")
	for frame in 36:
		await get_tree().physics_frame
		if _loading_landing_ready():
			break
	_update_camera(1.0)
	await cover.stage(100, "加载完成")
	loading_screen = null
	cover.hide()
	cover.queue_free()
	_loading_visibility_changed()

func _loading_landing_ready() -> bool:
	return player.is_on_floor()

func _loading_visibility_changed() -> void:
	if first_person:
		_set_pointer_capture(not is_loading() and (DisplayServer.get_name() == "headless" or get_window().has_focus()))

func _create_world() -> Node3D:
	return Node3D.new()

func _spawn_position() -> Vector3:
	return Vector3(0, 0.4, 3)

func _movement_limit() -> float:
	return 62.0

func _within_movement_bounds(position: Vector3) -> bool:
	var limit := _movement_limit()
	return absf(position.x) <= limit and absf(position.z) <= limit

func _build_foot_contacts(world: Node3D) -> void:
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(0.32, 0.40)
	for i in 2:
		var mark := MeshInstance3D.new()
		mark.mesh = footprint
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://assets/foot_contact.gdshader")
		mark.material_override = shade
		world.add_child(mark)
		contact_marks.append(mark)

func _hud() -> void:
	var title_box := VBoxContainer.new()
	title_box.position = Vector2(40, 36)
	title_box.add_child(display_label("牛马宇宙", 12, Color("f9efd5")))
	title_box.add_child(label(world_title, 29, Color.WHITE))
	title_box.add_child(label(world_subtitle, 13, Color("e0eadc")))
	for l in title_box.get_children():
		l.add_theme_color_override("font_shadow_color", Color(0.06, 0.18, 0.22, 0.65))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
	add_child(title_box)
	var exit_button: Button = button(exit_text + "  /  Esc", "chevron", _exit, true)
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_button.position = Vector2(-218, 35)
	exit_button.size = Vector2(180, 46)
	add_child(exit_button)
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", box(Color(0.06, 0.14, 0.19, 0.70), 12))
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(35, -126)
	var camera_help := "移动鼠标观察    左键重新锁定视角" if first_person else "右键拖动视角    滚轮缩放"
	var instructions: Label = label("W A S D  行走    Shift  奔跑    空格轻点小跳 / 按住高跳\n%s    Esc  %s" % [camera_help, exit_text], 13, Color("f4efdd"))
	instructions.add_theme_constant_override("line_spacing", 10)
	help.add_child(instructions)
	add_child(help)
	var health := VBoxContainer.new()
	health.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	health.position = Vector2(-155, -90)
	health.size.x = 310
	var character_name: Label = label(character_data.get("name", "旅人"), 14, Color.WHITE)
	character_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	character_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	health.add_child(character_name)
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(310, 8)
	stamina_bar.show_percentage = false
	stamina_bar.value = 100
	var bar_background = box(Color("354e4a"), 4)
	bar_background.set_content_margin_all(0)
	stamina_bar.add_theme_stylebox_override("background", bar_background)
	var fill = box(Color("b7dc8a"), 4)
	fill.set_content_margin_all(0)
	stamina_bar.add_theme_stylebox_override("fill", fill)
	health.add_child(stamina_bar)
	var stamina_caption := label("体力", 11, Color("e2e9ce"))
	stamina_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for hud_label in [character_name, stamina_caption]:
		hud_label.add_theme_color_override("font_outline_color", Color(0.05, 0.13, 0.18, 0.85))
		hud_label.add_theme_constant_override("outline_size", 4)
	health.add_child(stamina_caption)
	add_child(health)
	var crosshair_area := CenterContainer.new()
	crosshair_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if first_person:
		aim_reticle = Cursor.aim_reticle()
		crosshair_area.add_child(aim_reticle)
	else:
		var crosshair := label("·", 24, Color(1, 1, 1, 0.85))
		crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair_area.add_child(crosshair)
	add_child(crosshair_area)

func _input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventKey and event.physical_keycode == KEY_SPACE and not event.echo:
		if event.pressed:
			jump_buffer = 0.12
		else:
			jump_held = false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_exit()
		return
	if first_person:
		_first_person_input(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		rotating = false
	if event is InputEventMouseMotion and rotating:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, -0.15, 0.75)

func _world_camera_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				rotating = true
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(2.7, distance - 0.4)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(10, distance + 0.4)

func _first_person_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == _pointer_capture_mode():
		_apply_mouse_look(_mouse_look.motion_from_event(event))

func _process(delta: float) -> void:
	if not is_loading():
		var motion := _mouse_look.sample_window_motion(get_window(), delta)
		if not motion.is_zero_approx():
			_apply_mouse_look(motion)

func _apply_mouse_look(motion: Vector2) -> void:
	yaw -= motion.x * 0.003
	pitch = clampf(pitch - motion.y * 0.003, -1.45, 1.45)

func _capture_on_click(event: InputEvent) -> void:
	if not is_loading() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_set_pointer_capture(true)

func _set_pointer_capture(captured: bool) -> void:
	Cursor.set_viewport_shape(world_cursor, Control.CURSOR_CROSS if captured else Control.CURSOR_ARROW)
	_mouse_look.set_released(not captured)
	if is_instance_valid(aim_reticle):
		aim_reticle.visible = captured

func _pointer_capture_mode() -> Input.MouseMode:
	return _mouse_look.lock_mode()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		rotating = false
		if first_person:
			_set_pointer_capture(false)

func _physics_process(delta: float) -> void:
	if is_loading():
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		player.velocity.y = -1.0 if player.is_on_floor() else maxf(-12.0, player.velocity.y - 20.0 * delta)
		player.move_and_slide()
		return
	var axis := _movement_axis()
	var stamina_limited := _uses_sprint_stamina()
	if stamina_limited and stamina >= 20.0:
		sprint_exhausted = false
	var running := _sprint_held() and (not stamina_limited or not sprint_exhausted) and not axis.is_zero_approx() and _can_sprint()
	var speed := _movement_speed(running)
	if stamina_limited:
		stamina = clampf(stamina + (-22.0 if running else 14.0) * delta, 0, 100)
		stamina_bar.value = stamina
		if stamina <= 0.0:
			sprint_exhausted = true
	var direction := _movement_direction(axis, delta)
	var horizontal := Vector2(player.velocity.x, player.velocity.z)
	var acceleration := _movement_acceleration(not direction.is_zero_approx())
	horizontal = horizontal.move_toward(Vector2(direction.x, direction.z) * speed, acceleration * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.y
	_update_jump(delta)
	player.move_and_slide()
	if player.position.y < _minimum_movement_height() or not _within_movement_bounds(player.position):
		player.position = _spawn_position() + Vector3.UP * 1.6
		player.velocity = Vector3.ZERO
		windup_left = 0.0
		edge_grace = 0.0
		jump_buffer = 0.0
		jump_held = false
	var actual := player.get_real_velocity()
	var ground_speed := Vector2(actual.x, actual.z).length()
	var previous_yaw := character.rotation.y
	if first_person:
		character.rotation.y = yaw + PI
	elif ground_speed > 0.1 and _face_movement():
		character.rotation.y = lerp_angle(previous_yaw, atan2(actual.x, actual.z), 1.0 - exp(-13.0 * delta))
	var turn_rate := angle_difference(previous_yaw, character.rotation.y) / delta
	_animate_player(delta,ground_speed,turn_rate)
	if not first_person:
		_update_foot_contacts()
	_update_camera(delta)

func _animate_player(delta: float, ground_speed: float, turn_rate: float) -> void:
	var grounded := player.is_on_floor()
	var floor_normal := player.get_floor_normal() if grounded else Vector3.UP
	var crouch := 1.0 - windup_left / JUMP_WINDUP if windup_left > 0.0 else 0.0
	character.animate(delta, ground_speed, grounded, player.velocity.y, turn_rate, crouch, floor_normal)

func _face_movement() -> bool:
	return true

func _minimum_movement_height() -> float:
	return -8.0

func _movement_direction(axis: Vector2, _delta: float) -> Vector3:
	return Vector3(axis.x, 0, axis.y).rotated(Vector3.UP, yaw)

func _movement_axis() -> Vector2:
	return Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()

func _sprint_held() -> bool:
	return Input.is_physical_key_pressed(KEY_SHIFT)

func _can_sprint() -> bool:
	return true

func _uses_sprint_stamina() -> bool:
	return true

func _movement_speed(running: bool) -> float:
	return RUN_SPEED if running else WALK_SPEED

func _movement_acceleration(directed: bool) -> float:
	if player.is_on_floor():
		return 19.0 if directed else 22.0
	return 7.5 if directed else 1.8

func _update_foot_contacts() -> void:
	var bones: Skeleton3D = character.skeleton
	# A new body or hair base may replace the rig without replacing the player.
	if bones != _contact_skeleton:
		_contact_skeleton = bones
		foot_bones.assign([bones.find_bone("J_Bip_L_Foot"), bones.find_bone("J_Bip_R_Foot")])
	var space := player.get_world_3d().direct_space_state
	for i in contact_marks.size():
		var shoe := bones.global_transform * bones.get_bone_global_pose(foot_bones[i])
		var sole := shoe * Vector3(0.0, -bones.get_bone_global_rest(foot_bones[i]).origin.y, -0.035)
		var ray := PhysicsRayQueryParameters3D.create(sole + Vector3.UP * 0.13, sole + Vector3.DOWN * 0.29)
		ray.exclude = [player.get_rid()]
		var hit := space.intersect_ray(ray)
		var mark := contact_marks[i]
		mark.visible = not hit.is_empty()
		if mark.visible:
			var normal: Vector3 = hit.normal
			var facing := shoe.basis.z.slide(normal).normalized()
			if facing.length_squared() < 0.8:
				facing = bones.global_basis.z.slide(normal).normalized()
			mark.global_transform = Transform3D(Basis(normal.cross(facing), normal, facing), hit.position + normal * 0.006)
			var height_above := sole.y - float(hit.position.y)
			mark.material_override.set_shader_parameter("strength", 0.24 * (1.0 - smoothstep(0.015, 0.20, height_above)))

func _update_jump(delta: float) -> void:
	if player.is_on_floor():
		edge_grace = LEDGE_GRACE
	else:
		edge_grace = maxf(0.0, edge_grace - delta)
	var starting_jump := jump_buffer > 0.0 and edge_grace > 0.0 and windup_left <= 0.0
	if starting_jump:
		windup_left = 0.0 if first_person else JUMP_WINDUP
		jump_buffer = 0.0
		jump_held = Input.is_physical_key_pressed(KEY_SPACE)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if starting_jump or windup_left > 0.0:
		windup_left = maxf(0.0, windup_left - delta)
		if windup_left <= 0.0:
			player.velocity.y = Locomotion.TAKEOFF_SPEED
			edge_grace = 0.0
			jumped.emit()
			return
	if not player.is_on_floor():
		player.velocity.y = Locomotion.jump_velocity(player.velocity.y, jump_held, delta)

func _update_camera(delta: float) -> void:
	if first_person:
		var eye_height := character.eye_y * character.model.scale.y * character.scale.y
		camera.global_position = player.global_position + Vector3.UP * eye_height
		camera.rotation = Vector3(pitch, yaw, 0)
		return
	var target := player.global_position + Vector3.UP * 1.4 * Profile.height_factor(character_data)
	var desired := target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var ray := PhysicsRayQueryParameters3D.create(target, desired)
	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = hit.position + hit.normal * 0.3
	camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-9 * delta))
	camera.look_at(target)

func _exit() -> void:
	if self == get_tree().current_scene:
		get_tree().quit()
		return
	if is_queued_for_deletion():
		return
	queue_free()
	exit_requested.emit()

func _exit_tree() -> void:
	if first_person:
		_mouse_look.set_released(true)
