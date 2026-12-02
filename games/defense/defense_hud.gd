extends "res://scripts/interface.gd"

signal draw_requested
signal upgrade_requested
signal sell_requested
signal wave_requested
signal view_requested
signal shop_requested
signal refresh_requested
signal bought(index: int)
signal primary_requested
signal leave_requested
signal pad_requested(index: int)

const TacticalMap := preload("res://games/defense/defense_map.gd")

const Shell := Color("#192a36ef")
const Soft := Color("#bbd0d6")
const White := Color("#f4f3e5")
const Mint := Color("#a3edcb")
const Sunrise := Color("#f4be81")

var wave_label: Label
var state_label: Label
var gold_label: Label
var energy_label: Label
var relay_bars: Array[ProgressBar] = []
var relay_labels: Array[Label] = []
var energy_bar: ProgressBar
var movement_meter: ProgressBar
var pad_label: Label
var trap_label: Label
var trap_detail: Label
var note: Label
var draw_button: Button
var upgrade_button: Button
var sell_button: Button
var next_button: Button
var shop_button: Button
var shop_panel: PanelContainer
var offers: Array[Button] = []
var refresh_button: Button
var modal: ColorRect
var modal_title: Label
var modal_detail: Label
var modal_primary: Button
var map_modal: ColorRect
var tactical_map: TacticalMap
var aim_hint: Label

func build(title: String, nickname: String, leave: String, relay_names: Array) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var patrol := VBoxContainer.new()
	patrol.add_theme_constant_override("separation", 5)
	patrol.add_child(label(title, 16, Mint))
	wave_label = label("", 27, White)
	patrol.add_child(wave_label)
	state_label = label("", 14, Soft)
	patrol.add_child(state_label)
	_place(_card(patrol), Control.PRESET_TOP_LEFT, Vector2(23, 23), 252)

	var stations := VBoxContainer.new()
	stations.add_theme_constant_override("separation", 6)
	for title_text in relay_names:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		var caption := label(str(title_text), 14, White)
		caption.custom_minimum_size.x = 108
		row.add_child(caption)
		relay_labels.append(caption)
		var bar := _meter(Mint)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.x = 58
		row.add_child(bar)
		relay_bars.append(bar)
		stations.add_child(row)
	_place(_card(stations), Control.PRESET_TOP_RIGHT, Vector2(-253, 23), 230)

	var income := HBoxContainer.new()
	income.add_theme_constant_override("separation", 19)
	gold_label = label("", 21, Sunrise)
	income.add_child(gold_label)
	var charge := VBoxContainer.new()
	charge.add_theme_constant_override("separation", 3)
	energy_label = label("", 13, Mint)
	charge.add_child(energy_label)
	energy_bar = _meter(Mint)
	energy_bar.custom_minimum_size.x = 126
	charge.add_child(energy_bar)
	income.add_child(charge)
	_place(_card(income), Control.PRESET_CENTER_TOP, Vector2(-154, 23), 308)

	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 7)
	var commands := HBoxContainer.new()
	commands.add_theme_constant_override("separation", 9)
	next_button = _button("开始本波", "DefenseNext", wave_requested.emit, true)
	commands.add_child(next_button)
	shop_button = _button("商店 Z", "DefenseShop", shop_requested.emit)
	commands.add_child(shop_button)
	commands.add_child(_button("防线图 M", "DefenseView", view_requested.emit))
	controls.add_child(commands)
	controls.add_child(label("WASD 移动  ·  鼠标转视角  ·  F 支援脉冲", 13, Soft))
	controls.add_child(label("左键选建造位  ·  E 抽取  ·  U 升级  ·  空格开始", 13, Soft))
	controls.add_child(label("按住 Alt 显示光标", 12, Soft))
	movement_meter = _meter(Mint)
	movement_meter.custom_minimum_size.y = 5
	controls.add_child(movement_meter)
	_place(_card(controls), Control.PRESET_BOTTOM_LEFT, Vector2(23, -174), 400)

	var trap := VBoxContainer.new()
	trap.add_theme_constant_override("separation", 7)
	pad_label = label("", 14, Mint)
	trap.add_child(pad_label)
	trap_label = label("", 23, White)
	trap.add_child(trap_label)
	trap_detail = label("", 13, Soft)
	trap_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trap.add_child(trap_detail)
	draw_button = _button("抽取", "DefenseDraw", draw_requested.emit, true)
	trap.add_child(draw_button)
	var manage := HBoxContainer.new()
	manage.add_theme_constant_override("separation", 8)
	upgrade_button = _button("升级", "DefenseUpgrade", upgrade_requested.emit, true)
	sell_button = _button("出售", "DefenseSell", sell_requested.emit)
	for entry in [upgrade_button, sell_button]:
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		manage.add_child(entry)
	trap.add_child(manage)
	_place(_card(trap), Control.PRESET_BOTTOM_RIGHT, Vector2(-302, -213), 279)
	note = label("", 17, White)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_outline_color", Color("#15212b"))
	note.add_theme_constant_override("outline_size", 8)
	_place(note, Control.PRESET_CENTER_BOTTOM, Vector2(-241, -147), 482)
	note.hide()

	var shop := VBoxContainer.new()
	shop.add_theme_constant_override("separation", 8)
	shop.add_child(label("机关商店", 20, Mint))
	for index in 3:
		var offer := _button("", "DefenseOffer%d" % index, bought.emit.bind(index))
		shop.add_child(offer)
		offers.append(offer)
	refresh_button = _button("刷新", "DefenseRefresh", refresh_requested.emit)
	shop.add_child(refresh_button)
	shop.add_child(_button("收起商店", "DefenseCloseShop", shop_requested.emit))
	shop_panel = _card(shop)
	_place(shop_panel, Control.PRESET_CENTER_RIGHT, Vector2(-302, -210), 279)
	shop_panel.hide()

	aim_hint = label("", 13, White)
	aim_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim_hint.add_theme_color_override("font_outline_color", Color("#172c33"))
	aim_hint.add_theme_constant_override("outline_size", 6)
	_place(aim_hint, Control.PRESET_CENTER, Vector2(-106, 15), 212)
	aim_hint.hide()
	_build_map()

	modal = ColorRect.new()
	modal.color = Color("#121e2db5")
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = 365
	menu.add_theme_constant_override("separation", 13)
	menu.add_child(label(nickname, 14, Mint))
	modal_title = label("", 30, White)
	menu.add_child(modal_title)
	modal_detail = label("", 15, Soft)
	modal_detail.custom_minimum_size.y = 51
	modal_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(modal_detail)
	modal_primary = _button("", "DefensePrimary", primary_requested.emit, true)
	menu.add_child(modal_primary)
	menu.add_child(_button(leave, "DefenseExit", leave_requested.emit))
	center.add_child(_card(menu, 24))
	modal.hide()

func _build_map() -> void:
	map_modal = ColorRect.new()
	map_modal.name = "DefenseMapOverlay"
	map_modal.color = Color("#13252bd9")
	map_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(map_modal)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_modal.add_child(center)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	var header := HBoxContainer.new()
	header.add_child(label("星灯堡防线图", 22, White))
	spacer(header)
	header.add_child(_button("关闭 M / Esc", "DefenseCloseMap", view_requested.emit))
	layout.add_child(header)
	tactical_map = TacticalMap.new()
	layout.add_child(tactical_map)
	tactical_map.pad_selected.connect(pad_requested.emit)
	layout.add_child(label("点击编号选择建造位", 13, Soft))
	center.add_child(_card(layout, 16))
	map_modal.hide()

func update_top(wave: int, total: int, state: String, gold: int, energy: int, limit: int, active: int,
		health: Array[int], maximum: int, names: Array) -> void:
	wave_label.text = "第 %d / %d 波" % [wave, total]
	state_label.text = state
	gold_label.text = "%d 金币" % gold
	energy_label.text = "星能 %d / %d" % [energy, limit]
	energy_bar.value = 100.0 * energy / limit
	for i in relay_bars.size():
		relay_bars[i].value = 100.0 * health[i] / maximum
		relay_labels[i].text = "%s  %02d" % [names[i], health[i]]
		relay_labels[i].modulate = Mint if i == active else (Soft if health[i] > 0 else Color("#a57578"))

func empty_pad(index: int, can_buy: bool, cost: int, charged: bool) -> void:
	pad_label.text = "建造位 %02d" % (index + 1)
	trap_label.text = "空闲地块"
	trap_detail.text = "星能已满，下次抽取直接获得二阶机关。" if charged else "从机关池随机抽取并布置。"
	draw_button.text = "E  抽取 · %d 金币" % cost
	draw_button.disabled = not can_buy
	draw_button.show()
	upgrade_button.hide()
	sell_button.hide()

func occupied_pad(index: int, title: String, kind: String, tier: int, cost: int, refund: int, can_upgrade: bool) -> void:
	pad_label.text = "建造位 %02d  ·  %d 阶" % [index + 1, tier]
	trap_label.text = title
	trap_detail.text = kind
	draw_button.hide()
	upgrade_button.text = "U  升级 %d" % cost if tier < 3 else "已满阶"
	upgrade_button.disabled = not can_upgrade
	upgrade_button.show()
	sell_button.text = "出售 +%d" % refund
	sell_button.show()

func show_modal(title: String, details: String, action: String) -> void:
	modal_title.text = title
	modal_detail.text = details
	modal_primary.text = action
	modal.show()
	modal_primary.grab_focus()

func hide_modal() -> void:
	modal_primary.release_focus()
	modal.hide()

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
	var surface := box(Shell, 10, Color("#48616e"))
	surface.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", surface)
	panel.add_child(content)
	return panel

func _meter(fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("background", box(Color("#3b515d"), 3))
	bar.add_theme_stylebox_override("fill", box(fill, 3))
	return bar

func _button(text: String, key: String, handler: Callable, primary := false) -> Button:
	var action := button(text, "", handler, primary)
	action.name = key
	action.custom_minimum_size.y = 36
	action.add_theme_color_override("font_focus_color", Color("#1a2d36") if primary else Mint)
	if not primary:
		action.add_theme_stylebox_override("normal", box(Color("#284354"), 7))
	return action
