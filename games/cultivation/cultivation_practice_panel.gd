extends VBoxContainer

signal mode_requested(mode: String)
signal weapon_requested(slot: int, id: String)
signal skill_requested(slot: int, id: String)
signal reset_requested(action: String)
signal star_requested(form: String)
signal star_confirm_requested
signal rune_requested(rune: String)
signal rune_confirm_requested
signal resume_requested
signal exit_requested

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Practice := preload("res://games/cultivation/cultivation_practice.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")

var _timed: Button
var _sandbox: Button
var _fire: Button
var _mode_note: Label
var _round: Button
var _cooldowns: Button
var _counter: Button
var _sandbox_layout: HFlowContainer
var _fire_card: PanelContainer
var _fire_status: Label
var _weapons: Array[OptionButton] = []
var _skills: Array[OptionButton] = []
var _weapon_ids: Array[String] = []
var _skill_ids: Array[String] = [""]
var _held_label: Label
var _forms: Dictionary[String, Button] = {}
var _form_status: Label
var _confirm: Button
var _runes: Dictionary[String, Button] = {}
var _rune_status: Label
var _rune_confirm: Button
var _stats: Label
var _combo: Label
var _sequence: Label
var _sources_empty: Label
var _sources_scroll: ScrollContainer
var _sources: GridContainer

func setup(state: Dictionary) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_weapon_ids.assign(Data.Equipment.WEAPONS.keys())
	for id: String in Data.SKILLS:
		if Data.SKILLS[id].effect != "passive":
			_skill_ids.append(id)
	_build_modes()
	_build_fire()
	_build_sandbox()
	sync(state)

func sync(state: Dictionary) -> void:
	var sandbox: bool = state.get("mode", "timed") == "sandbox"
	var fire_active := bool(state.get("fire_active", false))
	var free_setup := sandbox and not fire_active
	_timed.visible = not fire_active and str(state.get("practice_location", "")).is_empty()
	_sandbox.set_pressed_no_signal(free_setup)
	_timed.set_pressed_no_signal(not sandbox and not fire_active)
	_fire.visible = fire_active or bool(state.get("fire_available", false))
	_fire.set_pressed_no_signal(fire_active)
	_round.visible = not fire_active
	_cooldowns.visible = free_setup
	_counter.visible = free_setup
	_sandbox_layout.visible = free_setup
	_fire_card.visible = fire_active
	if fire_active:
		_mode_note.text = "打开面板时演练暂停，继续后可接着练。"
		_update_fire_status(state)
	elif sandbox:
		_mode_note.text = "借用法器和术法装配仅在本次试招中生效。设置后关上面板开始练习。"
	else:
		_mode_note.text = "使用实战配装，在 %d 秒内击破三座木靶。" % roundi(Data.PRACTICE_TIME)
	if not free_setup:
		return
	var weapons: Array = state.get("weapon_slots", [])
	var held_slot := int(state.get("active_weapon_slot", -1))
	for index: int in _weapons.size():
		_weapons[index].select(_weapon_ids.find(str(weapons[index])) if index < weapons.size() else -1)
		_weapons[index].tooltip_text = "当前手持" if index == held_slot else "借用并切换到这个栏位"
	var held := str(state.get("held", ""))
	_held_label.text = "当前试用 · %s" % Data.Equipment.weapon(held).name
	var slots: Array = state.get("slots", [])
	for index: int in _skills.size():
		_skills[index].select(maxi(0, _skill_ids.find(str(slots[index]))) if index < slots.size() else 0)
	var preview := Data.FieldArts.normalized_form(state.get("star_form", ""))
	var saved := Data.FieldArts.normalized_form(state.get("saved_star_form", ""))
	for form: String in _forms:
		_forms[form].set_pressed_no_signal(form == preview)
	_form_status.text = "试演形态 %s · 实战形态 %s" % [Data.FieldArts.FORMS[preview].title, Data.FieldArts.FORMS[saved].title]
	_confirm.disabled = not bool(state.get("can_confirm_star", false))
	_update_runes(held, state)
	_update_stats(state.get("stats", {}))

func _build_modes() -> void:
	var mode_row := _flow(self)
	_timed = _button(mode_row, "PracticeModeTimed", "限时挑战", mode_requested.emit.bind("timed"))
	_sandbox = _button(mode_row, "PracticeModeSandbox", "自由试招", mode_requested.emit.bind("sandbox"))
	_fire = _button(mode_row, "PracticeModeFire", "火印演练", _start_fire)
	var group := ButtonGroup.new()
	for option: Button in [_timed, _sandbox, _fire]:
		option.toggle_mode = true
		option.button_group = group
	_round = _button(mode_row, "PracticeResetRound", "重开一轮", reset_requested.emit.bind("round"))
	_cooldowns = _button(mode_row, "PracticeResetCooldowns", "重置冷却", reset_requested.emit.bind("cooldowns"))
	_counter = _button(mode_row, "PracticeCounter", "木人回击", reset_requested.emit.bind("counter"))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	add_child(controls)
	_mode_note = _label(controls, "", 14, UiStyle.MUTED)
	_mode_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button(controls, "PracticeExitButton", "离开试法台", exit_requested.emit)

func _build_fire() -> void:
	var card := _section(self, "燃符打断")
	_fire_card = card.get_parent() as PanelContainer
	_fire_status = _label(card, "", 16, UiStyle.JADE)
	_fire_status.name = "PracticeFireStatus"
	_label(card, "等符纸点燃，靠近符师约 2 米，按 Q 施放临时回风罡。每次火印结束后会自动准备下一次。", 15, UiStyle.PAPER)
	_label(card, "演练不发放战利品，也可在出口按 F 离场。", 14, UiStyle.MUTED)
	var actions := _flow(card)
	_button(actions, "PracticeResumeFire", "继续演练", resume_requested.emit, true)
	_button(actions, "PracticeRestartFire", "重新演练", reset_requested.emit.bind("fire"))

func _start_fire() -> void:
	if not _fire_card.visible:
		reset_requested.emit("fire")

func _update_fire_status(state: Dictionary) -> void:
	var cue := "等待符师燃符"
	match state.get("fire_phase", ""):
		"windup":
			cue = "符纸已燃，可近身打断"
		"impact":
			cue = "火印已落，稍后可再试"
		"interrupted":
			cue = "打断成功，稍后可再试"
	_fire_status.text = "%s · 本轮成功打断 %d 次" % [cue, int(state.get("fire_interrupts", 0))]

func _build_sandbox() -> void:
	_sandbox_layout = _flow(self, 12)
	_sandbox_layout.add_theme_constant_override("v_separation", 12)
	var rack := _section(_sandbox_layout, "借用法器与术法")
	for index: int in Data.WEAPON_KEYS.size():
		var row := _slot_row(rack, OS.get_keycode_string(Data.WEAPON_KEYS[index]))
		var option := _option(row, "PracticeWeapon_%d" % index)
		for id: String in _weapon_ids:
			_add_choice(option, str(Data.Equipment.weapon(id).name), id)
		option.item_selected.connect(_choose_weapon.bind(index))
		_weapons.append(option)
	_held_label = _label(rack, "", 14, UiStyle.JADE)
	var skills_grid := GridContainer.new()
	skills_grid.columns = 2
	skills_grid.add_theme_constant_override("h_separation", 12)
	skills_grid.add_theme_constant_override("v_separation", 6)
	rack.add_child(skills_grid)
	for index: int in Data.SKILL_KEYS.size():
		var row := _slot_row(skills_grid, Data.slot_label(index))
		var option := _option(row, "PracticeSkill_%d" % index)
		option.tooltip_text = "选择另一栏的术法可互换。选择空栏可卸下。"
		for id: String in _skill_ids:
			_add_choice(option, "空栏" if id.is_empty() else str(Data.SKILLS[id].name), id)
		option.item_selected.connect(_choose_skill.bind(index))
		_skills.append(option)
	var review := VBoxContainer.new()
	review.custom_minimum_size.x = 326
	review.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	review.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	review.add_theme_constant_override("separation", 10)
	_sandbox_layout.add_child(review)
	_build_stats(review)
	_build_star_forms(review)
	_build_tide_runes(review)

func _build_stats(parent: Container) -> void:
	var record := _section(parent, "本轮记录")
	_stats = _label(record, "", 16, UiStyle.JADE)
	_stats.name = "PracticeStats"
	_combo = _label(record, "", 14, UiStyle.GOLD)
	_combo.name = "PracticeCombo"
	_combo.tooltip_text = "相邻操作间隔不超过 3 秒时计入同一连段"
	_sequence = _label(record, "", 14, UiStyle.MUTED)
	_sequence.name = "PracticeSequence"
	_sequence.max_lines_visible = 2
	_sequence.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sources_empty = _label(record, "首次施法或普攻开始计时。间隔超过 3 秒，下一次出手另开连段。", 14, UiStyle.MUTED)
	_sources_empty.name = "PracticeSourcesEmpty"
	_sources_scroll = ScrollContainer.new()
	_sources_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	record.add_child(_sources_scroll)
	_sources = GridContainer.new()
	_sources.name = "PracticeSourceTable"
	_sources.columns = 3
	_sources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sources.add_theme_constant_override("h_separation", 9)
	_sources.add_theme_constant_override("v_separation", 5)
	_sources_scroll.add_child(_sources)
	_source_cell("PracticeSourceHeading", "招式", UiStyle.MUTED)
	_source_cell("PracticeRoundHeading", "本轮命中 / 伤害", UiStyle.MUTED, true)
	_source_cell("PracticeComboHeading", "连段命中 / 伤害", UiStyle.MUTED, true)

func _build_star_forms(parent: Container) -> void:
	var card := _section(parent, "星陨法阵")
	var actions := _flow(card)
	var group := ButtonGroup.new()
	for form: String in Data.FieldArts.FORMS:
		var spec: Dictionary = Data.FieldArts.FORMS[form]
		var suffix := "standard" if form.is_empty() else form
		var choice := _button(actions, "PracticeStar_" + suffix, "试演%s" % spec.title, star_requested.emit.bind(form))
		choice.toggle_mode = true
		choice.button_group = group
		choice.tooltip_text = "半径 %s 米 · 每轮伤害为原式的 %d%%" % [String.num(spec.radius, 3), roundi(spec.multiplier * 100.0)]
		_forms[form] = choice
	_form_status = _label(card, "", 14, UiStyle.MUTED)
	_confirm = _button(_flow(card), "PracticeConfirmStar", "确认实战形态", star_confirm_requested.emit, true)

func _build_tide_runes(parent: Container) -> void:
	var card := _section(parent, "潮剑铭纹")
	var actions := _flow(card)
	var group := ButtonGroup.new()
	for id: String in Data.FieldArts.TIDE_RUNES:
		var rune: Dictionary = Data.FieldArts.TIDE_RUNES[id]
		var suffix := "standard" if id.is_empty() else id
		var choice := _button(actions, "PracticePanelRune_" + suffix, "试演%s" % rune.title, rune_requested.emit.bind(id))
		choice.toggle_mode = true
		choice.button_group = group
		choice.tooltip_text = rune.description
		_runes[id] = choice
	_rune_status = _label(card, "", 14, UiStyle.MUTED)
	_rune_status.name = "PracticePanelRuneStatus"
	_rune_confirm = _button(_flow(card), "PracticePanelConfirmRune", "确认刻入实战法器", rune_confirm_requested.emit, true)

func _update_runes(weapon: String, state: Dictionary) -> void:
	var tide := Data.Equipment.accepts_tide_rune(weapon)
	var owned := tide and bool(state.get("tide_rune_owned", false))
	var preview := Data.FieldArts.normalized_tide_rune(state.get("tide_rune", ""))
	var saved := Data.FieldArts.normalized_tide_rune(state.get("saved_tide_rune", ""))
	for id: String in _runes:
		_runes[id].disabled = not tide
		_runes[id].set_pressed_no_signal(tide and id == preview)
	_rune_confirm.disabled = not owned or saved == preview
	if not tide:
		_rune_status.text = "在借用栏选择潮剑，或换持已借用的潮剑。"
		return
	var applied := "实战%s" % Data.FieldArts.TIDE_RUNES[saved].title if owned else "未拥有此法器，试演供本场练习"
	var rune: Dictionary = Data.FieldArts.TIDE_RUNES[preview]
	_rune_status.text = "%s · 试演%s · %s\n%s" % [Data.Equipment.weapon(weapon).name, rune.title, applied, rune.description]

func _choose_weapon(index: int, slot: int) -> void:
	weapon_requested.emit(slot, _weapon_ids[index])

func _choose_skill(index: int, slot: int) -> void:
	skill_requested.emit(slot, _skill_ids[index])

func _update_stats(stats: Dictionary) -> void:
	_stats.text = "%.2f 秒 · %d 次出手 · %d 命中 · %d 伤害" % [float(stats.get("elapsed", 0.0)),
		int(stats.get("casts", 0)), int(stats.get("hits", 0)), roundi(float(stats.get("damage", 0.0)))]
	var combo: Dictionary = stats.get("combo", {})
	_combo.text = "当前连段 · %d 命中 · %d 伤害 · %.2f 秒" % [int(combo.get("hits", 0)),
		roundi(float(combo.get("damage", 0.0))), float(combo.get("elapsed", 0.0))]
	var names := PackedStringArray()
	for id: String in combo.get("sequence", []):
		names.append(Practice.name_of(id))
	_sequence.text = " → ".join(names)
	_sequence.tooltip_text = _sequence.text
	_sequence.visible = not names.is_empty()
	var rows: Dictionary = stats.get("rows", {})
	var combo_rows: Dictionary = combo.get("rows", {})
	_combo.visible = not combo_rows.is_empty()
	_update_sources(rows, combo_rows)

func _update_sources(rows: Dictionary, combo_rows: Dictionary) -> void:
	for cell: Node in _sources.get_children().slice(_sources.columns):
		_sources.remove_child(cell)
		cell.queue_free()
	_sources_empty.visible = rows.is_empty()
	_sources_scroll.visible = not rows.is_empty()
	_sources_scroll.custom_minimum_size.y = minf(132.0, 27.0 + rows.size() * 22.0)
	for source: String in rows:
		var key := source
		if source.begins_with("@"):
			key = "basic_unarmed" if source.length() == 1 else "basic_" + source.substr(1)
		var title := Practice.name_of(source)
		var name_cell := _source_cell("PracticeSource_" + key, title, UiStyle.PAPER)
		name_cell.tooltip_text = title
		name_cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_source_cell("PracticeRound_" + key, _hit_damage(rows[source]), UiStyle.PAPER, true)
		var in_combo := combo_rows.has(source)
		var current := _hit_damage(combo_rows[source]) if in_combo else "—"
		_source_cell("PracticeCombo_" + key, current, UiStyle.GOLD if in_combo else UiStyle.MUTED, true)

func _source_cell(id: String, text: String, color: Color, numeric := false) -> Label:
	var cell := _label(_sources, text, 13, color)
	cell.name = id
	cell.autowrap_mode = TextServer.AUTOWRAP_OFF
	if numeric:
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return cell

static func _hit_damage(row: Dictionary) -> String:
	return "%d / %d" % [int(row.get("hits", 0)), roundi(float(row.get("damage", 0.0)))]

func _section(parent: Container, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 326
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.SURFACE))
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	panel.add_child(body)
	_label(body, title, 17, UiStyle.PAPER)
	return body

func _flow(parent: Container, gap := 8) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", gap)
	flow.add_theme_constant_override("v_separation", 6)
	parent.add_child(flow)
	return flow

func _slot_row(parent: Container, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 7)
	parent.add_child(row)
	var caption := _label(row, key, 14, UiStyle.GOLD)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.custom_minimum_size.x = 17
	return row

func _option(parent: Container, id: String) -> OptionButton:
	var option := OptionButton.new()
	option.name = id
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size = Vector2(112, 34)
	option.get_popup().max_size = Vector2i(0, 345)
	UiStyle.button_skin(option)
	parent.add_child(option)
	return option

func _add_choice(option: OptionButton, caption: String, id: String) -> void:
	option.add_item(caption)
	option.set_item_metadata(option.item_count - 1, id)

func _button(parent: Container, id: String, caption: String, action: Callable, filled := false) -> Button:
	var control := Button.new()
	control.name = id
	control.text = caption
	control.custom_minimum_size.y = 34
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiStyle.button_skin(control, filled)
	control.pressed.connect(action)
	parent.add_child(control)
	return control

func _label(parent: Container, text: String, points: int, tint: Color) -> Label:
	var line := Label.new()
	line.text = text
	line.add_theme_font_size_override("font_size", points)
	line.add_theme_color_override("font_color", tint)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)
	return line
