extends VBoxContainer

signal option_requested(option: String, value: Variant)
signal preview_requested
signal help_requested
signal party_requested
signal exit_requested

const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Settings := preload("res://games/cultivation/cultivation_settings.gd")

var _pages := VBoxContainer.new()
var _navigation := VBoxContainer.new()
var _sections: Dictionary = {}
var _picks: Dictionary = {}
var _saved: Dictionary = {}
var _draft: Dictionary = {}
var _apply: Button
var _status: Label
var _display_available := true
var _look_speed: HSlider
var _look_value: Label
var _volume: HSlider
var _volume_value: Label
var _volume_dragging := false
var _options: Dictionary = {}

func setup(values: Dictionary, display_available: bool) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	var split := HBoxContainer.new()
	add_child(split)
	_navigation.custom_minimum_size.x = 115
	split.add_child(_navigation)
	_label(_navigation, "设置分类", 13, UiStyle.GOLD)
	_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_pages)
	_build_display()
	_build_sound()
	var controls := _section("操作")
	var row := _row(controls, "镜头灵敏度")
	_look_speed = HSlider.new()
	_look_speed.name = "LookSensitivity"
	_look_speed.min_value = 25
	_look_speed.max_value = 200
	_look_speed.step = 1
	_look_speed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_look_speed)
	_look_value = _label(row, "", 14, UiStyle.JADE)
	_look_speed.value_changed.connect(func(value: float):
		_draft.sensitivity = roundi(value)
		_render_values())
	_add_options(controls, "垂直视角", "invert_y", [false, true], ["默认", "反转"], ["LookNormal", "LookInverted"])
	var keys := _section("快捷键")
	for line: String in ["WASD  移动       Shift  奔跑", "鼠标  转向        Alt  显示光标", "空格  跳跃        F  交互", "Q / E / R / 1–4  施放术法", "M  地图    L  任务    B  背包    K  术法", "H  商城    G  秘境    P  同游    F1  帮助"]:
		_label(keys, line, 14, UiStyle.PAPER)
	var actions := _flow(self)
	_button(actions, "SettingsHelpButton", "游戏帮助  F1", help_requested.emit)
	_button(actions, "SettingsPartyButton", "联机房间  P", party_requested.emit)
	_button(actions, "CultivationExitButton", "返回大厅", exit_requested.emit)
	var footer := HBoxContainer.new()
	add_child(footer)
	_status = _label(footer, "", 13, UiStyle.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(footer, "SettingsDefaults", "恢复默认", func():
		_draft = Settings.DEFAULTS.duplicate()
		if not _display_available:
			_draft.fullscreen = _saved.fullscreen
		_render_values())
	_apply = _button(footer, "SettingsApply", "应用设置", _apply_changes)
	UiStyle.button_skin(_apply, true)
	_select_section("音频")
	sync(values, display_available)

func _apply_changes() -> void:
	var requested := _draft.duplicate()
	for option: String in requested:
		if requested[option] != _saved[option]:
			option_requested.emit(option, requested[option])

func _select_section(title: String) -> void:
	for key: String in _sections:
		_sections[key].visible = key == title
		_picks[key].set_pressed_no_signal(key == title)

func sync(values: Dictionary, display_available: bool) -> void:
	_display_available = display_available
	for option: String in Settings.DEFAULTS:
		var stored: Variant = values.get(option, Settings.DEFAULTS[option])
		if not _draft.has(option) or _draft[option] == _saved.get(option):
			_draft[option] = stored
		_saved[option] = stored
	_render_values()

func _render_values() -> void:
	_look_speed.set_value_no_signal(_draft.sensitivity)
	_look_value.text = "%d%%" % _draft.sensitivity
	_apply.disabled = _draft == _saved
	_status.text = "设置已保存" if _apply.disabled else "有未应用的更改"
	if not _volume_dragging:
		_volume.set_value_no_signal(clampi(int(_draft.volume), 0, 100))
	_volume_value.text = "%d%%" % roundi(_volume.value)
	for option: String in _options:
		var selected: Variant = _draft[option]
		for value: Variant in _options[option]:
			var control: Button = _options[option][value]
			control.set_pressed_no_signal(value == selected)
			if option == "fullscreen":
				control.disabled = not _display_available
				control.tooltip_text = "在独立游戏窗口中切换显示模式" if control.disabled else ""
				var frame := UiStyle.JADE.darkened(0.3) if value == selected else Color("384239")
				control.add_theme_stylebox_override("disabled", UiStyle.surface(Color("19221f"), frame, 4))

func _build_sound() -> void:
	var section := _section("音频")
	var row := _row(section, "总音量")
	_volume = HSlider.new()
	_volume.name = "SettingsVolume"
	_volume.min_value = 0.0
	_volume.max_value = 100.0
	_volume.step = 1.0
	_volume.custom_minimum_size = Vector2(75, 34)
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_volume.tooltip_text = "调整总音量"
	_volume.add_theme_stylebox_override("slider", UiStyle.surface(Color("34433a"), Color.TRANSPARENT, 2, Vector2(0, 2)))
	_volume.add_theme_stylebox_override("grabber_area", UiStyle.surface(UiStyle.JADE, Color.TRANSPARENT, 2, Vector2(0, 2)))
	_volume.add_theme_stylebox_override("grabber_area_highlight", UiStyle.surface(UiStyle.JADE.lightened(0.12), Color.TRANSPARENT, 2, Vector2(0, 2)))
	row.add_child(_volume)
	_volume_value = _label(row, "", 15, UiStyle.JADE)
	_volume_value.name = "SettingsVolumeValue"
	_volume_value.custom_minimum_size.x = 46
	_volume_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(row, "SettingsListenButton", "试听", preview_requested.emit)
	_volume.value_changed.connect(_volume_changed)
	_volume.drag_started.connect(func(): _volume_dragging = true)
	_volume.drag_ended.connect(func(_changed: bool): _volume_dragging = false)

func _volume_changed(value: float) -> void:
	var percent := roundi(value)
	_volume_value.text = "%d%%" % percent
	_draft.volume = percent
	_render_values()

func _build_display() -> void:
	var section := _section("画面")
	_add_options(section, "显示模式", "fullscreen", [false, true], ["窗口", "全屏"], ["SettingsWindowed", "SettingsFullscreen"])
	_add_options(section, "3D 渲染比例", "render_scale", Settings.SCALES, ["70%", "85%", "100%"],
		["SettingsRenderScale_70", "SettingsRenderScale_85", "SettingsRenderScale_100"])
	_add_options(section, "帧率上限", "fps_limit", Settings.FPS_LIMITS, ["30 FPS", "60 FPS", "120 FPS"],
		["SettingsFPS_30", "SettingsFPS_60", "SettingsFPS_120"])

func _add_options(parent: Container, label_text: String, option: String, values: Array, captions: Array, names: Array) -> void:
	var row := _row(parent, label_text)
	var controls := _flow(row)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	var choices := {}
	var active_style := UiStyle.surface(Color("2d4438"), UiStyle.JADE, 4)
	for index: int in values.size():
		var value: Variant = values[index]
		var choice := _button(controls, names[index], captions[index], func():
			_draft[option] = value
			_render_values())
		choice.custom_minimum_size.x = 76
		choice.toggle_mode = true
		choice.button_group = group
		choice.add_theme_stylebox_override("pressed", active_style)
		choice.add_theme_stylebox_override("hover_pressed", active_style)
		choice.add_theme_color_override("font_pressed_color", UiStyle.JADE)
		choice.add_theme_color_override("font_hover_pressed_color", UiStyle.JADE)
		choices[value] = choice
	_options[option] = choices

func _section(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.SURFACE))
	_pages.add_child(panel)
	_sections[title] = panel
	var pick := _button(_navigation, "SettingsTab" + title, title, _select_section.bind(title))
	pick.toggle_mode = true
	_picks[title] = pick
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)
	_label(content, title, 18, UiStyle.PAPER)
	return content

func _row(parent: Container, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var caption := _label(row, title, 14, UiStyle.MUTED)
	caption.custom_minimum_size.x = 105
	return row

func _flow(parent: Container) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	parent.add_child(flow)
	return flow

func _button(parent: Container, id: String, caption: String, action: Callable) -> Button:
	var control := Button.new()
	control.name = id
	control.text = caption
	control.custom_minimum_size.y = 34
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiStyle.button_skin(control)
	control.pressed.connect(action)
	parent.add_child(control)
	return control

func _label(parent: Container, text: String, size_px: int, tint: Color) -> Label:
	var value := Label.new()
	value.text = text
	value.add_theme_font_size_override("font_size", size_px)
	value.add_theme_color_override("font_color", tint)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(value)
	return value
