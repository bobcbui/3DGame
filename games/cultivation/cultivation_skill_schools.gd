extends VBoxContainer

signal family_selected(family: String)
signal art_selected(art: String)

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Style := preload("res://games/cultivation/cultivation_ui_style.gd")
const ROLES := ["招式", "招式", "常驻专精", "觉醒"]

static func arts_for(family: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(Data.Equipment.signature_arts(family))
	for id in Data.PASSIVE_IDS:
		if Data.SKILLS[id].get("family", "") == family:
			ids.insert(2, id)
			break
	return ids

func show_school(family: String, held_family: String, arts: Array[String], selected: String, levels: Dictionary, sandbox: bool) -> void:
	add_theme_constant_override("separation", 11)
	var tabs := HFlowContainer.new()
	add_child(tabs)
	for id: String in Data.Equipment.FAMILY_NAMES:
		var caption: String = Data.Equipment.FAMILY_NAMES[id]
		var tab := _choice(tabs, caption, id == family, family_selected.emit.bind(id))
		tab.name = "SkillSchoolFamily_" + id
		tab.tooltip_text = caption + (" · 当前手持" if id == held_family else "")

	var school_name: String = Data.Equipment.FAMILY_NAMES[family]
	var status := Label.new()
	status.name = "SkillSchoolStatus"
	status.text = "持%s时获得同系加成 · 成长按当前配装预览" % school_name
	if family == held_family:
		status.text = "当前手持%s · 同系加成生效" % school_name
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", Style.JADE if family == held_family else Style.MUTED)
	add_child(status)

	var graph := VBoxContainer.new()
	graph.add_theme_constant_override("separation", 0)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.surface(Style.INK, Style.EDGE, 6, Vector2(11, 12)))
	frame.add_child(graph)
	add_child(frame)
	var signatures := _row(graph)
	graph.add_child(Connections.new())
	var specializations := _row(graph)
	for index in arts.size():
		var id := arts[index]
		var art: Dictionary = Data.SKILLS[id]
		var level := int(levels.get(id, 1))
		var parent := signatures if index < 2 else specializations
		var state := "Lv.%d" % level if sandbox or levels.has(id) or id in Data.STARTER_ARTS else "未习得"
		var role := "进阶招式" if index == 3 and family in Data.Equipment.LESSON_WEAPONS else str(ROLES[index])
		var node := _choice(parent, "%s\n%s · %s" % [art.name, role, state], id == selected,
			art_selected.emit.bind(id))
		node.name = "SkillSchoolArt_" + id
		node.custom_minimum_size.y = 65.0
		node.tooltip_text = art.description
		node.add_theme_color_override("font_color", art.color if id != selected else Style.INK)

func _row(parent: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)
	return row

func _choice(row: Container, caption: String, selected: bool, action: Callable) -> Button:
	var choice := Button.new()
	choice.text = caption
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	choice.toggle_mode = true
	choice.set_pressed_no_signal(selected)
	Style.button_skin(choice, selected, Vector2(8, 6))
	choice.pressed.connect(action)
	row.add_child(choice)
	return choice

class Connections extends Control:
	func _init() -> void:
		custom_minimum_size.y = 19.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var color := Style.EDGE.lerp(Style.GOLD, 0.35)
		var center := size.y * 0.5
		var left := size.x * 0.25 - 7.0 * 0.25
		var right := size.x - left
		for x in [left, right]:
			draw_line(Vector2(x, 0), Vector2(x, size.y), color, 1.0, true)
		draw_line(Vector2(left, center), Vector2(right, center), color, 1.0, true)
		draw_circle(Vector2(size.x * 0.5, center), 2.5, color, true, -1.0, true)
