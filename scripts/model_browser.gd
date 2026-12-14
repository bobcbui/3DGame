extends "res://scripts/interface.gd"

signal close_requested

const Album := preload("res://scripts/lobby_album.gd")
const Catalog := preload("res://scripts/model_catalog.gd")
const Turntable := preload("res://scripts/model_turntable.gd")

var profile: Dictionary
var catalog: Catalog
var filter := OptionButton.new()
var search := LineEdit.new()
var list := ItemList.new()
var stage := Turntable.new()
var selected_id := ""
var id_field := LineEdit.new()
var count_label: Label
var title_label: Label
var source_label: Label
var message: Label
var copy: Button
var spin: Button
var reset: Button
var _previews: Dictionary[Button, Control] = {}
var _header: HBoxContainer
var _page: VBoxContainer
var active_preview: Control
var model_columns: HBoxContainer

func _ready() -> void:
	name = "AssetManager"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := _paper(self, Album.MILK, Vector2(28, 19), 0)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	outer.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	header.add_child(label("资产管理", 30, Album.INK))
	spacer(header)
	_header = header
	_page = page
	for entry in Catalog.Registry.discover(true):
		var provider := entry.lobby()
		if provider: provider.register_previews(self)
	header.add_child(_action("返回大厅", close_requested.emit))
	var columns := HBoxContainer.new()
	model_columns = columns
	columns.add_theme_constant_override("separation", 18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	_build_index(columns)
	_build_preview(columns)
	_filter_entries()
	search.grab_focus()

func add_preview(id: StringName, caption: String, create: Callable) -> void:
	var toggle := _action(caption, Callable())
	toggle.name = id
	_header.add_child(toggle)
	_previews[toggle] = null
	toggle.pressed.connect(_toggle_preview.bind(toggle, create))
	toggle.set_meta(&"caption", caption)


func _toggle_preview(toggle: Button, create: Callable) -> void:
	if not _previews[toggle]:
		var view: Control = create.call(profile)
		if not view: return
		view.size_flags_vertical = SIZE_EXPAND_FILL
		_page.add_child(view)
		_previews[toggle] = view
	active_preview = null if active_preview == _previews[toggle] else _previews[toggle]
	model_columns.visible = active_preview == null
	for button in _previews:
		var preview := _previews[button]
		if preview:
			preview.visible = preview == active_preview
			button.text = "模型目录" if preview.visible else button.get_meta(&"caption")


func _paper(parent: Control, fill: Color, pad: Vector2, radius := 18) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Album.paper(fill, Album.PAPER_EDGE, radius, pad))
	parent.add_child(panel)
	return panel

func _action(caption: String, action: Callable, primary := false) -> Button:
	var control := button(caption, "", action)
	Album.button_skin(control, primary, Vector2(14, 7), 12)
	return control

func _style_field(field: LineEdit) -> void:
	for state in ["normal", "read_only", "focus"]:
		field.add_theme_stylebox_override(state, Album.paper(Album.MILK, Album.CHERRY if state == "focus" else Album.PAPER_EDGE, 9, Vector2(11, 7)))
	field.add_theme_color_override("font_color", Album.INK)
	field.add_theme_color_override("font_uneditable_color", Album.TYPE)
	field.add_theme_color_override("font_placeholder_color", Album.TYPE)
	field.add_theme_color_override("caret_color", Album.CHERRY)

func _build_index(columns: HBoxContainer) -> void:
	var card := _paper(columns, Album.CARD, Vector2(16, 16))
	card.custom_minimum_size.x = 300
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	card.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	heading.add_child(label("模型目录", 20, Album.INK))
	spacer(heading)
	count_label = label("", 15, Album.CHERRY)
	heading.add_child(count_label)
	search.placeholder_text = "搜索名称或模型 ID"
	search.clear_button_enabled = true
	_style_field(search)
	stack.add_child(search)
	search.text_changed.connect(func(_query: String): _filter_entries())
	Album.button_skin(filter, false, Vector2(11, 7), 9)
	filter.add_item("全部来源")
	for entry: Dictionary in catalog.entries.values():
		if not _has_group(entry.group):
			filter.add_item(entry.group)
	filter.item_selected.connect(func(_index: int): _filter_entries())
	stack.add_child(filter)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.auto_height = false
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.add_theme_stylebox_override("panel", Album.paper(Album.CARD, Album.CARD, 0))
	list.add_theme_stylebox_override("selected", Album.paper(Album.PETAL, Album.SEAM, 6))
	list.add_theme_stylebox_override("selected_focus", Album.paper(Album.PETAL, Album.CHERRY, 6))
	list.add_theme_color_override("font_color", Album.TYPE)
	list.add_theme_color_override("font_selected_color", Album.INK)
	list.add_theme_constant_override("v_separation", 6)
	list.item_selected.connect(_select_index)
	stack.add_child(list)

func _has_group(group: String) -> bool:
	for i in range(1, filter.item_count):
		if filter.get_item_text(i) == group:
			return true
	return false

func _build_preview(columns: HBoxContainer) -> void:
	var card := _paper(columns, Album.CARD, Vector2(18, 15))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 15)
	body.add_child(info)
	title_label = label("", 25, Album.INK)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(title_label)
	source_label = label("", 15, Album.CHERRY)
	info.add_child(source_label)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(stage)
	message = label("", 19, Album.INK)
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	body.add_child(controls)
	controls.add_child(label("拖动旋转 · 滚轮缩放", 15, Album.TYPE))
	spacer(controls)
	spin = _action("自动旋转", Callable())
	spin.toggle_mode = true
	spin.toggled.connect(func(active: bool):
		stage.spinning = active
		spin.text = "停止旋转" if active else "自动旋转")
	controls.add_child(spin)
	reset = _action("复位视角", func(): spin.button_pressed = false; stage.reset_view())
	controls.add_child(reset)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	body.add_child(footer)
	footer.add_child(label("模型 ID", 15, Album.TYPE))
	id_field.editable = false
	id_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_field(id_field)
	footer.add_child(id_field)
	copy = _action("复制 ID", _copy_id, true)
	footer.add_child(copy)

func _filter_entries() -> void:
	var query := catalog.canonical_id(search.text.strip_edges()).to_lower()
	var group := filter.get_item_text(filter.selected)
	var keep := selected_id
	var target := 0
	list.clear()
	for entry: Dictionary in catalog.entries.values():
		if filter.selected > 0 and entry.group != group:
			continue
		if not query.is_empty() and not (entry.title + " " + entry.id + " " + entry.group).to_lower().contains(query):
			continue
		var index := list.add_item(entry.title)
		list.set_item_metadata(index, entry.id)
		list.set_item_tooltip(index, entry.group + "\n" + entry.id)
		if entry.id == keep:
			target = index
	count_label.text = "%d 项" % list.item_count
	if list.item_count:
		list.select(target)
		list.ensure_current_is_visible()
		_select_index(target)
	else:
		_show("")

func _select_index(index: int) -> void:
	_show(list.get_item_metadata(index))

func _show(id: String) -> void:
	id = catalog.canonical_id(id)
	if id == selected_id and is_instance_valid(stage.model):
		return
	selected_id = id
	spin.button_pressed = false
	copy.text = "复制 ID"
	copy.disabled = id.is_empty()
	id_field.text = id
	id_field.tooltip_text = id
	var entry := catalog.entries.get(id, {}) as Dictionary
	title_label.text = entry.get("title", "模型预览")
	source_label.text = "" if entry.is_empty() else "%s  /  %s" % [entry.group, entry.kind]
	var available := stage.show_asset(catalog, id, profile)
	spin.disabled = not available
	reset.disabled = not available
	message.visible = not available
	message.text = "没有匹配的模型" if id.is_empty() else "模型暂时无法预览"

func _copy_id() -> void:
	if selected_id.is_empty():
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(selected_id)
		copy.text = "已复制"
	else:
		id_field.grab_focus()
		id_field.select_all()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close_requested.emit()

