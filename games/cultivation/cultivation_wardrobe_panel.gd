extends "res://scripts/interface.gd"

signal apply_requested(outfit: Dictionary)
signal save_requested(index: int, caption: String, outfit: Dictionary)
signal effect_requested(id: String, enabled: bool)

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Preview := preload("res://games/cultivation/cultivation_wardrobe_preview.gd")
const GOLD := Color("e7c68d")
const PAPER := Color("f1e6cd")
const SAGE := Color("b2cdc2")
const SURFACE := Color("233838")
const EDGE := Color("526b64")

var progress: Progress
var profile: Dictionary
var draft: Dictionary
var selected_slot := "head"
var preview: Preview
var _close_focus := false
var _undo_outfit: Variant
var _picker: VBoxContainer
var _sets: VBoxContainer
var _picker_tab: Button
var _sets_tab: Button
var _item_scroll: ScrollContainer
var _slot_buttons: Dictionary[String, Button] = {}
var _item_buttons: Dictionary[String, Button] = {}
var _clear_item: Button
var _item_title: Label
var _item_detail: Label
var _effect_buttons: Dictionary[String, Button] = {}
var _view_focus: Button
var _draft_status: Label
var _apply: Button
var _reset: Button
var _undo: Button
var _preset_fields: Array[LineEdit] = []
var _preset_preview: Array[Button] = []
var _preset_save: Array[Button] = []
var _stored_names: Dictionary[int, String] = {}

func setup(current_progress: Progress, current_profile: Dictionary) -> void:
	progress = current_progress
	profile = current_profile
	draft = progress.wardrobe_outfit().duplicate()
	custom_minimum_size.y = 624
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	add_child(columns)
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_preview(columns)
	_build_editor(columns)
	_show_sets_page(false)
	sync()

func sync() -> void:
	var owned := _draft_owned()
	var changed := draft != progress.wardrobe_outfit()
	_apply.disabled = not changed or not owned
	_reset.disabled = not changed
	_undo.disabled = _undo_outfit == null
	if not owned:
		_draft_status.text = "试穿包含尚未获得的外观"
	elif changed:
		_draft_status.text = "试穿中"
	else:
		_draft_status.text = "当前穿戴"
	_update_picker()
	_update_presets()
	preview.present(profile, draft, progress.held_weapon(), progress.wardrobe_muted)

func _build_preview(columns: HBoxContainer) -> void:
	var stage := VBoxContainer.new()
	stage.custom_minimum_size.x = 418
	stage.add_theme_constant_override("separation", 10)
	columns.add_child(_card(stage, Color("1b3033")))
	preview = Preview.new()
	preview.name = "WardrobePreview"
	preview.custom_minimum_size.y = 516
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(preview)
	var toolbar := HBoxContainer.new()
	toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	toolbar.add_theme_constant_override("separation", 7)
	stage.add_child(toolbar)
	var left := button("向左转", "", func(): preview.turn(-PI / 8.0))
	left.name = "WardrobeRotateLeft"
	toolbar.add_child(left)
	var right := button("向右转", "", func(): preview.turn(PI / 8.0))
	right.name = "WardrobeRotateRight"
	toolbar.add_child(right)
	var reset_view := button("重置视角", "", preview.reset_angle)
	reset_view.name = "WardrobeResetView"
	toolbar.add_child(reset_view)
	_view_focus = button("近看部位", "", _toggle_focus)
	_view_focus.name = "WardrobeFocusButton"
	toolbar.add_child(_view_focus)
	var hint := label("拖动角色可旋转", 13, SAGE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(hint)

func _build_editor(columns: HBoxContainer) -> void:
	var editor := VBoxContainer.new()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_theme_constant_override("separation", 12)
	columns.add_child(editor)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	editor.add_child(tabs)
	_picker_tab = button("外观", "", _show_sets_page.bind(false))
	_picker_tab.name = "WardrobeItemsTab"
	tabs.add_child(_picker_tab)
	_sets_tab = button("搭配", "", _show_sets_page.bind(true))
	_sets_tab.name = "WardrobeSetsTab"
	tabs.add_child(_sets_tab)
	_build_picker(editor)
	_build_sets(editor)
	var footer := HFlowContainer.new()
	footer.add_theme_constant_override("h_separation", 8)
	footer.add_theme_constant_override("v_separation", 3)
	editor.add_child(footer)
	_draft_status = label("", 14, GOLD)
	footer.add_child(_draft_status)
	_undo = button("撤销上次穿戴", "", _undo_last_apply)
	_undo.name = "WardrobeUndoButton"
	footer.add_child(_undo)
	_reset = button("还原试穿", "", _reset_draft)
	_reset.name = "WardrobeResetDraftButton"
	footer.add_child(_reset)
	_apply = button("确认穿戴", "", _apply_draft, true)
	_apply.name = "WardrobeApplyButton"
	footer.add_child(_apply)

func _build_picker(editor: VBoxContainer) -> void:
	_picker = VBoxContainer.new()
	_picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_picker.add_theme_constant_override("separation", 10)
	editor.add_child(_picker)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 7)
	_picker.add_child(slots)
	for slot: String in Data.Wardrobe.SLOTS:
		var tab := button(Data.Wardrobe.SLOT_NAMES[slot], "", _select_slot.bind(slot))
		tab.name = "WardrobeSlot_" + slot
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots.add_child(tab)
		_slot_buttons[slot] = tab
	_item_scroll = ScrollContainer.new()
	_item_scroll.custom_minimum_size.y = 258
	_item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_item_scroll.follow_focus = true
	_picker.add_child(_item_scroll)
	var items := GridContainer.new()
	items.columns = 2
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("h_separation", 8)
	items.add_theme_constant_override("v_separation", 8)
	_item_scroll.add_child(items)
	_clear_item = button("", "", _stage_item.bind(""))
	_clear_item.name = "WardrobeClearSlot"
	_clear_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_child(_clear_item)
	for id: String in Data.Wardrobe.ITEMS:
		var pick := button("", "", _stage_item.bind(id))
		pick.name = "WardrobeItem_" + id
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		items.add_child(pick)
		_item_buttons[id] = pick
	var details := VBoxContainer.new()
	details.custom_minimum_size.y = 86
	details.add_theme_constant_override("separation", 5)
	_picker.add_child(_card(details))
	var heading := HBoxContainer.new()
	_item_title = label("", 17, PAPER)
	_item_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_item_title)
	for id: String in Data.Wardrobe.EFFECTS:
		var toggle := button("关闭特效", "", _toggle_effect.bind(id))
		toggle.name = "WardrobeEffect_" + id
		toggle.hide()
		heading.add_child(toggle)
		_effect_buttons[id] = toggle
	details.add_child(heading)
	_item_detail = label("", 14, SAGE)
	_item_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(_item_detail)

func _build_sets(editor: VBoxContainer) -> void:
	_sets = VBoxContainer.new()
	_sets.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sets.add_theme_constant_override("separation", 12)
	editor.add_child(_sets)
	_sets.add_child(label("预设搭配", 17, GOLD))
	var looks := HFlowContainer.new()
	looks.add_theme_constant_override("h_separation", 8)
	_sets.add_child(looks)
	var look_index := 0
	for caption: String in Data.Wardrobe.LOOKS:
		var stage := button(caption, "", _stage_outfit.bind(Data.Wardrobe.LOOKS[caption]))
		stage.name = "WardrobeLook_%d" % look_index
		looks.add_child(stage)
		look_index += 1
	_sets.add_child(label("我的搭配", 17, GOLD))
	for index in Data.Wardrobe.PRESET_SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var field := LineEdit.new()
		field.name = "WardrobePresetName_%d" % index
		field.placeholder_text = "为搭配 %d 命名" % (index + 1)
		field.max_length = 12
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.text_changed.connect(func(_text: String): _update_presets())
		row.add_child(field)
		_preset_fields.append(field)
		var stage := button("试穿", "", _preview_preset.bind(index))
		stage.name = "WardrobePresetPreview_%d" % index
		row.add_child(stage)
		_preset_preview.append(stage)
		var save := button("保存搭配", "", _save_preset.bind(index))
		save.name = "WardrobePresetSave_%d" % index
		row.add_child(save)
		_preset_save.append(save)
		_sets.add_child(_card(row))

func _update_picker() -> void:
	var selected: String = draft.get(selected_slot, "")
	for slot: String in _slot_buttons:
		_style_choice(_slot_buttons[slot], selected_slot == slot)
	_clear_item.text = "采用捏脸发型" if selected_slot == "hair" else "清空本部位"
	_style_choice(_clear_item, selected.is_empty())
	for id: String in _item_buttons:
		var item: Dictionary = Data.Wardrobe.ITEMS[id]
		var pick := _item_buttons[id]
		pick.visible = item.slot == selected_slot
		pick.text = "%s · %s" % [item.title, "已拥有" if progress.count(id) > 0 else "未获得"]
		_style_choice(pick, selected == id)
	for id: String in _effect_buttons:
		var toggle := _effect_buttons[id]
		toggle.visible = id == selected and progress.count(id) > 0
		toggle.text = "开启特效" if id in progress.wardrobe_muted else "关闭特效"
	if selected.is_empty() or not Data.Wardrobe.ITEMS.has(selected):
		_item_title.text = "沿用捏脸发型" if selected_slot == "hair" else "当前部位未佩戴外观"
		_item_detail.text = ""
		return
	var active: Dictionary = Data.Wardrobe.ITEMS[selected]
	_item_title.text = active.title
	_item_detail.text = active.description
	var source: String = active.get("source", "")
	if progress.count(selected) == 0 and not source.is_empty():
		_item_detail.text += "\n获取条件 · " + source
	var effect: String = Data.Wardrobe.EFFECTS.get(selected, "")
	if not effect.is_empty():
		_item_detail.text += "\n特效 · " + effect

func _update_presets() -> void:
	var owned := _draft_owned()
	for index in Data.Wardrobe.PRESET_SLOTS:
		var preset: Dictionary = progress.wardrobe_presets.get(index, {})
		var stored: String = preset.get("name", "")
		var field := _preset_fields[index]
		if _stored_names.get(index, "") != stored:
			_stored_names[index] = stored
			field.text = stored
		_preset_preview[index].disabled = preset.is_empty()
		_preset_save[index].disabled = not owned or field.text.strip_edges().is_empty()

func _select_slot(slot: String) -> void:
	if selected_slot == slot:
		return
	selected_slot = slot
	_close_focus = false
	_view_focus.text = "近看部位"
	preview.focus_part(selected_slot, false)
	_item_scroll.scroll_vertical = 0
	_update_picker()

func _show_sets_page(show_sets: bool) -> void:
	_sets.visible = show_sets
	_picker.visible = not show_sets
	_style_choice(_picker_tab, not show_sets)
	_style_choice(_sets_tab, show_sets)

func _stage_item(id: String) -> void:
	if id.is_empty():
		draft.erase(selected_slot)
	else:
		draft[Data.Wardrobe.ITEMS[id].slot] = id
	sync()

func _stage_outfit(outfit: Dictionary) -> void:
	draft = outfit.duplicate()
	sync()

func _preview_preset(index: int) -> void:
	var preset: Dictionary = progress.wardrobe_presets.get(index, {})
	if not preset.is_empty():
		_stage_outfit(preset.outfit)

func _save_preset(index: int) -> void:
	if not _preset_save[index].disabled:
		save_requested.emit(index, _preset_fields[index].text.strip_edges(), draft.duplicate())

func _apply_draft() -> void:
	if _apply.disabled:
		return
	_undo_outfit = progress.wardrobe_outfit().duplicate()
	apply_requested.emit(draft.duplicate())

func _undo_last_apply() -> void:
	if _undo_outfit is Dictionary:
		draft = _undo_outfit
		_undo_outfit = null
		apply_requested.emit(draft.duplicate())

func _reset_draft() -> void:
	_stage_outfit(progress.wardrobe_outfit())

func _draft_owned() -> bool:
	for id: String in draft.values():
		if progress.count(id) == 0:
			return false
	return true

func _toggle_effect(id: String) -> void:
	if id == draft.get(selected_slot, "") and progress.count(id) > 0:
		effect_requested.emit(id, id in progress.wardrobe_muted)

func _toggle_focus() -> void:
	_close_focus = not _close_focus
	_view_focus.text = "查看全身" if _close_focus else "近看部位"
	if _close_focus and selected_slot == "back":
		preview.reset_angle()
		preview.turn(PI)
	preview.focus_part(selected_slot, _close_focus)

func _style_choice(control: Button, selected: bool) -> void:
	var style := box(Color("354d46") if selected else SURFACE, 7, GOLD if selected else EDGE)
	style.content_margin_left = 10
	style.content_margin_right = 10
	control.add_theme_stylebox_override("normal", style)
	control.add_theme_stylebox_override("hover", style)
	var tint := GOLD if selected else PAPER
	control.add_theme_color_override("font_color", tint)
	control.add_theme_color_override("font_hover_color", tint)
	control.add_theme_color_override("font_focus_color", tint)

func _card(content: Control, tint := SURFACE) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", box(tint, 10, EDGE))
	card.add_child(content)
	return card
