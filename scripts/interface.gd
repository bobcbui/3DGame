extends Control

const INK := Color("f3ead8")
const MUTED := Color("aab9cc")
const ACCENT := Color("d9bf89")
const LINE := Color("405372")

func _build_theme() -> void:
	var t := Theme.new()
	t.default_font = load("res://assets/ui_font.ttc")
	t.default_font_size = 14
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", ACCENT)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_constant("outline_size", "Label", 0)
	t.set_constant("h_separation", "Button", 9)
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state_name, "Button", box(Color.TRANSPARENT))
	for entry in [["slider", Color("3d506d")], ["grabber_area", ACCENT], ["grabber_area_highlight", ACCENT.lightened(0.15)]]:
		var track := box(entry[1], 3)
		track.content_margin_top = 2
		track.content_margin_bottom = 2
		track.content_margin_left = 0
		track.content_margin_right = 0
		t.set_stylebox(entry[0], "HSlider", track)
	t.set_icon("grabber", "HSlider", _knob())
	t.set_icon("grabber_highlight", "HSlider", _knob())
	t.set_constant("grabber_offset", "HSlider", 0)
	t.set_stylebox("normal", "LineEdit", box(Color("243752"), 8, Color("405372")))
	t.set_stylebox("focus", "LineEdit", box(Color("2b415f"), 8, ACCENT))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_constant("minimum_grab_thickness", "VScrollBar", 4)
	t.set_stylebox("panel", "AcceptDialog", box(Color("1b2c46"), 14, LINE))
	t.set_stylebox("panel", "PopupPanel", box(Color("1b2c46"), 12, LINE))
	var window_border := box(Color("1b2c46"), 14, LINE)
	window_border.content_margin_top = 38
	window_border.content_margin_bottom = 16
	window_border.content_margin_left = 18
	window_border.content_margin_right = 18
	t.set_stylebox("embedded_border", "Window", window_border)
	t.set_stylebox("embedded_unfocused_border", "Window", window_border)
	t.set_color("title_color", "Window", INK)
	t.set_color("title_outline_modulate", "Window", Color.TRANSPARENT)
	t.set_color("close_pressed_color", "Window", ACCENT)
	t.set_color("close_hover_color", "Window", ACCENT)
	theme = t

func box(color: Color, radius: int = 10, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_border_width_all(1 if border.a > 0 else 0)
	b.border_color = border
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = 10
	b.content_margin_bottom = 10
	return b

func _knob() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><circle cx="10" cy="10" r="8" fill="white" stroke="#d9bf89" stroke-width="2.5"/><circle cx="10" cy="10" r="2.5" fill="#d9bf89"/></svg>')
	return ImageTexture.create_from_image(image)

func icon(kind: String, color: Color = INK, pixels: int = 22) -> ImageTexture:
	var paths := {
		"face": '<path d="M7 4Q12 1 17 4L18 12Q17 19 12 21Q7 19 6 12Z"/><path d="M8 10h1m6 0h1m-6 6q2 1 4 0"/>',
		"eye": '<path d="M2 12Q12 0 22 12Q12 24 2 12Z"/><circle cx="12" cy="12" r="4"/>',
		"nose": '<path d="m11 3-3 11q3 2 6 0M5 19q7 4 14 0"/>',
		"hair": '<path d="M4 20V10Q4 2 12 2t8 8v10M4 12q6-2 7-8 2 7 9 8M7 13v6m10-6v6"/>',
		"makeup": '<path d="m5 20 6-9 4 3-6 8ZM11 11l3-7q3-4 5-1t-1 6l-3 5M4 3v4M2 5h4"/>',
		"dice": '<rect x="4" y="4" width="16" height="16" rx="4" transform="rotate(12 12 12)"/><path d="M8 8h.1M16 8h.1M12 12h.1M8 16h.1M16 16h.1" stroke-width="2.8"/>',
		"undo": '<path d="M8 5 3 10l5 5M3 10h11q7 0 7 6t-7 5"/>',
		"redo": '<path d="m16 5 5 5-5 5m5-5H10q-7 0-7 6t7 5"/>',
		"reset": '<path d="M4 8a9 9 0 1 1-1 7M4 2v6h6"/>',
		"save": '<path d="M5 3h13l3 3v15H3V3ZM7 3v7h10V3M7 21v-7h10v7"/>',
		"rotate": '<path d="M4 9q-4 6 8 7t8-7M4 4v5h5M7 19h10"/>',
		"zoom": '<circle cx="10" cy="10" r="6"/><path d="m15 15 6 6M7 10h6m-3-3v6"/>',
		"frame": '<path d="M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6"/>',
		"camera": '<path d="m8 5 2-3h4l2 3h5v15H3V5Z"/><circle cx="12" cy="12" r="4"/>',
		"check": '<path d="m5 12 5 5L20 6"/>',
		"chevron": '<path d="m9 5 7 7-7 7"/>',
		"folder": '<path d="M3 6h7l2 3h9v12H3ZM3 6V3h7l2 3h9v3"/>',
		"spark": '<path d="m12 2 3 7 7 3-7 3-3 7-3-7-7-3 7-3ZM20 2v4m-2-2h4"/>',
		"sun": '<circle cx="12" cy="12" r="4"/><path d="M12 1v3m0 16v3M1 12h3m16 0h3M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2"/>'
	}
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><g fill="none" stroke="#%s" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % [pixels, pixels, color.to_html(false), paths.get(kind, paths.spark)]
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)

func label(text: String, font_size: int = 14, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func display_label(text: String, font_size: int, color: Color = INK) -> Label:
	var l := label(text, font_size, color)
	l.add_theme_font_override("font", load("res://assets/display.ttf"))
	return l

func button(text: String, kind: String = "", action: Callable = Callable(), filled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not kind.is_empty():
		b.icon = icon(kind, Color.WHITE if filled else INK, 18)
	if filled:
		b.add_theme_stylebox_override("normal", box(ACCENT, 9))
		b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.12), 9))
		b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.12), 9))
		b.icon = icon(kind, Color("182b45"), 18) if not kind.is_empty() else null
		b.add_theme_color_override("font_color", Color("182b45"))
		b.add_theme_color_override("font_hover_color", Color("182b45"))
		b.add_theme_color_override("font_pressed_color", Color("182b45"))
	else:
		b.add_theme_stylebox_override("hover", box(Color("334b69"), 9))
		b.add_theme_stylebox_override("pressed", box(Color("3a526e"), 9))
	if action.is_valid():
		b.pressed.connect(action)
	return b

func spacer(parent: Node, horizontal: bool = true) -> Control:
	var c := Control.new()
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

func margin(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m

func rule() -> HSeparator:
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = LINE
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	return line

func add_backdrop() -> void:
	var background := ColorRect.new()
	background.color = Color("12243d")
	var background_mat := ShaderMaterial.new()
	background_mat.shader = load("res://assets/celestial_background.gdshader")
	background.material = background_mat
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
