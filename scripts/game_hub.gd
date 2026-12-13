extends "res://scripts/workshop_ui.gd"

const Profile = preload("res://scripts/character_profile.gd")
const Preview = preload("res://scripts/avatar_preview.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const Game = preload("res://scripts/game_session.gd")
const Entry = preload("res://scripts/game_entry.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")
const Album := preload("res://scripts/lobby_album.gd")
const ModelBrowser := preload("res://scripts/model_browser.gd")
const RoomEditor := preload("res://scripts/lobby_character_editor.gd")
const Inventory := preload("res://scripts/lobby_inventory.gd")
enum LobbyTab { GAMES, BAG, WARDROBE, FACE }

class LobbyTabBar extends TabBar:
	const EDGE_INSET := 6.0

	func set_tab_style(state: StringName, style: StyleBoxFlat) -> void:
		style.expand_margin_left = -EDGE_INSET
		style.expand_margin_right = -EDGE_INSET
		add_theme_stylebox_override(state, style)

	func _has_point(point: Vector2) -> bool:
		if not Rect2(Vector2.ZERO, size).has_point(point):
			return false
		var index := get_tab_idx_at_point(point)
		if index < 0:
			return true
		return get_tab_rect(index).grow_individual(-EDGE_INSET, 0, -EDGE_INSET, 0).has_point(point)

const Library := preload("res://scripts/lobby_library.gd")
const Store := preload("res://scripts/space_inventory.gd")
const DUSK := preload("res://assets/lobby/twilight.gdshader")
const ROOM := preload("res://assets/lobby/bedroom.webp")
const CHERRIES := preload("res://assets/lobby/cherry-orbit.svg")
const Registry := preload("res://scripts/game_registry.gd")

signal game_entered
static var GAMES := Registry.discover()

var profile_path := Profile.SAVE_PATH
var profile: Dictionary
var screen: Control
var lobby_avatar: MorphAvatar
var _welcome_avatar: MorphAvatar
var _loading_screen: LoadingScreen
var _scene_worker: Thread
var _room_editor: RoomEditor
var _model_catalog: ModelBrowser.Catalog
var _model_browser: ModelBrowser
var _browser_return_focus: Control
var _owned_cosmetics := {}
var _pending_cosmetics := {}

func _ready() -> void:
	get_window().title = "牛马宇宙 · 游戏大厅"
	_build_theme()
	workshop_background()
	if "--smoke-test" in OS.get_cmdline_user_args():
		profile_path = ""
		profile = Profile.defaults()
		_show_lobby(LobbyTab.FACE)
		return
	profile = Profile.read(profile_path)
	if profile.is_empty():
		_show_welcome()
	else:
		_show_lobby()

func _mount(next: Control) -> void:
	if not next is Game:
		_cancel_loading()
	if is_instance_valid(_model_browser):
		_close_asset_manager()
	lobby_avatar = null
	_welcome_avatar = null
	_room_editor = null
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = next
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	get_viewport().call_deferred(&"update_mouse_cursor_state")

func _backdrop() -> TextureRect:
	var room := workshop_picture(ROOM)
	var night := ShaderMaterial.new()
	night.shader = DUSK
	room.material = night
	room.resized.connect(func(): night.set_shader_parameter("extent", room.size))
	return room

func _lobby_header(creating := false) -> PanelContainer:
	var header := PanelContainer.new()
	var bar := Album.paper(Color("#10152c"), Album.INDIGO, 0, Vector2(37, 11))
	bar.set_border_width_all(0)
	bar.border_width_bottom = 1
	header.add_theme_stylebox_override("panel", bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	header.add_child(row)
	var mark := workshop_picture(CHERRIES)
	mark.custom_minimum_size = Vector2(45, 45)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(mark)
	var brand := label("牛马宇宙", 28, Color.WHITE)
	brand.add_theme_font_override("font", _brand_font)
	row.add_child(brand)
	var divider := VSeparator.new()
	var rule_style := StyleBoxLine.new()
	rule_style.color = Album.INDIGO
	rule_style.vertical = true
	rule_style.grow_begin = -10
	rule_style.grow_end = -10
	divider.add_theme_stylebox_override("separator", rule_style)
	row.add_child(divider)
	row.add_child(label("创建角色" if creating else "游戏大厅", 18, Album.MUTED))
	spacer(row)
	if creating:
		row.add_child(_settings_button())
		return header
	var assets := _lobby_button("资产管理", "backpack", _open_asset_manager)
	assets.name = "LobbyAssetManagerButton"
	row.add_child(assets)
	row.add_child(_settings_button())
	return header

func _open_asset_manager() -> void:
	if is_instance_valid(_model_browser) or is_instance_valid(_loading_screen):
		return
	_browser_return_focus = get_viewport().gui_get_focus_owner()
	if not is_instance_valid(_browser_return_focus):
		_browser_return_focus = screen.find_child("LobbyAssetManagerButton", true, false)
	if _model_catalog == null:
		_model_catalog = ModelBrowser.Catalog.new()
	_model_browser = ModelBrowser.new()
	_model_browser.catalog = _model_catalog
	_model_browser.profile = _room_editor.data.duplicate(true) if is_instance_valid(_room_editor) and _room_editor.visible else profile.duplicate(true)
	_model_browser.close_requested.connect(_close_asset_manager)
	screen.hide()
	add_child(_model_browser)

func _close_asset_manager() -> void:
	remove_child(_model_browser)
	_model_browser.queue_free()
	_model_browser = null
	_model_catalog.release_preview_resource()
	screen.show()
	if is_instance_valid(_browser_return_focus) and _browser_return_focus.is_visible_in_tree():
		_browser_return_focus.grab_focus()
	_browser_return_focus = null

func _settings_button() -> Button:
	var settings := _lobby_button("设置", "settings", _show_settings)
	settings.name = "DisplaySettings"
	return settings

func _lobby_button(caption: String, symbol := "", action := Callable(), primary := false) -> Button:
	var control := button(caption, "", action)
	control.icon = workshop_symbol(symbol) if not symbol.is_empty() else null
	control.add_theme_constant_override("icon_max_width", 21)
	control.add_theme_constant_override("h_separation", 9)
	Album.night_button(control, primary)
	return control

func _lobby_glyph(symbol: String, extent: int) -> TextureRect:
	var glyph := workshop_picture(workshop_symbol(symbol))
	glyph.custom_minimum_size = Vector2(extent, extent)
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.modulate = Album.CHERRY
	return glyph

func _show_welcome() -> void:
	var root := VBoxContainer.new()
	root.name = "Welcome"
	root.add_theme_constant_override("separation", 0)
	root.add_child(_lobby_header(true))
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var room := _backdrop()
	room.material.set_shader_parameter("platform", true)
	room.material.set_shader_parameter("base", Vector2(.275, .836))
	workshop_place(body, room)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Album.paper(Album.SHELL, Album.INDIGO, 26, Vector2(39, 38)))
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	workshop_place(body, panel, Rect2(0.552, .5, .356, 0))
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 16)
	panel.add_child(form)
	form.add_child(label("创建你的角色", 36, Color.WHITE))
	form.add_child(label("昵称和外观将在所有游戏中共用", 16, Album.MUTED))
	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 12)
	var gender_group := ButtonGroup.new()
	for gender in ["female", "male"]:
		var option := button("女性" if gender == "female" else "男性")
		option.name = "CreateFemale" if gender == "female" else "CreateMale"
		option.toggle_mode = true
		option.button_group = gender_group
		option.button_pressed = gender == "female"
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 48
		Album.night_button(option, option.button_pressed)
		option.toggled.connect(func(active: bool):
			Album.night_button(option, active)
			if active: _welcome_avatar.build(Profile.defaults(gender)))
		gender_row.add_child(option)
	form.add_child(margin(gender_row, 0, 12, 0, 0))

	var name_group := VBoxContainer.new()
	name_group.add_theme_constant_override("separation", 8)
	name_group.add_child(label("角色昵称", 16, Color.WHITE))
	var input := LineEdit.new()
	input.name = "Nickname"
	input.max_length = Profile.MAX_NAME_LENGTH
	input.placeholder_text = "输入昵称"
	input.custom_minimum_size.y = 56
	input.add_theme_font_size_override("font_size", 19)
	Album.input_skin(input)
	name_group.add_child(input)
	var error := label("", 13, Color("#f3aa99"))
	error.name = "NicknameError"
	error.custom_minimum_size.y = 20
	name_group.add_child(error)
	form.add_child(margin(name_group, 0, 15, 0, 0))
	var accept := func():
		var cleaned := Profile.clean_name(input.text)
		if cleaned.is_empty():
			error.text = "请输入昵称后继续"
			input.grab_focus()
			return
		var initial := Profile.defaults("male" if gender_group.get_pressed_button().name == "CreateMale" else "female")
		initial.name = cleaned
		if Profile.write(initial, profile_path) != OK:
			error.text = "角色保存失败，请重试"
			return
		profile = initial
		_show_lobby(LobbyTab.FACE)
	input.text_submitted.connect(func(_value: String): accept.call())
	input.text_changed.connect(func(_value: String): error.text = "")
	var create := _lobby_button("下一步  调整外观", "chevron", accept, true)
	create.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	create.name = "CreateCharacter"
	create.custom_minimum_size.y = 55
	form.add_child(create)
	var surface := Control.new()
	surface.clip_contents = true
	workshop_place(body, surface, Rect2(.05, .045, .45, .835))
	var preview := _avatar_stage(surface)
	workshop_place(body, _preview_hint(true), Rect2(.275, .87, 0, 0), Vector4(-64,0,64,31))
	_mount(root)
	preview.setup(2.08, 7.20, false, true)
	preview.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.camera.size = 4.60
	_welcome_avatar = preview.avatar
	_welcome_avatar.rotation.y = 0.27
	_welcome_avatar.build(Profile.defaults())

	input.grab_focus()

func _show_lobby(initial_tab := LobbyTab.GAMES) -> void:
	get_window().title = "牛马宇宙 · 游戏大厅"
	Inventory.restore_game_rewards(profile_path)
	_owned_cosmetics = Profile.Collection.owned(profile_path, profile.wardrobe)
	var root := VBoxContainer.new()
	root.name = "Lobby"
	root.add_theme_constant_override("separation", 0)
	root.add_child(_lobby_header())
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var room := _backdrop()
	room.material.set_shader_parameter("platform", true)
	workshop_place(body, room)

	var stage_area := Control.new()
	stage_area.clip_contents = true
	workshop_place(body, stage_area, Rect2(0.025, 0.087, 0.360, 0.721))
	var preview := _avatar_stage(stage_area)

	var identity := VBoxContainer.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_theme_constant_override("separation", 3)
	var nickname := label(str(profile.name), 32, Color.WHITE)
	nickname.name = "CharacterName"
	nickname.add_theme_font_override("font", _brand_font)
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.tooltip_text = str(profile.name)
	identity.add_child(nickname)
	identity.add_child(label("已拥有 %d 件装扮" % _owned_cosmetics.size(), 15, Album.MUTED))
	workshop_place(body, identity, Rect2(0.036, .046, .32, 0))
	var hint := _preview_hint(true)
	workshop_place(body, hint, Rect2(.205, .813, 0, 0), Vector4(-63, 0, 63, 31))
	var progress := _progress_summary()
	workshop_place(body, progress, Rect2(.062, .885, .286, 0))

	var album := VBoxContainer.new()
	album.add_theme_constant_override("separation", 15)
	var tabs := _lobby_tabs()
	album.add_child(tabs)
	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	album.add_child(pages)
	var catalog := Library.new()
	catalog.name = "GameCatalog"
	workshop_place(pages, catalog)
	catalog.build(self, GAMES, profile_path)
	var catalog_panel := Album.new()
	var light_panel := catalog_panel.get_theme_stylebox("panel")
	var night_panel := Album.paper(Album.SHELL, Color("#414a74"), 24, Vector2(23, 20))
	catalog_panel.add_theme_stylebox_override("panel", night_panel)
	catalog_panel.add_child(album)
	workshop_place(body, catalog_panel, Rect2(.404, .038, .565, .915))

	_mount(root)
	for id: String in _pending_cosmetics.keys():
		_unlock_cosmetic(id)
	preview.setup(2.09, 7.3, false, true)
	_room_camera(preview)
	var frame_preview := func(editing: bool):
		hint.visible = not editing
		identity.visible = not editing
		progress.visible = not editing
		room.material.set_shader_parameter("platform", not editing)
		catalog_panel.add_theme_stylebox_override("panel", night_panel if tabs.current_tab == LobbyTab.GAMES else light_panel)
		stage_area.set_anchor(SIDE_LEFT, 0.005 if editing else .025, true)
		stage_area.set_anchor(SIDE_RIGHT, 0.402 if editing else .385, true)
		stage_area.set_anchor(SIDE_TOP, 0.045 if editing else .087, true)
		stage_area.set_anchor(SIDE_BOTTOM, 1.0 if editing else .808, true)
	tabs.tab_changed.connect(_change_lobby_tab.bind(tabs, pages, catalog, preview, nickname, frame_preview))
	lobby_avatar = preview.avatar
	lobby_avatar.rotation.y = -0.06
	lobby_avatar.build(profile)
	tabs.current_tab = initial_tab

func _progress_summary() -> VBoxContainer:
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 9)
	var store := Store.new()
	# Reading a lobby summary must not migrate or commit an older world save.
	if not profile_path.is_empty():
		var save := Profile.read_record(profile_path.get_basename() + ".space.json")
		if save.get("format") == Store.FORMAT and save.get("settings") is Dictionary:
			store.data.settings = save.settings
	var level := store.hunter_level()
	var row := HBoxContainer.new()
	row.add_child(label("我的空间    Lv.%d" % level, 17, Color.WHITE))
	spacer(row)
	var xp := label(store.experience_caption(), 15, Album.MINT)
	xp.name = "HunterXP"
	row.add_child(xp)
	summary.add_child(row)
	var gauge := ProgressBar.new()
	gauge.name = "HunterProgress"
	gauge.show_percentage = false
	gauge.custom_minimum_size.y = 7
	gauge.add_theme_stylebox_override("background", Album.paper(Album.INDIGO, Album.INDIGO, 4))
	gauge.add_theme_stylebox_override("fill", Album.paper(Album.MINT, Album.MINT, 4))
	gauge.max_value = maxi(1, Store.xp_for(level+1)-Store.xp_for(level))
	gauge.value = gauge.max_value if level == Store.LEVEL_CAP else int(store.preference("hunter_xp",0))-Store.xp_for(level)
	summary.add_child(gauge)
	return summary

func _lobby_tabs() -> TabBar:
	var bar := LobbyTabBar.new()
	bar.name = "LobbyTabs"
	bar.focus_mode = Control.FOCUS_ALL
	bar.tab_alignment = TabBar.ALIGNMENT_CENTER
	bar.add_theme_font_override("font", _brand_font)
	bar.add_theme_font_size_override("font_size", 20)
	bar.add_theme_color_override("font_selected_color", Album.SHELL)
	bar.add_theme_color_override("font_unselected_color", Color.WHITE)
	bar.add_theme_color_override("font_hovered_color", Color.WHITE)
	bar.add_theme_color_override("icon_selected_color", Album.SHELL)
	bar.add_theme_color_override("icon_unselected_color", Color.WHITE)
	bar.add_theme_color_override("icon_hovered_color", Color.WHITE)
	var pad := Vector2(24 + LobbyTabBar.EDGE_INSET, 9)
	bar.set_tab_style("tab_selected", Album.paper(Album.MINT, Album.MINT, 12, pad))
	bar.set_tab_style("tab_unselected", Album.paper(Color("#282e4a"), Album.INDIGO, 12, pad))
	bar.set_tab_style("tab_hovered", Album.paper(Album.INDIGO, Album.MINT, 12, pad))
	bar.set_tab_style("tab_focus", bar.get_theme_stylebox("tab_focus").duplicate())
	bar.add_theme_constant_override("h_separation", 8)
	for tab: Array in [["游戏", "gamepad"], ["背包", "backpack"], ["装扮", "hanger"], ["捏脸", "face"]]:
		bar.add_tab(tab[0], workshop_symbol(tab[1]))
		bar.set_tab_icon_max_width(bar.tab_count - 1, 23)
	bar.current_tab = LobbyTab.GAMES
	return bar

func _change_lobby_tab(index: int, tabs: TabBar, pages: Control, catalog: VBoxContainer,
		preview: Preview, nickname: Label, frame_preview: Callable) -> void:
	var editing := index in [LobbyTab.WARDROBE, LobbyTab.FACE]
	if is_instance_valid(_room_editor) and _room_editor.visible and not editing:
		if _room_editor.has_unsaved_changes():
			if not _room_editor._save_character():
				tabs.set_block_signals(true)
				tabs.current_tab = LobbyTab.WARDROBE if _room_editor.wardrobe_tools.visible else LobbyTab.FACE
				tabs.set_block_signals(false)
				return
			_room_character_saved(_room_editor.data, nickname)
		_room_editor.finish_fitting()
		_room_editor.hide()
		_room_editor.set_process(false)
		_room_camera(preview)
		preview.avatar.rotation.y = -0.06
	catalog.visible = index == LobbyTab.GAMES
	frame_preview.call(editing)
	var bag := pages.get_node_or_null("Inventory") as Inventory
	if index == LobbyTab.BAG and bag != null and bag.character_style != Profile.fit_style(profile):
		pages.remove_child(bag)
		bag.queue_free()
		bag = null
	if index == LobbyTab.BAG and bag == null:
		bag = Inventory.new()
		bag.name = "Inventory"
		bag.build(profile_path, profile.wardrobe, workshop_symbol, Profile.fit_style(profile))
		bag.try_on.connect(func(slot: int, item: int):
			tabs.current_tab = LobbyTab.WARDROBE
			_room_editor._select_wardrobe_slot(slot)
			_room_editor._equip_wardrobe_index(item))
		workshop_place(pages, bag)
	if bag != null:
		bag.visible = index == LobbyTab.BAG
	if editing:
		if not is_instance_valid(_room_editor):
			_room_editor = RoomEditor.new()
			_room_editor.name = "RoomEditor"
			_room_editor.room_preview = preview
			_room_editor.preview_nickname = nickname
			_room_editor.managed = true
			_room_editor.editing = true
			_room_editor.start_in_wardrobe = index == LobbyTab.WARDROBE
			_room_editor.save_path = profile_path
			_room_editor.data = profile.duplicate(true)
			_room_editor.completed.connect(_room_character_saved.bind(nickname))
			workshop_place(pages, _room_editor)
		_room_editor.open_page(index == LobbyTab.WARDROBE)

func _room_character_saved(character: Dictionary, nickname: Label) -> void:
	profile = character.duplicate(true)
	lobby_avatar.settings.name = profile.name
	nickname.text = str(profile.name)
	nickname.tooltip_text = nickname.text

func _room_camera(preview: Preview) -> void:
	var height := Profile.height_factor(profile)
	preview.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.camera.size = 4.35 * maxf(height, 1.0)
	preview.camera.position = Vector3(0, 2.09 * height, 7.3)

func _show_settings() -> void:
	if screen.has_node("LobbySettingsOverlay"):
		return
	var overlay := CanvasLayer.new()
	overlay.name = "LobbySettingsOverlay"
	screen.add_child(overlay)
	var backdrop := ColorRect.new()
	backdrop.color = Color("#0c1135b7")
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dialog := AcceptDialog.new()
	dialog.name = "LobbySettings"
	dialog.title = "设置"
	dialog.ok_button_text = "完成"
	dialog.min_size = Vector2i(390, 232)
	dialog.borderless = true
	dialog.exclusive = true
	dialog.transparent_bg = true
	dialog.transparent = true
	dialog.add_theme_stylebox_override("panel", Album.paper(Album.MILK, Album.SEAM, 21, Vector2(20, 16)))
	Album.button_skin(dialog.get_ok_button(), true)
	dialog.get_ok_button().custom_minimum_size = Vector2(100, 34)
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 14)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	heading.add_child(_lobby_glyph("settings", 23))
	heading.add_child(workshop_title("设置", 24, Album.INK))
	options.add_child(heading)
	var fullscreen := CheckButton.new()
	fullscreen.name = "LobbyFullscreen"
	fullscreen.text = "全屏显示"
	fullscreen.button_pressed = get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	Album.button_skin(fullscreen, false, Vector2(12, 8))
	fullscreen.toggled.connect(func(enabled: bool):
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED)
	options.add_child(fullscreen)
	var exit_game := _lobby_button("退出游戏")
	exit_game.name = "LobbyQuitGame"
	options.add_child(exit_game)
	var save_error := label("", 15, Album.CHERRY)
	save_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_error.hide()
	options.add_child(save_error)
	exit_game.pressed.connect(func():
		if not save_error.visible and is_instance_valid(_room_editor) and _room_editor.visible:
			if _room_editor.has_unsaved_changes():
				if not _room_editor._save_character():
					save_error.text = _room_editor.toast_label.text
					save_error.show()
					exit_game.text = "放弃修改并退出"
					dialog.get_ok_button().grab_focus()
					return
		get_tree().quit())
	dialog.add_child(options)
	overlay.add_child(dialog)
	dialog.confirmed.connect(overlay.queue_free)
	dialog.canceled.connect(overlay.queue_free)
	dialog.popup_centered()

func _avatar_stage(area: Control) -> Preview:
	var surface := SubViewportContainer.new()
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.stretch = true
	area.add_child(surface)
	var target := SubViewport.new()
	target.own_world_3d = true
	target.transparent_bg = true
	target.msaa_3d = Viewport.MSAA_4X
	surface.add_child(target)
	Cursor.add_viewport_surface(target, Control.CURSOR_DRAG)
	var preview := Preview.new()
	target.add_child(preview)
	surface.gui_input.connect(func(event: InputEvent):
		if is_instance_valid(_room_editor) and _room_editor.is_visible_in_tree():
			_room_editor._preview_input(event)
		elif is_instance_valid(preview.avatar) and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			preview.avatar.rotation.y += event.relative.x * 0.012)
	return preview

func _preview_hint(in_room := false) -> PanelContainer:
	var pill := PanelContainer.new()
	var ink := Color.WHITE if in_room else CREAM
	var style := Album.paper(Color("#171e3f9a"), Color("#d7e1ff46"), 15, Vector2(6, 3)) if in_room else workshop_box(Color("#29423cd9"), 17, EDGE, 4)
	pill.add_theme_stylebox_override("panel", style)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph := workshop_picture(workshop_symbol("mouse"))
	glyph.custom_minimum_size = Vector2(17, 17)
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.modulate = ink
	row.add_child(glyph)
	var hint := label("拖动旋转", 14, ink)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hint)
	pill.add_child(row)
	return pill

func _add_preview_hint(area: Control) -> void:
	workshop_place(area, _preview_hint(), Rect2(0, 1, 0, 0), Vector4(18, -52, 141, -17))

func _process(delta: float) -> void:
	if is_instance_valid(_model_browser):
		return
	if is_instance_valid(lobby_avatar):
		if not is_instance_valid(_room_editor) or not _room_editor.visible:
			lobby_avatar.animate(delta)
	elif is_instance_valid(_welcome_avatar):
		_welcome_avatar.animate(delta)


func _launch(entry: Entry) -> void:
	if is_instance_valid(_loading_screen) or screen.name != "Lobby":
		return
	var cover := LoadingScreen.new()
	cover.build(entry.title, entry.cover, entry.accent)
	add_child(cover)
	_loading_screen = cover
	cover.begin_reading("正在读取游戏资源")
	await cover.wait_for_paint()
	if not _owns_loading(cover):
		return
	var packed := await _load_game_scene(entry.scene_path, cover)
	if not _owns_loading(cover):
		return
	if packed == null or not packed.can_instantiate():
		_show_load_failure(cover)
		return
	cover.update_progress(26, "正在准备游戏场景")
	var node := packed.instantiate()
	var game := node as Game
	if game == null:
		node.free()
		_show_load_failure(cover)
		return
	game.profile_path = profile_path
	game.exit_text = "返回大厅"
	game.character_data = profile.duplicate(true)
	game.loading_screen = cover
	game.cosmetic_earned.connect(_unlock_cosmetic)
	game.exit_requested.connect(func():
		if game != screen:
			return
		var saved := Profile.read(profile_path)
		if not saved.is_empty():
			profile = saved
		_show_lobby())
	get_window().title = "牛马宇宙 · " + entry.title
	_mount(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	if not _owns_loading(cover) or game != screen:
		return
	await game.reveal_loaded_world()
	if not is_inside_tree() or is_queued_for_deletion() or game != screen:
		return
	Library.record_play(profile_path, entry)
	_loading_screen = null
	game_entered.emit()

func _unlock_cosmetic(id: String) -> void:
	if _owned_cosmetics.has(id):
		_pending_cosmetics.erase(id)
		return
	if not Profile.Collection.SOURCES.has(id):
		return
	var error := Profile.Collection.grant(profile_path, id)
	if error != OK and error != ERR_ALREADY_EXISTS:
		if not _pending_cosmetics.has(id):
			_cosmetic_notice("装扮未能保存，返回大厅时会重试")
		_pending_cosmetics[id] = true
		return
	_pending_cosmetics.erase(id)
	_owned_cosmetics[id] = true
	if id.begins_with("weapon_skin_"):
		_cosmetic_notice("武器涂装已收入庄园武器库 · " + str(Profile.Collection.source(id)))
		return
	if error == OK:
		for slot: String in Profile.Wardrobe.SLOTS:
			var item := Profile.Wardrobe.item(slot, id, Profile.fit_style(profile))
			if not item.is_empty():
				_cosmetic_notice("装扮已收入背包 · " + str(item[1]))
				break

func _cosmetic_notice(caption: String) -> void:
	var stack := screen.get_node_or_null("CosmeticNotices/Messages") as VBoxContainer
	if stack == null:
		var layer := CanvasLayer.new()
		layer.name = "CosmeticNotices"
		layer.layer = 85
		screen.add_child(layer)
		stack = VBoxContainer.new()
		stack.name = "Messages"
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		stack.grow_horizontal = Control.GROW_DIRECTION_BOTH
		stack.offset_top = 70
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Album.paper(Album.MILK, Album.SEAM, 15, Vector2(18, 8)))
	stack.add_child(card)
	var message := label(caption, 17, Album.INK)
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(message)
	var fade := card.create_tween()
	fade.tween_interval(3)
	fade.tween_property(card, "modulate:a", 0.0, 0.3)
	fade.tween_callback(card.queue_free)

func _owns_loading(cover: Variant) -> bool:
	# A previous loading screen can already have been freed across an await.
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(cover) \
		and cover == _loading_screen and cover.is_inside_tree() and not cover.is_queued_for_deletion()

func _cancel_loading() -> void:
	if is_instance_valid(_loading_screen):
		_loading_screen.queue_free()
	_loading_screen = null

func _exit_tree() -> void:
	_cancel_loading()
	if _scene_worker:
		_scene_worker.wait_to_finish()
		_scene_worker = null

func _load_game_scene(path: String, cover: LoadingScreen) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return null
	# A cancelled read still owns its worker until it finishes. Serialize loads
	# so two games cannot prepare the same dependencies on different threads.
	while _scene_worker:
		await get_tree().process_frame
		if not _owns_loading(cover):
			return null
	var cached := ResourceLoader.get_cached_ref(path) as PackedScene
	if cached:
		return cached
	# On 4.7.2 the threaded request API left RefCounted objects at shutdown
	# in our scene-loading tests. A single joined reader avoids that path.
	# Only resource I/O runs here. Instantiation and UI stay on the main thread.
	var worker := Thread.new()
	if worker.start(ResourceLoader.load.bind(path, "PackedScene")) != OK:
		return ResourceLoader.load(path, "PackedScene") as PackedScene
	_scene_worker = worker
	while worker.is_alive():
		await get_tree().process_frame
		if _scene_worker != worker:
			return null
	var packed := worker.wait_to_finish() as PackedScene
	_scene_worker = null
	return packed

func _show_load_failure(cover: LoadingScreen) -> void:
	cover.fail("游戏资源加载失败，请返回大厅重试。")
	cover.dismissed.connect(func():
		if _loading_screen == cover:
			_cancel_loading()
	, CONNECT_ONE_SHOT)
