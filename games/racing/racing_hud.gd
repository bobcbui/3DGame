extends "res://scripts/interface.gd"

signal action_requested
signal leave_requested

const CourseMenu := preload("res://scripts/course_menu.gd")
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
		# Draw rivals first so a pack at the start cannot cover the player's marker.
		for i in range(1, car_points.size()):
			draw_circle(_map(car_points[i]), 3.5, RECORD, true, -1, true)
		if not car_points.is_empty():
			var player := _map(car_points[0])
			draw_circle(player, 6.6, PANEL, true, -1, true)
			draw_circle(player, 5.0, ICE, true, -1, true)
			draw_circle(player, 2.0, WHITE, true, -1, true)

	func _map(point: Vector2) -> Vector2:
		var usable := size - Vector2(18, 18)
		var scale_factor := minf(usable.x / _bounds.size.x, usable.y / _bounds.size.y)
		return size * 0.5 + (point - _bounds.get_center()) * scale_factor

var lap_text: Label
var place_text: Label
var run_time: Label
var best_time: Label
var velocity_text: Label
var boost_text: Label
var boost_bar: ProgressBar
var timer_text: Label
var modal: CourseMenu
var primary: Button
var panel_title: Label:
	get: return modal.heading
var panel_detail: Label:
	get: return modal.details
var _instruments := Control.new()
var _map: CourseMap

func build(title: String, nickname: String, leave: String, outline: PackedVector2Array, boost_cost: float) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_instruments.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_instruments)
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
	speed_block.add_theme_constant_override("separation", 5)
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 8)
	velocity_text = label("", 44, WHITE)
	speed_row.add_child(velocity_text)
	var units := label("km/h", 17, PASTEL)
	units.size_flags_vertical = Control.SIZE_SHRINK_END
	speed_row.add_child(units)
	speed_block.add_child(speed_row)
	boost_text = label("", 16, ICE)
	speed_block.add_child(boost_text)
	boost_bar = ProgressBar.new()
	boost_bar.show_percentage = false
	boost_bar.custom_minimum_size.y = 11
	var track_fill := box(Color("#385060"), 5)
	var charge_fill := box(ICE, 5)
	track_fill.set_content_margin_all(0)
	charge_fill.set_content_margin_all(0)
	boost_bar.add_theme_stylebox_override("background", track_fill)
	boost_bar.add_theme_stylebox_override("fill", charge_fill)
	speed_block.add_child(boost_bar)
	var threshold := ColorRect.new()
	threshold.color = WHITE
	threshold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boost_bar.add_child(threshold)
	threshold.anchor_left = boost_cost / boost_bar.max_value
	threshold.anchor_right = threshold.anchor_left
	threshold.anchor_bottom = 1.0
	threshold.offset_left = -1
	threshold.offset_right = 1
	threshold.offset_top = -2
	threshold.offset_bottom = 2
	_place(_card(speed_block), Control.PRESET_BOTTOM_LEFT, Vector2(26, -159), 235)

	_map = CourseMap.new()
	_map.setup(outline)
	_place(_card(_map), Control.PRESET_BOTTOM_RIGHT, Vector2(-229, -190), 203)
	timer_text = label("", 66, ICE)
	timer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_text.add_theme_color_override("font_outline_color", PANEL)
	timer_text.add_theme_constant_override("outline_size", 12)
	_place(timer_text, Control.PRESET_CENTER_TOP, Vector2(-165, 17), 330)
	timer_text.hide()

	modal = CourseMenu.new()
	add_child(modal)
	modal.build(title, nickname, leave, "Racing", PANEL, ICE,
		{"W / S": "油门 / 刹车", "A / D": "转向", "Shift": "漂移", "空格": "氮气", "Esc": "暂停"})
	modal.confirmed.connect(action_requested.emit)
	modal.leave_requested.connect(leave_requested.emit)
	primary = modal.primary

func show_menu(title: String, details: String, action_text: String, show_bindings := true) -> void:
	_instruments.hide()
	modal.present(title, details, action_text, show_bindings)

func hide_menu() -> void:
	modal.dismiss()
	_instruments.show()

func show_count(text: String) -> void:
	timer_text.text = text
	timer_text.visible = not text.is_empty()

func show_race(lap: int, laps: int, place: int, elapsed: float, record: float, speed: float, reserve: float, state: String) -> void:
	lap_text.text = "第 %d / %d 圈" % [mini(lap, laps), laps]
	place_text.text = "第 %d 名" % place
	run_time.text = time_text(elapsed)
	best_time.text = "最快总成绩  %s" % (time_text(record) if record > 0.0 else "—")
	velocity_text.text = "%d" % roundi(speed * 3.6)
	boost_text.text = state
	boost_bar.value = reserve

func update_map(points: PackedVector2Array) -> void:
	_map.car_points = points
	_map.queue_redraw()

static func time_text(seconds: float) -> String:
	var centiseconds := maxi(0, roundi(seconds * 100))
	return "%02d:%02d.%02d" % [floori(centiseconds / 6000.0), floori(centiseconds / 100.0) % 60, centiseconds % 100]

func _place(control: Control, preset: int, offset: Vector2, width: float) -> void:
	_instruments.add_child(control)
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
