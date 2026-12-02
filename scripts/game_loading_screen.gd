extends CanvasLayer

signal dismissed

const FONT := preload("res://assets/ui_font.ttc")

var _detail: Label
var _percent: Label
var _meter: ProgressBar
var _panel: VBoxContainer
var _failed := false

func build(title: String, cover: Texture2D = null, accent := Color("a5cfbc")) -> void:
	name = "GameLoading"
	layer = 100
	var background := ColorRect.new()
	background.color = Color("101b24")
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	if cover != null:
		var art := TextureRect.new()
		art.texture = cover
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate = Color(0.35, 0.40, 0.43)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		background.add_child(art)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(center)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.x = 532
	var surface := _style(Color("111d25f7"), 9)
	surface.set_border_width_all(1)
	surface.border_color = accent.darkened(0.58)
	surface.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", surface)
	center.add_child(card)

	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 13)
	card.add_child(_panel)
	_panel.add_child(_label(title, 27, Color("f2ebdf")))
	var row := HBoxContainer.new()
	_panel.add_child(row)
	_detail = _label("正在准备", 15, Color("c1ccc9"))
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_detail)
	_percent = _label("0%", 15, accent)
	_percent.custom_minimum_size.x = 50
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_percent)
	_meter = ProgressBar.new()
	_meter.name = "LoadingProgress"
	_meter.custom_minimum_size.y = 8
	_meter.show_percentage = false
	_meter.add_theme_stylebox_override("background", _style(Color("2a3a44"), 4))
	_meter.add_theme_stylebox_override("fill", _style(accent, 4))
	_panel.add_child(_meter)

func update_progress(percent: float, detail: String) -> void:
	_meter.value = maxf(_meter.value, clampf(percent, 0, 100))
	_percent.text = "%d%%" % int(_meter.value)
	_detail.text = detail

func stage(percent: float, detail: String) -> void:
	update_progress(percent, detail)
	await wait_for_paint()

func wait_for_paint() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw

func fail(message: String) -> void:
	_failed = true
	_detail.text = message
	_percent.hide()
	_meter.hide()
	var button := Button.new()
	button.text = "返回大厅"
	button.add_theme_font_override("font", FONT)
	button.custom_minimum_size.y = 36
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.pressed.connect(dismissed.emit)
	_panel.add_child(button)
	button.grab_focus()

func _input(event: InputEvent) -> void:
	if visible and not _failed and (event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

static func _label(caption: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	return label

static func _style(tint: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	return style
