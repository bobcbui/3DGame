extends "res://scripts/workshop_ui.gd"

const Profile = preload("res://scripts/character_profile.gd")
const Creator = preload("res://main.tscn")
const Preview = preload("res://scripts/avatar_preview.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const Game = preload("res://scripts/exploration.gd")
const Entry = preload("res://scripts/game_entry.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")
const LOBBY_HERO := preload("res://assets/terrace/island-hero.png")
const GALLERY_ART := {
	&"PlayCargoShip": preload("res://assets/terrace/cargo-card.png"),
	&"PlayHarbor": preload("res://assets/terrace/harbor-card.webp"),
	&"PlayRunner": preload("res://assets/terrace/runner-card.webp"),
}

signal game_entered
const GAMES: Array[Entry] = [
	preload("res://games/cultivation/game.tres"),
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

func _ready() -> void:
	get_window().title = "MORPH · 游戏大厅"
	_build_theme()
	workshop_background()
	if "--smoke-test" in OS.get_cmdline_user_args():
		_mount(Creator.instantiate())
		return
	profile = Profile.read(profile_path)
	if profile.is_empty():
		_show_welcome()
	else:
		_show_lobby()

func _mount(next: Control) -> void:
	lobby_avatar = null
	_welcome_avatar = null
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = next
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	get_viewport().call_deferred(&"update_mouse_cursor_state")

func _shell(screen_name: String, heading: String, shortcuts: HBoxContainer = null) -> VBoxContainer:
	var root := VBoxContainer.new()
	root.name = screen_name
	root.add_theme_constant_override("separation", 0)
	var left := HBoxContainer.new()
	left.add_child(workshop_brand())
	if shortcuts == null:
		shortcuts = HBoxContainer.new()
	var title := workshop_title(heading, 27, CREAM)
	root.add_child(workshop_header(left, shortcuts, title, "gamepad" if screen_name == "Lobby" else ""))
	return root

func _show_welcome(nickname := "") -> void:
	var root := _shell("Welcome", "角色工坊")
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
	input.text = nickname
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
		_show_creator(initial, false)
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
	preview.setup(2.08, 7.20, false)
	preview.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.camera.size = 4.60
	_welcome_avatar = preview.avatar
	_welcome_avatar.rotation.y = 0.27
	_welcome_avatar.build(Profile.defaults())

	input.grab_focus()

func _show_creator(initial: Dictionary, editing: bool, wardrobe := false) -> void:
	var studio := Creator.instantiate()
	studio.managed = true
	studio.editing = editing
	studio.start_in_wardrobe = wardrobe
	studio.save_path = profile_path
	studio.data = initial.duplicate(true)
	studio.completed.connect(_character_saved)
	if editing:
		studio.back_requested.connect(_show_lobby)
	else:
		studio.back_requested.connect(_show_welcome.bind(initial.name))
	_mount(studio)

func _character_saved(character: Dictionary) -> void:
	profile = character
	_show_lobby()

func _show_lobby() -> void:
	var shortcuts := HBoxContainer.new()
	shortcuts.add_theme_constant_override("separation", 18)
	var quick_actions := [
		["衣橱", "backpack", _show_creator.bind(profile, true, true)],
		["编辑角色", "users", _show_creator.bind(profile, true)],
		["显示设置", "settings", _show_display_settings],
	]
	for action: Array in quick_actions:
		var shortcut := workshop_button("", action[1], action[2])
		shortcut.tooltip_text = action[0]
		shortcut.custom_minimum_size = Vector2(52, 45)
		shortcut.add_theme_constant_override("icon_max_width", 27)
		workshop_button_style(shortcut, false, true)
		shortcuts.add_child(shortcut)
	var root := _shell("Lobby", "游戏大厅", shortcuts)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var stage_area := Control.new()
	stage_area.clip_contents = true
	workshop_place(body, stage_area, Rect2(0.074, 0.078, 0.340, 0.711))
	var preview := _avatar_stage(stage_area)

	var identity := VBoxContainer.new()
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_theme_constant_override("separation", 1)
	var overline := workshop_title("我的角色", 21, Color("#f7d894"))
	overline.add_theme_color_override("font_outline_color", Color("#203a3c"))
	overline.add_theme_constant_override("outline_size", 3)
	identity.add_child(overline)
	var nickname := workshop_title(str(profile.name), 44, Color("#fffaf0"))
	nickname.name = "CharacterName"
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.tooltip_text = str(profile.name)
	nickname.add_theme_color_override("font_outline_color", Color("#264a5d98"))
	nickname.add_theme_constant_override("outline_size", 5)
	identity.add_child(nickname)
	workshop_place(body, identity, Rect2(0.118, 0.061, 0.211, 0.118))

	var hint := _preview_hint()
	workshop_place(body, hint, Rect2(0.056, 0.719, 0, 0), Vector4(0, 0, 122, 35))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 11)
	var edit := workshop_button("编辑角色", "face", _show_creator.bind(profile, true), true)
	edit.name = "EditCharacter"
	edit.custom_minimum_size.y = 54
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_override("font", _terrace_display)
	edit.add_theme_font_size_override("font_size", 22)
	actions.add_child(edit)
	var wear := workshop_button("装扮", "hanger", _show_creator.bind(profile, true, true))
	wear.name = "OpenWardrobe"
	wear.custom_minimum_size.y = 54
	wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wear.add_theme_font_override("font", _terrace_display)
	wear.add_theme_font_size_override("font_size", 22)
	actions.add_child(wear)
	workshop_place(body, actions, Rect2(0.048, 0.839, 0.291, 0), Vector4(0, 0, 0, 57))

	var catalog := VBoxContainer.new()
	catalog.name = "GameCatalog"
	catalog.add_theme_constant_override("separation", 17)
	var caption := HBoxContainer.new()
	caption.add_theme_constant_override("separation", 24)
	caption.add_child(workshop_title("选择游戏", 51))
	var ornament := workshop_laurel()
	ornament.size_flags_vertical = Control.SIZE_SHRINK_END
	caption.add_child(ornament)
	var heading_rule := rule()
	heading_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.add_child(heading_rule)
	catalog.add_child(caption)
	catalog.add_child(_featured_game(GAMES[0]))
	_build_gallery(catalog)
	var parchment := workshop_paper(catalog, true, 23, 37)
	workshop_place(body, parchment, Rect2(0.352, 0.045, 0.641, 0.903))

	_mount(root)
	preview.setup(2.09, 7.3, false)
	preview.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview.camera.size = 4.35
	preview.avatar.direct_light_gain = 1.05
	lobby_avatar = preview.avatar
	lobby_avatar.rotation.y = -0.06
	lobby_avatar.build(profile)

func _show_display_settings() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "显示设置"
	dialog.ok_button_text = "完成"
	dialog.min_size = Vector2i(365, 158)
	dialog.exclusive = true
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 10)
	var fullscreen := CheckButton.new()
	fullscreen.name = "LobbyFullscreen"
	fullscreen.text = "全屏显示"
	fullscreen.button_pressed = get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	fullscreen.add_theme_color_override("font_color", PAPER)
	fullscreen.add_theme_color_override("font_hover_color", MINT)
	fullscreen.toggled.connect(func(enabled: bool):
		get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED)
	options.add_child(fullscreen)
	dialog.add_child(options)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _featured_game(entry: Entry) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = "FeaturedGame"
	frame.custom_minimum_size.y = 352
	var rim := workshop_box(Color("#fff1cc"), 27, GOLD, 4)
	rim.set_border_width_all(2)
	rim.shadow_color = Color("#76603155")
	rim.shadow_size = 6
	frame.add_theme_stylebox_override("panel", rim)
	var surface := Control.new()
	frame.add_child(surface)
	var photo := workshop_picture(LOBBY_HERO, 22, true)
	workshop_place(surface, photo)
	var details := VBoxContainer.new()
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.add_theme_constant_override("separation", 7)
	var title := workshop_title(entry.title, 53, Color("#fffaf0"))
	title.add_theme_color_override("font_outline_color", Color("#193c30"))
	title.add_theme_constant_override("outline_size", 3)
	details.add_child(title)
	var genre := HBoxContainer.new()
	genre.add_theme_constant_override("separation", 9)
	var art := workshop_picture(workshop_symbol("swords"))
	art.custom_minimum_size = Vector2(24, 24)
	art.modulate = Color("#f7d78f")
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	genre.add_child(art)
	genre.add_child(workshop_title(entry.genre, 19, Color("#f9dfa3")))
	details.add_child(genre)
	var description := label(entry.description, 17, Color("#fff9e7"))
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details.add_child(description)
	workshop_place(surface, details, Rect2(0, 1, 0.66, 0), Vector4(37, -164, -3, -20))
	var play := workshop_button("进入游戏", "play", _launch.bind(entry), true)
	play.name = entry.button_name
	play.add_theme_font_override("font", _terrace_display)
	play.add_theme_font_size_override("font_size", 27)
	workshop_plaque_button(play)
	workshop_place(surface, play, Rect2(1, 1, 0, 0), Vector4(-252, -80, -22, -21))
	return frame

func _build_gallery(catalog: VBoxContainer) -> void:
	var carousel := ScrollContainer.new()
	carousel.name = "OtherGames"
	carousel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	carousel.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	carousel.follow_focus = true
	carousel.custom_minimum_size.y = 220
	catalog.add_child(carousel)
	var games := HBoxContainer.new()
	games.name = "GameList"
	games.add_theme_constant_override("separation", 10)
	carousel.add_child(games)
	for entry in GAMES.slice(1):
		games.add_child(_game_card(entry))
	carousel.resized.connect(func():
		var width := floorf((carousel.size.x - 20) / 3.0)
		for card: Control in games.get_children():
			card.custom_minimum_size.x = maxf(width, 170.0))
	var navigation := HBoxContainer.new()
	navigation.alignment = BoxContainer.ALIGNMENT_END
	navigation.add_theme_constant_override("separation", 10)
	var previous := workshop_button("", "previous")
	previous.name = "PreviousGames"
	previous.tooltip_text = "上一组游戏"
	previous.custom_minimum_size = Vector2(38, 34)
	var more := workshop_button("更多游戏", "chevron")
	more.name = "MoreGames"
	more.custom_minimum_size.y = 34
	more.add_theme_font_size_override("font_size", 14)
	previous.disabled = true
	navigation.add_child(previous)
	navigation.add_child(more)
	catalog.add_child(navigation)
	previous.pressed.connect(func(): carousel.scroll_horizontal = maxi(carousel.scroll_horizontal - roundi(carousel.size.x), 0))
	more.pressed.connect(func(): carousel.scroll_horizontal += roundi(carousel.size.x))
	var bar := carousel.get_h_scroll_bar()
	bar.value_changed.connect(func(value: float):
		previous.disabled = value < 5
		more.disabled = value + bar.page >= bar.max_value - 5)
	bar.changed.connect(func():
		previous.disabled = bar.value < 5
		more.disabled = bar.value + bar.page >= bar.max_value - 5)

func _game_card(entry: Entry) -> Button:
	var card := workshop_button("", "", _launch.bind(entry))
	card.name = entry.button_name
	card.tooltip_text = "%s\n%s" % [entry.genre, entry.description]
	card.custom_minimum_size = Vector2(237, 218)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var art := workshop_picture(GALLERY_ART.get(entry.button_name, entry.cover), 13)
	workshop_place(card, art, Rect2(0, 0, 1, 0.75), Vector4(4, 4, -4, 0))
	var game_title := workshop_title(entry.title, 26)
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	workshop_place(card, game_title, Rect2(0, 0.75, 1, 0.25))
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
		if is_instance_valid(preview.avatar) and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			preview.avatar.rotation.y += event.relative.x * 0.012)
	return preview

func _preview_hint() -> PanelContainer:
	var pill := workshop_card(Color("#29423cd9"), 17, 4)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph := workshop_picture(workshop_symbol("mouse"))
	glyph.custom_minimum_size = Vector2(17, 17)
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.modulate = CREAM
	row.add_child(glyph)
	var hint := label("拖动旋转", 14, CREAM)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hint)
	pill.add_child(row)
	return pill

func _add_preview_hint(area: Control) -> void:
	workshop_place(area, _preview_hint(), Rect2(0, 1, 0, 0), Vector4(18, -52, 141, -17))

func _process(delta: float) -> void:
	if is_instance_valid(lobby_avatar):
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
	game.exit_requested.connect(_show_lobby)
	_mount(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await game.reveal_loaded_world()
	_loading_screen = null
	game_entered.emit()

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
