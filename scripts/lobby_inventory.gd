extends VBoxContainer

const Registry := preload("res://scripts/game_registry.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Collection := Profile.Collection
const Wardrobe := Profile.Wardrobe
signal try_on(slot: int, item_index: int)
const Album := preload("res://scripts/lobby_album.gd")
# Callables connected to buttons hold a weak reference to their target.
# Keep providers alive until the bag (and its buttons) is freed.
var _providers: Array[RefCounted] = []
var _heading := HBoxContainer.new()
var _grid := GridContainer.new()
var _group := ButtonGroup.new()
var _symbol: Callable
var item_title := Label.new()
var description := Label.new()
var action := Button.new()
var selected_action: Callable
var character_style := 0

# Previous releases already recorded these milestones. Other challenges start
# counting in the game because previous saves have no matching statistic.
static func restore_game_rewards(profile_path: String) -> void:
	if profile_path.is_empty():
		return
	var grants: Array[String] = []
	for entry in Registry.discover(true):
		var provider := entry.lobby()
		if provider: grants.append_array(provider.recover_rewards(profile_path))
	for id in grants:
		var error := Collection.grant(profile_path, id)
		if error != OK and error != ERR_ALREADY_EXISTS:
			push_warning("装扮 %s 未能从游戏记录恢复：%s" % [id, error_string(error)])

func build(profile_path: String, outfit: Dictionary, symbol: Callable, style := 0) -> void:
	character_style = style
	_symbol = symbol
	var owned := Collection.owned(profile_path, outfit)
	add_theme_constant_override("separation", 14)
	var heading := _heading
	add_child(heading)
	var source := _label("我的装扮", 25, Album.INK)
	source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(source)
	var count := _label("", 17, Album.CHERRY)
	heading.add_child(count)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var grid := _grid
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", Album.paper(Album.PETAL, Album.SEAM, 15, Vector2(18, 12)))
	add_child(detail)
	var lines := VBoxContainer.new()
	var detail_row := HBoxContainer.new()
	detail.add_child(detail_row)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_row.add_child(lines)
	action.name = "WearItem"
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Album.button_skin(action, true)
	action.pressed.connect(func(): selected_action.call())
	detail_row.add_child(action)
	item_title.add_theme_font_size_override("font_size", 19)
	item_title.add_theme_color_override("font_color", Album.INK)
	lines.add_child(item_title)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 16)
	description.add_theme_color_override("font_color", Album.TYPE)
	lines.add_child(description)

	var group := _group
	for slot_index in Wardrobe.SLOTS.size():
		var slot: String = Wardrobe.SLOTS[slot_index]
		for i in Wardrobe.ITEMS[slot].size():
			var item := Wardrobe.for_style(Wardrobe.ITEMS[slot][i], style)
			var id: String = item[0]
			if not owned.has(id):
				continue
			var image := load(Wardrobe.thumbnail_path(id,style)) as Texture2D
			var display := _show_shared.bind(item[1], Wardrobe.LABELS[slot_index], id, slot_index, i + 1)
			_add_piece(grid, group, id, item[1], image, false, display)
	for entry in Registry.discover(true):
		var provider := entry.lobby()
		if provider:
			_providers.append(provider)
			provider.populate_bag(profile_path, self)
	count.text = "已拥有 %d 件" % grid.get_child_count()


func add_game_item(id: String, title: String, symbol: String, display: Callable) -> void:
	_add_piece(_grid, _group, id, title, _symbol.call(symbol), true, display)


func add_record(id: String, caption: String, title: String, content: Callable) -> void:
	var notes := Button.new()
	notes.name = id
	notes.text = caption
	Album.button_skin(notes,false)
	_heading.add_child(notes)
	notes.pressed.connect(func():
		var dialog := AcceptDialog.new()
		dialog.title = title
		add_child(dialog)
		var body := VBoxContainer.new()
		dialog.add_child(body)
		content.call(body)
		dialog.close_requested.connect(dialog.queue_free)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.popup_centered(Vector2i(640,280)))


func present_item(title: String, details: String, caption: String, callback: Callable, disabled := false) -> void:
	item_title.text = title
	description.text = details
	action.text = caption
	action.disabled = disabled
	selected_action = callback


func _add_piece(grid: GridContainer, group: ButtonGroup, id: String, title: String, icon: Texture2D,
		game_item: bool, display: Callable) -> void:
	var pick := Button.new()
	pick.name = "BagItem_" + id
	pick.text = title
	pick.icon = icon
	pick.expand_icon = true
	pick.add_theme_constant_override("icon_max_width", 32 if game_item else 54)
	pick.add_theme_constant_override("h_separation", 12)
	pick.add_theme_font_size_override("font_size", 17)
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size.y = 72
	pick.toggle_mode = true
	pick.button_group = group
	Album.button_skin(pick, false, Vector2(14, 6), 14)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		pick.add_theme_color_override("icon_" + state + "_color", Album.CHERRY if game_item else Color.WHITE)
	pick.pressed.connect(display)
	grid.add_child(pick)
	if grid.get_child_count() == 1:
		pick.set_pressed_no_signal(true)
		display.call()

func _show_shared(title: String, category: String, id: String, slot_index: int, item_index: int) -> void:
	present_item("%s · %s" % [title, category], Collection.source(id), "试穿",
			try_on.emit.bind(slot_index, item_index))


func _label(caption: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = caption
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

