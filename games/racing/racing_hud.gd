extends "res://scripts/interface.gd"

signal action_requested
signal leave_requested

const PANEL := Color("#162439ee")
const STROKE := Color("#3b566e")
const ICE := Color("#a4f4ef")
const WHITE := Color("#f0f7fc")
const PASTEL := Color("#adc6d7")
const RECORD := Color("#ffc296")

class CourseMap extends Control:
	var contour := PackedVector2Array()
	var car_points := PackedVector2Array()
	var _bounds: Rect2

	func setup(points: PackedVector2Array) -> void:
		contour = points
		_bounds = Rect2(points[0], Vector2.ZERO)
		for point in points:
			_bounds = _bounds.expand(point)
		custom_minimum_size = Vector2(164, 138)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if contour.is_empty():
			return
		var line := PackedVector2Array()
		for point in contour:
			line.append(_map(point))
		draw_polyline(line, Color("#2a4560"), 8.0, true)
		draw_polyline(line, Color("#7595ac"), 2.2, true)
		for i in car_points.size():
			draw_circle(_map(car_points[i]), 4.2 if i == 0 else 3.1, ICE if i == 0 else RECORD, true, -1, true)

	func _map(point: Vector2) -> Vector2:
		return (point - _bounds.position) / _bounds.size * (size - Vector2(15, 15)) + Vector2(7.5, 7.5)

var lap_text: Label
var place_text: Label
var run_time: Label
var best_time: Label
var velocity_text: Label
var boost_text: Label
var boost_bar: ProgressBar
var timer_text: Label
var panel_title: Label
var panel_detail: Label
var modal: ColorRect
var primary: Button
var _map: CourseMap

func build(title: String, nickname: String, leave: String, outline: PackedVector2Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var place_block := VBoxContainer.new()
	place_block.add_theme_constant_override("separation", 5)
	place_block.add_child(label(title, 16, ICE))
	place_text = label("", 36, WHITE)
	place_block.add_child(place_text)
	lap_text = label("", 14, PASTEL)
	place_block.add_child(lap_text)
	_place(_card(place_block), Control.PRESET_TOP_LEFT, Vector2(26, 24), 186)

	var time_block := VBoxContainer.new()
	time_block.add_theme_constant_override("separation", 5)
	run_time = label("", 24, WHITE)
	best_time = label("", 13, PASTEL)
	time_block.add_child(run_time)
	time_block.add_child(best_time)
	_place(_card(time_block), Control.PRESET_TOP_RIGHT, Vector2(-235, 24), 209)

	var speed_block := VBoxContainer.new()
	speed_block.add_theme_constant_override("separation", 4)
	velocity_text = label("", 30, WHITE)
	speed_block.add_child(velocity_text)
	speed_block.add_child(label("W/S 油门和刹车  ·  A/D 转向", 13, PASTEL))
	speed_block.add_child(label("Shift 漂移  ·  空格 氮气  ·  Esc 暂停", 13, PASTEL))
	_place(_card(speed_block), Control.PRESET_BOTTOM_LEFT, Vector2(26, -133), 278)

	var boost_block := VBoxContainer.new()
	boost_block.add_theme_constant_override("separation", 7)
	boost_text = label("", 16, ICE)
	boost_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boost_block.add_child(boost_text)
	boost_bar = ProgressBar.new()
	boost_bar.show_percentage = false
	boost_bar.custom_minimum_size.y = 9
	boost_bar.add_theme_stylebox_override("background", box(Color("#314b63"), 4))
	boost_bar.add_theme_stylebox_override("fill", box(ICE, 4))
	boost_block.add_child(boost_bar)
	_place(_card(boost_block), Control.PRESET_CENTER_BOTTOM, Vector2(-149, -94), 298)

	_map = CourseMap.new()
	_map.setup(outline)
	_place(_card(_map), Control.PRESET_BOTTOM_RIGHT, Vector2(-229, -190), 203)
	timer_text = label("", 66, ICE)
	timer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_text.add_theme_color_override("font_outline_color", PANEL)
	timer_text.add_theme_constant_override("outline_size", 12)
	_place(timer_text, Control.PRESET_CENTER_TOP, Vector2(-165, 121), 330)
	timer_text.hide()

	modal = ColorRect.new()
	modal.color = Color("#102034b5")
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 372
	actions.add_theme_constant_override("separation", 13)
	actions.add_child(label(nickname, 14, ICE))
	panel_title = label("", 31, WHITE)
	actions.add_child(panel_title)
	panel_detail = label("", 15, PASTEL)
	panel_detail.add_theme_constant_override("line_spacing", 8)
	panel_detail.custom_minimum_size.y = 57
	panel_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(panel_detail)
	primary = button("", "chevron", action_requested.emit, true)
	primary.name = "RacingPrimary"
	primary.custom_minimum_size.y = 46
	primary.add_theme_color_override("font_focus_color", Color("#18283b"))
	actions.add_child(primary)
	var back := button(leave, "", leave_requested.emit)
	back.name = "RacingExit"
	actions.add_child(back)
	center.add_child(_card(actions, 23))
	modal.hide()

func show_menu(title: String, details: String, action_text: String) -> void:
	panel_title.text = title
	panel_detail.text = details
	primary.text = action_text
	modal.show()
	primary.grab_focus()

func hide_menu() -> void:
	primary.release_focus()
	modal.hide()

func show_count(text: String) -> void:
	timer_text.text = text
	timer_text.visible = not text.is_empty()

func show_race(lap: int, laps: int, place: int, elapsed: float, record: float, speed: float, reserve: float, state: String) -> void:
	lap_text.text = "第 %d / %d 圈" % [mini(lap, laps), laps]
	place_text.text = "%d / 4" % place
	run_time.text = time_text(elapsed)
	best_time.text = "最快总成绩  %s" % (time_text(record) if record > 0.0 else "—")
	velocity_text.text = "%03d km/h" % roundi(speed * 3.6)
	boost_text.text = state
	boost_bar.value = reserve

func update_map(points: PackedVector2Array) -> void:
	_map.car_points = points
	_map.queue_redraw()

static func time_text(seconds: float) -> String:
	var centiseconds := maxi(0, roundi(seconds * 100))
	return "%02d:%02d.%02d" % [floori(centiseconds / 6000.0), floori(centiseconds / 100.0) % 60, centiseconds % 100]

func _place(control: Control, preset: int, offset: Vector2, width: float) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(preset)
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + width
	control.offset_bottom = offset.y
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _card(content: Control, padding := 13) -> PanelContainer:
	var panel := PanelContainer.new()
	var surface := box(PANEL, 10, STROKE)
	surface.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", surface)
	panel.add_child(content)
	return panel
