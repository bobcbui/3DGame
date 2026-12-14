extends "res://scripts/workshop_ui.gd"

signal completed(character: Dictionary)
signal back_requested

const Profile = preload("res://scripts/character_profile.gd")
const Preview = preload("res://scripts/avatar_preview.gd")
const Avatar = preload("res://scripts/rigged_avatar.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const EDITOR_TERRACE := preload("res://assets/terrace/editor-terrace.png")
const HALO := preload("res://assets/terrace/portrait-halo.png")
enum Pane { FACE, HAIR, COLORS, BODY, FEATURES }
const CATEGORIES := [
	["脸型预设", "脸型"],
	["发型预设", "发型"],
	["角色配色", "配色"],
	["体型搭配", "体型"],
	["五官组合", "五官"],
]
const PRESETS := Profile.PRESETS
const CATEGORY_KEYS := [
	Profile.SHAPE_KEYS,
	Profile.HAIR_STYLE_KEYS + ["hair_color"],
	["skin_color", "eye_color", "iris_gloss", "iris_pattern", "lip_color"],
	Profile.BODY_FEATURES,
	Profile.FEATURE_KEYS,
]
const SKIN_COLORS := ["#fce5dc", "#f9dacb", "#efc5ac", "#d9a58a", "#b57d65", "#865c4b", "#ffe1d4", "#fae0da", "#d99b75"]
const EYE_COLORS := ["#549dca", "#8a9e80", "#a87645", "#a285bf", "#677f9e", "#574438", "#77be49", "#9750d6", "#e59a24", "#54bdf6"]
const HAIR_COLORS := ["#e7d3a7", "#8b685d", "#392c2b", "#514e68", "#d3a0ad", "#b4bbbe", "#f39897", "#244465", "#703b35", "#e5e6fb"]

const HAIR_PAGE_SIZE := 10
const HAIR_PORTRAITS := {
	"female": preload("res://assets/characters/hairstyles/female.png"),
	"male": preload("res://assets/characters/hairstyles/male.png"),
}
const FACE_PORTRAITS := {
	"female": preload("res://assets/characters/hairstyles/faces_female.png"),
	"male": preload("res://assets/characters/hairstyles/faces_male.png"),
}

@export var movement_preview: PackedScene

var data: Dictionary = Profile.defaults()
var avatar: Avatar
var managed := false
var editing := false
var start_in_wardrobe := false
var save_path := Profile.SAVE_PATH
var camera: Camera3D
var viewport: SubViewport
var stage: SubViewportContainer
var category := 0
var side_buttons: Array[Button] = []
var preset_buttons: Array[Button] = []
var gender_buttons: Dictionary[String,Button] = {}
var appearance_drafts := {}
const MALE_PRESETS := Profile.MALE_PRESETS
var framing_buttons: Array[Button] = []
var undo_button: Button
var redo_button: Button
var parameter_scroll: ScrollContainer
var parameters: VBoxContainer
var panel_host: VBoxContainer
var category_panels: Dictionary[int, VBoxContainer] = {}
var _panel_gender := {}
var _panel_choices := {}
var _panel_swatches := {}
var toast_label: Label
var toast_panel: PanelContainer
var name_field: LineEdit
var save_button: Button
var editor_panel: PanelContainer
var preview_dock: PanelContainer
var preview_tools: HBoxContainer
var portrait_backdrop: TextureRect
var portrait_halo: TextureRect
var angle_buttons: Array[Button] = []
var category_heading: Label
var workshop_heading: Label
var face_mode: Button
var wardrobe_mode: Button
var face_tools: VBoxContainer
var wardrobe_tools: VBoxContainer
var wardrobe_slots: Array[Button] = []
var wardrobe_items: Array[Button] = []
var wardrobe_status: Array[Label] = []
var wardrobe_titles: Array[Label] = []
var wardrobe_badges: Array[PanelContainer] = []
var wardrobe_thumbnails: Array[TextureRect] = []
var wardrobe_swatches: Array[HBoxContainer] = []
var wardrobe_heading: Label
var wardrobe_count: Label
var wardrobe_reset: Button
var base_buttons: Array[Button] = []
var look_buttons: Dictionary[String, Button] = {}
var _fitting_look := ""
var _previous_view: Dictionary
var _catalog: ScrollContainer
var _item_grid: GridContainer
var owned_cosmetics: Dictionary
var wardrobe_slot := 3
var preview_nickname: Label
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var _saved_gender := ""
var _saved_appearances := {}
var reference_face: Dictionary:
	get: return _saved_appearances[data.gender]
var comparing := false
var compare_button: Button
var _face_modes: Array[Button] = []
var _shape_only := {}
var hair_pages: HBoxContainer
var hair_swatches: HBoxContainer
var hair_page := 0
var displayed_cut := -1
var dragging := false
var target_rotation := 0.0
var target_zoom := 3.62
var _base_zoom := 3.62
var target_focus := 2.96
var view_mode := 0
const TryOn := preload("res://engine/character/pose_preview.gd")
const FIT_ACTIONS := TryOn.NAMES
const SHADE_ID := 10
const SLOW_ID := 11
const PAUSE_ID := 12
var fit_slow := false
var fit_paused := false
var _return_mode := -1
var _return_wheel := 0.
var pose_menu: MenuButton
var fit_action := 0
var fit_clock := 0.0
var incline: MeshInstance3D
var original_lights := {}
var auto_rotate := false
var toast_timer: Timer
var saved_dialog: AcceptDialog
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	if not managed:
		get_window().title = "牛马宇宙 · 角色工坊"
	rng.randomize()
	data = Profile.validate(data)
	appearance_drafts = Profile.appearances(save_path)
	owned_cosmetics = Profile.Collection.owned(save_path, Profile.read(save_path).get("wardrobe", {}))
	_remember_appearances(appearance_drafts)
	_build_theme()
	_build_ui()
	_build_world()
	_rebuild_parameters()
	avatar.build(data)
	_set_wardrobe_mode(start_in_wardrobe)
	camera.position = Vector3(0, target_focus, target_zoom)
	get_window().focus_exited.connect(_end_compare)
	set_process(true)
	if "--smoke-test" in OS.get_cmdline_user_args():
		call_deferred("_smoke_test")

func _build_ui() -> void:
	portrait_backdrop = workshop_picture(TERRACE)
	workshop_place(self, portrait_backdrop)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	_build_header(root)
	var scene := Control.new()
	scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scene)
	_build_center(scene)
	_build_parameters_panel(scene)
	_build_toast()
	saved_dialog = AcceptDialog.new()
	saved_dialog.title = "我的角色 · 本地存档"
	saved_dialog.min_size = Vector2i(500, 240)
	saved_dialog.ok_button_text = "关闭"
	add_child(saved_dialog)
	_refresh_history()

func _build_header(root: VBoxContainer) -> void:
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 19)
	left.add_child(workshop_brand())
	if managed:
		var back := workshop_button("返回", "back", back_requested.emit)
		back.name = "WorkshopBack"
		workshop_button_style(back, false, true)
		left.add_child(back)
	else:
		var library := workshop_button("我的角色", "face", _open_library)
		workshop_button_style(library, false, true)
		left.add_child(library)
		var explore := workshop_button("场景试玩", "spark", _enter_world)
		workshop_button_style(explore, false, true)
		left.add_child(explore)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 11)
	workshop_heading = workshop_title("捏脸工坊", 29, CREAM)
	undo_button = workshop_button("", "undo", _undo)
	undo_button.name = "WorkshopUndo"
	undo_button.tooltip_text = "撤销  Ctrl+Z"
	redo_button = workshop_button("", "redo", _redo)
	redo_button.name = "WorkshopRedo"
	redo_button.tooltip_text = "重做  Ctrl+Y"
	for history in [undo_button, redo_button]:
		history.custom_minimum_size = Vector2(51, 46)
		history.add_theme_constant_override("icon_max_width", 28)
		workshop_button_style(history, false, true)
		right.add_child(history)
	var caption := "保存角色"
	if managed:
		caption = "保存并返回大厅" if editing else "保存并进入大厅"
	save_button = workshop_button(caption, "check", _finish_character if managed else _save_character)
	if managed:
		save_button.name = "FinishCharacter"
	save_button.add_theme_font_override("font", _terrace_display)
	save_button.add_theme_font_size_override("font_size", 19)
	save_button.custom_minimum_size.x = 190
	save_button.tooltip_text = "保存角色  Ctrl+S"
	right.add_child(save_button)
	root.add_child(workshop_header(left, right, workshop_heading))

func _build_center(scene: Control) -> void:
	portrait_halo = workshop_picture(HALO)
	portrait_halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_halo.modulate.a = 0.84
	workshop_place(scene, portrait_halo, Rect2(0.340, 0.245, 0, 0), Vector4(-188, -188, 188, 188))
	stage = SubViewportContainer.new()
	stage.name = "CharacterStage"
	stage.stretch = true
	stage.clip_contents = true
	stage.gui_input.connect(_preview_input)
	workshop_place(scene, stage, Rect2(0.118, 0.025, 0.445, 0.728))
	viewport = SubViewport.new()
	viewport.size = Vector2i(700, 650)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.add_child(viewport)
	Cursor.add_viewport_surface(viewport, Control.CURSOR_DRAG)

	var title := VBoxContainer.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_constant_override("separation", 2)
	var overline := workshop_title("角色预览", 21, Color("#fae2a8"))
	overline.add_theme_color_override("font_outline_color", NIGHT)
	overline.add_theme_constant_override("outline_size", 3)
	title.add_child(overline)
	preview_nickname = workshop_title("", 44, Color("#fff9ef"))
	preview_nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_nickname.add_theme_color_override("font_outline_color", Color("#24475da3"))
	preview_nickname.add_theme_constant_override("outline_size", 4)
	title.add_child(preview_nickname)
	workshop_place(scene, title, Rect2(0.101, 0.055, 0.200, 0.132))
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.add_theme_constant_override("separation", 8)
	_add_compare_button(tools)
	var rotate := workshop_button("", "rotate", _toggle_rotate)
	rotate.name = "PreviewRotate"
	rotate.tooltip_text = "自动旋转"
	rotate.custom_minimum_size = Vector2(44, 43)
	tools.add_child(rotate)
	var capture := workshop_button("", "camera", _capture_portrait)
	capture.name = "PreviewCapture"
	capture.tooltip_text = "保存透明角色截图"
	capture.custom_minimum_size = Vector2(44, 43)
	tools.add_child(capture)
	preview_tools = tools
	workshop_place(scene, tools, Rect2(0.561, 0.052, 0, 0), Vector4(-224, 0, 0, 47))

	var dock := VBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 3)
	_add_view_buttons(views)
	toolbar.add_child(views)
	spacer(toolbar)
	var hint := label("拖动旋转 · 滚轮缩放", 15, PAPER)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.add_child(hint)
	spacer(toolbar)
	var framing := HBoxContainer.new()
	framing.add_theme_constant_override("separation", 3)
	_add_framing_buttons(framing)
	toolbar.add_child(framing)
	dock.add_child(toolbar)
	dock.add_child(rule())
	_build_presets(dock)
	preview_dock = workshop_paper(dock, false, 13, 24)
	workshop_place(scene, preview_dock, Rect2(0.018, 0.729, 0.549, 0.227))

func _build_presets(container: VBoxContainer, compact := false) -> void:
	if not compact:
		var caption := HBoxContainer.new()
		caption.add_theme_constant_override("separation", 8)
		caption.add_child(workshop_title("外观预设", 22))
		var flourish := workshop_laurel()
		flourish.custom_minimum_size = Vector2(54, 23)
		caption.add_child(flourish)
		container.add_child(caption)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	container.add_child(cards)
	if compact:
		cards.add_child(workshop_title("外观预设", 17))
	for i in PRESETS.size():
		var pick := workshop_button(PRESETS[i][0], "", _apply_preset.bind(i))
		pick.name = "Preset%d" % i
		pick.custom_minimum_size = Vector2(79, 43) if compact else Vector2(82, 69)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.icon = load("res://assets/presets/%d.png" % i)
		pick.expand_icon = true
		pick.add_theme_constant_override("icon_max_width", 32 if compact else 55)
		pick.add_theme_constant_override("h_separation", 6)
		pick.add_theme_font_override("font", _terrace_display)
		pick.add_theme_font_size_override("font_size", 14 if compact else 18)
		cards.add_child(pick)
		preset_buttons.append(pick)
	_refresh_selection()

func _build_parameters_panel(scene: Control) -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	editor_panel = workshop_paper(body, false, 23, 34)
	workshop_place(scene, editor_panel, Rect2(0.580, 0.033, 0.402, 0.918))
	_build_editor_controls(body)

func _build_editor_controls(body: VBoxContainer, include_modes := true) -> void:
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation", 14)
	var name_label := workshop_title("角色昵称", 21)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	identity.add_child(name_label)
	name_field = LineEdit.new()
	name_field.name = "CharacterNickname"
	name_field.text = data.name
	name_field.placeholder_text = "输入角色昵称"
	name_field.max_length = Profile.MAX_NAME_LENGTH
	name_field.custom_minimum_size.y = 44
	name_field.add_theme_font_size_override("font_size", 20)
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.focus_entered.connect(func(): name_field.set_meta("edited", false))
	name_field.text_changed.connect(func(value: String):
		if value == data.name:
			return
		if not name_field.get_meta("edited", false):
			_push_undo()
			name_field.set_meta("edited", true)
		data.name = value
		preview_nickname.text = Profile.clean_name(value)
		_mark_dirty())
	identity.add_child(name_field)
	body.add_child(identity)
	if include_modes:
		_build_mode_switch(body)

	face_tools = VBoxContainer.new()
	face_tools.add_theme_constant_override("separation", 11)
	face_tools.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(face_tools)
	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation",8)
	gender_row.add_child(workshop_title("角色性别",17))
	for gender: String in Profile.GENDERS:
		var choice := workshop_button("女性" if gender == "female" else "男性", "", _set_gender.bind(gender))
		choice.name = "GenderFemale" if gender == "female" else "GenderMale"
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size.y = 36
		gender_buttons[gender] = choice
		gender_row.add_child(choice)
	face_tools.add_child(gender_row)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 5)
	for i in CATEGORIES.size():
		var tab := workshop_button(CATEGORIES[i][1], "", _select_category.bind(i))
		tab.name = "AppearanceTab%d" % i
		tab.tooltip_text = CATEGORIES[i][0]
		tab.add_theme_font_override("font", _terrace_display)
		tab.add_theme_font_size_override("font_size", 19)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
		side_buttons.append(tab)
	tabs.move_child(side_buttons[Pane.FEATURES], 1)
	face_tools.add_child(tabs)
	face_tools.add_child(rule())

	var title_row := HBoxContainer.new()
	category_heading = workshop_title("", 30)
	category_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(category_heading)
	spacer(title_row)
	title_row.add_theme_constant_override("separation", 5)
	for i in 2:
		var mode := workshop_button(["整脸", "只换轮廓"][i], "", _set_shape_only.bind(i == 1))
		mode.name = ["WholeFace", "OutlineOnly"][i]
		mode.tooltip_text = ["使用预设的脸型、眉眼、鼻形与唇形", "切换脸型时保留当前五官和妆感"][i]
		mode.add_theme_font_size_override("font_size", 16)
		mode.custom_minimum_size.y = 40
		_face_modes.append(mode)
		title_row.add_child(mode)
	hair_pages = HBoxContainer.new()
	hair_pages.name = "HairPages"
	hair_pages.add_theme_constant_override("separation", 5)
	var count := Profile.hair_styles(data.gender).size()
	for first in range(0, count, HAIR_PAGE_SIZE):
		var i := floori(first / float(HAIR_PAGE_SIZE))
		var page := workshop_button("%02d–%02d" % [first + 1, mini(first + HAIR_PAGE_SIZE, count)], "", _show_hair_page.bind(i))
		page.name = "HairPage%d" % i
		page.custom_minimum_size = Vector2(66, 34)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_font_size_override("font_size", 16)
		hair_pages.add_child(page)
	hair_pages.hide()
	face_tools.add_child(hair_pages)
	var reset_part := workshop_button("重置本组", "reset", _reset_category)
	reset_part.add_theme_font_size_override("font_size", 16)
	reset_part.custom_minimum_size.y = 40
	title_row.add_child(reset_part)
	face_tools.add_child(title_row)
	face_tools.move_child(hair_pages, -1)
	parameter_scroll = ScrollContainer.new()
	parameter_scroll.name = "AppearanceParameters"
	parameter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parameter_scroll.follow_focus = true
	parameter_scroll.resized.connect(_arrange_hair_cards)
	parameter_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	face_tools.add_child(parameter_scroll)
	panel_host = VBoxContainer.new()
	panel_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll_content := margin(panel_host, 0, 5, 9, 5)
	scroll_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parameter_scroll.add_child(scroll_content)
	face_tools.add_child(rule())
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 9)
	var reset := workshop_button("重置全部", "reset", _reset_all)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.custom_minimum_size.y = 48
	reset.add_theme_font_override("font", _terrace_display)
	reset.add_theme_font_size_override("font_size", 21)
	bottom.add_child(reset)
	var random := workshop_button("随机外观", "dice", _randomize_character)
	random.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	random.custom_minimum_size.y = 48
	random.add_theme_font_override("font", _terrace_display)
	random.add_theme_font_size_override("font_size", 21)
	bottom.add_child(random)
	face_tools.add_child(bottom)
	_build_wardrobe(body)

func _build_mode_switch(body: VBoxContainer) -> void:
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	face_mode = workshop_button("捏脸", "", _set_wardrobe_mode.bind(false))
	face_mode.name = "AppearanceMode"
	wardrobe_mode = workshop_button("装扮", "", _set_wardrobe_mode.bind(true))
	wardrobe_mode.name = "WardrobeMode"
	for mode in [face_mode, wardrobe_mode]:
		mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode.custom_minimum_size.y = 48
		mode.add_theme_font_override("font", _terrace_display)
		mode.add_theme_font_size_override("font_size", 23)
		modes.add_child(mode)
	body.add_child(modes)

func _build_wardrobe(body: VBoxContainer) -> void:
	wardrobe_tools = VBoxContainer.new()
	wardrobe_tools.name = "WardrobePanel"
	wardrobe_tools.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wardrobe_tools.add_theme_constant_override("separation", 10)
	body.add_child(wardrobe_tools)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	wardrobe_tools.add_child(tabs)
	for i in Wardrobe.SLOTS.size():
		var tab := workshop_button("", "", _select_wardrobe_slot.bind(i))
		tab.name = "WardrobeSlot%d" % i
		tab.custom_minimum_size = Vector2(61, 68)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.tooltip_text = Wardrobe.LABELS[i]
		tabs.add_child(tab)
		wardrobe_slots.append(tab)
		var symbol := workshop_picture(workshop_symbol(Wardrobe.SLOTS[i]))
		symbol.name = "SlotIcon"
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		workshop_place(tab, symbol, Rect2(0.5, 0, 0, 0), Vector4(-15, 6, 15, 36))
		var caption := label(Wardrobe.LABELS[i], 16)
		caption.name = "SlotLabel"
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		workshop_place(tab, caption, Rect2(0, 1, 1, 0), Vector4(0, -30, 0, -4))
	wardrobe_tools.add_child(rule())
	var title_row := HBoxContainer.new()
	wardrobe_heading = workshop_title("", 30)
	title_row.add_child(wardrobe_heading)
	spacer(title_row)
	for i in 2:
		var base := workshop_button(["花语原装", "学院原装"][i], "", _select_outfit_base.bind(i))
		base.name = "OutfitBase%d" % i
		base.tooltip_text = "切换原装与服装版型，保留发型和已穿戴的单品"
		base.add_theme_font_size_override("font_size", 16)
		title_row.add_child(base)
		base_buttons.append(base)
	spacer(title_row)
	wardrobe_count = label("", 16, SOFT)
	wardrobe_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(wardrobe_count)
	wardrobe_tools.add_child(title_row)
	var scroll := ScrollContainer.new()
	_catalog = scroll
	scroll.name = "WardrobeCatalog"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wardrobe_tools.add_child(scroll)
	var items := GridContainer.new()
	_item_grid = items
	items.columns = 2
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("h_separation", 12)
	items.add_theme_constant_override("v_separation", 12)
	scroll.add_child(items)
	var largest_catalog := 0
	for styles: Array in Wardrobe.ITEMS.values():
		largest_catalog = maxi(largest_catalog,styles.size())
	for i in largest_catalog+1:
		var choice := workshop_button("", "", _equip_wardrobe_index.bind(i))
		choice.name = "WardrobeItem%d" % i
		choice.custom_minimum_size = Vector2(166, 193)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		items.add_child(choice)
		wardrobe_items.append(choice)
		var thumbnail := workshop_picture(null)
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		workshop_place(choice, thumbnail, Rect2(0, 0, 1, 0.77), Vector4(17, 12, -17, 0))
		wardrobe_thumbnails.append(thumbnail)
		var caption := workshop_title("", 20)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		workshop_place(choice, caption, Rect2(0, 0.77, 1, 0.23), Vector4(16, 0, -50, 0))
		wardrobe_titles.append(caption)
		var source := label("", 13, PAPER)
		source.name = "UnlockSource"
		source.mouse_filter = Control.MOUSE_FILTER_IGNORE
		source.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		workshop_place(choice, source, Rect2(0, 0.64, 1, 0.13), Vector4(6, 0, -6, 0))
		var chips := HBoxContainer.new()
		chips.alignment = BoxContainer.ALIGNMENT_END
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips.add_theme_constant_override("separation", 5)
		for j in 2:
			var chip := Panel.new()
			chip.custom_minimum_size = Vector2(15, 15)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chips.add_child(chip)
		workshop_place(choice, chips, Rect2(1, 0.77, 0, 0.23), Vector4(-49, 0, -13, 0))
		wardrobe_swatches.append(chips)
		var badge := workshop_card(MINT, 12, 4)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var status := label("已穿戴", 13, CREAM)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(status)
		workshop_place(choice, badge, Rect2(1, 0, 0, 0), Vector4(-76, 8, -8, 36))
		wardrobe_badges.append(badge)
		wardrobe_status.append(status)
	scroll.resized.connect(_arrange_wardrobe)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	wardrobe_tools.add_child(row)
	for key: String in Wardrobe.LOOKS:
		var look := workshop_button(key, "", _wear_look.bind(key))
		look.name = "OutfitLook%d" % row.get_child_count()
		look.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		look.add_theme_font_size_override("font_size", 16)
		look.button_down.connect(_try_look.bind(key))
		look.button_up.connect(_end_look)
		look.focus_exited.connect(_end_look)
		look_buttons[key] = look
		row.add_child(look)
	wardrobe_reset = workshop_button("恢复原装", "reset", _reset_wardrobe)
	wardrobe_reset.tooltip_text = "移除全部服饰和配件，保留原装版型"
	wardrobe_reset.custom_minimum_size.y = 46
	wardrobe_reset.add_theme_font_size_override("font_size", 16)
	row.add_child(wardrobe_reset)

func _arrange_wardrobe() -> void:
	var count: int = Wardrobe.ITEMS[Wardrobe.SLOTS[wardrobe_slot]].size() + 1
	_item_grid.columns = 3 if count > 4 and _catalog.size.x > 690.0 else 2
	var height := clampf(floorf((_catalog.size.y - 12.0) * 0.5), 142.0, 218.0)
	for card in wardrobe_items:
		card.custom_minimum_size.y = height

func _look_requirements(key: String) -> PackedStringArray:
	var missing := PackedStringArray()
	for id: String in Wardrobe.LOOKS[key].values():
		if not owned_cosmetics.has(id):
			missing.append(Profile.Collection.source(id))
	return missing

func _try_look(key: String) -> void:
	if _look_requirements(key).is_empty() or not wardrobe_tools.is_visible_in_tree():
		return
	_end_look()
	_fitting_look = key
	_previous_view = {"mode":view_mode, "angle":target_rotation, "zoom":target_zoom, "rotate":auto_rotate}
	# Only the preview rig receives locked pieces. The editable draft, history
	# and saved inventory never contain the temporary outfit.
	var outfit: Dictionary = data.wardrobe.merged(Wardrobe.LOOKS[key], true)
	avatar.build(data.merged({"wardrobe":outfit}, true))
	_set_view(0.0)
	_set_portrait(2)
	wardrobe_count.text = "试穿中 · 松开还原"
	_highlight_look()

func _end_look() -> void:
	if _fitting_look.is_empty(): return
	_fitting_look = ""
	avatar.build(data)
	_set_view(_previous_view.angle)
	_set_portrait(_previous_view.mode)
	target_zoom = _previous_view.zoom
	auto_rotate = _previous_view.rotate
	_refresh_angles()
	_highlight_look()
	wardrobe_count.text = "已装扮 %d / %d" % [data.wardrobe.size(), Wardrobe.SLOTS.size()]

func _highlight_look() -> void:
	for key: String in look_buttons:
		var selected: bool = data.wardrobe == data.wardrobe.merged(Wardrobe.LOOKS[key], true)
		_sync_choice(look_buttons[key], selected if _fitting_look.is_empty() else key == _fitting_look)

func _wear_look(key: String) -> void:
	_end_look()
	if not _look_requirements(key).is_empty(): return
	var outfit: Dictionary = data.wardrobe.merged(Wardrobe.LOOKS[key], true)
	if data.wardrobe == outfit: return
	_push_undo()
	data.wardrobe = outfit
	_update_avatar()
	_select_wardrobe_slot(maxi(3, wardrobe_slot))

func _set_wardrobe_mode(active: bool) -> void:
	_end_compare()
	_compare_caption(active)
	face_tools.visible = not active
	wardrobe_tools.visible = active
	workshop_heading.text = "角色衣橱" if active else "捏脸工坊"
	_style_choice(face_mode, not active)
	_style_choice(wardrobe_mode, active)
	var split := 0.538 if active else 0.580
	editor_panel.set_anchor(SIDE_LEFT, split, true)
	preview_dock.set_anchor(SIDE_RIGHT, split - 0.012, true)
	preview_tools.set_anchor(SIDE_LEFT, split - 0.017, true)
	preview_tools.set_anchor(SIDE_RIGHT, split - 0.017, true)
	stage.set_anchor(SIDE_LEFT, 0.066 if active else 0.118, true)
	stage.set_anchor(SIDE_RIGHT, split - 0.015, true)
	if active:
		_select_wardrobe_slot(wardrobe_slot)
	else:
		_frame_category()

func _select_wardrobe_slot(index: int) -> void:
	_end_look()
	wardrobe_slot = index
	_catalog.scroll_vertical = 0
	_set_view(PI if index == 0 else 0.0)
	_choose_frame([2, 1, 1, 2, 2, 2][index])
	_refresh_wardrobe()

func _refresh_wardrobe() -> void:
	var slot: String = Wardrobe.SLOTS[wardrobe_slot]
	var outfit: Dictionary = data.get("wardrobe", {})
	var worn: String = outfit.get(slot, "")
	var styles: Array = Wardrobe.ITEMS[slot]
	var rig_style := Profile.fit_style(data)
	_arrange_wardrobe()
	for key: String in look_buttons:
		var button := look_buttons[key]
		var missing := _look_requirements(key)
		button.text = key if missing.is_empty() else key + " · 按住试穿"
		button.tooltip_text = "穿上整套服装，保留配件" if missing.is_empty() else "按住试穿，松开还原\n" + "\n".join(missing)
	_highlight_look()
	wardrobe_heading.text = Wardrobe.LABELS[wardrobe_slot]
	wardrobe_count.text = "已装扮 %d / %d" % [outfit.size(), Wardrobe.SLOTS.size()]
	wardrobe_reset.disabled = outfit.is_empty()
	for i in base_buttons.size():
		base_buttons[i].visible = data.gender == "female"
		_sync_choice(base_buttons[i], i == rig_style)
	for i in wardrobe_slots.size():
		var chosen := i == wardrobe_slot
		var tab := wardrobe_slots[i]
		_sync_choice(tab, chosen, "tab" if not chosen else "")
		(tab.get_node("SlotIcon") as TextureRect).modulate = CREAM if chosen else PAPER
		(tab.get_node("SlotLabel") as Label).add_theme_color_override("font_color", CREAM if chosen else PAPER)
	for i in wardrobe_items.size():
		var choice := wardrobe_items[i]
		choice.visible = i<=styles.size()
		if not choice.visible:
			continue
		var title := ""
		var thumbnail_id := ""
		var selected := worn.is_empty()
		if i == 0:
			title = "不佩戴" if wardrobe_slot < 3 else "角色原装"
			thumbnail_id = slot + "_base"
			if data.gender == "male" and Wardrobe.MALE_DEFAULT_LABELS.has(slot):
				title = Wardrobe.MALE_DEFAULT_LABELS[slot]
				thumbnail_id = "rosewatch_" + slot
			elif rig_style == 1 and slot in ["top", "pants", "shoes"]:
				thumbnail_id += "_1"
			wardrobe_swatches[i].hide()
		else:
			var item := Wardrobe.for_style(styles[i - 1], rig_style)
			title = item[1]
			thumbnail_id = item[0]
			selected = worn == item[0]
			wardrobe_swatches[i].show()
			for j in 2:
				var chip: Panel = wardrobe_swatches[i].get_child(j)
				chip.add_theme_stylebox_override("panel", workshop_box(item[j + 2], 8, EDGE))
		var locked := i > 0 and not owned_cosmetics.has(thumbnail_id)
		choice.disabled = locked
		var source := choice.get_node("UnlockSource") as Label
		source.visible = locked
		source.text = Profile.Collection.source(thumbnail_id) if locked else ""
		wardrobe_titles[i].text = title
		choice.tooltip_text = title + "\n" + source.text if locked else title
		var path := Wardrobe.thumbnail_path(thumbnail_id, rig_style)
		var exists := ResourceLoader.exists(path, "Texture2D")
		var art := wardrobe_thumbnails[i]
		art.texture = load(path) if exists else workshop_symbol("none")
		art.modulate = Color.WHITE if exists else EDGE
		art.anchor_bottom = 0.63 if locked else 0.77
		var inset := 17.0 if exists else 84.0
		art.offset_left = inset
		art.offset_right = -inset
		_sync_choice(choice, selected, "catalog", false)
		wardrobe_status[i].text = "待解锁" if locked else ("已选择" if i == 0 else "已穿戴")
		wardrobe_badges[i].visible = selected or locked


func _select_outfit_base(index: int) -> void:
	if data.gender != "female" or index not in [0, 1] or Profile.fit_style(data) == index:
		return
	_push_undo()
	data.outfit_base = index
	_update_avatar()
	_refresh_wardrobe()

func _equip_wardrobe_index(index: int) -> void:
	var slot: String = Wardrobe.SLOTS[wardrobe_slot]
	var id: String = "" if index == 0 else Wardrobe.ITEMS[slot][index - 1][0]
	if not id.is_empty() and not owned_cosmetics.has(id):
		return
	var outfit: Dictionary = data.get("wardrobe", {}).duplicate()
	if slot=="backpack":
		_set_view(.62 if id in ["herb_lilac","herb_mugwort"] else PI)
	if outfit.get(slot, "") == id:
		return
	_push_undo()
	if id.is_empty():
		outfit.erase(slot)
	else:
		outfit[slot] = id
	data.wardrobe = outfit
	_update_avatar()
	_refresh_wardrobe()

func _reset_wardrobe() -> void:
	if data.wardrobe.is_empty():
		_end_look()
		return
	_push_undo()
	data.wardrobe = {}
	_update_avatar()
	_refresh_wardrobe()


func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", box(INK, 12))
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_top = -100
	toast_panel.offset_left = -180
	toast_panel.offset_right = 180
	toast_panel.offset_bottom = -52
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = label("", 13, Color("182b45"))
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)
	toast_panel.visible = false
	add_child(toast_panel)
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast_panel.hide())
	add_child(toast_timer)

func _build_world() -> void:
	var preview := Preview.new()
	viewport.add_child(preview)
	preview.setup(target_focus, target_zoom, false, true)
	preview.avatar.direct_light_gain = 0.91
	camera = preview.camera
	avatar = preview.avatar
	avatar.rotation.y = target_rotation

func _rebuild_parameters() -> void:
	hair_pages.visible = category == Pane.HAIR
	for button in _face_modes:
		button.visible = category == Pane.FACE
	if category == Pane.FACE:
		# When reopening a saved combination, protect edits to a known contour.
		if not _shape_only.has(data.gender):
			var keep := false
			for i in Profile.face_styles(data.gender).size():
				var face := Profile.face_choice(data.gender, i)
				if _matches(face, Profile.SHAPE_KEYS):
					keep = not _matches(face)
					break
			_shape_only[data.gender] = keep
		_set_shape_only(_shape_only[data.gender])
	if category == Pane.HAIR:
		# The portrait atlas and callbacks depend only on gender. Selection,
		# page and colour can change independently of the cards.
		category_heading.text = "发型 · " + Profile.hair_styles(data.gender)[data.hair_style]
		if displayed_cut != data.hair_style:
			displayed_cut = data.hair_style
			var page := floori(displayed_cut / float(HAIR_PAGE_SIZE))
			if page != hair_page:
				parameter_scroll.scroll_vertical = 0
			hair_page = page
	else:
		category_heading.text = CATEGORIES[category][0]
	if parameters and parameters != category_panels.get(category):
		parameters.hide()
	if category_panels.has(category):
		parameters = category_panels[category]
		if _panel_gender[category] == data.gender:
			parameters.show()
			_refresh_panel()
			_refresh_selection()
			return
		panel_host.remove_child(parameters)
		parameters.queue_free()
	parameters = VBoxContainer.new()
	parameters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parameters.add_theme_constant_override("separation", 8)
	category_panels[category] = parameters
	_panel_gender[category] = data.gender
	_panel_choices[category] = {}
	_panel_swatches[category] = {}
	match category:
		Pane.FACE:
			var designs: Array = Profile.Portrait.DESIGNS[data.gender]
			var looks := _choice_grid(designs.size())
			for slot in designs.size():
				var design: Dictionary = designs[slot]
				var choice := Profile.portrait_choice(data.gender, slot)
				var title := "%s · %s" % [design.name, Profile.hair_styles(data.gender)[design.hair]]
				var button := _portrait_card(title, _apply_appearance_choice.bind(choice),
					_matches(choice), Profile.face_styles(data.gender).size() + slot, true)
				button.name = "PortraitLook%d" % slot
				button.tooltip_text = "搭配脸型、五官、发型与配色，保留体型和装扮"
				_panel_choices[category][button] = choice
				looks.add_child(button)
			parameters.add_child(workshop_title("脸型与轮廓", 18))
			var grid := _choice_grid(3)
			var faces := Profile.face_styles(data.gender)
			for i in faces.size():
				var shape := Profile.face_choice(data.gender, i)
				var selected := _matches(shape, Profile.SHAPE_KEYS)
				var card := _portrait_card(faces[i][0], _set_face_style.bind(i), selected, i, true)
				_panel_choices[category][card] = shape
				card.name = "FaceChoice%d" % i
				grid.add_child(card)
		Pane.HAIR:
			hair_swatches = _swatches("hair_color", HAIR_COLORS, "发色")
			_add_finish("hair_sheen", "发泽", ["柔雾", "丝光", "亮泽"], [12., 54., 88.])
			var grid := _choice_grid(5)
			grid.name = "HairGrid"
			var cuts := Profile.hair_styles(data.gender)
			for i in cuts.size():
				var card := _portrait_card(cuts[i], _set_bangs.bind(i), data.hair_style == i, i, false)
				card.name = "HairChoice%d" % i
				grid.add_child(card)
			_show_hair_page(hair_page)
		Pane.COLORS:
			_swatches("skin_color", SKIN_COLORS, "肤色")
			_swatches("eye_color", EYE_COLORS, "瞳色")
			_add_finish("iris_pattern", "瞳纹", ["自然", "金星", "菱晶"], [0., 50., 100.])
			_add_finish("iris_gloss", "眼神光", ["柔光", "清透", "星辉"], [22., 50., 86.])
			_swatches("lip_color", ["#ad7b70", "#bb747e", "#ce829a", "#b47265", "#a76680", "#c55b58"], "唇色")
		Pane.FEATURES:
			for group: int in [0, 4, 1, 2, 3]:
				var spec: Array = Profile.FEATURE_GROUPS[group]
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 7)
				row.add_child(workshop_title(spec[0], 18))
				var options := GridContainer.new()
				options.columns = 4
				options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				options.add_theme_constant_override("h_separation", 7)
				row.add_child(options)
				for i in spec[2].size():
					var choice := Profile.feature_choice(data.gender, group, i)
					var tile: int = Profile.Portrait.feature_start(data.gender, group) + i
					var item := _portrait_card(spec[2][i][0], _select_features.bind(choice), _matches(choice), tile, true)
					item.name = "Feature%d_%d" % [group, i]
					item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					item.custom_minimum_size.y = 66
					_panel_choices[category][item] = choice
					options.add_child(item)
				parameters.add_child(row)
		Pane.BODY:
			parameters.add_child(workshop_title("身高", 19))
			var heights := _choice_grid(Profile.HEIGHT_STYLES.size())
			for i in Profile.HEIGHT_STYLES.size():
				_add_body_choice(heights, "HeightChoice%d" % i, Profile.HEIGHT_STYLES[i],
					{"body_height":Profile.HEIGHT_VALUES[i]})
			parameters.add_child(workshop_title("体型", 19))
			var builds := _choice_grid(Profile.BUILD_STYLES.size())
			for i in Profile.BUILD_STYLES.size():
				_add_body_choice(builds, "BuildChoice%d" % i, Profile.BUILD_STYLES[i],
					Profile.build_choice(data.gender, i))
	panel_host.add_child(parameters)
	_refresh_selection()

func _add_finish(key: String, caption: String, labels: Array, levels: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.add_child(workshop_title(caption, 19))
	parameters.add_child(row)
	for i in labels.size():
		var choice := {key: levels[i]}
		var item := workshop_button(labels[i], "", _select_finish.bind(choice))
		item.name = key + str(i)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.custom_minimum_size.y = 38
		_panel_choices[category][item] = choice
		_sync_choice(item, _matches(choice))
		row.add_child(item)

func _select_finish(choice: Dictionary) -> void:
	if _matches(choice): return
	if choice.has("iris_gloss"):
		_set_shape_only(true)
	_apply_appearance_choice(choice)

func _refresh_panel() -> void:
	# Within one rig the controls are immutable. Reuse their bound choices
	# so undo, redo and clicks retain focus and the scrolled viewport.
	if category == Pane.HAIR:
		_show_hair_page(hair_page)
	var choices: Dictionary = _panel_choices[category]
	for item: Button in choices:
		if category == Pane.FACE:
			var keys := [] if choices[item].has("hair_style") else Profile.SHAPE_KEYS
			_sync_choice(item, _matches(choices[item], keys), "catalog")
		elif category == Pane.FEATURES:
			_sync_choice(item, _matches(choices[item]), "catalog")
		else:
			_sync_choice(item, _matches(choices[item]))
	var colors: Dictionary = _panel_swatches[category]
	for swatch: Button in colors:
		var spec: Array = colors[swatch]
		var selected := Color(data[spec[0]]).is_equal_approx(spec[1])
		if (swatch.icon != null) != selected:
			_style_swatch(swatch, spec[1], selected)

func _matches(choice: Dictionary, keys := []) -> bool:
	# Preserve the stored curvature and the active card on older portraits.
	if choice == Profile.SOFT_SMILE and data.smile == Profile.PREVIOUS_SMILE.smile:
		choice = Profile.PREVIOUS_SMILE
	for key: String in (choice.keys() if keys.is_empty() else keys):
		if choice[key] is String:
			if data[key] != choice[key]: return false
		elif not is_equal_approx(data[key], choice[key]): return false
	return true

func _choice_grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	parameters.add_child(grid)
	return grid

func _add_body_choice(grid: GridContainer, id: String, caption: String, choice: Dictionary) -> void:
	var item := workshop_button(caption, "", _apply_appearance_choice.bind(choice))
	item.name = id
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.custom_minimum_size.y = 56
	_panel_choices[category][item] = choice
	_sync_choice(item, _matches(choice))
	grid.add_child(item)

func _portrait_card(caption: String, action: Callable, selected: bool, index: int, face: bool) -> Button:
	var item := workshop_button(caption, "", action)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.custom_minimum_size.y = 94 if face else 102
	item.add_theme_font_size_override("font_size", 19 if face else 16)
	item.add_theme_constant_override("h_separation", 4)
	item.add_theme_constant_override("v_separation", 0)
	item.expand_icon = true
	item.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.clip_text = true
	item.tooltip_text = caption
	_sync_choice(item, selected, "catalog")
	var atlas := AtlasTexture.new()
	atlas.atlas = (FACE_PORTRAITS if face else HAIR_PORTRAITS)[data.gender]
	var columns := 3 if face else 5
	atlas.region = Rect2(index % columns * 160, floori(index / float(columns)) * 160, 160, 160)
	atlas.filter_clip = true
	item.icon = atlas
	return item

func _arrange_hair_cards() -> void:
	if category != Pane.HAIR or not category_panels.has(Pane.HAIR):
		return
	# The standalone workshop has a narrower panel than the room editor.
	var stack := parameter_scroll.size.x < 860
	# Reserve two finish rows, their gaps and the scroll inset above the grid.
	var height := clampf(floorf((parameter_scroll.size.y - 112.) * .5), 78. if stack else 66., 102.)
	for card: Button in category_panels[Pane.HAIR].get_node("HairGrid").get_children():
		card.custom_minimum_size.y = height
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if stack else HORIZONTAL_ALIGNMENT_LEFT
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if stack else VERTICAL_ALIGNMENT_CENTER

func _show_hair_page(page: int) -> void:
	if page != hair_page:
		parameter_scroll.scroll_vertical = 0
	hair_page = page
	_arrange_hair_cards()
	var grid := parameters.get_node("HairGrid")
	for i in grid.get_child_count():
		var card := grid.get_child(i) as Button
		card.visible = i >= page * HAIR_PAGE_SIZE and i < (page + 1) * HAIR_PAGE_SIZE
		_sync_choice(card, data.hair_style == i, "catalog")
	for i in hair_pages.get_child_count():
		_sync_choice(hair_pages.get_child(i), i == page)

func _style_swatch(button: Button, color: Color, selected: bool) -> void:
	button.icon = workshop_symbol("check") if selected else null
	var edge_tint := Color("#b57c23") if selected else Color("#cbb39d")
	var swatch := workshop_box(color, 32, edge_tint, 0)
	swatch.set_border_width_all(2 if selected else 1)
	button.add_theme_stylebox_override("normal", swatch)
	button.add_theme_stylebox_override("pressed", swatch)

func _swatches(key: String, colors: Array, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	for hex in colors:
		var selected := Color(data[key]).is_equal_approx(Color(hex))
		var b := workshop_button("")
		_panel_swatches[category][b] = [key, Color(hex)]
		_style_swatch(b, Color(hex), selected)
		b.add_theme_constant_override("icon_max_width", 23)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(32, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("hover", workshop_box(Color(hex).lightened(0.08), 32, GOLD))
		b.add_theme_color_override("icon_normal_color", Color.WHITE if Color(hex).get_luminance() < 0.4 else NIGHT)
		b.tooltip_text = hex.to_upper()
		b.pressed.connect(func():
			if Color(data[key]).is_equal_approx(Color(hex)):
				return
			_apply_appearance_choice({key:hex})
		)
		row.add_child(b)
	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 9)
	color_row.add_child(workshop_title(caption, 19))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_row.add_child(row)
	parameters.add_child(color_row)
	return row

func _category_view(index: int) -> int:
	if index == Pane.BODY:
		return 2
	return 0 if index == Pane.HAIR else 1

func _frame_category() -> void:
	# Match the rear three-quarter view used by the hair catalogue.
	_set_view(deg_to_rad(147.0) if category == Pane.HAIR else 0.0)
	_choose_frame(_category_view(category))

func _select_category(index: int) -> void:
	if category != index:
		displayed_cut = -1
		parameter_scroll.scroll_vertical = 0
		var reorient := index == Pane.HAIR or category == Pane.HAIR
		category = index
		if reorient:
			_frame_category()
		else:
			_choose_frame(_category_view(index))
	_rebuild_parameters()

func _refresh_selection() -> void:
	if is_instance_valid(preview_nickname):
		preview_nickname.text = Profile.clean_name(data.name)
	for i in side_buttons.size():
		_sync_choice(side_buttons[i], category == i, "tab")
	for gender: String in gender_buttons:
		_sync_choice(gender_buttons[gender], data.gender == gender)
	for i in preset_buttons.size():
		var preset := preset_buttons[i]
		if preset.get_meta("gender", "") != data.gender:
			preset.set_meta("gender", data.gender)
			preset.text = MALE_PRESETS[i][0] if data.gender == "male" else PRESETS[i][0]
			var portrait := "res://assets/presets/rosewatch_%d.png" % i if data.gender == "male" else "res://assets/presets/%d.png" % i
			preset.icon = load(portrait) if ResourceLoader.exists(portrait) else null
		_sync_choice(preset, int(data.preset) == i, "preset")
	for i in framing_buttons.size():
		_sync_choice(framing_buttons[i], view_mode == i)
	_refresh_angles()

func _add_compare_button(tools: Container) -> void:
	compare_button = workshop_button("按住看原貌")
	compare_button.name = "CompareAppearance"
	compare_button.tooltip_text = "按住查看当前性别的原貌，松开回到当前修改"
	compare_button.button_down.connect(_start_compare)
	compare_button.button_up.connect(_end_compare)
	compare_button.focus_exited.connect(_end_compare)
	tools.add_child(compare_button)

func _add_framing_buttons(framing: Container) -> void:
	for i in 3:
		var view := workshop_button(["半身", "面部", "全身"][i], "", _choose_frame.bind(i))
		view.name = ["ViewHalf", "ViewFace", "ViewFull"][i]
		view.add_theme_font_override("font", _terrace_display)
		view.custom_minimum_size = Vector2(66, 37)
		framing.add_child(view)
		framing_buttons.append(view)

const VIEW_ANGLES := [0.0, -PI / 2., PI, -PI / 4.]

func _add_view_buttons(views: Container, oblique := false) -> void:
	for i in (4 if oblique else 3):
		var side := workshop_button(["正面", "侧面", "背面", "45°"][i], "", _set_view.bind(VIEW_ANGLES[i]))
		side.name = ["ViewFront", "ViewSide", "ViewBack", "ViewOblique"][i]
		side.add_theme_font_override("font", _terrace_display)
		side.custom_minimum_size = Vector2(66, 37)
		views.add_child(side)
		angle_buttons.append(side)
	if oblique:
		# Preserve the original front/side/back button indices for existing callers.
		views.move_child(angle_buttons[3], 1)
		angle_buttons[3].tooltip_text = "斜侧面查看鼻梁、下巴和发束"
	_add_pose_menu(views)

func _add_pose_menu(views: Container) -> void:
	pose_menu = MenuButton.new()
	pose_menu.name = "FitPoseMenu"
	pose_menu.text = "动作试穿 ▾"
	workshop_button_style(pose_menu,false)
	views.add_child(pose_menu)
	var popup := pose_menu.get_popup()
	for i in FIT_ACTIONS.size():
		popup.add_radio_check_item(FIT_ACTIONS[i],i)
	popup.set_item_checked(0,true)
	popup.add_separator()
	popup.add_check_item("暂停动作", PAUSE_ID)
	popup.add_check_item("半速播放", SLOW_ID)
	popup.add_separator()
	popup.add_check_item("树荫光", SHADE_ID)
	popup.id_pressed.connect(_select_fit_action)

func _select_fit_action(id: int) -> void:
	var popup := pose_menu.get_popup()
	if id == SHADE_ID:
		var shade := original_lights.is_empty()
		if shade:
			for light in camera.get_parent().get_children():
				if light is DirectionalLight3D:
					original_lights[light] = [light.light_energy,light.light_color]
					light.light_energy *= .53
					light.light_color = light.light_color.lerp(Color("ccdded"),.67)
		else:
			_restore_preview_light()
		popup.set_item_checked(popup.get_item_index(SHADE_ID),shade)
		return
	if id == PAUSE_ID:
		fit_paused = not fit_paused
		if fit_paused: avatar.prepare_portrait()
		popup.set_item_checked(popup.get_item_index(PAUSE_ID), fit_paused)
		_pose_caption()
		return
	if id == SLOW_ID:
		fit_slow = not fit_slow
		popup.set_item_checked(popup.get_item_index(SLOW_ID), fit_slow)
		return
	if id < 0 or id >= FIT_ACTIONS.size(): return
	var previous := fit_action
	fit_action = id
	fit_clock = 0.
	fit_paused = false
	popup.set_item_checked(popup.get_item_index(PAUSE_ID), false)
	if previous == TryOn.Pose.JUMP:
		avatar.position.y = 0.
		camera.v_offset = 0.
	if id != TryOn.Pose.IDLE:
		auto_rotate = false
		if previous == TryOn.Pose.IDLE:
			_return_mode = view_mode
			_return_wheel = target_zoom - _base_zoom
			_set_portrait(2)
	elif _return_mode >= 0:
		_set_portrait(_return_mode)
		target_zoom = clampf(_base_zoom + _return_wheel, 1.5, _zoom_limit())
		_return_mode = -1
	# Reframe when crossing the jump boundary directly from another action,
	# or when the user explicitly chose full body during this preview.
	if view_mode == 2 and (previous == TryOn.Pose.JUMP) != (id == TryOn.Pose.JUMP):
		_focus_avatar()
	for i in FIT_ACTIONS.size():
		popup.set_item_checked(i, i == id)
	_pose_caption()
	if id == TryOn.Pose.SLOPE and not is_instance_valid(incline):
		incline = MeshInstance3D.new()
		incline.name = "FittingIncline"
		var deck := BoxMesh.new()
		deck.size = Vector3(1.42,.10,1.60)
		incline.mesh = deck
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("c3ad99")
		incline.material_override = paint
		incline.position.y = -.064
		incline.rotation.x = -.22
		avatar.add_child(incline)
	if is_instance_valid(incline):
		incline.visible = id == TryOn.Pose.SLOPE
	avatar.motion.gesture = avatar.motion.Gesture.RAISE_HAND if id == TryOn.Pose.RAISE else avatar.motion.Gesture.REST

func _pose_caption() -> void:
	var label_text: String = "动作试穿" if fit_action == TryOn.Pose.IDLE else FIT_ACTIONS[fit_action]
	pose_menu.text = ("已暂停" if fit_paused else label_text) + " ▾"
	pose_menu.tooltip_text = "当前动作 · " + FIT_ACTIONS[fit_action]

func _restore_preview_light() -> void:
	for light in original_lights:
		if is_instance_valid(light):
			light.light_energy = original_lights[light][0]
			light.light_color = original_lights[light][1]
	original_lights.clear()

func finish_fitting() -> void:
	_end_look()
	_select_fit_action(TryOn.Pose.IDLE)
	avatar.motion.finish_preview()
	if fit_slow: _select_fit_action(SLOW_ID)
	_restore_preview_light()
	var popup := pose_menu.get_popup()
	popup.set_item_checked(popup.get_item_index(SHADE_ID),false)

func _refresh_angles() -> void:
	for i in angle_buttons.size():
		var angle: float = VIEW_ANGLES[i]
		var selected := not auto_rotate and absf(angle_difference(target_rotation, angle)) < 0.06
		_sync_choice(angle_buttons[i], selected)

func _sync_choice(control: Button, selected: bool, presentation := "", sync_icon := true) -> void:
	# Rebuilding the theme overrides also invalidates the control's layout.
	if control.has_meta("active") and control.get_meta("active") == selected \
			and control.get_meta("active_presentation", "") == presentation:
		return
	control.set_meta("active", selected)
	control.set_meta("active_presentation", presentation)
	control.begin_bulk_theme_override()
	_style_choice(control, selected, presentation)
	if sync_icon and presentation in ["catalog", "preset"]:
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			control.add_theme_color_override("icon_" + state + "_color", Color.WHITE)
	control.end_bulk_theme_override()

func _style_choice(control: Button, selected: bool, presentation := "") -> void:
	workshop_button_style(control, selected and presentation.is_empty())
	if presentation == "tab":
		var line := workshop_box(Color.TRANSPARENT, 3, GOLD, 8)
		line.set_border_width_all(0)
		line.border_width_bottom = 4 if selected else 0
		control.add_theme_stylebox_override("normal", line)
		var hover := workshop_box(Color("#e5cc9c4c"), 6, Color.TRANSPARENT, 8)
		control.add_theme_stylebox_override("hover", hover)
		control.add_theme_stylebox_override("pressed", line)
	elif presentation in ["preset", "catalog"] and selected:
		var frame := workshop_box(Color("#fff1d0"), 13, Color("#c28d36"), 10)
		frame.set_border_width_all(2)
		control.add_theme_stylebox_override("normal", frame)
	# Keep the cache honest when callers style a button directly.
	control.set_meta("active", selected)
	control.set_meta("active_presentation", presentation)

func _refresh_history() -> void:
	undo_button.disabled = undo_stack.is_empty()
	redo_button.disabled = redo_stack.is_empty()

func _update_avatar() -> void:
	if not comparing:
		avatar.build(data)
		_focus_avatar()
	_mark_dirty()

func _compare_caption(wardrobe: bool) -> void:
	compare_button.text = "按住看原装" if wardrobe else "按住看原貌"
	compare_button.tooltip_text = "按住查看基础服装，保留当前脸型、发型和体型" if wardrobe else "按住查看当前性别的原貌，松开回到当前修改"

func _start_compare() -> void:
	if comparing or not _fitting_look.is_empty():
		return
	comparing = true
	avatar.prepare_portrait()
	var wardrobe := wardrobe_tools.visible
	avatar.build(data.merged({"wardrobe":{}}, true) if wardrobe else reference_face)
	_focus_avatar()
	compare_button.text = "查看原装中" if wardrobe else "查看原貌中"
	_style_choice(compare_button, true)

func _end_compare() -> void:
	_end_look()
	if comparing:
		comparing = false
		avatar.build(data)
		_compare_caption(wardrobe_tools.visible)
		_style_choice(compare_button, false)
		_focus_avatar()

func _remember_appearances(saved: Dictionary) -> void:
	_saved_gender = data.gender
	_saved_appearances = saved.duplicate(true)
	_saved_appearances[data.gender] = data.duplicate(true)
	for gender: String in Profile.GENDERS:
		if not _saved_appearances.has(gender):
			_saved_appearances[gender] = Profile.defaults(gender)

func has_unsaved_changes() -> bool:
	# The active draft lives in data. A round trip through the other gender
	# may leave edits there even if the currently visible avatar is unchanged.
	if data.gender != _saved_gender or data != reference_face:
		return true
	for gender: String in appearance_drafts:
		if gender != data.gender and appearance_drafts[gender] != _saved_appearances[gender]:
			return true
	return false

func _mark_dirty() -> void:
	if has_unsaved_changes():
		save_button.tooltip_text = "有未保存的修改  Ctrl+S"
	else:
		_set_saved_status()

func _push_undo() -> void:
	_end_look()
	undo_stack.append(data.duplicate(true))
	if undo_stack.size() > 40:
		undo_stack.pop_front()
	redo_stack.clear()
	_refresh_history()

func _set_gender(gender: String) -> void:
	if data.gender == gender:
		return
	_apply_state(appearance_drafts.get(gender, Profile.defaults(gender)))

func _apply_state(state: Dictionary) -> bool:
	# Leave the redo branch and saved status intact when nothing changed.
	if state == data:
		return false
	_push_undo()
	_restore_state(state)
	return true

func _restore_state(state: Dictionary) -> void:
	_end_compare()
	var switched_gender: bool = data.gender != state.gender
	if switched_gender:
		avatar.prepare_portrait()
		displayed_cut = -1
		appearance_drafts[data.gender] = data.duplicate(true)
	data = state.duplicate(true)
	name_field.set_meta("edited", false)
	name_field.text = data.name
	_update_avatar()
	_rebuild_parameters()
	if switched_gender:
		_set_portrait(view_mode)
	if wardrobe_tools.visible:
		_refresh_wardrobe()

func _undo() -> void:
	if undo_stack.is_empty():
		_toast("还没有可以撤销的修改")
		return
	redo_stack.append(data.duplicate(true))
	_restore_state(undo_stack.pop_back())
	_refresh_history()
	_toast("已撤销上一次修改")

func _redo() -> void:
	if redo_stack.is_empty():
		return
	undo_stack.append(data.duplicate(true))
	_restore_state(redo_stack.pop_back())
	_refresh_history()
	_toast("已重做修改")

func _apply_preset(index: int) -> void:
	# The preset id alone is insufficient for imported or edited characters.
	var next := Profile.defaults(data.gender)
	next.name = data.name
	next.wardrobe = data.wardrobe
	next.outfit_base = data.outfit_base
	for key in Profile.BODY_FEATURES:
		next[key] = data[key]
	if data.gender == "male":
		next.merge(MALE_PRESETS[index][1], true)
	else:
		next.merge(Profile.PRESET_FEATURES[index], true)
		next.hair_color = PRESETS[index][2]
		next.eye_color = PRESETS[index][3]
		next.skin_color = PRESETS[index][4]
		next.bangs = 1 if index in [0, 4] else 0
		next.hair_length = [82.0, 85.0, 35.0, 50.0, 90.0][index]
		next.eye_tilt = [55.0, 40.0, 65.0, 70.0, 60.0][index]
	next.hair_style = next.bangs
	next.preset = index
	if _apply_state(next):
		_toast("已应用「%s」外观预设" % (MALE_PRESETS[index][0] if data.gender == "male" else PRESETS[index][0]))

func _set_shape_only(keep: bool) -> void:
	_shape_only[data.gender] = keep
	_sync_choice(_face_modes[0], not keep)
	_sync_choice(_face_modes[1], keep)

func _select_features(choice: Dictionary) -> void:
	if choice == Profile.SOFT_SMILE and _matches(choice): return
	# A subsequent face selection should not silently discard a custom mix.
	if not choice.has("blush"):
		_set_shape_only(true)
	_apply_appearance_choice(choice)

func _set_face_style(index: int) -> void:
	var face := Profile.face_choice(data.gender, index)
	if _shape_only.get(data.gender, false):
		var outline := {}
		for key in Profile.SHAPE_KEYS:
			outline[key] = face[key]
		_apply_appearance_choice(outline)
	else:
		_apply_appearance_choice(face)

func _set_bangs(index: int) -> void:
	# A look or a legacy save can have custom lengths for a catalogue cut.
	# Clicking its highlighted card must not change them or consume redo.
	if data.hair_style != index:
		var cut := Profile.hair_choice(data.gender, index)
		var previous := Profile.hair_choice(data.gender, data.hair_style)
		if not is_equal_approx(data.hair_sheen, previous.hair_sheen):
			cut.hair_sheen = data.hair_sheen
		_apply_appearance_choice(cut)

func _apply_appearance_choice(choice: Dictionary) -> bool:
	var next := data.merged(choice, true)
	if next == data:
		return false
	_push_undo()
	data = next
	data.preset = -1
	_update_avatar()
	_rebuild_parameters()
	return true

func _randomize_character() -> void:
	var look := Profile.face_choice(data.gender, rng.randi_range(0, Profile.face_styles(data.gender).size() - 1))
	look.merge(Profile.hair_choice(data.gender, rng.randi_range(0, Profile.hair_styles(data.gender).size() - 1)))
	look.merge(Profile.build_choice(data.gender, rng.randi_range(0, Profile.BUILD_STYLES.size() - 1)))
	look.body_height = Profile.HEIGHT_VALUES[rng.randi_range(0, Profile.HEIGHT_VALUES.size() - 1)]
	look.hair_color = HAIR_COLORS[rng.randi_range(0, HAIR_COLORS.size() - 1)]
	look.skin_color = SKIN_COLORS[rng.randi_range(0, SKIN_COLORS.size() - 1)]
	look.eye_color = EYE_COLORS[rng.randi_range(0, EYE_COLORS.size() - 1)]
	if _apply_appearance_choice(look):
		_toast("已随机搭配预设")

func _reset_category() -> void:
	var choice := {}
	var defaults := Profile.defaults(data.gender)
	for key in CATEGORY_KEYS[category]:
		choice[key] = defaults[key]
	if _apply_appearance_choice(choice):
		_toast("已重置当前部位")

func _reset_all() -> void:
	var initial := Profile.defaults(data.gender)
	initial.name = data.name
	initial.outfit_base = data.outfit_base
	initial.wardrobe = data.get("wardrobe", {})
	if _apply_state(initial):
		_toast("已恢复初始角色，可通过撤销找回")
	_frame_category()

func _set_view(angle: float) -> void:
	auto_rotate = false
	target_rotation = angle
	_refresh_angles()

func _choose_frame(index: int) -> void:
	# An explicit framing choice overrides the temporary full-body view.
	_return_mode = -1
	_set_portrait(index)

func _toggle_portrait() -> void:
	_choose_frame((view_mode + 1) % 3)

func _set_portrait(index: int) -> void:
	view_mode = index
	_focus_avatar(true)
	portrait_backdrop.texture = EDITOR_TERRACE if wardrobe_tools.visible or index == 2 else TERRACE
	portrait_halo.visible = not wardrobe_tools.visible and index != 2
	_refresh_selection()

func _portrait_zoom(index: int) -> float:
	return [3.62, 1.93 if data.gender == "male" else 1.65, 8.55][index]

func _focus_avatar(reset_zoom := false) -> void:
	# The rigs have different rest eye heights. Leave room above the crown
	# for buns, and keep the user's wheel offset when editing body presets.
	var height := Profile.height_factor(avatar.settings)
	var eyes := avatar.eye_y * avatar.model.scale.y
	target_focus = [eyes - .32 * height, _face_focus(), 1.78 * height][view_mode]
	var wheel := 0.0 if reset_zoom else target_zoom - _base_zoom
	var scale_zoom: float = [height, height, maxf(.94, height * .96)][view_mode]
	_base_zoom = _portrait_zoom(view_mode) * scale_zoom
	if view_mode == 2 and fit_action == TryOn.Pose.JUMP:
		# Keep a stationary floor and the original crown margin throughout
		# the arc. Half the added height goes on either side of the centre.
		var half_rise := TryOn.peak_rise() * .5
		target_focus += half_rise
		_base_zoom += half_rise / tan(deg_to_rad(camera.fov * .5))
	target_zoom = clampf(_base_zoom + wheel, 1.5, _zoom_limit())

func _zoom_limit() -> float:
	return maxf(10., _base_zoom + .9)

func _face_focus() -> float:
	return avatar.eye_y * avatar.model.scale.y - 0.045

func _toggle_rotate() -> void:
	auto_rotate = not auto_rotate
	_refresh_angles()
	_toast("自动旋转已开启" if auto_rotate else "自动旋转已暂停")

func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_zoom = maxf(1.5, target_zoom - 0.3)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_zoom = minf(_zoom_limit(), target_zoom + 0.3)
	if event is InputEventMouseMotion and dragging:
		target_rotation += event.relative.x * 0.009
		auto_rotate = false
		_refresh_angles()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
		_end_compare()
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
		match event.keycode:
			KEY_S:
				get_viewport().set_input_as_handled()
				if managed:
					_finish_character()
				else:
					_save_character()
			KEY_Z:
				if event.shift_pressed:
					_redo()
				else:
					_undo()
				get_viewport().set_input_as_handled()
			KEY_Y:
				_redo()
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(avatar) or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	var playing := not comparing and not fit_paused
	var step := delta * .5 if fit_slow else delta
	if auto_rotate and playing:
		target_rotation += step * .35
	if playing: fit_clock += step
	var heading := target_rotation
	if fit_action == TryOn.Pose.TURN:
		heading += TryOn.turn_at(fit_clock)
	avatar.rotation.y = lerp_angle(avatar.rotation.y, heading, 1.0 - exp(-12 * delta))
	if playing:
		var normal := Vector3.UP
		if fit_action == TryOn.Pose.SLOPE:
			normal = avatar.global_basis * incline.basis.y.normalized()
		TryOn.advance(avatar, fit_action, step, fit_clock, normal)
	if fit_action == TryOn.Pose.JUMP:
		camera.v_offset = avatar.position.y if view_mode != 2 else 0.
	camera.position.z = lerpf(camera.position.z, target_zoom, 1.0 - exp(-8 * delta))
	camera.position.y = lerpf(camera.position.y, target_focus, 1.0 - exp(-8 * delta))

func _enter_world() -> void:
	var exploration := movement_preview.instantiate()
	exploration.character_data = data.duplicate(true)
	exploration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	exploration.exit_requested.connect(func(): viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(exploration)

func _toast(message: String) -> void:
	toast_label.text = message
	toast_panel.show()
	toast_timer.start(3.0)

func _finish_character() -> void:
	if _save_character():
		completed.emit(data.duplicate(true))

func _save_character() -> bool:
	_end_compare()
	var nickname := Profile.clean_name(name_field.text)
	if nickname.is_empty():
		_toast("请输入角色昵称")
		name_field.grab_focus()
		return false
	var drafts := appearance_drafts.duplicate(true)
	drafts[data.gender] = data.merged({"name": nickname}, true)
	for gender: String in drafts:
		var draft: Dictionary = drafts[gender]
		draft.name = Profile.clean_name(draft.name)
		if draft.name.is_empty():
			_toast("请在捏脸页填写%s角色昵称" % ("男性" if gender == "male" else "女性"))
			return false
	var result := Profile.write(drafts[data.gender], save_path, drafts)
	if result != OK:
		match result:
			ERR_UNAUTHORIZED:
				_toast("角色穿戴了未解锁的装扮，请更换后再保存")
			ERR_FILE_CORRUPT, ERR_FILE_UNRECOGNIZED:
				_toast("角色存档损坏或版本不兼容，已保留原文件")
			_:
				_toast("保存失败，请检查磁盘空间和目录写入权限")
		return false
	data.name = nickname
	name_field.text = nickname
	appearance_drafts = drafts
	_remember_appearances(appearance_drafts)
	_set_saved_status()
	_toast("「%s」已保存" % data.name)
	return true

func _set_saved_status() -> void:
	save_button.tooltip_text = "角色已保存到本机  Ctrl+S"

func _open_library() -> void:
	for child in saved_dialog.get_children():
		if child is VBoxContainer and child.name == "LibraryContent":
			saved_dialog.remove_child(child)
			child.queue_free()
	var body := VBoxContainer.new()
	body.name = "LibraryContent"
	body.add_theme_constant_override("separation", 16)
	saved_dialog.add_child(body)
	if not FileAccess.file_exists(save_path):
		body.add_child(label("还没有保存的角色", 19))
		body.add_child(label("完成创作后，点击右上角“保存角色”。", 13, SOFT))
	else:
		var character := Profile.read(save_path)
		if character.is_empty():
			body.add_child(label("存档格式无法读取。", 14))
		else:
			body.add_child(label("%s  /  本地存档 01" % character.get("name", "未命名角色"), 19))
			body.add_child(label("读取后可以继续调整外观。当前修改可撤销。", 12, SOFT))
			body.add_child(button("读取角色", "folder", func():
				_apply_state(character)
				_remember_appearances(Profile.appearances(save_path))
				_mark_dirty()
				saved_dialog.hide()
				_toast("已读取本地角色")
			, true))
	var path_label := label("存档目录：" + OS.get_user_data_dir(), 11, SOFT)
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(path_label)
	body.add_child(button("打开存档文件夹", "folder", func(): OS.shell_open(OS.get_user_data_dir())))
	saved_dialog.popup_centered(Vector2i(560, 240))

func _capture_portrait() -> void:
	avatar.prepare_portrait()
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var error := _save_portrait_png(image, "user://portrait.png")
	_toast("透明角色截图已保存到存档目录" if error == OK else "截图保存失败")

func _save_portrait_png(image: Image, path: String) -> Error:
	if avatar.native_geometry and image.get_format() == Image.FORMAT_RGBA8 and not image.has_mipmaps():
		var data: Array = ClassDB.class_call_static(&"MorphClothKernel", &"portrait_png", image.get_data(), image.get_width(), image.get_height())
		if data.size() == 1:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				return FileAccess.get_open_error()
			return OK if file.store_buffer(data[0]) else ERR_FILE_CANT_WRITE
	return image.save_png(path)

func _smoke_test() -> void:
	# Exercise real scene controls, serialization and geometry at extreme values.
	for i in CATEGORIES.size():
		_select_category(i)
		assert(parameters.get_child_count() > 0)
	_select_category(Pane.FACE)
	var original := data.duplicate(true)
	(parameters.find_child("FaceChoice1", true, false) as Button).pressed.emit()
	assert(data.face_width != original.face_width and data.bangs == original.bangs)
	var face_width: float = data.face_width
	_select_category(Pane.HAIR)
	(parameters.find_child("HairChoice2", true, false) as Button).pressed.emit()
	assert(data.bangs == 2 and data.face_width == face_width)
	_undo()
	assert(data.bangs == original.bangs and data.face_width == face_width)
	_redo()
	assert(data.bangs == 2 and data.face_width == face_width)
	for i in PRESETS.size():
		_apply_preset(i)
		assert(data.preset == i)
	_randomize_character()
	var randomized := data.duplicate(true)
	_undo()
	_redo()
	assert(data == randomized)
	for key in data:
		if data[key] is float:
			data[key] = 100.0
	avatar.build(data)
	for key in data:
		if data[key] is float:
			data[key] = 0.0
	avatar.build(data)
	var parsed = JSON.parse_string(JSON.stringify({"character": data}))
	assert(Profile.validate(parsed.character).face_width == 0.0)
	assert(Profile.validate({"face_width": 999, "bangs": -3, "hair_color": "bad-color"}).face_width == 100.0)
	assert(Profile.write(data, "user://morph_smoke_test.json") == OK)
	var roundtrip = JSON.parse_string(FileAccess.get_file_as_string("user://morph_smoke_test.json"))
	assert(roundtrip.format == "morph-character")
	assert(Profile.validate(roundtrip.character) == data)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://morph_smoke_test.json"))
	_reset_all()
	_select_category(0)
	print("MORPH_SMOKE_TEST_OK: categories, presets, undo/redo, mesh extremes, JSON validation, disk roundtrip")
	get_tree().quit()
