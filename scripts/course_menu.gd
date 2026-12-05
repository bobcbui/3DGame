extends "res://scripts/interface.gd"
## Shared start, pause and result panel for the two timed courses.

signal confirmed
signal leave_requested

var primary: Button
var heading: Label
var details: Label
var _keys: GridContainer

func build(game_title: String, nickname: String, leave: String, prefix: String, surface: Color, accent: Color, bindings: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.72, 1.0])
	gradient.colors = PackedColorArray([Color(surface, 0.73), Color(surface, 0.40), Color(surface, 0.04), Color(surface, 0.04)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2.RIGHT
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var dock := HBoxContainer.new()
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.offset_left = 40
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := box(Color(surface, 0.96), 15, surface.lightened(0.22))
	style.set_content_margin_all(24)
	style.border_width_left = 4
	style.border_color = accent.darkened(0.24)
	card.add_theme_stylebox_override("panel", style)
	dock.add_child(card)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 320
	column.add_theme_constant_override("separation", 11)
	card.add_child(column)
	var byline := HBoxContainer.new()
	byline.add_child(label(game_title, 18, accent))
	spacer(byline)
	var driver := label(nickname, 15, Color("e0dce1"))
	driver.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	driver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	driver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	byline.add_child(driver)
	column.add_child(byline)
	heading = label("", 39, Color("fff9ee"))
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(heading)
	details = label("", 17, Color("e5e7e4"))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(details)
	_keys = GridContainer.new()
	_keys.columns = 2
	_keys.add_theme_constant_override("h_separation", 16)
	_keys.add_theme_constant_override("v_separation", 7)
	for key: String in bindings:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var keycap := PanelContainer.new()
		var cap_style := box(surface.lightened(0.14), 5, surface.lightened(0.31))
		cap_style.content_margin_top = 1
		cap_style.content_margin_bottom = 2
		keycap.add_theme_stylebox_override("panel", cap_style)
		keycap.custom_minimum_size.x = 60
		var key_text := label(key, 15, accent)
		key_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		keycap.add_child(key_text)
		row.add_child(keycap)
		row.add_child(label(str(bindings[key]), 16, Color("fff4e4")))
		_keys.add_child(row)
	column.add_child(_keys)
	primary = button("", "", confirmed.emit, true)
	primary.name = prefix + "Primary"
	primary.custom_minimum_size.y = 48
	primary.add_theme_font_size_override("font_size", 20)
	for state: String in ["normal", "hover", "pressed"]:
		var tint := accent if state == "normal" else (accent.lightened(0.12) if state == "hover" else accent.darkened(0.11))
		primary.add_theme_stylebox_override(state, box(tint, 8))
	for state: String in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		primary.add_theme_color_override(state, Color("18282d"))
	column.add_child(primary)
	var back := button(leave, "", leave_requested.emit)
	back.name = prefix + "Exit"
	column.add_child(back)
	hide()

func present(title: String, summary: String, action: String, show_bindings := true) -> void:
	heading.text = title
	details.text = summary
	primary.text = action
	_keys.visible = show_bindings
	show()
	primary.grab_focus()

func dismiss() -> void:
	primary.release_focus()
	hide()

