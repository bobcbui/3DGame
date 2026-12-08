extends "res://scripts/exploration.gd"

const Sim := preload("res://games/town/town_sim.gd")
const Town := preload("res://games/town/town_world.gd")
const PAPER := Color("#faf6ebf5")
const BORDER := Color("#d7ddd0")
const TEXT := Color("#243e41")
const SUBTLE := Color("#516a65")
const PINE := Color("#265c53")
const ALERT := Color("#a74637")
const INVALID := Vector2i(-1, -1)
const MONTH_SECONDS := 7.0
const TOOL_HINTS := [
	"查看地块", "沿直线拖动，连接对外公路", "住宅提供住处，靠近公园更宜居",
	"商业需要居民，也提供岗位", "工业提供更多岗位，远离住宅布局",
	"覆盖周围 4 格，提升住宅满意度", "接通道路后，为周围 9 格供水供电",
	"拆除设施，返还四分之一建设费",
]

var sim := Sim.new()
var town: Town
var _surface: SubViewportContainer
var _save_path := ""
var _save_blocked := false
var _tool := Sim.Lot.ROAD
var _speed := 1
var _time := 0.0
var _pointer := INVALID
var _drag_start := INVALID
var _placed_preview: Array[Vector2i] = []
var _tool_buttons: Array[Button] = []
var _speed_buttons: Dictionary[int, Button] = {}
var _demand: Array[ProgressBar] = []
var _stats: Array[Label] = []
var _month: Label
var _goal: Label
var _serviced: Label
var _balance: Label
var _tax: Label
var _hint: Label
var _inspect: Label
var _feedback: Label
var _feedback_until := 0

func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _initial_load_step(30, "正在读取小镇档案")
	if not profile_path.is_empty():
		_save_path = "user://" + profile_path.get_file().get_basename() + ".town.json"
		_load_town()
	await _initial_load_step(52, "正在生成河岸、道路和街区")
	_build_view()
	await _initial_load_step(86, "正在准备建设工具和城镇账本")
	_build_hud()
	_refresh_hud()
	_select_tool(Sim.Lot.ROAD)
	if _save_blocked:
		_notice("存档无法读取 · 此次建设不会覆盖原档", true)
	initial_content_built = true
	initial_content_ready.emit()
	if not is_loading():
		set_process(true)

func reveal_loaded_world() -> void:
	var cover := loading_screen
	await cover.stage(96, "正在准备小镇首帧")
	await cover.stage(100, "加载完成")
	loading_screen = null
	cover.hide()
	cover.queue_free()
	set_process(true)

func _build_view() -> void:
	_surface = SubViewportContainer.new()
	_surface.name = "TownViewport"
	_surface.stretch = true
	_surface.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_surface)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_surface.add_child(viewport)
	town = Town.new()
	viewport.add_child(town)
	town.build(sim)
	camera = town.camera
	world_cursor = Cursor.add_viewport_surface(viewport, Control.CURSOR_CROSS)
	_surface.gui_input.connect(_world_input)
	_surface.mouse_exited.connect(func():
		if _drag_start == INVALID:
			_pointer = INVALID
			_update_brush())

func _build_hud() -> void:
	var skin := Theme.new()
	skin.default_font = preload("res://assets/ui_font.ttc")
	skin.default_font_size = 15
	theme = skin
	var top := _panel(PAPER, 16, 16.0, 11.0)
	_attach(top, PRESET_TOP_WIDE, Vector4(22, 18, -22, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	top.add_child(row)
	var title := VBoxContainer.new()
	title.add_theme_constant_override("separation", 0)
	title.add_child(label(world_title, 26, TEXT))
	_month = label("", 13, SUBTLE)
	title.add_child(_month)
	row.add_child(title)
	row.add_child(_rule())
	for caption: String in ["资金", "人口", "满意度", "月收支"]:
		var block := VBoxContainer.new()
		block.size_flags_horizontal = SIZE_EXPAND_FILL
		block.add_theme_constant_override("separation", 0)
		block.add_child(label(caption, 13, SUBTLE))
		var value := label("", 21, TEXT)
		value.name = ["Funds", "Population", "Happiness", "Income"][_stats.size()]
		block.add_child(value)
		_stats.append(value)
		row.add_child(block)
	row.add_child(_rule())
	row.add_child(_button("存档", _save_pressed, 73))
	row.add_child(_button("返回大厅", _leave, 95))

	var demand_panel := _panel(PAPER, 14, 14.0, 13.0)
	demand_panel.custom_minimum_size.x = 198
	_attach(demand_panel, PRESET_TOP_LEFT, Vector4(22, 113, 220, 113))
	var demand_stack := VBoxContainer.new()
	demand_stack.add_theme_constant_override("separation", 8)
	demand_panel.add_child(demand_stack)
	demand_stack.add_child(label("建设需求", 18, TEXT))
	for kind in [Sim.Lot.HOME, Sim.Lot.SHOP, Sim.Lot.WORKSHOP]:
		var bucket := VBoxContainer.new()
		bucket.add_theme_constant_override("separation", 4)
		bucket.add_child(label(Sim.TITLES[kind], 14, SUBTLE))
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 7
		meter.add_theme_stylebox_override("background", box(Color("#dce3d5"), 4))
		meter.add_theme_stylebox_override("fill", box(Town.LOT_TINTS[kind], 4))
		bucket.add_child(meter)
		demand_stack.add_child(bucket)
		_demand.append(meter)
	demand_stack.add_child(HSeparator.new())
	_serviced = label("", 14, SUBTLE)
	_balance = label("", 14, SUBTLE)
	demand_stack.add_child(_serviced)
	demand_stack.add_child(_balance)
	var tax_row := HBoxContainer.new()
	tax_row.add_theme_constant_override("separation", 5)
	_tax = label("", 15, TEXT)
	_tax.size_flags_horizontal = SIZE_EXPAND_FILL
	tax_row.add_child(_tax)
	tax_row.add_child(_button("−", _change_tax.bind(-1), 28))
	tax_row.add_child(_button("+", _change_tax.bind(1), 28))
	demand_stack.add_child(tax_row)
	demand_stack.add_child(HSeparator.new())
	_goal = label("", 14, PINE)
	demand_stack.add_child(_goal)

	var inspector := _panel(PAPER, 13, 14.0, 11.0)
	_attach(inspector, PRESET_TOP_RIGHT, Vector4(-262, 113, -22, 113))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	inspector.add_child(info)
	_inspect = label("", 16, TEXT)
	_inspect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_inspect)
	info.add_child(label("右键拖动 · 滚轮缩放 · Q/E 旋转", 13, SUBTLE))

	var dock := VBoxContainer.new()
	dock.name = "BuildDock"
	dock.add_theme_constant_override("separation", 7)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(dock, PRESET_BOTTOM_WIDE, Vector4(22, -138, -22, -18))
	var notice_row := HBoxContainer.new()
	notice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(notice_row)
	var hint_panel := _panel(PAPER, 12, 13.0, 7.0)
	notice_row.add_child(hint_panel)
	_hint = label("", 14, TEXT)
	hint_panel.add_child(_hint)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_row.add_child(gap)
	var controls := _panel(PAPER, 12, 7.0, 5.0)
	notice_row.add_child(controls)
	var time_buttons := HBoxContainer.new()
	time_buttons.add_theme_constant_override("separation", 5)
	controls.add_child(time_buttons)
	for speed in [0, 1, 2, 4]:
		var button := _button("暂停" if speed == 0 else "%d×" % speed, _set_speed.bind(speed), 46)
		button.toggle_mode = true
		_speed_buttons[speed] = button
		time_buttons.add_child(button)
	_set_speed(1)

	var tools_panel := _panel(PAPER, 15, 8.0, 7.0)
	dock.add_child(tools_panel)
	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 7)
	tools_panel.add_child(tool_row)
	for kind in range(Sim.Lot.EMPTY, Sim.Lot.REMOVE + 1):
		var caption: String = ["查看", "铺路", "住宅", "商业", "工业", "公园", "市政站", "拆除"][kind]
		var price := "$%d / 格" % Sim.COST[kind] if Sim.COST[kind] > 0 else ("返还 25%" if kind == Sim.Lot.REMOVE else "地块信息")
		var button := _button("%d  %s\n%s" % [kind, caption, price], _select_tool.bind(kind))
		button.name = "Tool%d" % kind
		button.tooltip_text = TOOL_HINTS[kind]
		button.toggle_mode = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 53
		if kind != Sim.Lot.EMPTY:
			button.add_theme_stylebox_override("normal", _button_style(Town.LOT_TINTS[kind].lerp(PAPER, .82)))
		_tool_buttons.append(button)
		tool_row.add_child(button)

	var toast := _panel(Color("#233e41ef"), 14, 18.0, 8.0)
	toast.name = "BuildFeedback"
	_attach(toast, PRESET_CENTER_TOP, Vector4(-215, 115, 215, 115))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback = label("", 15, Color.WHITE)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(_feedback)
	toast.hide()

func _attach(node: Control, preset: int, offsets: Vector4) -> void:
	add_child(node)
	node.set_anchors_and_offsets_preset(preset)
	node.offset_left = offsets.x
	node.offset_top = offsets.y
	node.offset_right = offsets.z
	node.offset_bottom = offsets.w

func _panel(color: Color, radius: int, horizontal: float, vertical: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := box(color, radius, BORDER)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	style.shadow_color = Color("#293f3727")
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _rule() -> VSeparator:
	var rule := VSeparator.new()
	var line := StyleBoxLine.new()
	line.color = BORDER
	line.vertical = true
	rule.add_theme_stylebox_override("separator", line)
	return rule

func _button_style(color: Color) -> StyleBoxFlat:
	var style := box(color, 8, BORDER)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

func _button(caption: String, action: Callable, width := 0) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(width, 31)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_hover_color", PINE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", TEXT)
	button.add_theme_stylebox_override("normal", _button_style(Color("#f0f1e7")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#dcecdf")))
	button.add_theme_stylebox_override("pressed", _button_style(PINE))
	var focus_style := _button_style(Color.TRANSPARENT)
	focus_style.border_color = Color("#79a990")
	focus_style.draw_center = false
	button.add_theme_stylebox_override("focus", focus_style)
	button.pressed.connect(action)
	return button

func _world_input(event: InputEvent) -> void:
	if is_loading():
		return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT or event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			town.change_view(-event.relative * town.zoom / maxf(1.0, _surface.size.y))
		_point_at(event.position)
		return
	if not event is InputEventMouseButton:
		return
	_point_at(event.position)
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				town.change_view(Vector2.ZERO, .90 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11)
				_point_at(event.position)
		MOUSE_BUTTON_LEFT:
			if event.pressed and Sim.inside(_pointer) and _tool != Sim.Lot.EMPTY:
				_drag_start = _pointer
				_update_brush()
			elif not event.pressed and _drag_start != INVALID:
				_place_brush()

func _point_at(position: Vector2) -> void:
	var point := town.cell_from_screen(position * Vector2(viewport.size) / _surface.size.max(Vector2.ONE))
	if not Sim.inside(point):
		point = INVALID
	if point != _pointer:
		_pointer = point
		_update_brush()

func _update_brush() -> void:
	_placed_preview.clear()
	_inspect.text = sim.lot_status(_pointer) if Sim.inside(_pointer) else "指向地块查看详情"
	var hint: String = TOOL_HINTS[_tool]
	if Sim.inside(_pointer) and _tool != Sim.Lot.EMPTY:
		var from := _pointer if _drag_start == INVALID else _drag_start
		var target := _pointer
		if _tool == Sim.Lot.ROAD:
			var distance := (target - from).abs()
			if distance.x >= distance.y:
				target.y = from.y
			else:
				target.x = from.x
		var error := ""
		var cost := 0
		for y in range(mini(from.y, target.y), maxi(from.y, target.y) + 1):
			for x in range(mini(from.x, target.x), maxi(from.x, target.x) + 1):
				var cell := Vector2i(x, y)
				_placed_preview.append(cell)
				if sim.lot_at(cell) == _tool:
					continue
				if error.is_empty():
					error = sim.edit_error(cell, _tool)
				cost += Sim.COST[_tool]
		var valid := error.is_empty() and (cost == 0 or cost <= sim.funds)
		if not error.is_empty():
			hint = error
		elif cost > sim.funds and cost > 0:
			hint = "预算不足，需要 $%d" % cost
		elif _drag_start != INVALID and cost > 0:
			hint = "建设 %d 格 · $%d" % [_placed_preview.size(), cost]
		town.show_brush(_placed_preview, Town.LOT_TINTS[_tool] if valid else Town.LOT_TINTS[Sim.Lot.REMOVE], true)
	else:
		town.show_brush(_placed_preview, Color.WHITE, _tool != Sim.Lot.EMPTY)
	_hint.text = hint

func _place_brush() -> void:
	var result := sim.edit(_placed_preview, _tool)
	_drag_start = INVALID
	if not result.error.is_empty():
		_notice(result.error, true)
	elif result.has("cells"):
		town.redraw(result.cells, true)
		_refresh_hud()
		if result.amount != 0:
			_notice(("建设支出 $%d" if result.amount > 0 else "拆除返还 $%d") % absi(result.amount))
		_store_town()
	_update_brush()

func _select_tool(kind: int) -> void:
	_tool = kind
	_drag_start = INVALID
	for i in _tool_buttons.size():
		_tool_buttons[i].set_pressed_no_signal(i == kind)
	_update_brush()

func _set_speed(speed: int) -> void:
	_speed = speed
	for value: int in _speed_buttons:
		_speed_buttons[value].set_pressed_no_signal(value == speed)

func _change_tax(change: int) -> void:
	sim.tax = clampi(sim.tax + change, 6, 16)
	sim.refresh()
	_refresh_hud()
	_store_town()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_loading() or not event.is_pressed() or event.is_echo():
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key >= KEY_0 and key <= KEY_7:
		_select_tool(key - KEY_0)
	else:
		match key:
			KEY_SPACE: _set_speed(0 if _speed != 0 else 1)
			KEY_ESCAPE: _select_tool(Sim.Lot.EMPTY)
			KEY_Q: town.change_view(Vector2.ZERO, 1.0, -.42)
			KEY_E: town.change_view(Vector2.ZERO, 1.0, .42)
			KEY_F5: _save_pressed()
			_: return
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var movement := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if movement != Vector2.ZERO:
		town.change_view(movement.normalized() * delta * town.zoom * .42)
		_point_at(_surface.get_local_mouse_position())
	if _feedback_until > 0 and Time.get_ticks_msec() >= _feedback_until:
		_feedback.get_parent().hide()
		_feedback_until = 0
	if _speed == 0:
		return
	town.advance_cars(delta * minf(_speed, 2.0))
	_time += delta * _speed
	if _time < MONTH_SECONDS:
		return
	_time -= MONTH_SECONDS
	var previous := sim.milestone
	town.redraw(sim.advance_month(), false)
	_refresh_hud()
	_update_brush()
	if sim.milestone > previous:
		_notice("达成 %d 人里程碑 · 获得发展补助" % sim.milestone)
	_store_town()

func _refresh_hud() -> void:
	_month.text = "第 %d 年 · %02d 月" % [1 + floori((sim.month - 1) / 12.0), 1 + (sim.month - 1) % 12]
	_stats[0].text = ("-$%d" if sim.funds < 0 else "$%d") % absi(sim.funds)
	_stats[1].text = "%d 人" % sim.residents
	_stats[2].text = "%d%%" % sim.happiness
	var net := sim.income - sim.upkeep
	_stats[3].text = ("-$%d" if net < 0 else "+$%d") % absi(net)
	_stats[0].add_theme_color_override("font_color", ALERT if sim.funds < 0 else TEXT)
	_stats[3].add_theme_color_override("font_color", ALERT if net < 0 else PINE)
	for i in _demand.size():
		_demand[i].value = sim.demand[i]
	_serviced.text = "住房 %d  ·  岗位 %d" % [sim.homes, sim.jobs]
	_balance.text = "税收 $%d  ·  养护 $%d" % [sim.income, sim.upkeep]
	_tax.text = "税率 %d%%" % sim.tax
	var goal := sim.next_milestone()
	_goal.text = "人口目标  %d / %d" % [sim.residents, goal] if goal > 0 else "已达成人口目标"

func _notice(message: String, warning := false) -> void:
	_feedback.text = message
	_feedback.add_theme_color_override("font_color", Color("#ffd6b9") if warning else Color("#f4f7e8"))
	_feedback.get_parent().show()
	_feedback_until = Time.get_ticks_msec() + 2300

func _load_town() -> void:
	if not FileAccess.file_exists(_save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save_path))
	_save_blocked = not data is Dictionary or not sim.restore(data)

func _store_town() -> Error:
	if _save_path.is_empty():
		return OK
	return ERR_FILE_CORRUPT if _save_blocked else Profile.write_record(sim.snapshot(), _save_path)

func _save_pressed() -> void:
	var success := _store_town() == OK
	_notice("小镇已存档" if success else "无法写入小镇存档", not success)

func _leave() -> void:
	var result := _store_town()
	if result != OK and not _save_blocked:
		_notice("存档失败，请重试后返回大厅", true)
		return
	_exit()
