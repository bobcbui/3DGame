extends CanvasLayer

const LedgerList = preload("res://games/courier/ui/ledger_list.gd")
signal close_pressed
signal borrow_pressed(amount: int)
signal pay_pressed(id: String)
signal read_pressed(id: String)
signal page_changed(page: String)

const INK := Color("#20372f")
const QUIET := Color("#58695d")
const PAPER := Color("#fff6e3")
const WHITE := Color("#fffaf0")
const RULE := Color("#d9d2bd")
const PALE := Color("#f2e9d3")
const GREEN := Color("#28624f")
const MINT := Color("#c7e0c6")
const ORANGE := Color("#ff9956")
const RUST := Color("#a24625")
const SHEET_SIZE := Vector2(1032, 608)

var _screen := ColorRect.new()
var _sheet := Control.new()
var _body: Panel
var _sans := SystemFont.new()
var _bold := SystemFont.new()
var _serif := SystemFont.new()
var _digits := SystemFont.new()
var _data: Dictionary
var _page := "life"
var _tab := "待付账单"
var _message_id := ""
var _notice := ""
var game_title := "超级小妹"
var _scroll_positions: Dictionary = {}
var _scrolls: Dictionary = {}
var _styles: Dictionary = {}

func _ready() -> void:
	layer = 10
	_sans.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "PingFang SC", "Microsoft YaHei"])
	_bold.font_names = _sans.font_names
	_bold.font_weight = 700
	_serif.font_names = PackedStringArray(["Noto Serif CJK SC", "Songti SC", "SimSun"])
	_serif.font_weight = 800
	_digits.font_names = PackedStringArray(["Bahnschrift", "Barlow", "Arial"])
	_digits.font_weight = 650
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.color = Color("#101e18bb")
	_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.add_child(_sheet)
	_sheet.size = SHEET_SIZE
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_screen.resized.connect(_fit)
	_fit()
	hide()

func _fit() -> void:
	var factor := minf(_screen.size.x / 1280.0, _screen.size.y / 720.0)
	_sheet.scale = Vector2.ONE * factor
	_sheet.position = ((_screen.size - SHEET_SIZE * factor) * 0.5).round()

func show_page(page: String, data: Dictionary, notice: String = "") -> void:
	if not visible:
		_tab = "待付账单"
		_message_id = ""
		_scroll_positions.clear()
	_data = data
	_notice = notice
	_page = page
	show()
	_redraw()

func dismiss() -> void:
	hide()
	_scrolls.clear()
	_scroll_positions.clear()
	_message_id = ""

func _switch_page(page: String) -> void:
	if page != _page:
		page_changed.emit(page)

func _switch_tab(tab: String) -> void:
	_tab = tab
	_notice = ""
	_redraw()

func _select_message(message: Dictionary) -> void:
	_message_id = str(message.id)
	_notice = ""
	if not bool(message.read):
		read_pressed.emit(_message_id)
	else:
		_redraw()

func _redraw() -> void:
	for key in _scrolls:
		var old_scroll: ScrollContainer = _scrolls[key]
		if old_scroll.has_meta("position_ready"):
			_scroll_positions[key] = old_scroll.scroll_vertical
	_scrolls.clear()
	for child in _sheet.get_children():
		_sheet.remove_child(child)
		child.queue_free()
	_body = _panel(_sheet, Rect2(Vector2.ZERO, SHEET_SIZE), PAPER, 10)
	var rail := _panel(_body, Rect2(0, 0, 206, 608), INK, 10)
	_panel(rail, Rect2(195, 0, 11, 608), INK)
	_text(rail, game_title, Rect2(22, 20, 162, 38), 26, PAPER, _serif)
	_panel(rail, Rect2(22, 74, 162, 1), Color("#637c6a"))
	_text(rail, "骑手档案", Rect2(22, 89, 162, 25), 14, MINT)
	var name_value := str(_data.get("player_name", "小路"))
	var name_size := 25 if _bold.get_string_size(name_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x < 164.0 else 17
	var rider_name := _text(rail, name_value, Rect2(21, 112, 165, 54), name_size, WHITE, _bold, HORIZONTAL_ALIGNMENT_LEFT, true)
	rider_name.tooltip_text = name_value
	_text(rail, str(_data.get("bike_name", "")), Rect2(22, 166, 162, 27), 15, MINT)
	var unread := 0
	for message: Dictionary in _data.get("messages", []):
		if not message.read:
			unread += 1
	_nav(rail, "life", "人生账本", 220)
	var inbox_caption := "消息收件箱" if unread == 0 else "消息收件箱  %d" % unread
	_nav(rail, "inbox", inbox_caption, 276)
	_panel(rail, Rect2(22, 503, 162, 1), Color("#637c6a"))
	_text(rail, "我的故事", Rect2(22, 522, 160, 23), 14, MINT)
	_text(rail, str(_data.get("story_title", "")), Rect2(22, 548, 167, 35), 17, PAPER, _bold)
	var heading := "财富账本" if _page == "life" else "消息收件箱"
	_text(_body, heading, Rect2(233, 15, 330, 58), 38, INK, _serif)
	_text(_body, "第 %02d 天" % int(_data.day), Rect2(740, 22, 130, 40), 17, QUIET, _bold, HORIZONTAL_ALIGNMENT_RIGHT)
	var close := _button(_body, "合上  ×", Rect2(902, 23, 103, 38), PALE, INK)
	close.pressed.connect(func(): close_pressed.emit())
	if _page == "life":
		_draw_life()
	else:
		_draw_inbox()
	if not _notice.is_empty():
		var feedback := _panel(_body, Rect2(234, 556, 770, 36), MINT, 4)
		_text(feedback, _notice, Rect2(13, 1, 743, 34), 15, INK, _bold)
	for key in _scrolls:
		var scroll: ScrollContainer = _scrolls[key]
		_restore_scroll.call_deferred(scroll, int(_scroll_positions.get(key, 0)))

func _restore_scroll(scroll: ScrollContainer, offset: int) -> void:
	if is_instance_valid(scroll) and scroll.is_inside_tree():
		scroll.scroll_vertical = offset
		scroll.set_meta("position_ready", true)

func _nav(rail: Control, page: String, caption: String, y: float) -> void:
	var active := _page == page
	var button := _button(rail, caption, Rect2(15, y, 176, 46), MINT if active else Color("#314c40"), INK if active else PAPER)
	button.pressed.connect(_switch_page.bind(page))

func _draw_life() -> void:
	var summary := _panel(_body, Rect2(234, 86, 770, 103), INK, 6)
	_balance(summary, "可用储蓄", int(_data.savings), 19, 262, true)
	_balance(summary, "净资产", int(_data.net), 301, 226, false)
	_balance(summary, "未还借款", int(_data.debt), 554, 195, false)
	_panel(summary, Rect2(277, 19, 1, 65), Color("#587464"))
	_panel(summary, Rect2(532, 19, 1, 65), Color("#587464"))
	_text(_body, "净资产 = 储蓄 − 全部未付账单（含借款）", Rect2(236, 192, 765, 27), 13, QUIET)
	var headings := ["待付账单", "消费记录", "收支流水", "借款"]
	for i in headings.size():
		var title: String = headings[i]
		var chosen := title == _tab
		var button := _button(_body, title, Rect2(234 + 124 * i, 230, 113, 39), INK if chosen else PALE, PAPER if chosen else INK)
		button.pressed.connect(_switch_tab.bind(title))
	var h := 253 if not _notice.is_empty() else 291
	match _tab:
		"待付账单":
			_draw_bills(h)
		"消费记录", "收支流水":
			_draw_entries(h)
		"借款":
			_draw_borrow()

func _balance(parent: Control, title: String, value: int, x: float, w: float, large: bool) -> void:
	_text(parent, title, Rect2(x, 10, w, 27), 15, MINT)
	_text(parent, "¥ %d" % value, Rect2(x, 34, w, 58), 39 if large else 32, PAPER, _digits)

func _draw_bills(height: int) -> void:
	var pending: Array = []
	for bill: Dictionary in _data.bills:
		if not bool(bill.paid):
			pending.append(bill)
	# LifeBook.snapshot already orders open bills by due date.
	_records_list(Rect2(234, 284, 770, height), "bills", pending, 64, _bill_row, "当前账单已全部结清")

func _bill_row(row: Panel, bill: Dictionary) -> void:
	var overdue := int(bill.due_day) < int(_data.day)
	_panel(row, Rect2(0, 9, 3, 45), ORANGE if overdue else GREEN)
	_text(row, str(bill.title), Rect2(15, 5, 375, 30), 18, INK, _bold)
	_text(row, _due_text(bill), Rect2(16, 35, 386, 23), 14, RUST if overdue else QUIET)
	_text(row, "¥ %d" % int(bill.amount), Rect2(407, 11, 192, 43), 25, INK, _digits, HORIZONTAL_ALIGNMENT_RIGHT)
	var pay := _button(row, "支付账单", Rect2(623, 12, 112, 39), ORANGE, INK)
	pay.pressed.connect(func(): pay_pressed.emit(str(bill.id)))

func _due_text(bill: Dictionary) -> String:
	if bool(bill.paid):
		return "已结清"
	var until := int(bill.due_day) - int(_data.day)
	var status := "还剩 %d 天" % until
	if until == 0:
		status = "今天到期"
	elif until < 0:
		status = "已逾期 %d 天" % -until
	return "第 %d 天到期   ·   %s" % [int(bill.due_day), status]

func _draw_entries(height: int) -> void:
	var entries: Array = _data.entries
	if _tab == "消费记录":
		entries = entries.filter(func(entry: Dictionary) -> bool: return entry.kind == "expense")
	_records_list(Rect2(234, 284, 770, height), _tab, entries, 50, _entry_row, "暂无" + _tab)

func _entry_row(row: Panel, entry: Dictionary) -> void:
	var amount := int(entry.amount)
	_text(row, "第 %02d 天" % int(entry.day), Rect2(13, 5, 104, 40), 15, QUIET, _bold)
	_text(row, str(entry.title), Rect2(119, 4, 435, 42), 17, INK)
	var signed_amount := "+ ¥ %d" % amount if amount >= 0 else "− ¥ %d" % absi(amount)
	_text(row, signed_amount, Rect2(555, 4, 178, 42), 22, GREEN if amount >= 0 else RUST, _digits, HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_borrow() -> void:
	var loan := _panel(_body, Rect2(234, 284, 770, 246), WHITE, 6, RULE)
	_text(loan, "无息周转借款", Rect2(19, 13, 405, 42), 25, INK, _serif)
	_text(loan, "可借 ¥ %d" % int(_data.credit_left), Rect2(432, 16, 313, 36), 19, GREEN, _bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_panel(loan, Rect2(20, 68, 725, 1), RULE)
	_text(loan, "总额度 600 元，借入后立即存入储蓄。", Rect2(20, 79, 722, 30), 17, INK)
	_text(loan, "本次借款在第 %d 天到期，可在「待付账单」提前偿还。" % (int(_data.day) + 3), Rect2(20, 114, 723, 32), 16, QUIET)
	for i in 2:
		var amount := 100 if i == 0 else 300
		var button := _button(loan, "借入 %d 元" % amount, Rect2(20 + 213 * i, 174, 194, 48), ORANGE, INK)
		button.disabled = amount > int(_data.credit_left)
		button.pressed.connect(func(): borrow_pressed.emit(amount))

func _draw_inbox() -> void:
	var messages: Array = _data.messages
	var height := 454 if not _notice.is_empty() else 499
	_records_list(Rect2(234, 87, 283, height), "inbox", messages, 82, _message_row, "还没有来信")
	var selected: Dictionary = {}
	for message: Dictionary in messages:
		if str(message.id) == _message_id:
			selected = message
			break
	var letter := _panel(_body, Rect2(529, 87, 475, height), WHITE, 6, RULE)
	if selected.is_empty():
		_text(letter, "来信", Rect2(25, 27, 423, 48), 29, INK, _serif)
		_panel(letter, Rect2(25, 88, 425, 1), RULE)
		_text(letter, "点开左侧来信，查看正文和关联账单。", Rect2(25, 112, 424, 65), 17, QUIET)
		return
	_text(letter, str(selected.subject), Rect2(23, 14, 429, 66), 22, INK, _bold, HORIZONTAL_ALIGNMENT_LEFT, true)
	var read_status := "已读" if bool(selected.read) else "未读"
	_text(letter, "%s   ·   第 %d 天   ·   %s" % [selected.sender, int(selected.day), read_status], Rect2(24, 83, 427, 30), 14, QUIET)
	_panel(letter, Rect2(24, 124, 427, 1), RULE)
	var bill := _find_bill(str(selected.get("bill_id", "")))
	var body_height := height - 158 if bill.is_empty() else height - 285
	var letter_lines := _list(letter, Rect2(24, 142, 427, body_height), "letter/" + str(selected.id))
	var paragraph := Label.new()
	paragraph.text = str(selected.body)
	paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paragraph.add_theme_font_override("font", _sans)
	paragraph.add_theme_font_size_override("font_size", 17)
	paragraph.add_theme_color_override("font_color", INK)
	paragraph.add_theme_constant_override("line_spacing", 5)
	paragraph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paragraph.mouse_filter = Control.MOUSE_FILTER_PASS
	letter_lines.add_child(paragraph)
	if not bill.is_empty():
		_linked_bill(letter, bill, height - 127)

func _message_row(row: Panel, message: Dictionary) -> void:
	var chosen := str(message.id) == _message_id
	var button := _button(row, "", Rect2(0, 0, 264, 82), MINT if chosen else WHITE, INK, RULE)
	button.set_anchor_and_offset(SIDE_RIGHT, 1.0, 0.0)
	button.pressed.connect(_select_message.bind(message))
	if not bool(message.read):
		_panel(button, Rect2(10, 15, 7, 7), RUST, 4)
	_text(button, str(message.sender), Rect2(23, 5, 164, 26), 15, GREEN, _bold)
	_text(button, "第 %d 天" % int(message.day), Rect2(181, 5, 71, 26), 13, QUIET, null, HORIZONTAL_ALIGNMENT_RIGHT)
	var subject := _text(button, str(message.subject), Rect2(13, 33, 238, 38), 16, INK, _bold if not bool(message.read) else _sans)
	subject.tooltip_text = str(message.subject)

func _find_bill(id: String) -> Dictionary:
	if not id.is_empty():
		for bill: Dictionary in _data.bills:
			if str(bill.id) == id:
				return bill
	return {}

func _linked_bill(letter: Panel, bill: Dictionary, y: float) -> void:
	var slip := _panel(letter, Rect2(21, y, 433, 106), PALE, 5)
	_text(slip, str(bill.title), Rect2(14, 8, 254, 28), 16, INK, _bold)
	_text(slip, "¥ %d" % int(bill.amount), Rect2(270, 7, 148, 31), 23, INK, _digits, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(slip, _due_text(bill), Rect2(14, 52, 264, 34), 14, QUIET)
	var pay := _button(slip, "已结清" if bool(bill.paid) else "支付账单", Rect2(302, 50, 116, 40), ORANGE, INK)
	pay.disabled = bool(bill.paid)
	pay.pressed.connect(func(): pay_pressed.emit(str(bill.id)))

func _records_list(rect: Rect2, key: String, items: Array, row_height: int, draw_row: Callable, empty_text: String) -> void:
	if items.is_empty():
		_empty_row(_list(_body, rect, key), empty_text)
		return
	var scroll := LedgerList.new()
	_put(scroll, _body, rect)
	scroll.populate(items, row_height, _style(WHITE, 4, RULE), draw_row)
	_scrolls[key] = scroll

func _list(parent: Control, rect: Rect2, key: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	_put(scroll, parent, rect)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	_scrolls[key] = scroll
	return rows

func _row(parent: VBoxContainer, height: int) -> Panel:
	var row := Panel.new()
	row.custom_minimum_size.y = height
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_stylebox_override("panel", _style(WHITE, 4, RULE))
	parent.add_child(row)
	return row

func _empty_row(parent: VBoxContainer, caption: String) -> void:
	var row := _row(parent, 57)
	_text(row, caption, Rect2(15, 7, 250, 42), 16, QUIET)

func _style(fill: Color, radius: int, edge := Color.TRANSPARENT, border_width := 1) -> StyleBoxFlat:
	var key := [fill, radius, edge, border_width]
	if _styles.has(key):
		return _styles[key]
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(border_width if edge.a > 0.0 else 0)
	_styles[key] = style
	return style

func _put(node: Control, parent: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _panel(parent: Control, rect: Rect2, fill: Color, radius := 0, edge := Color.TRANSPARENT) -> Panel:
	var node := Panel.new()
	node.add_theme_stylebox_override("panel", _style(fill, radius, edge))
	_put(node, parent, rect)
	return node

func _text(parent: Control, value: String, rect: Rect2, font_size: int, color: Color, font: Font = null,
		align := HORIZONTAL_ALIGNMENT_LEFT, wrap := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", font if font else _sans)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_put(label, parent, rect)
	return label

func _button(parent: Control, caption: String, rect: Rect2, fill: Color, ink: Color, edge := Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_override("font", _bold)
	button.add_theme_font_size_override("font_size", 16)
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_color_override("font_disabled_color", QUIET)
	button.add_theme_stylebox_override("normal", _style(fill, 5, edge))
	button.add_theme_stylebox_override("hover", _style(fill.lightened(0.10), 5, GREEN))
	button.add_theme_stylebox_override("pressed", _style(fill.darkened(0.09), 5, GREEN))
	button.add_theme_stylebox_override("disabled", _style(RULE, 5))
	var focus := _style(Color.TRANSPARENT, 5, Color("#478f83"), 2)
	button.add_theme_stylebox_override("focus", focus)
	_put(button, parent, rect)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button
