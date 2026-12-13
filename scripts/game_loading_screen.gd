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
	var art := TextureRect.new()
	art.name = "LoadingIllustration"
	art.texture = cover if cover != null else preload("res://assets/terrace/terrace-panorama.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(art)

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.60, 0.84, 1.0])
	fade.colors = PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, Color("101d2988"), Color("0c1620ed")])
	var wash := GradientTexture2D.new()
	wash.gradient = fade
	wash.fill_from = Vector2(0.5, 0)
	wash.fill_to = Vector2(0.5, 1)
	var shade := TextureRect.new()
	shade.texture = wash
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(shade)

	_panel = VBoxContainer.new()
	_panel.add_theme_constant_override("separation", 6)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = 34
	_panel.offset_right = -34
	_panel.offset_bottom = -23
	_panel.offset_top = -23
	background.add_child(_panel)
	_panel.add_child(_label(title, 26, Color("fff4dc")))
	var row := HBoxContainer.new()
	_panel.add_child(row)
	_detail = _label("正在准备", 15, Color("e5e9e4"))
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_detail)
	_percent = _label("0%", 17, Color("fff2ca"))
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_percent)

	_meter = ProgressBar.new()
	_meter.name = "LoadingProgress"
	_meter.show_percentage = false
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.add_theme_stylebox_override("background", _style(Color("26313c"), 0))
	_meter.add_theme_stylebox_override("fill", _style(accent.lightened(0.25), 0))
	_meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_meter.offset_top = -6
	background.add_child(_meter)

func begin_reading(detail: String) -> void:
	_meter.indeterminate = true
	_percent.text = "…"
	_detail.text = detail

func update_progress(percent: float, detail: String) -> void:
	_meter.indeterminate = false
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
	_meter.indeterminate = false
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
