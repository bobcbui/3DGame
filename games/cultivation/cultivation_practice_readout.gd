extends PanelContainer
## A compact live view of the current sparring combo.

const Practice := preload("res://games/cultivation/cultivation_practice.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const RECENT_SOURCES := 3

var _summary: Label
var _names: Array[Label] = []
var _results: Array[Label] = []
var _shown: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.panel())
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	add_child(column)
	_summary = _label("PracticeLiveCombo", 15, UiStyle.GOLD)
	column.add_child(_summary)
	for index in RECENT_SOURCES:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		column.add_child(row)
		var source := _label("PracticeLiveSource%d" % index, 13, UiStyle.PAPER)
		source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		source.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(source)
		_names.append(source)
		var result := _label("PracticeLiveResult%d" % index, 13, UiStyle.JADE)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(result)
		_results.append(result)
	hide()

func show_combo(combo: Dictionary) -> void:
	if combo == _shown:
		return
	_shown = combo
	var sequence: Array = combo.get("sequence", [])
	visible = not sequence.is_empty()
	if not visible:
		return
	_summary.text = "连段 · %d 命中 · %d 伤害" % [int(combo.get("hits", 0)), roundi(float(combo.get("damage", 0.0)))]
	var rows: Dictionary = combo.get("rows", {})
	var displayed: Dictionary[String, bool] = {}
	var line := 0
	for index in range(sequence.size() - 1, -1, -1):
		var id: String = sequence[index]
		if displayed.has(id) or not rows.has(id):
			continue
		var result: Dictionary = rows[id]
		_names[line].text = Practice.name_of(id)
		_results[line].text = "%d 命中 / %d" % [int(result.hits), roundi(float(result.damage))]
		displayed[id] = true
		line += 1
		if line == RECENT_SOURCES:
			break
	for index in RECENT_SOURCES:
		(_names[index].get_parent() as Control).visible = index < line

static func _label(id: String, points: int, color: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	return label
