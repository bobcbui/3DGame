extends VBoxContainer

const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Collection := Profile.Collection
const Wardrobe := Profile.Wardrobe
signal try_on(slot: int, item_index: int)
const Album := preload("res://scripts/lobby_album.gd")
const SpaceInventory := preload("res://scripts/space_inventory.gd")
const SLOT_SYMBOLS := {"head": "hat", "hair": "spark", "face": "face", "robe": "top", "waist": "hanger", "back": "backpack"}

var item_title := Label.new()
var description := Label.new()
var action := Button.new()
var selected_action: Callable
var _profile_path: String
var character_style := 0

# Previous releases already recorded these milestones. Other challenges start
# counting in the game because previous saves have no matching statistic.
static func restore_game_rewards(profile_path: String) -> void:
	if profile_path.is_empty():
		return
	var grants: Array[String] = []
	var base := profile_path.get_basename()
	var record := ConfigFile.new()
	if record.load(base + ".runner.cfg") == OK:
		var score: Variant = record.get_value("record", "score", 0)
		if score is int and score >= Collection.RUN_BRONZE:
			grants.append("jogger")
		if score is int and score >= Collection.RUN_GOLD:
			grants.append("amber_shoes")
			grants.append("weapon_skin_runner")
	if record.load(base + ".racing.cfg") == OK:
		var seconds: Variant = record.get_value("record", "seconds", 0)
		if (seconds is int or seconds is float) and is_finite(seconds) and seconds > 0:
			grants.append("mint_jacket")
			grants.append("weapon_skin_rally")
			SpaceInventory.new(profile_path).award_once("racing_finished", {SpaceInventory.SPRINT: 1})
	if record.load(base + ".courier.cfg") == OK:
		var day: Variant = record.get_value("rider", "day", 1)
		if day is int and day > 1:
			grants.append_array(["sand_pack", "ink_shoes"])
	var island := Progress.new(Progress.path_for_profile(profile_path))
	grants.append_array(island.pouch_colors)
	for clears: int in island.realm_clears.values():
		if clears > 0:
			grants.append("square_ink")
			break
	for id in grants:
		var error := Collection.grant(profile_path, id)
		if error != OK and error != ERR_ALREADY_EXISTS:
			push_warning("装扮 %s 未能从游戏记录恢复：%s" % [id, error_string(error)])

func build(profile_path: String, outfit: Dictionary, symbol: Callable, style := 0) -> void:
	character_style = style
	_profile_path = profile_path
	var owned := Collection.owned(profile_path, outfit)
	var progress := Progress.new(Progress.path_for_profile(profile_path))
	add_theme_constant_override("separation", 14)
	var heading := HBoxContainer.new()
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
	var grid := GridContainer.new()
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

	var group := ButtonGroup.new()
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
	for id: String in Progress.Data.Wardrobe.ITEMS:
		if id in Progress.Data.Wardrobe.STARTER or progress.count(id) <= 0:
			continue
		var item: Dictionary = Progress.Data.Wardrobe.ITEMS[id]
		_add_piece(grid, group, id, item.title, symbol.call(SLOT_SYMBOLS[item.slot]), true, _show_island.bind(id))
	count.text = "已拥有 %d 件" % grid.get_child_count()
	if progress.water_stage>0:
		var notes:=Button.new()
		notes.name="WaterworksNotes"
		notes.text="花坞修渠手记"
		Album.button_skin(notes,false)
		heading.add_child(notes)
		notes.pressed.connect(func():
			var dialog:=AcceptDialog.new()
			dialog.title="山河志"
			add_child(dialog)
			var body:=VBoxContainer.new()
			dialog.add_child(body)
			Progress.Waterworks.add_notes(body,progress.water_stage,progress.path)
			dialog.close_requested.connect(dialog.queue_free)
			dialog.confirmed.connect(dialog.queue_free)
			dialog.popup_centered(Vector2i(640,280)))

func _add_piece(grid: GridContainer, group: ButtonGroup, id: String, title: String, icon: Texture2D,
		is_island: bool, display: Callable) -> void:
	var pick := Button.new()
	pick.name = "BagItem_" + id
	pick.text = title
	pick.icon = icon
	pick.expand_icon = true
	pick.add_theme_constant_override("icon_max_width", 32 if is_island else 54)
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
		pick.add_theme_color_override("icon_" + state + "_color", Album.CHERRY if is_island else Color.WHITE)
	pick.pressed.connect(display)
	grid.add_child(pick)
	if grid.get_child_count() == 1:
		pick.set_pressed_no_signal(true)
		display.call()

func _show_shared(title: String, category: String, id: String, slot_index: int, item_index: int) -> void:
	item_title.text = "%s · %s" % [title, category]
	description.text = Collection.source(id)
	action.text = "试穿"
	action.disabled = false
	selected_action = try_on.emit.bind(slot_index, item_index)

func _show_island(id: String) -> void:
	var item: Dictionary = Progress.Data.Wardrobe.ITEMS[id]
	item_title.text = "%s · %s" % [item.title, Progress.Data.Wardrobe.SLOT_NAMES[item.slot]]
	description.text = "萝莉修仙传 · " + str(item.description)
	var progress := Progress.new(Progress.path_for_profile(_profile_path))
	action.disabled = progress.wardrobe_outfit().get(item.slot) == id
	action.text = "山门已穿戴" if action.disabled else "在萝莉修仙传穿戴"
	selected_action = _wear_island.bind(id)

func _wear_island(id: String) -> void:
	var progress := Progress.new(Progress.path_for_profile(_profile_path))
	var outfit := progress.wardrobe_outfit()
	outfit[Progress.Data.Wardrobe.ITEMS[id].slot] = id
	if progress.wear_outfit(outfit) and progress.save() != OK:
		description.text = "穿戴未能保存，请重试。"
		return
	_show_island(id)

func _label(caption: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = caption
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

