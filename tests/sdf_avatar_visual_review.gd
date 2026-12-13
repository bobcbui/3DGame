extends SceneTree
## Compare the shared lobby baseline with the island runtime or its pure
## SDF reference. Append -- --pure-sdf to check the latter independently.
## Godot --path . --script res://tests/sdf_avatar_visual_review.gd

const Profile := preload("res://scripts/character_profile.gd")
const LobbyAvatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://games/princess/island/hybrid_avatar.gd")
const SdfAvatar := preload("res://engine/character/sdf_avatar.gd")
var _views: Array[Dictionary] = []
var _portrait := false
var _angle := 0.0
var _speed := 0.0
var _status: Label

func _initialize() -> void:
	call_deferred("_build")

func _build() -> void:
	var pure := "--pure-sdf" in OS.get_cmdline_user_args()
	var variant := "纯 SDF" if pure else "混合人物"
	root.title = "人物质量对比 · 大厅基准 / " + variant
	root.show()
	var ui := VBoxContainer.new()
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_theme_constant_override("separation", 8)
	var theme := Theme.new()
	theme.default_font = load("res://assets/ui_font.ttc")
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Color("263f4a"))
	ui.theme = theme
	var bar := HBoxContainer.new()
	ui.add_child(bar)
	for entry: Array in [["全身", _frame.bind(false)], ["脸部", _frame.bind(true)], ["正面", _turn.bind(0.0)], ["斜侧", _turn.bind(PI / 4.0)], ["侧面", _turn.bind(PI * 0.5)], ["背面", _turn.bind(PI)], ["静立", _pose.bind(0.0)], ["行走", _pose.bind(3.65)], ["奔跑", _pose.bind(7.15)]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		bar.add_child(button)
	_status = Label.new()
	_status.text = "正在生成对照人物…"
	bar.add_child(_status)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui.add_child(row)
	for gender: String in Profile.GENDERS:
		for sdf in [false, true]:
			var column := VBoxContainer.new()
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(column)
			var title := Label.new()
			title.text = (variant + " · " if sdf else "大厅基准 · ") + ("女" if gender == "female" else "男")
			title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(title)
			var surface := SubViewportContainer.new()
			surface.stretch = true
			surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
			column.add_child(surface)
			var target := SubViewport.new()
			target.own_world_3d = true
			target.msaa_3d = Viewport.MSAA_4X
			surface.add_child(target)
			var world := Node3D.new()
			target.add_child(world)
			_lighting(world)
			var camera := Camera3D.new()
			camera.current = true
			camera.fov = 32.0
			world.add_child(camera)
			var data := Profile.defaults(gender)
			# Compare the same ordinary outfit on both renderers.
			data.wardrobe = {"top":"mint_jacket", "pants":"denim", "shoes":"cream_shoes"}
			if "--original" in OS.get_cmdline_user_args():
				data.wardrobe.clear()
			elif "--accessories" in OS.get_cmdline_user_args():
				data.merge(Profile.hair_choice(gender, 1), true)
				data.wardrobe.merge({"hat":"navy_cap" if gender == "male" else "field_hat",
					"glasses":"round_gold" if gender == "male" else "square_ink", "backpack":"sand_pack"})
			var actor: Node3D
			if sdf:
				actor = SdfAvatar.new() if pure else Hybrid.new()
				world.add_child(actor)
				actor.build(data)
			else:
				actor = LobbyAvatar.spawn_in_world(world, data, PI)
			var bounds := _measure(actor)
			var factor := 1.95 / bounds.size.y
			actor.scale *= factor
			actor.position.y -= bounds.position.y * factor
			var eye_height: float
			if sdf and pure:
				eye_height = actor._head.global_position.y + actor._head.global_basis.y.length() * 0.13
			else:
				var base: LobbyAvatar = actor.rig if sdf else actor
				eye_height = base.skeleton.to_global(Vector3.UP * base.eye_y).y
			_views.append({"actor":actor, "camera":camera, "sdf":sdf, "eye":eye_height})
			await process_frame
	_status.text = "同为 1.95 米 · 相同镜头与灯光"
	_update_views()

func _lighting(world: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("75868d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e6e9f0")
	environment.ambient_light_energy = 0.35
	var env := WorldEnvironment.new()
	env.environment = environment
	world.add_child(env)
	for spec: Array in [[Vector3(-28, 145, 0), Color("fff2e4"), 0.70], [Vector3(-12, -45, 0), Color("dce5ff"), 0.15]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = spec[0]
		light.light_color = spec[1]
		light.light_energy = spec[2]
		world.add_child(light)

func _measure(actor: Node3D) -> AABB:
	var result := AABB()
	var initial := true
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or not part.is_visible_in_tree(): continue
		var box := part.global_transform * part.mesh.get_aabb()
		result = box if initial else result.merge(box)
		initial = false
	return result

func _frame(portrait: bool) -> void:
	_portrait = portrait
	_update_views()

func _turn(angle: float) -> void:
	_angle = angle
	_update_views()

func _pose(speed: float) -> void:
	_speed = speed

func _update_views() -> void:
	for view: Dictionary in _views:
		view.actor.rotation.y = _angle + (0.0 if view.sdf else PI)
		var height: float = view.eye if _portrait else 1.02
		view.camera.position = Vector3(0, height, -0.88 if _portrait else -4.25)
		view.camera.look_at(Vector3(0, height, 0), Vector3.UP)

func _process(delta: float) -> bool:
	for view: Dictionary in _views:
		view.actor.animate(delta, _speed, true, 0.0)
	return false
