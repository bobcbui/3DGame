extends VBoxContainer
## Compact top-center readout for the encounter's living guardian.

const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const HEALTH_NORMAL := Color("a95458")
const HEALTH_ENRAGED := Color("ba6248")
const PHASE_NORMAL := Color("d8b386")
const PHASE_ENRAGED := Color("f4b183")
const TRAIL_COLOR := Color("dfb994")
const CAST_COLOR := Color("ebbb78")
const TRAIL_DELAY := 0.24
const TRAIL_SPEED := 0.58

class HealthTicks extends Control:
	var threshold := 0.5:
		set(value):
			if value != threshold:
				threshold = value
				queue_redraw()

	func _draw() -> void:
		var start := Vector2(2, 2)
		var width := size.x - start.x * 2.0
		var marker := Vector2(roundf(start.x + width * threshold), size.y - 1.0)
		var brass := Color("f2c79a9c")
		for fraction: float in [0.25, 0.75]:
			if absf(fraction - threshold) > 0.015:
				var tick := Vector2(roundf(start.x + width * fraction), start.y)
				draw_line(tick, tick + Vector2.DOWN * 3.0, Color("d2aa846e"))
		draw_line(Vector2(marker.x, start.y), Vector2(marker.x, start.y + 4.0), brass)
		draw_colored_polygon(PackedVector2Array([marker + Vector2(-4, 2), marker + Vector2(4, 2), marker - Vector2(0, 3)]), brass)

var _boss_id := ""
var _phase := 0
var _health_fraction := 0.0
var _trail_fraction := 0.0
var _trail_hold := 0.0

var _title: Label
var _phase_title: Label
var _health: ProgressBar
var _health_fill: StyleBoxFlat
var _trail: ProgressBar
var _health_text: Label
var _health_ticks: HealthTicks
var _detail: Label
var _cast_row: MarginContainer
var _cast_title: Label
var _cast_percent: Label
var _cast_progress: ProgressBar

func _ready() -> void:
	_ensure_built()

func update_boss(state: Dictionary) -> void:
	_ensure_built()
	var id := str(state.get("id", ""))
	var health := float(state.get("hp", 0.0))
	var maximum := float(state.get("max_hp", 0.0))
	if id.is_empty() or not is_finite(health) or not is_finite(maximum) or health <= 0.0 or maximum <= 0.0:
		_clear()
		return
	health = minf(health, maximum)
	var fraction := health / maximum
	if _boss_id != id:
		_boss_id = id
		_trail_fraction = fraction
		_trail_hold = 0.0
	elif fraction < _health_fraction:
		_trail_fraction = maxf(_trail_fraction, _health_fraction)
		_trail_hold = TRAIL_DELAY
	elif fraction > _health_fraction:
		_trail_fraction = maxf(_trail_fraction, fraction)
	_health_fraction = fraction
	_health.max_value = maximum
	_health.value = health
	_trail.max_value = maximum
	_trail.value = _trail_fraction * maximum
	_health_text.text = "%d / %d" % [ceili(health), ceili(maximum)]
	_title.text = str(state.get("title", ""))
	_health_ticks.threshold = clampf(float(state.get("phase_threshold", 0.5)), 0.0, 1.0)
	_update_phase(maxi(1, int(state.get("phase", 1))))
	_detail.text = str(state.get("detail", ""))
	_detail.visible = not _detail.text.is_empty()
	_update_cast(str(state.get("cast", "")), float(state.get("cast_left", 0.0)), float(state.get("cast_total", 0.0)))
	set_process(_trail_fraction > _health_fraction)
	show()

func _clear() -> void:
	if _boss_id.is_empty():
		return
	_boss_id = ""
	_health_fraction = 0.0
	_trail_fraction = 0.0
	_trail_hold = 0.0
	_health.value = 0.0
	_trail.value = 0.0
	_health_text.text = ""
	_title.text = ""
	_detail.hide()
	_update_cast("", 0.0, 0.0)
	set_process(false)
	hide()

func _process(delta: float) -> void:
	var hold := minf(delta, _trail_hold)
	_trail_hold -= hold
	_trail_fraction = move_toward(_trail_fraction, _health_fraction, (delta - hold) * TRAIL_SPEED)
	_trail.value = _trail_fraction * _trail.max_value
	if _trail_fraction <= _health_fraction:
		set_process(false)

func _update_phase(phase: int) -> void:
	if phase == _phase:
		return
	_phase = phase
	var labels := ["第一阶段", "第二阶段", "第三阶段"]
	_phase_title.text = labels[phase - 1] if phase <= labels.size() else "阶段 %d" % phase
	_phase_title.add_theme_color_override("font_color", PHASE_NORMAL if phase == 1 else PHASE_ENRAGED)
	_health_fill.bg_color = HEALTH_NORMAL if phase == 1 else HEALTH_ENRAGED

func _update_cast(title: String, left: float, total: float) -> void:
	var measured := not title.is_empty() and is_finite(total) and is_finite(left) and total > 0.0
	var progress := clampf(1.0 - left / total, 0.0, 1.0) if measured else 0.0
	_cast_title.text = title
	_cast_progress.value = progress
	_cast_percent.text = "%d%%" % roundi(progress * 100.0) if measured else ""
	_cast_progress.visible = measured
	_cast_percent.visible = measured
	_cast_row.visible = not title.is_empty()

func _ensure_built() -> void:
	if is_instance_valid(_title):
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	set_process(false)
	hide()
	_build_body()
	_build_cast()

func _build_body() -> void:
	var shell := _panel(self, Color("261f22f5"), Color("a77b638c"), Vector2(12, 7))
	var body := _column(shell, 3)
	var header := _row(body)
	var category := _label(header, "BossCategory", 12, PHASE_NORMAL)
	category.text = "首领"
	category.custom_minimum_size.x = 65
	category.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title = _label(header, "BossTitle", 19, UiStyle.PAPER)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_phase_title = _label(header, "BossPhase", 12, PHASE_NORMAL)
	_phase_title.custom_minimum_size.x = 65
	_phase_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var meter := Control.new()
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.custom_minimum_size.y = 21
	body.add_child(meter)
	var recess := UiStyle.surface(Color("191317"), Color("9b7159a9"), 3, Vector2.ZERO)
	recess.set_content_margin_all(0)
	_trail = _bar(meter, "BossHealthTrail", recess, _fill(TRAIL_COLOR))
	_trail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_fill = _fill(HEALTH_NORMAL)
	_health = _bar(meter, "BossHealthBar", StyleBoxEmpty.new(), _health_fill)
	_health.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_ticks = HealthTicks.new()
	_health_ticks.name = "BossHealthTicks"
	_health_ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.add_child(_health_ticks)
	_health_ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_health_text = _label(meter, "BossHealthText", 13, UiStyle.PAPER)
	_health_text.add_theme_color_override("font_outline_color", Color("2b1d23"))
	_health_text.add_theme_constant_override("outline_size", 3)
	_health_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_health_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_detail = _label(body, "BossDetail", 13, UiStyle.MUTED)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.hide()

func _build_cast() -> void:
	_cast_row = MarginContainer.new()
	_cast_row.name = "BossCastRow"
	_cast_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast_row.add_theme_constant_override("margin_left", 12)
	_cast_row.add_theme_constant_override("margin_right", 12)
	add_child(_cast_row)
	var panel := _panel(_cast_row, Color("2c2622f5"), Color("8e7055a0"), Vector2(9, 4))
	var body := _column(panel, 2)
	var info := _row(body)
	var status := _label(info, "BossCastStatus", 12, CAST_COLOR)
	status.text = "蓄势"
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cast_title = _label(info, "BossCastTitle", 14, UiStyle.PAPER)
	_cast_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cast_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cast_percent = _label(info, "BossCastPercent", 12, CAST_COLOR)
	_cast_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cast_percent.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cast_percent.custom_minimum_size.x = 42
	_cast_progress = _bar(body, "BossCastProgress", _fill(Color("654c3d")), _fill(CAST_COLOR))
	_cast_progress.custom_minimum_size.y = 3
	_cast_row.hide()

static func _panel(parent: Control, fill: Color, outline: Color, pad: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiStyle.panel(fill, outline, pad))
	parent.add_child(panel)
	return panel

static func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column

static func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)
	return row

static func _label(parent: Control, id: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

static func _bar(parent: Control, id: String, backdrop: StyleBox, fill: StyleBox) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = id
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.step = 0.0
	bar.max_value = 1.0
	bar.add_theme_stylebox_override("background", backdrop)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar

static func _fill(tint: Color) -> StyleBoxFlat:
	return UiStyle.surface(tint, Color.TRANSPARENT, 2, Vector2.ZERO)
