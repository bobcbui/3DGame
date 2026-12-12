extends "res://scripts/game_session.gd"
## Playable SDF variant of the island personal-space game.

signal jumped

const Profile := preload("res://scripts/character_profile.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const WindowMouseLook := preload("res://scripts/window_mouse_look.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")
const HotbarSlot := preload("res://games/cultivation/cultivation_hud_slot.gd")
const Island := preload("res://games/sdf/sdf_island.gd")
const HybridAvatar := preload("res://games/sdf/hybrid_avatar.gd")

const WALK_SPEED := 4.35
const RUN_SPEED := 7.15
const GRAVITY := 22.0
const JUMP_SPEED := 7.1
const IVORY := Color("#f5eddb")
const GOLD := Color("#ffda91")
const SIDE_WIDTH := 240.0

@export var world_title := "我的空间 · SDF 版"

var world: Island
var player: CharacterBody3D
var avatar: HybridAvatar
var camera: Camera3D
var viewport: SubViewport
var _world_surface: SubViewportContainer
var _world_cursor: Control
var _map_panel: PanelContainer
var _map: IslandRadar
var _full_map: IslandRadar
var _location_card: PanelContainer
var _tracker_stack: VBoxContainer
var _task_label: Label
var _tips_card: PanelContainer
var _quick_menu: VBoxContainer
var _combat_row: VBoxContainer
var _page_shade: ColorRect
var _page_panel: PanelContainer
var _page_title: Label
var _page_body: VBoxContainer
var _prompt_panel: PanelContainer
var _status: Label
var _prompt: Label
var _notice: Label
var _notice_until := 0
var _interactable: Dictionary
var _yaw := 0.0
var _pitch := 0.23
var _distance := 7.2
var _jump_buffer := 0.0
var _time := 0.0
var _page := ""
var _focused := true
var _alt := false
var _pointer_captured := false
var _mouse_look := WindowMouseLook.new()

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
	_mouse_look.set_released(true)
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
		await _stage(89.0, "正在装配人物、服装与碰撞体")
	_build_player()
	_build_camera()
	_build_hud()
	if is_loading():
		await _stage(97.0, "正在准备城堡入口与游戏界面")
	_update_camera(1.0)
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	_alt = Input.is_physical_key_pressed(KEY_ALT)
	initial_content_built = true
	initial_content_ready.emit()
	if not is_loading():
		set_process(true)
		set_physics_process(true)
		set_process_input(true)
		_sync_mouse_lock()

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
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()
	_alt = Input.is_physical_key_pressed(KEY_ALT)
	set_process(true)
	set_physics_process(true)
	set_process_input(true)
	_sync_mouse_lock()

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
	_world_cursor = Cursor.add_viewport_surface(viewport, Control.CURSOR_ARROW)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "SdfPlayer"
	player.position = world.player_spawn()
	player.floor_snap_length = 0.26
	world.add_child(player)
	avatar = HybridAvatar.new()
	avatar.name = "SdfUnifiedAvatar"
	player.add_child(avatar)
	if not avatar.build(character_data):
		push_warning("Unsupported character DNA, using the lobby default")
		avatar.build(Profile.defaults())
	character_data = avatar.settings
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	var height_factor := Profile.height_factor(character_data)
	capsule.radius = 0.28 * lerpf(0.92, 1.08, float(character_data.body_build) / 100.0)
	capsule.height = 1.82 * height_factor
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	player.add_child(collider)
	avatar.rig.motion.follow_ground(player)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "SdfThirdPersonCamera"
	camera.fov = 55.0
	camera.far = 170.0
	camera.current = true
	world.add_child(camera)

func _build_hud() -> void:
	UiStyle.apply_theme(theme)
	var location := VBoxContainer.new()
	location.add_theme_constant_override("separation", 5)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	heading.add_child(_glyph("map", GOLD, 21))
	var place := display_label("湖心岛城堡", 20, GOLD)
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(place)
	location.add_child(heading)
	var identity := HBoxContainer.new()
	var nickname := label(str(character_data.get("name", "旅人")), 14, IVORY)
	nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_child(nickname)
	identity.add_child(label("个人空间", 12, UiStyle.MUTED))
	location.add_child(identity)
	var location_actions := _shortcut("设置", "Esc", "settings", "settings")
	location.add_child(location_actions)
	_location_card = _hud_card(location, Vector2(13, 8), "LocationCard")
	add_child(_location_card)

	_map_panel = PanelContainer.new()
	_map_panel.name = "LiveMinimapCard"
	_map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_panel.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_open_page("map")
			_map_panel.accept_event())
	var map_stack := VBoxContainer.new()
	map_stack.add_theme_constant_override("separation", 3)
	var map_heading := HBoxContainer.new()
	map_heading.add_child(_glyph("map", GOLD, 18))
	map_heading.add_child(label("舆图", 14, IVORY))
	map_heading.add_spacer(false)
	map_heading.add_child(_keycap("M"))
	map_stack.add_child(map_heading)
	_map = IslandRadar.new()
	_map.name = "LiveMinimap"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.custom_minimum_size = Vector2(216, 126)
	map_stack.add_child(_map)
	_map_panel.add_child(map_stack)
	_map_panel.add_theme_stylebox_override("panel", UiStyle.hud_panel(Vector2(8, 7)))
	_map_panel.draw.connect(func(): UiStyle.draw_hud_corners(_map_panel, _map_panel.size))
	_tracker_stack = VBoxContainer.new()
	_tracker_stack.name = "WorldTracker"
	_tracker_stack.add_theme_constant_override("separation", 7)
	_tracker_stack.add_child(_map_panel)
	var task_content := VBoxContainer.new()
	task_content.add_theme_constant_override("separation", 4)
	var task_heading := HBoxContainer.new()
	task_heading.add_child(_glyph("journal", GOLD, 18))
	task_heading.add_child(label("庄园探索", 14, GOLD))
	task_content.add_child(task_heading)
	_task_label = label("推开城堡外门，进入大厅", 13, IVORY)
	_task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task_content.add_child(_task_label)
	_tracker_stack.add_child(_hud_card(task_content, Vector2(11, 7), "QuestTracker"))
	add_child(_tracker_stack)

	_prompt = label("", 16, GOLD)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_shadow_color", Color("#10212bcc"))
	_prompt.add_theme_constant_override("shadow_offset_x", 1)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	_prompt.add_theme_color_override("font_outline_color", UiStyle.INK)
	_prompt.add_theme_constant_override("outline_size", 4)
	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 7)
	prompt_row.add_child(_prompt)
	prompt_row.add_child(_keycap("F"))
	_prompt_panel = _hud_card(prompt_row, Vector2(8, 4), "InteractionPrompt")
	_prompt_panel.hide()
	add_child(_prompt_panel)
	_status = label("", 12, UiStyle.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text = "自由探索　·　城堡导览"
	add_child(_status)
	var tips := VBoxContainer.new()
	tips.add_theme_constant_override("separation", 4)
	tips.add_child(label("游戏提示", 14, GOLD))
	var tip_text := label("WASD 移动 · Shift 奔跑\n空格跳跃 · F 交互\n鼠标转动视角 · Alt 显示鼠标", 12, IVORY)
	tip_text.name = "GameplayControls"
	tip_text.add_theme_constant_override("line_spacing", 1)
	tips.add_child(tip_text)
	_tips_card = _hud_card(tips, Vector2(12, 7), "GameplayTips")
	add_child(_tips_card)

	_quick_menu = VBoxContainer.new()
	_quick_menu.name = "QuickMenu"
	_quick_menu.add_theme_constant_override("separation", 3)
	var shortcuts := GridContainer.new()
	shortcuts.columns = 2
	shortcuts.add_theme_constant_override("h_separation", 4)
	shortcuts.add_theme_constant_override("v_separation", 1)
	_quick_menu.add_child(shortcuts)
	for entry: Array in [["地图", "M", "map"], ["手记", "L", "journal"], ["背包", "B", "bag"], ["术法", "K", "skills"]]:
		shortcuts.add_child(_shortcut(entry[0], entry[1], entry[2], entry[2]))
	var help := _shortcut("游戏帮助", "F1", "help", "help")
	help.add_theme_stylebox_override("normal", UiStyle.surface(Color("#244957ee"), UiStyle.HUD_FRAME, 8, Vector2(8, 3)))
	_quick_menu.add_child(help)
	add_child(_quick_menu)
	_build_combat_hud()
	_build_page_panel()
	_notice = label("", 15, IVORY)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_shadow_color", Color("#14252de8"))
	_notice.add_theme_constant_override("shadow_offset_x", 1)
	_notice.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_notice)
	resized.connect(_layout_hud)
	_layout_hud()

func _build_combat_hud() -> void:
	_combat_row = VBoxContainer.new()
	_combat_row.name = "CombatHud"
	_combat_row.add_theme_constant_override("separation", 6)
	var bar := HBoxContainer.new()
	bar.name = "SkillHotbar"
	bar.add_theme_constant_override("separation", 8)
	_combat_row.add_child(bar)
	for entry: Array in [
		["Q", "scatter_shot", "集中火力", Color("fddd88")],
		["E", "pierce", "双发", Color("a0d9f7")],
		["R", "weapon", "更换弹匣", Color("a0e7c2")],
		["左键", "ember_shot", "点射", Color("eee0ae")],
		["4", "line", "稳准一击", Color("c8b2f6")],
	]:
		var slot := HotbarSlot.new()
		slot.setup(entry[0], _skill_unavailable)
		slot.custom_minimum_size.x = 76.0
		bar.add_child(slot)
		slot.update_art(entry[1], {"name": entry[2], "color": entry[3]}, 0.0, 0.0, false)
		slot.tooltip_text = str(entry[2]) + " · 当前场景暂不可用"
	var weapon := label("当前场景暂无可用武器", 13, UiStyle.MUTED)
	weapon.name = "WeaponReadout"
	weapon.add_theme_color_override("font_outline_color", UiStyle.INK)
	weapon.add_theme_constant_override("outline_size", 4)
	_combat_row.add_child(weapon)
	add_child(_combat_row)

func _skill_unavailable() -> void:
	_show_notice("当前 SDF 场景暂未接入战斗技能")

func _build_page_panel() -> void:
	_page_shade = ColorRect.new()
	_page_shade.name = "MenuShade"
	_page_shade.color = Color("0d1e18a8")
	_page_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_page_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_shade.hide()
	add_child(_page_shade)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 10)
	var heading := HBoxContainer.new()
	_page_title = display_label("", 23, GOLD)
	_page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_page_title)
	heading.add_child(_shortcut("返回游戏", "Esc", "close", "close"))
	contents.add_child(heading)
	_page_body = VBoxContainer.new()
	_page_body.add_theme_constant_override("separation", 8)
	contents.add_child(_page_body)
	var footer := HBoxContainer.new()
	footer.add_spacer(false)
	footer.add_child(_styled_button("返回大厅", true, _exit))
	contents.add_child(footer)
	_page_panel = _hud_card(contents, Vector2(18, 14), "OriginalStylePage")
	_page_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_page_panel.custom_minimum_size = Vector2(490, 250)
	_page_panel.hide()
	add_child(_page_panel)

func _hud_card(content: Control, padding: Vector2, card_name: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = card_name
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiStyle.hud_panel(padding))
	card.draw.connect(func(): UiStyle.draw_hud_corners(card, card.size))
	card.add_child(content)
	return card

func _glyph(id: String, tint: Color, extent: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Glyphs.get_icon(id)
	icon.custom_minimum_size = Vector2(extent, extent)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func _keycap(key: String) -> PanelContainer:
	var key_label := label(key, 12, IVORY)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.custom_minimum_size.x = 16.0
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", UiStyle.surface(Color("#1b3942"), UiStyle.HUD_FRAME, 4, Vector2(4, 1)))
	cap.add_child(key_label)
	return cap

func _shortcut(caption: String, key: String, icon_id: String, page: String) -> Button:
	var control := Button.new()
	control.focus_mode = Control.FOCUS_NONE
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.custom_minimum_size.y = 30.0
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.clear_shortcut_surface(control)
	control.pressed.connect(_open_page.bind(page))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	row.add_child(_glyph(icon_id, IVORY, 16))
	var text_label := label(caption, 13, IVORY)
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_label)
	row.add_child(_keycap(key))
	control.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return control

func _styled_button(caption: String, emphasized: bool, action: Callable) -> Button:
	var control := Button.new()
	control.text = caption
	control.focus_mode = Control.FOCUS_NONE
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	control.pressed.connect(action)
	UiStyle.hud_button_skin(control, emphasized)
	return control

func _layout_hud() -> void:
	if size.x <= 0.0 or not is_instance_valid(_location_card):
		return
	var edge := 22.0 if size.x >= 1000.0 else 12.0
	var side := minf(SIDE_WIDTH, maxf(198.0, size.x * 0.27))
	_map.custom_minimum_size.x = side - 24.0
	_map.custom_minimum_size.y = clampf(size.y * 0.16, 112.0, 142.0)
	var location_size := Vector2(side, maxf(94.0, _location_card.get_combined_minimum_size().y))
	var tracker_size := Vector2(side, _tracker_stack.get_combined_minimum_size().y)
	var tips_size := Vector2(side, _tips_card.get_combined_minimum_size().y)
	var quick_size := Vector2(side, _quick_menu.get_combined_minimum_size().y)
	_place_hud(_location_card, Control.PRESET_TOP_LEFT, Vector2(edge, edge), location_size)
	_place_hud(_tracker_stack, Control.PRESET_TOP_RIGHT, Vector2(-edge - side, edge), tracker_size)
	_place_hud(_tips_card, Control.PRESET_BOTTOM_LEFT, Vector2(edge, -edge - tips_size.y), tips_size)
	_place_hud(_quick_menu, Control.PRESET_BOTTOM_RIGHT, Vector2(-edge - side, -edge - quick_size.y), quick_size)
	var combat_height := _combat_row.get_combined_minimum_size().y
	var combat_width := minf(500.0, size.x - side * 2.0 - edge * 2.0 - 20.0)
	_place_hud(_combat_row, Control.PRESET_CENTER_BOTTOM, Vector2(-combat_width * 0.5, -edge - combat_height), Vector2(combat_width, combat_height))
	_place_hud(_prompt_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-230, -edge - combat_height - 47.0), Vector2(460, 38))
	_place_hud(_status, Control.PRESET_CENTER_BOTTOM, Vector2(-190, -edge - combat_height - 69.0), Vector2(380, 18))
	_place_hud(_notice, Control.PRESET_CENTER_TOP, Vector2(-300, edge + 8.0), Vector2(600, 30))
	var page_size := Vector2(minf(560.0, size.x - edge * 2.0), minf(440.0, size.y - edge * 2.0))
	_place_hud(_page_panel, Control.PRESET_CENTER, Vector2(-page_size.x * 0.5, -page_size.y * 0.5), page_size)
	_map.queue_redraw()

func _place_hud(control: Control, preset: int, offset: Vector2, extent: Vector2) -> void:
	control.set_anchors_and_offsets_preset(preset)
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + extent.x
	control.offset_bottom = offset.y + extent.y

func _open_page(page: String) -> void:
	if page == "close":
		page = ""
	elif page == _page:
		page = ""
	_page = page
	if not is_instance_valid(_page_panel):
		return
	_page_panel.visible = not _page.is_empty()
	_page_shade.visible = not _page.is_empty()
	_notice.visible = _page.is_empty()
	if _page_panel.visible:
		for child: Node in _page_body.get_children():
			_page_body.remove_child(child)
			child.queue_free()
		match _page:
			"map":
				_page_title.text = "湖心岛舆图"
				_full_map = IslandRadar.new()
				_full_map.custom_minimum_size = Vector2(400, 275)
				_full_map.player_point = _map.player_point
				_page_body.add_child(_full_map)
				_page_body.add_child(label("WASD 移动 · 鼠标转动视角 · 滚轮缩放 · M 返回游戏", 13, UiStyle.MUTED))
			"journal":
				_page_title.text = "庄园手记"
				_page_body.add_child(label("湖心岛城堡是你的个人空间。", 16, IVORY))
				_page_body.add_child(label("当前探索：推开城堡外门，进入大厅。", 14, UiStyle.MUTED))
			"bag":
				_page_title.text = "背包"
				_page_body.add_child(label("装扮与跨游戏道具仍由大厅背包统一管理。", 15, IVORY))
				_page_body.add_child(label("按 Esc 返回游戏，或离开到大厅查看共享物品。", 13, UiStyle.MUTED))
			"skills":
				_page_title.text = "术法与技能"
				_page_body.add_child(label("个人空间保留自由探索操作，不启用战斗技能。", 15, IVORY))
				_page_body.add_child(label("战斗游戏中的技能与武器快捷键由对应游戏管理。", 13, UiStyle.MUTED))
			"help":
				_page_title.text = "游戏帮助 · 操作指南"
				for line: String in ["W A S D　移动　　Shift　奔跑", "空格　跳跃　　F　交互 / 推门", "鼠标移动　转动镜头　　滚轮　缩放", "按住 Alt　显示游戏鼠标", "M 地图　　L 手记　　B 背包　　K 术法", "F1 帮助　　Esc 菜单 / 返回游戏"]:
					_page_body.add_child(label(line, 14, IVORY))
			"settings":
				_page_title.text = "游戏菜单"
				_page_body.add_child(label("操作方式沿用《我的空间》：鼠标转向、按住 Alt 显示光标。", 14, IVORY))
				_page_body.add_child(label("继续探索，或返回大厅。", 14, UiStyle.MUTED))
	_sync_mouse_lock()
	_layout_hud()

func _world_input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(3.5, _distance - 0.5)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(12.0, _distance + 0.5)
			get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if is_loading() or not _focused:
		return
	if event is InputEventMouseMotion and _pointer_captured:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
		return
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_ALT:
			_alt = event.pressed
			_sync_mouse_lock()
			get_viewport().set_input_as_handled()
			return
		if not event.pressed or event.echo:
			return
		match key:
			KEY_ESCAPE:
				_open_page("" if not _page.is_empty() else "settings")
				get_viewport().set_input_as_handled()
			KEY_SPACE when _page.is_empty() and _pointer_captured:
				_jump_buffer = 0.12
				get_viewport().set_input_as_handled()
			KEY_M:
				_open_page("map")
				get_viewport().set_input_as_handled()
			KEY_L:
				_open_page("journal")
				get_viewport().set_input_as_handled()
			KEY_B:
				_open_page("bag")
				get_viewport().set_input_as_handled()
			KEY_K:
				_open_page("skills")
				get_viewport().set_input_as_handled()
			KEY_F1:
				_open_page("help")
				get_viewport().set_input_as_handled()
			KEY_J:
				_open_page("journal")
				get_viewport().set_input_as_handled()
			KEY_F:
				if _page.is_empty() and _pointer_captured:
					_interact()
				get_viewport().set_input_as_handled()
			KEY_Q, KEY_E, KEY_R, KEY_4:
				if _page.is_empty() and _pointer_captured:
					_skill_unavailable()
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _pointer_captured:
		var motion := _mouse_look.sample_window_motion(get_window(), delta)
		if not motion.is_zero_approx():
			_apply_mouse_look(motion)

func _apply_mouse_look(motion: Vector2) -> void:
	_yaw = wrapf(_yaw - motion.x * 0.0034, -PI, PI)
	_pitch = clampf(_pitch + motion.y * 0.0031, -0.58, 1.18)

func _sync_mouse_lock() -> void:
	var capture := _focused and not _alt and _page.is_empty() and not is_loading()
	if capture == _pointer_captured and (not capture or Input.mouse_mode == _mouse_look.lock_mode()):
		return
	_pointer_captured = capture
	_mouse_look.set_released(not capture)
	Cursor.set_viewport_shape(_world_cursor, Control.CURSOR_CROSS if capture else Control.CURSOR_ARROW)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_alt = false
		_sync_mouse_lock()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_alt = Input.is_physical_key_pressed(KEY_ALT)
		_sync_mouse_lock()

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
	if not _pointer_captured or not _page.is_empty():
		axis = Vector2.ZERO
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
	var previous_yaw := avatar.rotation.y
	if not direction.is_zero_approx():
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	var turn_rate := angle_difference(previous_yaw, avatar.rotation.y) / maxf(delta, 0.0001)
	var normal := player.get_floor_normal() if player.is_on_floor() else Vector3.UP
	var actual_speed := Vector2(player.velocity.x, player.velocity.z).length()
	avatar.animate(delta, actual_speed, player.is_on_floor(), player.velocity.y, turn_rate, normal)
	world.animate_residents(delta)
	_update_camera(delta)
	_update_prompt()
	_time += delta
	if _notice_until > 0 and Time.get_ticks_msec() >= _notice_until:
		_notice.text = ""
		_notice_until = 0
	var map_position := Vector2(player.position.x / 58.0 + 0.5, player.position.z / 58.0 + 0.5)
	_map.player_point = Vector2(clampf(map_position.x, 0.08, 0.92), clampf(map_position.y, 0.08, 0.92))
	_map.queue_redraw()
	if is_instance_valid(_full_map):
		_full_map.player_point = _map.player_point
		_full_map.queue_redraw()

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
	if not _page.is_empty() or not _pointer_captured:
		_prompt.text = ""
		_prompt_panel.hide()
		return
	_interactable = world.nearest_interaction(player.global_position)
	if _interactable.is_empty():
		_prompt.text = ""
		_prompt_panel.hide()
		return
	var suffix := "交互"
	if _interactable.id == "gate":
		suffix = "推开 / 关上"
	elif _interactable.id == "hall":
		suffix = "进入大厅 / 关门"
	_prompt.text = str(_interactable.name) + "　" + suffix
	_prompt_panel.show()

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

func _exit() -> void:
	_mouse_look.set_released(true)
	if self == get_tree().current_scene:
		get_tree().quit()
		return
	if is_queued_for_deletion():
		return
	queue_free()
	exit_requested.emit()

func _exit_tree() -> void:
	_mouse_look.set_released(true)
