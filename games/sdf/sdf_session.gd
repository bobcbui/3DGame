extends "res://scripts/game_session.gd"
## Playable, model-free SDF variant of the island personal-space game.

signal jumped

const Profile := preload("res://scripts/character_profile.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const Island := preload("res://games/sdf/sdf_island.gd")
const SdfAvatar := preload("res://games/sdf/sdf_avatar.gd")

const WALK_SPEED := 4.35
const RUN_SPEED := 7.15
const GRAVITY := 22.0
const JUMP_SPEED := 7.1
const IVORY := Color("#fff3dd")
const GOLD := Color("#f1d292")
const MINT := Color("#a9deca")

@export var world_title := "我的空间 · SDF 版"

var world: Island
var player: CharacterBody3D
var avatar: SdfAvatar
var camera: Camera3D
var viewport: SubViewport
var _world_surface: SubViewportContainer
var _map_panel: PanelContainer
var _map: IslandRadar
var _status: Label
var _prompt: Label
var _notice: Label
var _notice_until := 0
var _interactable: Dictionary
var _yaw := 0.0
var _pitch := 0.23
var _distance := 7.2
var _dragging := false
var _jump_buffer := 0.0
var _time := 0.0

class IslandRadar extends Control:
	var player_point := Vector2(0.5, 0.72)
	var map_open := false

	func _draw() -> void:
		var bounds := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		draw_rect(bounds, Color("#315c5b"), true)
		for i in 8:
			var a := Vector2(bounds.position.x, bounds.position.y + bounds.size.y * float(i) / 8.0)
			var b := Vector2(bounds.end.x, a.y)
			draw_line(a, b, Color("#d6dfca24"), 1.0)
			var c := Vector2(bounds.position.x + bounds.size.x * float(i) / 8.0, bounds.position.y)
			var d := Vector2(c.x, bounds.end.y)
			draw_line(c, d, Color("#d6dfca24"), 1.0)
		var coast := PackedVector2Array([
			Vector2(bounds.position.x + bounds.size.x * 0.18, bounds.position.y + bounds.size.y * 0.58),
			Vector2(bounds.position.x + bounds.size.x * 0.22, bounds.position.y + bounds.size.y * 0.38),
			Vector2(bounds.position.x + bounds.size.x * 0.39, bounds.position.y + bounds.size.y * 0.22),
			Vector2(bounds.position.x + bounds.size.x * 0.61, bounds.position.y + bounds.size.y * 0.23),
			Vector2(bounds.position.x + bounds.size.x * 0.80, bounds.position.y + bounds.size.y * 0.40),
			Vector2(bounds.position.x + bounds.size.x * 0.82, bounds.position.y + bounds.size.y * 0.63),
			Vector2(bounds.position.x + bounds.size.x * 0.65, bounds.position.y + bounds.size.y * 0.81),
			Vector2(bounds.position.x + bounds.size.x * 0.38, bounds.position.y + bounds.size.y * 0.82),
			Vector2(bounds.position.x + bounds.size.x * 0.18, bounds.position.y + bounds.size.y * 0.58),
		])
		draw_colored_polygon(coast, Color("#84a879"))
		draw_polyline(coast, Color("#d1c09b"), 2.5, true)
		var gate := Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y + bounds.size.y * 0.5)
		var road := PackedVector2Array([gate, Vector2(gate.x + 1, bounds.position.y + bounds.size.y * 0.61),
			Vector2(gate.x - 2, bounds.position.y + bounds.size.y * 0.70),
			Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y + bounds.size.y * 0.80)])
		draw_polyline(road, Color("#ebd9b5"), 2.1, true)
		draw_rect(Rect2(gate - Vector2(8, 8), Vector2(16, 16)), Color("#cfb47b"), true)
		draw_circle(bounds.position + bounds.size * player_point, 5.0, Color("#eaf4db"))
		draw_arc(bounds.position + bounds.size * player_point, 8.0, 0.0, TAU, 32, Color("#54c8b7"), 1.5, true)

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if character_data.is_empty():
		character_data = Profile.defaults()
	else:
		character_data = Profile.validate(character_data)
	if is_loading():
		await _stage(3.0, "正在创建独立的 SDF 游戏场景")
	_build_theme()
	_build_viewport()
	world = Island.new()
	world.name = "SDFGeneratedIsland"
	viewport.add_child(world)
	world.progress_changed.connect(_world_progress)
	if is_loading():
		await world.build(true)
	else:
		world.build(false)
	if is_loading():
		await _stage(89.0, "正在创建 SDF 人物与碰撞体")
	_build_player()
	_build_camera()
	_build_hud()
	if is_loading():
		await _stage(97.0, "正在准备城堡入口与游戏界面")
	_update_camera(1.0)
	initial_content_built = true
	initial_content_ready.emit()
	if not is_loading():
		set_process(true)
		set_physics_process(true)
		set_process_input(true)

func is_loading() -> bool:
	return is_instance_valid(loading_screen)

func reveal_loaded_world() -> void:
	var cover := loading_screen
	if cover != null:
		await cover.stage(98.0, "正在检查出生点与碰撞")
	for frame in 36:
		await get_tree().physics_frame
		if player != null and player.is_on_floor():
			break
	_update_camera(1.0)
	if cover != null:
		await cover.stage(100.0, "加载完成")
	loading_screen = null
	if cover != null:
		cover.hide()
		cover.queue_free()
	set_process(true)
	set_physics_process(true)
	set_process_input(true)

func _stage(percent: float, detail: String) -> void:
	if is_loading():
		await loading_screen.stage(percent, detail)

func _world_progress(percent: float, detail: String) -> void:
	if is_loading():
		loading_screen.update_progress(percent, detail)

func _build_viewport() -> void:
	_world_surface = SubViewportContainer.new()
	_world_surface.name = "SdfWorldViewportContainer"
	_world_surface.stretch = true
	_world_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_surface.gui_input.connect(_world_input)
	add_child(_world_surface)
	viewport = SubViewport.new()
	viewport.name = "SdfWorldViewport"
	viewport.own_world_3d = true
	viewport.size = Vector2i(1440, 960)
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_world_surface.add_child(viewport)
	Cursor.add_viewport_surface(viewport, Control.CURSOR_CROSS)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "SdfPlayer"
	player.position = world.player_spawn()
	player.floor_snap_length = 0.26
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.82
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	player.add_child(collider)
	world.add_child(player)
	avatar = SdfAvatar.new()
	avatar.name = "SdfUnifiedAvatar"
	avatar.build(character_data)
	player.add_child(avatar)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "SdfThirdPersonCamera"
	camera.fov = 55.0
	camera.far = 170.0
	camera.current = true
	world.add_child(camera)

func _build_hud() -> void:
	var title := VBoxContainer.new()
	title.position = Vector2(30, 24)
	title.add_child(display_label("牛马宇宙 · 无模型文件", 12, GOLD))
	title.add_child(display_label(world_title, 25, IVORY))
	title.add_child(label("地形、城堡、家具、角色和道具均由 SDF 运行时生成", 13, Color("#e1e8dc")))
	add_child(title)
	var exit_button := button("返回大厅  ·  Esc", "chevron", _exit)
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_button.position = Vector2(-205, 24)
	exit_button.size = Vector2(176, 42)
	add_child(exit_button)
	var mission := PanelContainer.new()
	mission.name = "SdfIslandMission"
	mission.position = Vector2(30, 120)
	mission.add_theme_stylebox_override("panel", box(Color("#142933dd"), 13, Color("#bdcbab")))
	var mission_label := label("湖心岛 · 城堡\n第一个目标：推开外门，进入大厅", 15, IVORY)
	mission_label.add_theme_constant_override("line_spacing", 4)
	mission.add_child(mission_label)
	add_child(mission)
	_map_panel = PanelContainer.new()
	_map_panel.name = "SdfIslandMap"
	_map_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map_panel.position = Vector2(-252, 78)
	_map_panel.custom_minimum_size = Vector2(218, 177)
	_map_panel.add_theme_stylebox_override("panel", box(Color("#142933df"), 12, Color("#d0b77c")))
	var map_stack := VBoxContainer.new()
	map_stack.add_theme_constant_override("separation", 4)
	map_stack.add_child(label("湖心岛  ·  M 收起", 13, IVORY))
	_map = IslandRadar.new()
	_map.custom_minimum_size = Vector2(194, 137)
	map_stack.add_child(_map)
	_map_panel.add_child(map_stack)
	add_child(_map_panel)
	_prompt = label("", 16, GOLD)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.position = Vector2(-210, -146)
	_prompt.size = Vector2(420, 32)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_shadow_color", Color("#10212bcc"))
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_prompt)
	var controls := PanelContainer.new()
	controls.position = Vector2(26, -96)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.add_theme_stylebox_override("panel", box(Color("#142933d9"), 12, Color("#94a99f")))
	controls.add_child(label("WASD 移动  ·  Shift 奔跑  ·  Space 跳跃  ·  右键转动镜头  ·  滚轮缩放\nF 推门 / 与角色交谈  ·  M 查看地图", 12, IVORY))
	add_child(controls)
	var status_panel := PanelContainer.new()
	status_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	status_panel.position = Vector2(-228, -93)
	status_panel.custom_minimum_size.x = 200
	status_panel.add_theme_stylebox_override("panel", box(Color("#142933d9"), 11, Color("#94a99f")))
	_status = label(str(character_data.get("name", "旅人")) + "  ·  岛屿探索", 13, IVORY)
	status_panel.add_child(_status)
	add_child(status_panel)
	_notice = label("", 15, IVORY)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_notice.position = Vector2(-300, 78)
	_notice.size = Vector2(600, 30)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_shadow_color", Color("#14252de8"))
	_notice.add_theme_constant_override("shadow_offset_x", 1)
	_notice.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_notice)

func _world_input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(3.5, _distance - 0.5)
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(12.0, _distance + 0.5)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.006
		_pitch = clampf(_pitch + event.relative.y * 0.004, -0.20, 0.78)
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				_exit()
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				_jump_buffer = 0.12
				get_viewport().set_input_as_handled()
			KEY_M:
				_map_panel.visible = not _map_panel.visible
				get_viewport().set_input_as_handled()
			KEY_F:
				_interact()
				get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		_dragging = false

func _physics_process(delta: float) -> void:
	if is_loading():
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		player.velocity.y = -1.0 if player.is_on_floor() else maxf(-14.0, player.velocity.y - GRAVITY * delta)
		player.move_and_slide()
		return
	var axis := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if axis.length_squared() > 1.0:
		axis = axis.normalized()
	var direction := Vector3(axis.x, 0.0, axis.y).rotated(Vector3.UP, _yaw)
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and not direction.is_zero_approx()
	var velocity := Vector2(player.velocity.x, player.velocity.z)
	velocity = velocity.move_toward(Vector2(direction.x, direction.z) * (RUN_SPEED if running else WALK_SPEED),
		18.0 * delta if player.is_on_floor() else 6.0 * delta)
	player.velocity.x = velocity.x
	player.velocity.z = velocity.y
	if player.is_on_floor():
		if _jump_buffer > 0.0:
			player.velocity.y = JUMP_SPEED
			_jump_buffer = 0.0
			jumped.emit()
	else:
		player.velocity.y -= GRAVITY * delta
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	player.move_and_slide()
	if player.position.y < -2.0 or absf(player.position.x) > 33.0 or absf(player.position.z) > 33.0:
		player.position = world.player_spawn()
		player.velocity = Vector3.ZERO
	if velocity.length() > 0.15:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	avatar.animate(delta, velocity.length(), player.is_on_floor(), player.velocity.y)
	_update_camera(delta)
	_update_prompt()
	_time += delta
	if _notice_until > 0 and Time.get_ticks_msec() >= _notice_until:
		_notice.text = ""
		_notice_until = 0
	var map_position := Vector2(player.position.x / 58.0 + 0.5, player.position.z / 58.0 + 0.5)
	_map.player_point = Vector2(clampf(map_position.x, 0.08, 0.92), clampf(map_position.y, 0.08, 0.92))
	_map.queue_redraw()

func _update_camera(delta: float) -> void:
	if player == null or camera == null:
		return
	var focus := player.global_position + Vector3.UP * 1.26
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var target := focus + direction * _distance
	var ray := PhysicsRayQueryParameters3D.create(focus, target)
	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		target = hit.position + hit.normal * 0.24
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-10.0 * delta))
	camera.look_at(focus)

func _update_prompt() -> void:
	_interactable = world.nearest_interaction(player.global_position)
	if _interactable.is_empty():
		_prompt.text = ""
		return
	var suffix := " · F 交互"
	if _interactable.id == "gate":
		suffix = " · F 推开 / 关上"
	elif _interactable.id == "hall":
		suffix = " · F 进入大厅 / 关门"
	_prompt.text = str(_interactable.name) + suffix

func _interact() -> void:
	if _interactable.is_empty():
		_interactable = world.nearest_interaction(player.global_position)
	if _interactable.is_empty():
		_show_notice("靠近城门、房间或城堡居民再按 F")
		return
	_show_notice(world.interact(_interactable))

func _show_notice(text: String) -> void:
	_notice.text = text
	_notice_until = Time.get_ticks_msec() + 2800

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false

func _exit() -> void:
	if self == get_tree().current_scene:
		get_tree().quit()
		return
	if is_queued_for_deletion():
		return
	queue_free()
	exit_requested.emit()
