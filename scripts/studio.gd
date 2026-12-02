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
const CATEGORIES := [
	["face", "脸型轮廓", "脸型"],
	["eye", "眼睛眉毛", "眼眉"],
	["nose", "鼻子嘴唇", "鼻唇"],
	["hair", "发型设计", "发型"],
	["makeup", "妆容服饰", "妆饰"]
]
const PRESETS := Profile.PRESETS
const CATEGORY_KEYS := [
	["face_width", "face_length", "jaw", "chin", "skin_color"],
	["eye_size", "eye_space", "eye_tilt", "eye_height", "brow", "eye_color"],
	["nose_height", "nose_size", "mouth_width", "smile"],
	["hair_length", "hair_volume", "bangs", "hair_color"],
	["blush", "outfit_color"]
]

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
var framing_buttons: Array[Button] = []
var undo_button: Button
var redo_button: Button
var parameter_scroll: ScrollContainer
var parameters: VBoxContainer
var panel_host: VBoxContainer
var category_panels: Dictionary[int, VBoxContainer] = {}
var panel_values := {}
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
var wardrobe_slot := 3
var preview_nickname: Label
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var slider_active := false
var dragging := false
var target_rotation := 0.0
var target_zoom := 3.62
var target_focus := 2.96
var view_mode := 0
var auto_rotate := false
var toast_timer: Timer
var saved_dialog: AcceptDialog
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	if not managed:
		get_window().title = "MORPH · 捏脸工坊"
	rng.randomize()
	_build_theme()
	_build_ui()
	_build_world()
	_rebuild_parameters()
	avatar.build(data)
	_set_wardrobe_mode(start_in_wardrobe)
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
	workshop_place(scene, tools, Rect2(0.561, 0.052, 0, 0), Vector4(-98, 0, 0, 47))

	var dock := VBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 3)
	for i in 3:
		var side := workshop_button(["正面", "侧面", "背面"][i], "", _set_view.bind([0.0, -PI / 2, PI][i]))
		side.name = ["ViewFront", "ViewSide", "ViewBack"][i]
		side.add_theme_font_override("font", _terrace_display)
		side.custom_minimum_size = Vector2(66, 37)
		views.add_child(side)
		angle_buttons.append(side)
	toolbar.add_child(views)
	spacer(toolbar)
	var hint := label("拖动旋转 · 滚轮缩放", 15, PAPER)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.add_child(hint)
	spacer(toolbar)
	var framing := HBoxContainer.new()
	framing.add_theme_constant_override("separation", 3)
	for i in 3:
		var view := workshop_button(["半身", "面部", "全身"][i], "", _set_portrait.bind(i))
		view.name = ["ViewHalf", "ViewFace", "ViewFull"][i]
		view.add_theme_font_override("font", _terrace_display)
		view.custom_minimum_size = Vector2(66, 37)
		framing.add_child(view)
		framing_buttons.append(view)
	toolbar.add_child(framing)
	dock.add_child(toolbar)
	dock.add_child(rule())
	_build_presets(dock)
	preview_dock = workshop_paper(dock, false, 13, 24)
	workshop_place(scene, preview_dock, Rect2(0.018, 0.729, 0.549, 0.227))

func _build_presets(container: VBoxContainer) -> void:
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
	for i in PRESETS.size():
		var pick := workshop_button(PRESETS[i][0], "", _apply_preset.bind(i))
		pick.name = "Preset%d" % i
		pick.custom_minimum_size = Vector2(82, 69)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.icon = load("res://assets/presets/%d.png" % i)
		pick.expand_icon = true
		pick.add_theme_constant_override("icon_max_width", 55)
		pick.add_theme_constant_override("h_separation", 6)
		pick.add_theme_font_override("font", _terrace_display)
		pick.add_theme_font_size_override("font_size", 18)
		cards.add_child(pick)
		preset_buttons.append(pick)
	_refresh_selection()

func _build_parameters_panel(scene: Control) -> void:
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	editor_panel = workshop_paper(body, false, 23, 34)
	workshop_place(scene, editor_panel, Rect2(0.580, 0.033, 0.402, 0.918))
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
	name_field.focus_entered.connect(_push_undo)
	name_field.text_changed.connect(func(value: String):
		data.name = value
		preview_nickname.text = Profile.clean_name(value)
		_mark_dirty())
	identity.add_child(name_field)
	body.add_child(identity)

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

	face_tools = VBoxContainer.new()
	face_tools.add_theme_constant_override("separation", 11)
	face_tools.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(face_tools)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_theme_constant_override("separation", 5)
	for i in CATEGORIES.size():
		var tab := workshop_button(CATEGORIES[i][2], "", _select_category.bind(i))
		tab.name = "AppearanceTab%d" % i
		tab.tooltip_text = CATEGORIES[i][1]
		tab.add_theme_font_override("font", _terrace_display)
		tab.add_theme_font_size_override("font_size", 19)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
		side_buttons.append(tab)
	face_tools.add_child(tabs)
	face_tools.add_child(rule())

	var title_row := HBoxContainer.new()
	category_heading = workshop_title("", 30)
	category_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(category_heading)
	spacer(title_row)
	var reset_part := workshop_button("重置此项", "reset", _reset_category)
	reset_part.add_theme_font_size_override("font_size", 16)
	reset_part.custom_minimum_size.y = 40
	title_row.add_child(reset_part)
	face_tools.add_child(title_row)
	parameter_scroll = ScrollContainer.new()
	parameter_scroll.name = "AppearanceParameters"
	parameter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parameter_scroll.follow_focus = true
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
	wardrobe_count = label("", 16, SOFT)
	wardrobe_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(wardrobe_count)
	wardrobe_tools.add_child(title_row)
	var scroll := ScrollContainer.new()
	scroll.name = "WardrobeCatalog"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wardrobe_tools.add_child(scroll)
	var items := GridContainer.new()
	items.columns = 2
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("h_separation", 12)
	items.add_theme_constant_override("v_separation", 12)
	scroll.add_child(items)
	for i in 4:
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
	wardrobe_reset = workshop_button("恢复默认装扮", "reset", _reset_wardrobe)
	wardrobe_reset.custom_minimum_size.y = 48
	wardrobe_reset.add_theme_font_override("font", _terrace_display)
	wardrobe_reset.add_theme_font_size_override("font_size", 21)
	wardrobe_tools.add_child(wardrobe_reset)

func _set_wardrobe_mode(active: bool) -> void:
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
		_set_view(0.0)
		_set_portrait(0)

func _select_wardrobe_slot(index: int) -> void:
	wardrobe_slot = index
	_set_view(PI if index == 0 else 0.0)
	_set_portrait([2, 1, 1, 2, 2, 2][index])
	_refresh_wardrobe()

func _refresh_wardrobe() -> void:
	var slot: String = Wardrobe.SLOTS[wardrobe_slot]
	var outfit: Dictionary = data.get("wardrobe", {})
	var worn: String = outfit.get(slot, "")
	var styles: Array = Wardrobe.ITEMS[slot]
	wardrobe_heading.text = Wardrobe.LABELS[wardrobe_slot]
	wardrobe_count.text = "已装扮 %d / %d" % [outfit.size(), Wardrobe.SLOTS.size()]
	wardrobe_reset.disabled = outfit.is_empty()
	for i in wardrobe_slots.size():
		var chosen := i == wardrobe_slot
		var tab := wardrobe_slots[i]
		_style_choice(tab, chosen, "tab" if not chosen else "")
		(tab.get_node("SlotIcon") as TextureRect).modulate = CREAM if chosen else PAPER
		(tab.get_node("SlotLabel") as Label).add_theme_color_override("font_color", CREAM if chosen else PAPER)
	for i in wardrobe_items.size():
		var choice := wardrobe_items[i]
		var title := ""
		var thumbnail_id := ""
		var selected := worn.is_empty()
		if i == 0:
			title = "不佩戴" if wardrobe_slot < 3 else "角色原装"
			thumbnail_id = slot + "_base"
			if avatar.current_style == 1 and slot in ["top", "pants", "shoes"]:
				thumbnail_id += "_1"
			wardrobe_swatches[i].hide()
		else:
			var item: Array = styles[i - 1]
			title = item[1]
			thumbnail_id = item[0]
			selected = worn == item[0]
			wardrobe_swatches[i].show()
			for j in 2:
				var chip: Panel = wardrobe_swatches[i].get_child(j)
				chip.add_theme_stylebox_override("panel", workshop_box(item[j + 2], 8, EDGE))
		wardrobe_titles[i].text = title
		choice.tooltip_text = title
		var path := "res://assets/terrace/wardrobe/%s.webp" % thumbnail_id
		var exists := ResourceLoader.exists(path, "Texture2D")
		var art := wardrobe_thumbnails[i]
		art.texture = load(path) if exists else workshop_symbol("none")
		art.modulate = Color.WHITE if exists else EDGE
		var inset := 17.0 if exists else 84.0
		art.offset_left = inset
		art.offset_right = -inset
		_style_choice(choice, selected, "catalog")
		wardrobe_status[i].text = "已选择" if i == 0 else "已穿戴"
		wardrobe_badges[i].visible = selected


func _equip_wardrobe_index(index: int) -> void:
	var slot: String = Wardrobe.SLOTS[wardrobe_slot]
	var id: String = "" if index == 0 else Wardrobe.ITEMS[slot][index - 1][0]
	var outfit: Dictionary = data.get("wardrobe", {}).duplicate()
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
	preview.setup(target_focus, target_zoom, false)
	preview.avatar.direct_light_gain = 1.08
	camera = preview.camera
	avatar = preview.avatar
	avatar.rotation.y = target_rotation

func _section(text: String) -> void:
	parameters.add_child(workshop_title(text, 23))

func _rebuild_parameters() -> void:
	category_heading.text = CATEGORIES[category][1]
	if parameters:
		parameters.hide()
	var values := []
	for key in CATEGORY_KEYS[category]:
		values.append(data[key])
	if category_panels.has(category):
		parameters = category_panels[category]
		if panel_values.get(category) == values:
			parameters.show()
			_refresh_selection()
			return
		panel_host.remove_child(parameters)
		parameters.queue_free()
	parameters = VBoxContainer.new()
	parameters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parameters.add_theme_constant_override("separation", 12)
	category_panels[category] = parameters
	panel_values[category] = values
	match category:
		0:
			_slider("脸部宽度", "face_width", "窄", "宽")
			_slider("脸部长度", "face_length", "短", "长")
			_slider("下颌饱满", "jaw", "柔和", "饱满")
			_slider("下巴长度", "chin", "圆润", "修长")
			parameters.add_child(rule())
			_swatches("skin_color", ["#fce5dc", "#f9dacb", "#efc5ac", "#d9a58a", "#b57d65", "#865c4b"], "肤色")
		1:
			_section("眼部细节")
			_slider("眼睛大小", "eye_size", "精致", "灵动")
			_slider("眼睛间距", "eye_space", "近", "远")
			_slider("眼尾倾斜", "eye_tilt", "下垂", "上扬")
			_slider("眼睛高度", "eye_height", "低", "高")
			_slider("眉毛高度", "brow", "低", "高")
			_swatches("eye_color", ["#6a9d91", "#697fbe", "#a285bf", "#a76c8d", "#ad8954", "#705c50"], "瞳孔颜色")
		2:
			_section("鼻唇细节")
			_slider("鼻子高度", "nose_height", "低", "高")
			_slider("鼻尖大小", "nose_size", "小", "大")
			_slider("嘴唇宽度", "mouth_width", "窄", "宽")
			_slider("微笑弧度", "smile", "平静", "微笑")
		3:
			_section("发型")
			var selected_hair := int(data.bangs)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			for i in 3:
				var b := workshop_button(["长卷发", "长直发", "短卷发"][i], "", _set_bangs.bind(i))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.add_theme_font_size_override("font_size", 13)
				_style_choice(b, selected_hair == i)
				row.add_child(b)
			parameters.add_child(row)
			_slider("头发长度", "hair_length", "轻盈", "飘逸")
			_slider("发型蓬松", "hair_volume", "服帖", "蓬松")
			parameters.add_child(rule())
			_swatches("hair_color", ["#b1a1c6", "#d3a0ad", "#8b685d", "#94acbe", "#514e68", "#e0cdab"], "头发颜色")
		4:
			_section("面部妆容")
			_slider("腮红浓度", "blush", "自然", "浓郁")
			_swatches("outfit_color", ["#443e59", "#3d5357", "#70515c", "#53657d", "#786d60", "#34343c"], "服饰颜色")
	panel_host.add_child(parameters)
	_refresh_selection()

func _slider(title: String, key: String, low: String, high: String) -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	var row := HBoxContainer.new()
	row.add_child(label(title, 19, PAPER))
	spacer(row)
	var value_label := label("%02d" % data[key], 18, PAPER)
	row.add_child(value_label)
	group.add_child(row)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = float(data[key])
	slider.custom_minimum_size.y = 24
	slider.tooltip_text = "%s – %s" % [low, high]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.drag_started.connect(func():
		_push_undo()
		slider_active = true
	)
	slider.drag_ended.connect(func(_changed: bool): slider_active = false)
	slider.value_changed.connect(func(value: float):
		if not slider_active:
			_push_undo()
		data[key] = value
		panel_values.erase(category)
		value_label.text = "%02d" % value
		_update_avatar()
	)
	group.add_child(slider)
	parameters.add_child(group)

func _swatches(key: String, colors: Array, caption: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for hex in colors:
		var selected := Color(data[key]).is_equal_approx(Color(hex))
		var b := workshop_button("", "check" if selected else "")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(51, 59)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var edge_tint := Color("#b57c23") if selected else Color("#cbb39d")
		var swatch := workshop_box(Color(hex), 32, edge_tint, 0)
		swatch.set_border_width_all(2 if selected else 1)
		b.add_theme_stylebox_override("normal", swatch)
		b.add_theme_stylebox_override("hover", workshop_box(Color(hex).lightened(0.08), 32, GOLD))
		b.add_theme_stylebox_override("pressed", swatch)
		b.add_theme_color_override("icon_normal_color", Color.WHITE if Color(hex).get_luminance() < 0.4 else NIGHT)
		b.tooltip_text = hex.to_upper()
		b.pressed.connect(func():
			_push_undo()
			data[key] = hex
			_update_avatar()
			_rebuild_parameters()
		)
		row.add_child(b)
	var color_row := HBoxContainer.new()
	color_row.add_child(workshop_title(caption, 23))
	spacer(color_row)
	var color_picker := ColorPickerButton.new()
	var picker_category := category
	color_picker.color = Color(data[key])
	color_picker.edit_alpha = false
	color_picker.custom_minimum_size = Vector2(62, 28)
	color_picker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	color_picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	color_picker.tooltip_text = "打开颜色选择器"
	color_picker.add_theme_stylebox_override("normal", workshop_box(TILE, 7, EDGE, 5))
	color_picker.add_theme_stylebox_override("hover", workshop_box(TILE.lightened(0.12), 7, MINT, 5))
	color_picker.popup_closed.connect(func():
		panel_values.erase(picker_category)
		_rebuild_parameters()
	)
	color_picker.picker_created.connect(func(): _push_undo())
	color_picker.color_changed.connect(func(color: Color):
		data[key] = "#" + color.to_html(false)
		panel_values.erase(picker_category)
		_update_avatar()
	)
	color_row.add_child(color_picker)
	parameters.add_child(color_row)
	parameters.add_child(row)

func _select_category(index: int) -> void:
	if category != index:
		parameter_scroll.scroll_vertical = 0
	category = index
	_rebuild_parameters()

func _refresh_selection() -> void:
	if is_instance_valid(preview_nickname):
		preview_nickname.text = Profile.clean_name(data.name)
	for i in side_buttons.size():
		_style_choice(side_buttons[i], category == i, "tab")
	for i in preset_buttons.size():
		var preset := preset_buttons[i]
		_style_choice(preset, int(data.preset) == i, "preset")
		for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			preset.add_theme_color_override("icon_" + state + "_color", Color.WHITE)
	for i in framing_buttons.size():
		_style_choice(framing_buttons[i], view_mode == i)
	_refresh_angles()

func _refresh_angles() -> void:
	for i in angle_buttons.size():
		var angle: float = [0.0, -PI / 2.0, PI][i]
		var selected := not auto_rotate and absf(angle_difference(target_rotation, angle)) < 0.06
		if angle_buttons[i].has_meta("active") and angle_buttons[i].get_meta("active") == selected:
			continue
		angle_buttons[i].set_meta("active", selected)
		_style_choice(angle_buttons[i], selected)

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

func _refresh_history() -> void:
	undo_button.disabled = undo_stack.is_empty()
	redo_button.disabled = redo_stack.is_empty()

func _update_avatar() -> void:
	avatar.build(data)
	_mark_dirty()

func _mark_dirty() -> void:
	save_button.tooltip_text = "有未保存的修改  Ctrl+S"

func _push_undo() -> void:
	undo_stack.append(data.duplicate(true))
	if undo_stack.size() > 40:
		undo_stack.pop_front()
	redo_stack.clear()
	_refresh_history()

func _restore_state(state: Dictionary) -> void:
	data = state.duplicate(true)
	name_field.text = data.name
	_update_avatar()
	_rebuild_parameters()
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
	_push_undo()
	var nickname: String = data.name
	var outfit: Dictionary = data.get("wardrobe", {})
	data = Profile.defaults()
	data.name = nickname
	data.wardrobe = outfit
	data.preset = index
	data.hair_color = PRESETS[index][2]
	data.eye_color = PRESETS[index][3]
	data.skin_color = PRESETS[index][4]
	data.bangs = 1 if index == 4 else 0
	data.hair_length = [65.0, 85.0, 35.0, 50.0, 90.0][index]
	data.eye_tilt = [55.0, 40.0, 65.0, 70.0, 60.0][index]
	name_field.text = data.name
	_update_avatar()
	_rebuild_parameters()
	if wardrobe_tools.visible:
		_refresh_wardrobe()
	_toast("已应用「%s」外观预设" % PRESETS[index][0])

func _set_bangs(index: int) -> void:
	_push_undo()
	data.bangs = index
	_update_avatar()
	_rebuild_parameters()

func _randomize_character() -> void:
	_push_undo()
	data = Profile.randomize_appearance(data, rng)
	_update_avatar()
	_rebuild_parameters()
	_toast("已随机调整外观")

func _reset_category() -> void:
	_push_undo()
	var keys: Array = CATEGORY_KEYS[category]
	var defaults := Profile.defaults()
	for key in keys:
		data[key] = defaults[key]
	_update_avatar()
	_rebuild_parameters()
	_toast("已重置当前部位")

func _reset_all() -> void:
	_push_undo()
	var initial := Profile.defaults()
	initial.name = data.name
	initial.wardrobe = data.get("wardrobe", {})
	_restore_state(initial)
	_set_view(0.0)
	_set_portrait(0)
	_toast("已恢复初始角色，可通过撤销找回")

func _set_view(angle: float) -> void:
	auto_rotate = false
	target_rotation = angle
	_refresh_angles()

func _toggle_portrait() -> void:
	_set_portrait((view_mode + 1) % 3)

func _set_portrait(index: int) -> void:
	view_mode = index
	target_zoom = [3.62, 2.20, 7.35][view_mode]
	target_focus = [2.96, 3.53, 1.78][view_mode]
	portrait_backdrop.texture = EDITOR_TERRACE if wardrobe_tools.visible or index == 2 else TERRACE
	portrait_halo.visible = not wardrobe_tools.visible and index != 2
	_refresh_selection()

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
			target_zoom = minf(8.5, target_zoom + 0.3)
	if event is InputEventMouseMotion and dragging:
		target_rotation += event.relative.x * 0.009
		auto_rotate = false
		_refresh_angles()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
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
	if not is_instance_valid(avatar) or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if auto_rotate:
		target_rotation += delta * 0.35
	avatar.rotation.y = lerp_angle(avatar.rotation.y, target_rotation, 1.0 - exp(-12 * delta))
	avatar.animate(delta)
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
	var nickname := Profile.clean_name(name_field.text)
	if nickname.is_empty():
		_toast("请输入角色昵称")
		name_field.grab_focus()
		return false
	data.name = nickname
	name_field.text = nickname
	if Profile.write(data, save_path) != OK:
		_toast("保存失败，请检查目录写入权限")
		return false
	_set_saved_status()
	_toast("「%s」已保存 · 在“我的角色”中继续编辑" % data.name)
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
				_push_undo()
				_restore_state(character)
				_set_saved_status()
				saved_dialog.hide()
				_toast("已读取本地角色")
			, true))
	var path_label := label("存档目录：" + OS.get_user_data_dir(), 11, SOFT)
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(path_label)
	body.add_child(button("打开存档文件夹", "folder", func(): OS.shell_open(OS.get_user_data_dir())))
	saved_dialog.popup_centered(Vector2i(560, 240))

func _capture_portrait() -> void:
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
	_select_category(0)
	var initial_width := float(data.face_width)
	var slider := parameters.find_child("face_width", true, false) as HSlider
	slider.value = 71.0 if initial_width != 71.0 else 48.0
	_select_category(1)
	_undo()
	_select_category(0)
	assert(parameters.find_child("face_width", true, false).value == initial_width)
	_redo()
	assert(parameters.find_child("face_width", true, false).value == data.face_width)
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
