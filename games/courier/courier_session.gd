extends "res://scripts/exploration.gd"

const Courier := preload("res://games/courier/gameplay/main.gd")

var courier: Courier

func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	await _initial_load_step(29, "正在打开配送街区")
	if character_data.is_empty():
		character_data = Profile.read(profile_path)
		if character_data.is_empty():
			character_data = Profile.defaults()
	character_data = Profile.validate(character_data)
	var surface := SubViewportContainer.new()
	surface.name = "CourierViewportContainer"
	surface.stretch = true
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1440, 960)
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	surface.add_child(viewport)
	world_cursor = Cursor.add_viewport_surface(viewport, Control.CURSOR_ARROW)
	courier = Courier.new()
	courier.appearance = character_data
	courier.cover = loading_screen
	courier.ui.game_title = world_title
	courier.ui.exit_text = exit_text
	courier.records.game_title = world_title
	if not profile_path.is_empty():
		courier.save_path = profile_path.get_basename() + ".courier.cfg"
		if profile_path == Profile.SAVE_PATH:
			courier.legacy_path = OS.get_data_dir().path_join("StreetCourier/daybook.cfg")
	courier.cosmetic_earned.connect(cosmetic_earned.emit)
	courier.exit_requested.connect(_exit)
	viewport.add_child(courier)
	if not courier.initialized:
		await courier.content_ready
	player = courier.rider
	character = courier.rider.avatar
	camera = courier.camera
	initial_content_built = true
	initial_content_ready.emit()
	if not is_loading():
		_enable_play()

func reveal_loaded_world() -> void:
	var cover := loading_screen
	await cover.stage(94, "正在准备街区首帧和配送档案")
	await cover.stage(100, "加载完成")
	loading_screen = null
	cover.hide()
	cover.queue_free()
	_enable_play()

func _enable_play() -> void:
	set_process_input(true)
	courier.enable_play()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not is_loading() and is_instance_valid(courier):
		var input_view := get_viewport()
		if courier.handle_key(event):
			input_view.set_input_as_handled()
