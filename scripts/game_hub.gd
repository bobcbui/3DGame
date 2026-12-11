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

const ROOM := preload("res://assets/lobby/bedroom.webp")
const CHERRIES := preload("res://assets/lobby/cherry-orbit.svg")
const LOBBY_HERO := preload("res://games/princess/assets/estate_cover.webp")
const GALLERY_ART := {
	&"PlayCultivation": LOBBY_HERO,
	&"PlaySdfSpace": LOBBY_HERO,
	&"PlayCargoShip": preload("res://games/shooter/assets/ruin_cover.webp"),
	&"PlayHarbor": preload("res://assets/terrace/harbor-card.webp"),
	&"PlayRunner": preload("res://assets/terrace/runner-card.webp"),
	&"PlayRacing": preload("res://assets/terrace/racing-card.webp"),
	&"PlayDefense": preload("res://assets/terrace/defense-card.webp"),
	&"PlayCourier": preload("res://assets/terrace/courier-card.webp"),
}

signal game_entered
const GAMES: Array[Entry] = [
	preload("res://games/princess/game.tres"),
	preload("res://games/sdf/game.tres"),
	preload("res://games/town/game.tres"),
	preload("res://games/shooter/game.tres"),
	preload("res://games/harbor/game.tres"),
	preload("res://games/runner/game.tres"),
	preload("res://games/racing/game.tres"),
	preload("res://games/defense/game.tres"),
	preload("res://games/courier/game.tres"),
]

var profile_path := Profile.SAVE_PATH
var profile: Dictionary
var screen: Control
var lobby_avatar: MorphAvatar
var _welcome_avatar: MorphAvatar
var _loading_screen: LoadingScreen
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

func _lobby_header() -> PanelContainer:
	var header := PanelContainer.new()
	var bar := Album.paper(Album.MILK, Album.SEAM, 0, Vector2(37, 10))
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
	var brand := label("牛马宇宙", 28, Album.INK)
	brand.add_theme_font_override("font", _brand_font)
	row.add_child(brand)
	var divider := VSeparator.new()
	var rule_style := StyleBoxLine.new()
	rule_style.color = Album.SEAM
	rule_style.vertical = true
	rule_style.grow_begin = -10
	rule_style.grow_end = -10
	divider.add_theme_stylebox_override("separator", rule_style)
	row.add_child(divider)
	row.add_child(label("游戏大厅", 19, Album.CHERRY))
	spacer(row)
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
	Album.button_skin(control, primary)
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
	var left_brand := HBoxContainer.new()
	left_brand.add_child(workshop_brand())
	var header_actions := HBoxContainer.new()
	header_actions.add_child(_settings_button())
	root.add_child(workshop_header(left_brand, header_actions, workshop_title("创建角色", 27, CREAM)))
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 30)
	var body := margin(split, 36, 27, 36, 32)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 415
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.75
	split.add_child(left)
	spacer(left, false)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 16)
	left.add_child(workshop_paper(form, false, 25))
	form.add_child(workshop_title("创建你的角色", 43))
	var introduction := label("为角色取个昵称，再调整喜欢的外观。", 17, SOFT)
	introduction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(introduction)

	var name_group := VBoxContainer.new()
	name_group.add_theme_constant_override("separation", 8)
	name_group.add_child(label("角色昵称", 14, PAPER))
	var input := LineEdit.new()
	input.name = "Nickname"
	input.max_length = Profile.MAX_NAME_LENGTH
	input.placeholder_text = "输入昵称"
	input.custom_minimum_size.y = 56
	input.add_theme_font_size_override("font_size", 19)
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
		var initial := Profile.defaults()
		initial.name = cleaned
		if Profile.write(initial, profile_path) != OK:
			error.text = "角色保存失败，请重试"
			return
		profile = initial
		_show_lobby(LobbyTab.FACE)
	input.text_submitted.connect(func(_value: String): accept.call())
	input.text_changed.connect(func(_value: String): error.text = "")
	var create := workshop_button("下一步：调整外观", "chevron", accept, true)
	create.name = "CreateCharacter"
	create.custom_minimum_size.y = 55
	form.add_child(create)
	form.add_child(label("昵称与外观会在各游戏中共用。", 13, SOFT))
	spacer(left, false)

	var hero := workshop_card(Color("#fdf0d949"), 26, 1)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.custom_minimum_size.x = 380
	split.add_child(hero)
	var surface := Control.new()
	surface.clip_contents = true
	hero.add_child(surface)
	var preview := _avatar_stage(surface)
	var caption := workshop_title("角色预览", 21, CREAM)
	caption.add_theme_color_override("font_outline_color", NIGHT)
	caption.add_theme_constant_override("outline_size", 3)
	caption.position = Vector2(24, 22)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(caption)
	_add_preview_hint(surface)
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
	workshop_place(body, workshop_picture(ROOM))

	var stage_area := Control.new()
	stage_area.clip_contents = true
	workshop_place(body, stage_area, Rect2(0.067, 0.130, 0.330, 0.717))
	var preview := _avatar_stage(stage_area)

	var identity_plate := PanelContainer.new()
	identity_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity_plate.add_theme_stylebox_override("panel", Album.paper(Color("#fffaf0f5"), Album.SEAM, 18, Vector2(18, 9)))
	var identity := VBoxContainer.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_theme_constant_override("separation", 0)
	identity.add_child(label("我的角色", 14, Album.CHERRY))
	var nickname := workshop_title(str(profile.name), 30, Album.INK)
	nickname.name = "CharacterName"
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.tooltip_text = str(profile.name)
	identity.add_child(nickname)
	identity_plate.add_child(identity)
	workshop_place(body, identity_plate, Rect2(0.030, 0.035, 0.139, 0))

	var hint := _preview_hint(true)
	workshop_place(body, hint, Rect2(0.233, 0.842, 0, 0), Vector4(-57, 0, 57, 29))

	var album := VBoxContainer.new()
	album.add_theme_constant_override("separation", 15)
	var tabs := _lobby_tabs()
	album.add_child(margin(tabs, 0, 2, 26, 0))
	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	album.add_child(pages)
	var catalog := VBoxContainer.new()
	catalog.name = "GameCatalog"
	catalog.add_theme_constant_override("separation", 15)
	workshop_place(pages, catalog)
	catalog.add_child(_featured_game(GAMES[0]))
	_build_gallery(catalog)
	var catalog_panel := Album.new()
	catalog_panel.add_child(album)
	workshop_place(body, catalog_panel, Rect2(0.404, 0.043, 0.569, 0.898))

	_mount(root)
	for id: String in _pending_cosmetics.keys():
		_unlock_cosmetic(id)
	preview.setup(2.09, 7.3, false, true)
	_room_camera(preview)
	var frame_preview := func(editing: bool):
		hint.visible = not editing
		stage_area.set_anchor(SIDE_LEFT, 0.005 if editing else 0.067, true)
		stage_area.set_anchor(SIDE_RIGHT, 0.402 if editing else 0.397, true)
		stage_area.set_anchor(SIDE_TOP, 0.045 if editing else 0.130, true)
		stage_area.set_anchor(SIDE_BOTTOM, 1.0 if editing else 0.847, true)
	tabs.tab_changed.connect(_change_lobby_tab.bind(tabs, pages, catalog, preview, nickname, frame_preview))
	lobby_avatar = preview.avatar
	lobby_avatar.rotation.y = -0.06
	lobby_avatar.build(profile)
	tabs.current_tab = initial_tab

func _lobby_tabs() -> TabBar:
	var bar := LobbyTabBar.new()
	bar.name = "LobbyTabs"
	bar.focus_mode = Control.FOCUS_ALL
	bar.tab_alignment = TabBar.ALIGNMENT_CENTER
	bar.add_theme_font_override("font", _terrace_display)
	bar.add_theme_font_size_override("font_size", 22)
	bar.add_theme_color_override("font_selected_color", Color.WHITE)
	bar.add_theme_color_override("font_unselected_color", Album.TYPE)
	bar.add_theme_color_override("font_hovered_color", Album.CHERRY)
	bar.add_theme_color_override("icon_selected_color", Color.WHITE)
	bar.add_theme_color_override("icon_unselected_color", Album.CHERRY)
	bar.add_theme_color_override("icon_hovered_color", Album.CHERRY)
	var pad := Vector2(24 + LobbyTabBar.EDGE_INSET, 9)
	bar.set_tab_style("tab_selected", Album.paper(Album.CHERRY, Album.CHERRY, 13, pad))
	bar.set_tab_style("tab_unselected", Album.paper(Album.CARD, Album.PAPER_EDGE, 13, pad))
	bar.set_tab_style("tab_hovered", Album.paper(Album.PETAL, Album.SEAM, 13, pad))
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
		if _room_editor.data != profile or _room_editor.preview_pending:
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
	backdrop.color = Color("#48253785")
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
			if _room_editor.data != profile or _room_editor.preview_pending:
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

func _featured_game(entry: Entry) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "FeaturedGame"
	frame.custom_minimum_size.y = 269
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.85
	frame.add_theme_stylebox_override("panel", Album.paper(Album.CARD, Album.PAPER_EDGE, 18, Vector2(5, 5)))
	var cover := Control.new()
	frame.add_child(cover)
	var photo := workshop_picture(LOBBY_HERO, 13, true)
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	workshop_place(cover, photo)
	var caption := VBoxContainer.new()
	caption.add_theme_constant_override("separation", 0)
	caption.alignment = BoxContainer.ALIGNMENT_END
	var genre := label(entry.genre, 16, Color("ffdfa9"))
	var title := workshop_title(entry.title, 40, Color("fff8eb"))
	var description := label(entry.description, 16, Color("fff6e6"))
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for line: Label in [genre, title, description]:
		line.add_theme_color_override("font_shadow_color", Color("1a2826df"))
		line.add_theme_constant_override("shadow_offset_y", 2)
		caption.add_child(line)
	workshop_place(cover, caption, Rect2(0, 1, 1, 0), Vector4(24, -120, -173, -16))

	var invitation := PanelContainer.new()
	invitation.add_theme_stylebox_override("panel", Album.paper(Color("fff0e8"), Album.SEAM, 20, Vector2(12, 6)))
	var content := HBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 8)
	content.add_child(_lobby_glyph("play", 20))
	content.add_child(label("进入游戏", 20, Album.INK))
	invitation.add_child(content)
	workshop_place(cover, invitation, Rect2(1, 1, 0, 0), Vector4(-154, -63, -18, -17))

	var play := Button.new()
	play.name = entry.button_name
	play.accessibility_name = "进入" + entry.title
	play.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play.pressed.connect(_launch.bind(entry))
	play.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	play.add_theme_stylebox_override("hover", Album.paper(Color("ffffff0a"), Color("ffe3bb"), 13, Vector2.ZERO))
	play.add_theme_stylebox_override("pressed", Album.paper(Color("75425826"), Album.SEAM, 13, Vector2.ZERO))
	var focus := Album.paper(Color.TRANSPARENT, Color("ffdc99"), 13, Vector2.ZERO)
	focus.draw_center = false
	focus.set_border_width_all(3)
	play.add_theme_stylebox_override("focus", focus)
	workshop_place(cover, play)
	return frame

func _build_gallery(catalog: VBoxContainer) -> void:
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 9)
	navigation.add_child(workshop_title("更多游戏", 24, Album.INK))
	var line := ColorRect.new()
	line.color = Album.PAPER_EDGE
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	navigation.add_child(line)
	var previous := _lobby_button("", "previous")
	previous.name = "PreviousGames"
	previous.tooltip_text = "上一组游戏"
	previous.custom_minimum_size = Vector2(36, 33)
	var more := _lobby_button("", "chevron")
	more.name = "MoreGames"
	more.tooltip_text = "下一组游戏"
	more.custom_minimum_size = Vector2(36, 33)
	var page := label("", 15, Album.TYPE)
	page.name = "GamePage"
	page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	navigation.add_child(previous)
	navigation.add_child(page)
	navigation.add_child(more)
	catalog.add_child(navigation)
	var carousel := ScrollContainer.new()
	carousel.name = "OtherGames"
	carousel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	carousel.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	carousel.follow_focus = true
	carousel.custom_minimum_size.y = 175
	carousel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog.add_child(carousel)
	var games := HBoxContainer.new()
	games.name = "GameList"
	const GAP := 12
	const PER_PAGE := 3
	games.add_theme_constant_override("separation", GAP)
	games.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carousel.add_child(games)
	for entry in GAMES.slice(1):
		games.add_child(_game_card(entry))
	carousel.resized.connect(func():
		var width := floorf((carousel.size.x - GAP * (PER_PAGE - 1)) / PER_PAGE)
		for card: Control in games.get_children():
			card.custom_minimum_size.x = maxf(width, 170.0))
	var bar := carousel.get_h_scroll_bar()
	previous.pressed.connect(func(): carousel.scroll_horizontal -= roundi(carousel.size.x) + GAP)
	more.pressed.connect(func(): carousel.scroll_horizontal += roundi(carousel.size.x) + GAP)
	var update_page := func():
		previous.disabled = bar.value < 5
		more.disabled = bar.value + bar.page >= bar.max_value - 5
		var pages := ceili(float(games.get_child_count()) / PER_PAGE)
		var current := 1 + roundi(bar.value / maxf(1, carousel.size.x + GAP))
		page.text = "%d / %d" % [clampi(current, 1, pages), pages]
	bar.value_changed.connect(func(_value: float): update_page.call())
	bar.changed.connect(update_page)
	update_page.call()

func _game_card(entry: Entry) -> Button:
	var card := _lobby_button("", "", _launch.bind(entry))
	card.name = entry.button_name
	card.accessibility_name = entry.title
	Album.button_skin(card, false, Vector2.ZERO, 15)
	card.tooltip_text = "%s\n%s" % [entry.genre, entry.description]
	card.custom_minimum_size = Vector2(170, 175)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var art := workshop_picture(GALLERY_ART.get(entry.button_name, entry.cover), 11)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	workshop_place(card, art, Rect2(0, 0, 1, 1), Vector4(5, 5, -5, -67))
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 0)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(workshop_title(entry.title, 22, Album.INK))
	footer.add_child(label(entry.genre, 14, Album.TYPE))
	workshop_place(card, footer, Rect2(0, 1, 1, 0), Vector4(13, -62, -29, -7))
	workshop_place(card, _lobby_glyph("chevron", 16), Rect2(1, 1, 0, 0), Vector4(-31, -48, -12, -23))
	return card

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
	var ink := Album.TYPE if in_room else CREAM
	var style := Album.paper(Color("#fff7f0eb"), Album.SEAM, 15, Vector2(6, 3)) if in_room else workshop_box(Color("#29423cd9"), 17, EDGE, 4)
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
	cover.build(entry.title, GALLERY_ART.get(entry.button_name, entry.cover), entry.accent)
	add_child(cover)
	_loading_screen = cover
	await cover.stage(0, "正在读取游戏资源")
	var packed := await _load_game_scene(entry.scene_path, cover)
	if packed == null or not packed.can_instantiate():
		_show_load_failure(cover)
		return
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
		var saved := Profile.read(profile_path)
		if not saved.is_empty():
			profile = saved
		_show_lobby())
	get_window().title = "牛马宇宙 · " + entry.title
	_mount(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await game.reveal_loaded_world()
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

func _load_game_scene(path: String, cover: LoadingScreen) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path, "PackedScene"):
		return null
	if ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return null
	var progress := []
	while true:
		match ResourceLoader.load_threaded_get_status(path, progress):
			ResourceLoader.THREAD_LOAD_LOADED:
				return ResourceLoader.load_threaded_get(path) as PackedScene
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var ratio := float(progress[0]) if not progress.is_empty() else 0.0
				await cover.stage(ratio * 26.0, "正在读取游戏资源")
			ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path)
				return null
			_:
				return null
	return null

func _show_load_failure(cover: LoadingScreen) -> void:
	cover.fail("游戏资源加载失败，请返回大厅重试。")
	cover.dismissed.connect(func():
		_loading_screen = null
		cover.queue_free()
	, CONNECT_ONE_SHOT)
