extends VBoxContainer

signal option_requested(option: String, value: Variant)
signal preview_requested
signal help_requested
signal party_requested
signal exit_requested

const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Settings := preload("res://games/cultivation/cultivation_settings.gd")

var _volume: HSlider
var _volume_value: Label
var _volume_dragging := false
var _options: Dictionary = {}

func setup(values: Dictionary, display_available: bool) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_sound()
	_build_display()
	var actions := _flow(self)
	_button(actions, "SettingsHelpButton", "游戏帮助  F1", help_requested.emit)
	_button(actions, "SettingsPartyButton", "联机房间  P", party_requested.emit)
	_button(actions, "CultivationExitButton", "返回大厅", exit_requested.emit)
	sync(values, display_available)

func sync(values: Dictionary, display_available: bool) -> void:
	if not _volume_dragging:
		_volume.set_value_no_signal(clampi(int(values.get("volume", Settings.DEFAULTS.volume)), 0, 100))
	_volume_value.text = "%d%%" % roundi(_volume.value)
	for option: String in _options:
		var selected: Variant = values.get(option, Settings.DEFAULTS[option])
		for value: Variant in _options[option]:
			var control: Button = _options[option][value]
			control.set_pressed_no_signal(value == selected)
			if option == "fullscreen":
				control.disabled = not display_available
				control.tooltip_text = "在独立游戏窗口中切换显示模式" if control.disabled else ""
				var frame := UiStyle.JADE.darkened(0.3) if value == selected else Color("384239")
				control.add_theme_stylebox_override("disabled", UiStyle.surface(Color("19221f"), frame, 4))

func _build_sound() -> void:
	var section := _section("声音")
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
	option_requested.emit("volume", percent)

func _build_display() -> void:
	var section := _section("显示")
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
		var choice := _button(controls, names[index], captions[index], option_requested.emit.bind(option, value))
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
	add_child(panel)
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
