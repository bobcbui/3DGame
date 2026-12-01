extends Control
## Third-person playable lighting and environment preview for the created avatar.
const RiggedAvatar = preload("res://scripts/rigged_avatar.gd")
const Field = preload("res://scripts/fantasy_world.gd")
const WALK_SPEED := 1.65
const RUN_SPEED := 6.75
const JUMP_WINDUP := 0.065
const LEDGE_GRACE := 0.085
var character_data: Dictionary
var player: CharacterBody3D
var character: Node3D
var camera: Camera3D
var viewport: SubViewport
var yaw := 0.0
var pitch := 0.18
var distance := 5.5
var rotating := false
var stamina := 100.0
var sprint_exhausted := false
var jump_buffer := 0.0
var edge_grace := 0.0
var windup_left := 0.0
var jump_held := false
var stamina_bar: ProgressBar
var paused_creator: SubViewport
var contact_marks: Array[MeshInstance3D] = []
var foot_bones: Array[int] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1440, 960)
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	var world := Field.new()
	viewport.add_child(world)
	player = CharacterBody3D.new()
	player.floor_snap_length = 0.20
	player.position = Vector3(0, 0.4, 3)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.95
	collision.shape = capsule
	collision.position.y = 1.0
	player.add_child(collision)
	world.add_child(player)
	character = RiggedAvatar.new()
	# Leave room for sky fill on light skin and cloth in the sun's shadowed pass.
	character.direct_light_gain = 0.36
	character.scale = Vector3.ONE * 0.55
	character.rotation.y = PI
	player.add_child(character)
	character.build(character_data)
	var footprint := PlaneMesh.new()
	footprint.size = Vector2(0.32, 0.40)
	for side in ["L", "R"]:
		foot_bones.append(character.skeleton.find_bone("J_Bip_%s_Foot" % side))
		var mark := MeshInstance3D.new()
		mark.mesh = footprint
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://assets/foot_contact.gdshader")
		mark.material_override = shade
		world.add_child(mark)
		contact_marks.append(mark)
	camera = Camera3D.new()
	camera.fov = 55
	camera.far = 160
	world.add_child(camera)
	_hud()
	paused_creator = get_parent().viewport
	paused_creator.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_update_camera(1.0)

func _hud() -> void:
	var parent = get_parent()
	var title_box := VBoxContainer.new()
	title_box.position = Vector2(40, 36)
	title_box.add_child(parent.display_label("✦  THE WHISPERING MEADOW", 12, Color("f9efd5")))
	title_box.add_child(parent.label("风息原野", 29, Color.WHITE))
	title_box.add_child(parent.label("清晨 · 微风   /   场景效果试玩", 13, Color("e0eadc")))
	for l in title_box.get_children():
		l.add_theme_color_override("font_shadow_color", Color(0.06, 0.18, 0.22, 0.65))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
	add_child(title_box)
	var exit_button: Button = parent.button("返回塑形  /  Esc", "chevron", _exit, true)
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_button.position = Vector2(-218, 35)
	exit_button.size = Vector2(180, 46)
	add_child(exit_button)
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", parent.box(Color(0.06, 0.14, 0.19, 0.70), 12))
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(35, -126)
	var instructions: Label = parent.label("W A S D  行走    Shift  奔跑    空格轻点小跳 / 按住高跳\n右键拖动视角    滚轮缩放    Esc  返回塑形", 13, Color("f4efdd"))
	instructions.add_theme_constant_override("line_spacing", 10)
	help.add_child(instructions)
	add_child(help)
	var health := VBoxContainer.new()
	health.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	health.position = Vector2(-155, -90)
	health.size.x = 310
	var character_name: Label = parent.label("%s  /  Lv. 1" % character_data.get("name", "旅人"), 14, Color.WHITE)
	character_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health.add_child(character_name)
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(310, 8)
	stamina_bar.show_percentage = false
	stamina_bar.value = 100
	var bar_background = parent.box(Color("354e4a"), 4)
	bar_background.set_content_margin_all(0)
	stamina_bar.add_theme_stylebox_override("background", bar_background)
	var fill = parent.box(Color("b7dc8a"), 4)
	fill.set_content_margin_all(0)
	stamina_bar.add_theme_stylebox_override("fill", fill)
	health.add_child(stamina_bar)
	health.add_child(parent.label("                ✦  体力 / STAMINA", 10, Color("e2e9ce")))
	add_child(health)
	var crosshair: Label = parent.label("·", 25, Color(1, 1, 1, 0.6))
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(crosshair)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_SPACE and not event.echo:
		if event.pressed:
			jump_buffer = 0.12
		else:
			jump_held = false
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_exit()
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			rotating = event.pressed
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(2.7, distance - 0.4)
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(10, distance + 0.4)
	if event is InputEventMouseMotion and rotating:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, -0.15, 0.75)

func _physics_process(delta: float) -> void:
	var axis := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	axis = axis.normalized()
	if stamina >= 20.0:
		sprint_exhausted = false
	var running := Input.is_physical_key_pressed(KEY_SHIFT) and not sprint_exhausted and axis.length() > 0
	var speed := RUN_SPEED if running else WALK_SPEED
	stamina = clampf(stamina + (-22.0 if running else 14.0) * delta, 0, 100)
	stamina_bar.value = stamina
	if stamina <= 0:
		sprint_exhausted = true
	var direction := Vector3(axis.x, 0, axis.y).rotated(Vector3.UP, yaw)
	var horizontal := Vector2(player.velocity.x, player.velocity.z)
	var acceleration := 19.0 if player.is_on_floor() else 7.5
	if axis.is_zero_approx():
		acceleration = 22.0 if player.is_on_floor() else 1.8
	horizontal = horizontal.move_toward(Vector2(direction.x, direction.z) * speed, acceleration * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.y
	_update_jump(delta)
	player.move_and_slide()
	if player.position.y < -8 or absf(player.position.x) > 62 or absf(player.position.z) > 62:
		player.position = Vector3(0, 2, 3)
		player.velocity = Vector3.ZERO
		windup_left = 0.0
		edge_grace = 0.0
		jump_buffer = 0.0
		jump_held = false
	var actual := player.get_real_velocity()
	var ground_speed := Vector2(actual.x, actual.z).length()
	var previous_yaw := character.rotation.y
	if ground_speed > 0.1:
		character.rotation.y = lerp_angle(previous_yaw, atan2(actual.x, actual.z), 1.0 - exp(-13.0 * delta))
	var turn_rate := angle_difference(previous_yaw, character.rotation.y) / delta
	var grounded := player.is_on_floor()
	var floor_normal := player.get_floor_normal() if grounded else Vector3.UP
	var crouch := 1.0 - windup_left / JUMP_WINDUP if windup_left > 0.0 else 0.0
	character.animate(delta, ground_speed, grounded, player.velocity.y, turn_rate, crouch, floor_normal)
	_update_foot_contacts()
	_update_camera(delta)

func _update_foot_contacts() -> void:
	var bones: Skeleton3D = character.skeleton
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
	if jump_buffer > 0.0 and edge_grace > 0.0 and windup_left <= 0.0:
		windup_left = JUMP_WINDUP
		jump_buffer = 0.0
		jump_held = Input.is_physical_key_pressed(KEY_SPACE)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if windup_left > 0.0:
		windup_left = maxf(0.0, windup_left - delta)
		if windup_left <= 0.0:
			player.velocity.y = 7.1
			edge_grace = 0.0
			return
	if not player.is_on_floor():
		var gravity := 30.0
		if player.velocity.y > 0.0:
			gravity = 23.0 if jump_held else 48.0
		player.velocity.y -= gravity * delta

func _update_camera(delta: float) -> void:
	var target := player.global_position + Vector3(0, 1.4, 0)
	var desired := target + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	var ray := PhysicsRayQueryParameters3D.create(target, desired)
	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		desired = hit.position + hit.normal * 0.3
	camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-9 * delta))
	camera.look_at(target)

func _exit() -> void:
	if is_instance_valid(paused_creator):
		paused_creator.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	queue_free()
