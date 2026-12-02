extends "res://scripts/interface.gd"

signal action_requested
signal leave_requested

const PANEL := Color("#221d32eb")
const STROKE := Color("#5b4969")
const PAPER := Color("#fff0df")
const GOLD := Color("#ffc76f")
const LILAC := Color("#ddcce7")

var range_text: Label
var speed_text: Label
var score_text: Label
var record_text: Label
var coin_text: Label
var timer_text: Label
var modal: ColorRect
var modal_title: Label
var modal_detail: Label
var primary: Button
var _ping: Label
var _ping_left := 0.0

func build(title: String, nickname: String, leave: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var distance_info := VBoxContainer.new()
	distance_info.add_theme_constant_override("separation", 3)
	distance_info.add_child(label(title, 17, GOLD))
	range_text = label("0 米", 34, PAPER)
	distance_info.add_child(range_text)
	speed_text = label("速度  0 km/h", 13, LILAC)
	distance_info.add_child(speed_text)
	_place(_card(distance_info), Control.PRESET_TOP_LEFT, Vector2(27, 24), 182)

	var counters := VBoxContainer.new()
	counters.add_theme_constant_override("separation", 6)
	coin_text = label("金币  0", 21, GOLD)
	score_text = label("分数  0", 15, PAPER)
	record_text = label("最高分  0", 14, LILAC)
	for value in [coin_text, score_text, record_text]:
		counters.add_child(value)
	_place(_card(counters), Control.PRESET_TOP_RIGHT, Vector2(-219, 24), 192)
	_ping = label("", 17, GOLD)
	_place(_ping, Control.PRESET_TOP_RIGHT, Vector2(-205, 146), 177)
	_ping.hide()

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 23)
	for entry in ["A / D  换道", "空格  跳跃", "S  滑铲", "Esc  暂停"]:
		controls.add_child(label(entry, 14, PAPER))
	_place(_card(controls), Control.PRESET_BOTTOM_LEFT, Vector2(27, -65), 0.0)

	timer_text = label("", 62, GOLD)
	timer_text.add_theme_color_override("font_outline_color", PANEL)
	timer_text.add_theme_constant_override("outline_size", 10)
	timer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(timer_text, Control.PRESET_CENTER_TOP, Vector2(-160, 139), 320)
	timer_text.hide()

	modal = ColorRect.new()
	modal.color = Color("#171322ad")
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 375
	actions.add_theme_constant_override("separation", 13)
	actions.add_child(label(nickname, 14, GOLD))
	modal_title = label("", 30, PAPER)
	actions.add_child(modal_title)
	modal_detail = label("", 15, LILAC)
	modal_detail.custom_minimum_size.y = 54
	modal_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_detail.add_theme_constant_override("line_spacing", 6)
	actions.add_child(modal_detail)
	primary = button("", "chevron", action_requested.emit, true)
	primary.name = "RunnerPrimary"
	primary.add_theme_color_override("font_focus_color", Color("#272034"))
	primary.custom_minimum_size.y = 47
	actions.add_child(primary)
	var exit_button := button(leave, "", leave_requested.emit)
	exit_button.name = "RunnerExit"
	actions.add_child(exit_button)
	center.add_child(_card(actions, 24))
	modal.hide()

func show_card(title: String, details: String, button_text: String) -> void:
	modal_title.text = title
	modal_detail.text = details
	primary.text = button_text
	modal.show()
	primary.grab_focus()

func close_card() -> void:
	primary.release_focus()
	modal.hide()

func report(meters: float, speed: float, coins: int, score: int, best: int) -> void:
	range_text.text = "%d 米" % floori(meters)
	speed_text.text = "速度  %d km/h" % roundi(speed * 3.6)
	coin_text.text = "金币  %d" % coins
	score_text.text = "分数  %d" % score
	record_text.text = "最高分  %d" % best

func show_count(text: String) -> void:
	timer_text.text = text
	timer_text.visible = not text.is_empty()

func coin_feedback(amount: int) -> void:
	_ping.text = "+%d 金币" % amount
	_ping.show()
	_ping.modulate.a = 1.0
	_ping_left = 0.72

func step(delta: float) -> void:
	if _ping_left > 0:
		_ping_left = maxf(0.0, _ping_left - delta)
		_ping.modulate.a = minf(1.0, _ping_left * 2.8)
		_ping.visible = _ping_left > 0.0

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
	var border := box(PANEL, 11, STROKE)
	border.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", border)
	panel.add_child(content)
	return panel
