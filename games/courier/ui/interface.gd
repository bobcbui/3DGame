extends CanvasLayer

signal bike_selected(index: int)
signal life_pressed
signal inbox_pressed
signal start_pressed
signal next_pressed
signal retry_pressed
signal new_story_pressed
signal resume_pressed
signal pause_pressed
signal finish_pressed
signal leave_pressed

const INK := Color("#20372f")
const SUB := Color("#58685a")
const PAPER := Color("#fff5df")
const LIGHT_PAPER := Color("#fff9eb")
const RULE := Color("#d2cbb5")
const ORANGE := Color("#ff9851")
const RUST := Color("#974222")
const MINT := Color("#a9dfbf")
const BIKE_NAMES := preload("res://games/courier/world/rider.gd").BIKE_NAMES


class ParcelMark extends Control:
	func _draw() -> void:
		var stroke := Color("#fff6df")
		var points := PackedVector2Array([Vector2(10, 12), Vector2(19, 8), Vector2(28, 12),
			Vector2(28, 22), Vector2(19, 26), Vector2(10, 22), Vector2(10, 12)])
		draw_polyline(points, stroke, 1.8, true)
		draw_polyline(PackedVector2Array([Vector2(10, 12), Vector2(19, 16),
			Vector2(28, 12)]), stroke, 1.7, true)
		draw_line(Vector2(19, 16), Vector2(19, 25), stroke, 1.7, true)
		draw_line(Vector2(5, 15), Vector2(9, 15), stroke, 1.6, true)
		draw_line(Vector2(3, 19), Vector2(9, 19), stroke, 1.6, true)


class TicketRule extends Control:
	func _draw() -> void:
		draw_dashed_line(Vector2(0, 1), Vector2(size.x, 1), Color("#b8b59f"), 1, 4)


var screen := Control.new()
var stage := Control.new()
var intro := Control.new()
var hud := Control.new()
var modal := Control.new()
var life_navigation := Control.new()
var sans := SystemFont.new()
var display_font := SystemFont.new()
var digits := SystemFont.new()
var sans_bold := SystemFont.new()

var intro_day: Label
var story_title: Label
var story_text: Label
var need_label: Label
var daily_amount: Label
var start_button: Button
var bikes: Array[Button] = []
var player_identity: Label
var game_title := "超级小妹"
var exit_text := "返回大厅"
var inbox_button: Button

var hud_day: Label
var hud_score: Label
var hud_time: Label
var hud_progress: ColorRect
var hud_order: Label
var phase_tab: Panel
var hud_phase: Label
var hud_distance: Label
var hud_orders: Label
var interact: Panel
var action_text: Label
var feedback: Panel
var feedback_text: Label
var finish_button: Button
var controls_text: Label
var shortcuts_text: Label


func _ready() -> void:
	layer = 2
	sans.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "Noto Sans SC", "PingFang SC", "Microsoft YaHei"])
	sans_bold.font_names = sans.font_names
	sans_bold.font_weight = 700
	display_font.font_names = PackedStringArray(["Noto Serif SC", "Noto Serif CJK SC", "Songti SC", "SimSun"])
	display_font.font_weight = 850
	digits.font_names = PackedStringArray(["Bahnschrift", "Barlow", "Arial", "Microsoft YaHei"])
	digits.font_weight = 650
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(stage)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for page: Control in [intro, hud, modal, life_navigation]:
		stage.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.hide()
	screen.resized.connect(_fit)
	_fit()
	_build_intro()
	_build_hud()


func _fit() -> void:
	var factor := minf(screen.size.x / 1280.0, screen.size.y / 720.0)
	if factor > 0.0:
		stage.scale = Vector2.ONE * factor
		stage.size = screen.size / factor


func _style(color: Color, radius: int = 0, edge: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(width)
	return style


func _place(node: Control, parent: Control, x: float, y: float, w: float, h: float, ax := 0.0, ay := 0.0) -> void:
	parent.add_child(node)
	node.set_anchor(SIDE_LEFT, ax)
	node.set_anchor(SIDE_RIGHT, ax)
	node.set_anchor(SIDE_TOP, ay)
	node.set_anchor(SIDE_BOTTOM, ay)
	node.offset_left = x
	node.offset_top = y
	node.offset_right = x + w
	node.offset_bottom = y + h
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _panel(parent: Control, x: float, y: float, w: float, h: float, color: Color,
		radius := 0, shadow := false, ax := 0.0, ay := 0.0) -> Panel:
	var node := Panel.new()
	var style := _style(color, radius)
	if shadow:
		style.shadow_color = Color("#0c1c263b")
		style.shadow_size = 9
		style.shadow_offset = Vector2(1, 4)
	node.add_theme_stylebox_override("panel", style)
	_place(node, parent, x, y, w, h, ax, ay)
	return node


func _rect(parent: Control, x: float, y: float, w: float, h: float, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.color = color
	_place(node, parent, x, y, w, h)
	return node


func _label(parent: Control, value: String, x: float, y: float, w: float, h: float,
		font_size: int, color: Color, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_override("font", font if font else sans)
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.horizontal_alignment = align
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.clip_text = true
	_place(node, parent, x, y, w, h)
	return node


func _wrapped(node: Label, spacing: int = 1) -> void:
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	node.add_theme_constant_override("line_spacing", spacing)


func _button(parent: Control, caption: String, x: float, y: float, w: float, h: float,
		font_size: int, fill: Color, color: Color, outline := Color.TRANSPARENT) -> Button:
	var node := Button.new()
	_place(node, parent, x, y, w, h)
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.text = caption
	node.add_theme_font_override("font", sans_bold)
	node.add_theme_font_size_override("font_size", font_size)
	for setting: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(setting, color)
	var border_width := 1 if outline.a > 0 else 0
	node.add_theme_stylebox_override("normal", _style(fill, 5, outline, border_width))
	var hover_fill := fill.lightened(0.12) if fill.a > 0 else Color("#d7c8a94d")
	node.add_theme_stylebox_override("hover", _style(hover_fill, 5, outline, border_width))
	node.add_theme_stylebox_override("pressed", _style(hover_fill.darkened(0.12), 5, outline, border_width))
	var focus := _style(Color.TRANSPARENT, 5, Color("#478f83"), 2)
	focus.set_expand_margin_all(2)
	node.add_theme_stylebox_override("focus", focus)
	return node


func _dash(parent: Control, x: float, y: float, w: float) -> void:
	_place(TicketRule.new(), parent, x, y, w, 2)


func _brand(parent: Control, x: float, y: float) -> void:
	var box := _panel(parent, x, y, 34, 34, INK, 7)
	_place(ParcelMark.new(), box, 0, 0, 34, 34)


func _build_intro() -> void:
	var card := _panel(intro, 28, -310, 446, 620, PAPER, 9, true, 0.0, 0.5)
	_brand(card, 26, 20)
	_label(card, "配送档案", 70, 20, 180, 34, 17, INK, sans_bold)
	intro_day = _label(card, "", 285, 20, 134, 34, 15, SUB, sans_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(card, game_title, 23, 53, 394, 80, 58, INK, display_font)
	_rect(card, 26, 134, 394, 2, INK)
	var change := _button(card, "换个故事  ↻", 318, 146, 102, 32, 14, Color.TRANSPARENT, SUB)
	change.pressed.connect(func(): new_story_pressed.emit())
	story_title = _label(card, "", 26, 144, 288, 36, 25, INK, sans_bold)
	story_text = _label(card, "", 27, 186, 392, 83, 16, INK)
	_wrapped(story_text, 2)
	var payout := _panel(card, 26, 270, 394, 58, Color("#efe6ce"), 5)
	_rect(payout, 0, 7, 3, 44, ORANGE)
	need_label = _label(payout, "", 13, 4, 240, 27, 16, INK, sans_bold)
	_label(payout, "每单 20 分，满 60 分发放", 13, 28, 240, 25, 14, SUB)
	daily_amount = _label(payout, "", 254, 3, 124, 50, 31, RUST, digits, HORIZONTAL_ALIGNMENT_RIGHT)
	_dash(card, 26, 345, 394)
	_label(card, "本次骑手", 26, 357, 104, 41, 16, INK, sans_bold)
	var rider_panel := _panel(card, 135, 357, 285, 41, LIGHT_PAPER, 5)
	player_identity = _label(rider_panel, "", 12, 0, 258, 41, 17, INK, sans_bold)
	player_identity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_label(card, "摩托车款式", 26, 424, 173, 25, 16, INK, sans_bold)
	for index in BIKE_NAMES.size():
		var button := _button(card, BIKE_NAMES[index], 26 + index * 134, 459, 126, 39, 16, LIGHT_PAPER, INK, RULE)
		button.pressed.connect(_pick_bike.bind(index))
		bikes.append(button)
	start_button = _button(card, "出发接单  →", 26, 521, 394, 51, 20, ORANGE, INK)
	start_button.name = "CourierStart"
	start_button.pressed.connect(start_pressed.emit)
	_leave_button(card, 142, 579, 162)

func _pick_bike(index: int) -> void:
	_mark_choice(bikes, index)
	bike_selected.emit(index)

func _mark_choice(choices: Array[Button], selected: int) -> void:
	for i in choices.size():
		var button := choices[i]
		var chosen := i == selected
		var fill := Color("#eee5ce") if chosen else LIGHT_PAPER
		var border := INK if chosen else RULE
		var stroke := 2 if chosen else 1
		button.add_theme_stylebox_override("normal", _style(fill, 5, border, stroke))
		button.add_theme_stylebox_override("hover", _style(fill.darkened(0.035), 5, border, stroke))
		button.add_theme_stylebox_override("pressed", _style(fill.darkened(0.065), 5, border, stroke))


func show_intro(story: Dictionary) -> void:
	_hide_modal()
	hud.hide()
	life_navigation.hide()
	player_identity.text = str(story.get("player_name", "旅人"))
	player_identity.tooltip_text = player_identity.text
	intro.show()
	var day := int(story.get("day", 1))
	intro_day.text = "第 %02d 天" % day
	story_title.text = str(story.get("title", "出发之前"))
	story_text.text = str(story.get("intro", ""))
	need_label.text = str(story.get("need", "今日所需"))
	daily_amount.text = "¥ %d" % int(story.get("amount", 0))
	var has_profile := bool(story.get("has_profile", day > 1))
	start_button.text = "第 %d 天 · 继续出车  →" % day if has_profile else "出发接单  →"
	if story.get("replacing_profile", false):
		start_button.text = "开启新人生并替换存档  →"
	_mark_choice(bikes, int(story.get("bike_index", 0)))


func _build_hud() -> void:
	var score_card := _panel(hud, 24, 24, 301, 94, PAPER, 7, true)
	var day_badge := _panel(score_card, 13, 13, 67, 67, INK, 5)
	_label(day_badge, "出勤日", 0, 4, 67, 23, 13, MINT, sans_bold, HORIZONTAL_ALIGNMENT_CENTER)
	hud_day = _label(day_badge, "", 0, 25, 67, 37, 31, PAPER, digits, HORIZONTAL_ALIGNMENT_CENTER)
	_label(score_card, "今日评分", 93, 12, 88, 24, 14, SUB, sans_bold)
	hud_score = _label(score_card, "", 93, 34, 98, 38, 26, INK, digits)
	_rect(score_card, 93, 74, 90, 4, RULE)
	hud_progress = _rect(score_card, 93, 74, 0, 4, RUST)
	_rect(score_card, 193, 15, 1, 64, RULE)
	_label(score_card, "剩余时间", 205, 12, 92, 24, 14, SUB, sans_bold)
	hud_time = _label(score_card, "", 205, 36, 87, 41, 24, INK, digits)
	var pause_area := Control.new()
	_place(pause_area, hud, -126, 24, 102, 45, 1.0, 0.0)
	var pause_btn := _button(pause_area, "暂停  Esc", 0, 0, 102, 42, 15, PAPER, INK)
	pause_btn.pressed.connect(func(): pause_pressed.emit())
	inbox_button = _button(life_navigation, "消息", 24, 132, 116, 43, 16, PAPER, INK)
	inbox_button.pressed.connect(func(): inbox_pressed.emit())
	var dispatch := _panel(hud, 24, -159, 346, 135, PAPER, 8, true, 0.0, 1.0)
	phase_tab = _panel(dispatch, 13, 10, 92, 26, ORANGE, 5)
	hud_phase = _label(phase_tab, "", 0, 0, 92, 26, 15, INK, sans_bold, HORIZONTAL_ALIGNMENT_CENTER)
	hud_distance = _label(dispatch, "", 187, 9, 144, 27, 16, INK, sans_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_order = _label(dispatch, "", 15, 41, 316, 40, 27, INK, sans_bold)
	hud_order.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rect(dispatch, 15, 87, 316, 1, RULE)
	hud_orders = _label(dispatch, "", 15, 94, 316, 31, 15, SUB)
	interact = _panel(dispatch, 14, 94, 318, 32, INK, 5)
	var key := _panel(interact, 5, 4, 56, 24, LIGHT_PAPER, 4)
	_label(key, "E / F", 0, 0, 56, 24, 14, INK, sans_bold, HORIZONTAL_ALIGNMENT_CENTER)
	action_text = _label(interact, "", 72, 0, 227, 32, 17, PAPER, sans_bold)
	var life_area := Control.new()
	_place(life_area, life_navigation, -128, -67, 104, 43, 1.0, 1.0)
	var life_button := _button(life_area, "人生", 0, 0, 104, 43, 17, ORANGE, INK)
	life_button.pressed.connect(func(): life_pressed.emit())
	var controls := _panel(hud, -520, -90, 384, 66, Color("#20372ff0"), 5, false, 1.0, 1.0)
	controls_text = _label(controls, "", 8, 5, 368, 27, 14, PAPER, sans_bold, HORIZONTAL_ALIGNMENT_CENTER)
	shortcuts_text = _label(controls, "", 8, 33, 368, 27, 13, PAPER, sans, HORIZONTAL_ALIGNMENT_CENTER)
	set_cursor_released(false)
	feedback = _panel(hud, -206, 25, 412, 44, Color("#20372fee"), 6, false, 0.5, 0.0)
	feedback_text = _label(feedback, "", 8, 0, 396, 43, 16, PAPER, sans_bold, HORIZONTAL_ALIGNMENT_CENTER)
	var finish_area := Control.new()
	_place(finish_area, hud, -170, 76, 146, 41, 1.0, 0.0)
	finish_button = _button(finish_area, "达标收工  Enter", 0, 0, 146, 41, 15, ORANGE, INK)
	finish_button.pressed.connect(func(): finish_pressed.emit())
	finish_button.hide()
	interact.hide()
	feedback.hide()


func show_play() -> void:
	intro.hide()
	_hide_modal()
	hud.show()
	life_navigation.show()


func _update_unread(unread: int) -> void:
	inbox_button.text = "消息  %d  ·  I" % unread if unread > 0 else "消息  ·  I"


func set_cursor_released(value: bool) -> void:
	controls_text.text = "光标已释放，配送计时暂停" if value else "鼠标 / A D 转向   W 前进   S 刹车 / 倒车"
	shortcuts_text.text = "松开 Alt 或按 Tab 返回骑行" if value else "Shift 加速   E 取送   L 人生   Alt 显示鼠标"

func update_play(data: Dictionary) -> void:
	_update_unread(int(data.get("unread", 0)))
	var score := int(data.get("score", 0))
	var seconds := maxi(0, ceili(float(data.get("seconds", 0))))
	var carrying := bool(data.get("carrying", false))
	hud_day.text = "%02d" % int(data.get("day", 1))
	hud_score.text = "%d / 60" % score
	hud_progress.size.x = clampf(float(score) / 60.0, 0.0, 1.0) * 90
	hud_time.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	var clock_color := RUST if seconds <= 15 else INK
	if hud_time.get_theme_color("font_color") != clock_color:
		hud_time.add_theme_color_override("font_color", clock_color)
	hud_order.text = str(data.get("task", ""))
	var near := bool(data.get("near", false))
	hud_distance.text = ("已到达" if carrying else "已到店") if near else "%d 米" % int(data.get("distance", 0))
	hud_phase.text = "送达顾客" if carrying else "商家取餐"
	var tag := phase_tab.get_theme_stylebox("panel") as StyleBoxFlat
	tag.bg_color = MINT if carrying else ORANGE
	hud_orders.text = "已送 %d 单    /    达标可领 ¥%d" % [int(data.get("delivered", 0)), int(data.get("amount", 0))]
	hud_orders.visible = not near
	action_text.text = "交付外卖" if carrying else "领取餐品"
	interact.visible = near
	feedback_text.text = str(data.get("feedback", ""))
	feedback.visible = not feedback_text.text.is_empty()
	finish_button.visible = score >= 60


func _hide_modal() -> void:
	modal.hide()
	for child in modal.get_children():
		modal.remove_child(child)
		child.queue_free()


func _modal_card(width: int, height: int) -> Panel:
	_hide_modal()
	modal.show()
	var shade := ColorRect.new()
	shade.color = Color("#15282099")
	modal.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	return _panel(modal, -width * 0.5, -height * 0.5, width, height, PAPER, 9, true, 0.5, 0.5)


func show_pause() -> void:
	life_navigation.hide()
	var card := _modal_card(408, 277)
	_brand(card, 27, 23)
	_label(card, "骑手休息中", 71, 23, 280, 34, 17, INK, sans_bold)
	_label(card, "配送已暂停", 25, 68, 358, 57, 38, INK, display_font)
	_dash(card, 27, 136, 354)
	var resume_btn := _button(card, "继续送餐  →", 27, 158, 354, 50, 18, ORANGE, INK)
	resume_btn.pressed.connect(func(): resume_pressed.emit())
	_leave_button(card, 121, 218, 165)
	resume_btn.grab_focus()


func show_result(data: Dictionary) -> void:
	intro.hide()
	hud.hide()
	life_navigation.show()
	_update_unread(int(data.get("unread", 0)))
	var card := _modal_card(490, 514)
	var success := bool(data.get("success", false))
	_brand(card, 28, 24)
	_label(card, "当日结算单", 74, 24, 178, 34, 17, INK, sans_bold)
	_label(card, "第 %02d 天" % int(data.get("day", 1)), 301, 24, 159, 34, 15, SUB, sans_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_rect(card, 28, 73, 434, 2, INK)
	var headline := "今天，达标了。" if success else "今天还差一点。"
	_label(card, headline, 26, 87, 434, 64, 42, INK, display_font)
	var note := _label(card, str(data.get("note", "")), 29, 163, 429, 68, 17, SUB)
	_wrapped(note, 2)
	var score: int = int(data.get("score", 0))
	var amount: int = int(data.get("amount", 0)) if success else 0
	var result_bar := _panel(card, 28, 238, 434, 82, INK, 5)
	var names := ["当日评分", "完成配送", "本日收入"]
	var values := ["%d / 60" % score, "%d 单" % int(data.get("delivered", 0)), "¥ %d" % amount]
	for i in 3:
		var left := 14 + i * 142
		_label(result_bar, names[i], left, 8, 127, 23, 14, MINT, sans_bold)
		_label(result_bar, values[i], left, 32, 127, 39, 23, PAPER, sans_bold)
		if i > 0:
			_rect(result_bar, left - 9, 15, 1, 51, Color("#688072"))
	_label(card, "累计达标收入", 29, 330, 208, 37, 16, SUB)
	_label(card, "¥ %d" % int(data.get("total", 0)), 245, 330, 215, 37, 22, INK, digits, HORIZONTAL_ALIGNMENT_RIGHT)
	_dash(card, 28, 380, 434)
	var advance := _button(card, "下一天  →" if success else "重试今天  →", 28, 400, 434, 51, 19, ORANGE, INK)
	if success:
		advance.pressed.connect(func(): next_pressed.emit())
	else:
		advance.pressed.connect(func(): retry_pressed.emit())
	var restart := _button(card, "重新开局", 83, 463, 154, 32, 15, Color.TRANSPARENT, SUB)
	restart.pressed.connect(func(): new_story_pressed.emit())
	_leave_button(card, 252, 463, 154)
	advance.grab_focus()

func _leave_button(parent: Control, x: float, y: float, width: float) -> void:
	var leave := _button(parent, exit_text, x, y, width, 32, 15, Color.TRANSPARENT, SUB)
	leave.name = "CourierExit"
	leave.pressed.connect(leave_pressed.emit)
