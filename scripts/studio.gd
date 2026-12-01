extends Control

const Avatar = preload("res://scripts/rigged_avatar.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const INK := Color("f3ead8")
const MUTED := Color("aab9cc")
const ACCENT := Color("d9bf89")
const LINE := Color("405372")
const CATEGORIES := [
	["face", "脸型轮廓", "FACE & CONTOUR"],
	["eye", "眼睛眉毛", "EYES & BROWS"],
	["nose", "鼻子嘴唇", "NOSE & LIPS"],
	["hair", "发型设计", "HAIR STYLING"],
	["makeup", "妆容服饰", "FINISHING TOUCHES"]
]
const PRESETS := [
	["晴岚", "DAYBREAK", "#e7d3a7", "#729dce", "#f9dacb"],
	["樱时", "SAKURA", "#d3a0ad", "#a76c8d", "#fce0d3"],
	["栗风", "CHESTNUT", "#8b685d", "#ad8954", "#f4cfb6"],
	["霜蓝", "FROST", "#94acbe", "#697fbe", "#f9ded4"],
	["墨夜", "MIDNIGHT", "#514e68", "#a285bf", "#efd0c3"]
]
const CATEGORY_KEYS := [
	["face_width", "face_length", "jaw", "chin", "skin_color"],
	["eye_size", "eye_space", "eye_tilt", "eye_height", "brow", "eye_color"],
	["nose_height", "nose_size", "mouth_width", "smile"],
	["hair_length", "hair_volume", "bangs", "hair_color"],
	["blush", "outfit_color"]
]

var data: Dictionary = Avatar.defaults()
var avatar: MorphAvatar
var camera: Camera3D
var viewport: SubViewport
var stage: SubViewportContainer
var category := 0
var side_buttons: Array[Button] = []
var preset_buttons: Array[Button] = []
var parameters: VBoxContainer
var panel_host: VBoxContainer
var category_panels: Dictionary[int, VBoxContainer] = {}
var panel_values := {}
var toast_label: Label
var toast_panel: PanelContainer
var name_field: LineEdit
var status_label: Label
var category_heading: Label
var preset_tag: Label
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var slider_active := false
var dragging := false
var target_rotation := -0.12
var target_zoom := 3.8
var target_focus := 3.12
var view_mode := 0
var auto_rotate := false
var elapsed := 0.0
var portrait_mode := false
var toast_timer: Timer
var saved_dialog: AcceptDialog
var dirty := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	get_window().title = "MORPH · 星霁旅人塑形"
	rng.randomize()
	_build_theme()
	_build_ui()
	_build_world()
	_rebuild_parameters()
	avatar.build(data)
	set_process(true)
	if "--smoke-test" in OS.get_cmdline_user_args():
		call_deferred("_smoke_test")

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

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("12243d")
	var background_mat := ShaderMaterial.new()
	background_mat.shader = load("res://assets/celestial_background.gdshader")
	background.material = background_mat
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	_build_header(root)
	root.add_child(rule())
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 26)
	var content := margin(columns, 28, 25, 28, 20)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content)
	_build_sidebar(columns)
	_build_center(columns)
	_build_parameters_panel(columns)
	_build_footer(root)
	_build_toast()
	saved_dialog = AcceptDialog.new()
	saved_dialog.title = "我的角色 · 本地存档"
	saved_dialog.min_size = Vector2i(500, 240)
	saved_dialog.ok_button_text = "关闭"
	add_child(saved_dialog)

func _build_header(root: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 82
	row.add_theme_constant_override("separation", 20)
	root.add_child(margin(row, 32, 0, 30, 0))
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icon.svg")
	logo.custom_minimum_size = Vector2(38, 38)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(logo)
	var brand := VBoxContainer.new()
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	brand.add_theme_constant_override("separation", 0)
	brand.add_child(display_label("M O R P H", 22))
	brand.add_child(label("星 霁 · 旅 人 塑 形", 10, MUTED))
	row.add_child(brand)
	var nav := button("角色创作")
	nav.add_theme_color_override("font_color", ACCENT)
	nav.custom_minimum_size.x = 112
	row.add_child(margin(nav, 38, 18, 0, 18))
	row.add_child(button("我的角色", "", _open_library))
	row.add_child(button("进入场景", "spark", _enter_world))
	spacer(row)
	var engine := label("✦  CEL SHADING / GODOT 4.7", 11, Color("b4c6d5"))
	row.add_child(engine)
	row.add_child(margin(button("", "undo", _undo), 12, 18, 0, 18))
	row.add_child(button("保存角色", "save", _save_character, true))

func _build_sidebar(columns: HBoxContainer) -> void:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 212
	side.add_theme_constant_override("separation", 10)
	columns.add_child(side)
	side.add_child(display_label("A NEW JOURNEY BEGINS", 10, MUTED))
	side.add_child(margin(label("旅途，从你开始", 21), 0, 8, 0, 0))
	side.add_child(label("以星辰为引，塑造你的旅人。", 12, MUTED))
	side.add_child(margin(rule(), 0, 14, 0, 10))
	for i in CATEGORIES.size():
		var b := button("", "", _select_category.bind(i))
		b.custom_minimum_size = Vector2(212, 70)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 14)
		var symbol := TextureRect.new()
		symbol.texture = icon(CATEGORIES[i][0], ACCENT, 25)
		symbol.custom_minimum_size = Vector2(25, 25)
		symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(symbol)
		var text := VBoxContainer.new()
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_theme_constant_override("separation", 4)
		text.add_child(label(CATEGORIES[i][1], 15))
		text.add_child(display_label(CATEGORIES[i][2], 9, MUTED))
		row.add_child(text)
		var overlay := margin(row, 17, 0, 12, 0)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(overlay)
		side.add_child(b)
		side_buttons.append(b)
	spacer(side, false)
	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override("panel", box(Color("1c304b"), 14))
	var tips := VBoxContainer.new()
	tips.add_theme_constant_override("separation", 12)
	tips.add_child(margin(label("✦  灵感从这里开始", 14, ACCENT), 2, 3, 0, 0))
	var copy := label("选择一款预设，\n再用细节讲述你的故事。", 12, Color("aab9cc"))
	copy.add_theme_constant_override("line_spacing", 7)
	tips.add_child(copy)
	tips.add_child(button("随机灵感", "dice", _randomize_character))
	tip.add_child(tips)
	side.add_child(tip)
	side.add_child(margin(label("本地创作 · 自由定制", 11, MUTED), 12, 9, 0, 7))

func _build_center(columns: HBoxContainer) -> void:
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 12)
	columns.add_child(center)
	var title_row := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 4)
	titles.add_child(display_label("✦  THE STARBOUND ATELIER", 10, MUTED))
	var name_row := HBoxContainer.new()
	name_row.add_child(label("与你，在此相遇。", 25))
	titles.add_child(name_row)
	title_row.add_child(titles)
	spacer(title_row)
	var badge := label("  LIVE  ●  ", 10, ACCENT)
	badge.add_theme_stylebox_override("normal", box(Color("2a405b"), 8))
	title_row.add_child(badge)
	center.add_child(margin(title_row, 12, 0, 12, 0))
	var scene_area := Control.new()
	scene_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_area.custom_minimum_size.y = 435
	center.add_child(scene_area)
	var grid := Control.new()
	grid.set_script(Backdrop)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene_area.add_child(grid)
	stage = SubViewportContainer.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.stretch = true
	stage.mouse_default_cursor_shape = Control.CURSOR_DRAG
	stage.gui_input.connect(_preview_input)
	scene_area.add_child(stage)
	viewport = SubViewport.new()
	viewport.size = Vector2i(700, 650)
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.add_child(viewport)
	var serial := VBoxContainer.new()
	serial.position = Vector2(14, 34)
	serial.add_child(display_label("01 / ORIGINAL", 10, MUTED))
	preset_tag = label("晴岚 · 灵感原型", 11, MUTED)
	serial.add_child(preset_tag)
	serial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene_area.add_child(serial)
	var tool_column := VBoxContainer.new()
	tool_column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	tool_column.position = Vector2(-48, -83)
	tool_column.add_theme_constant_override("separation", 9)
	for item in [["frame", "半身 / 面部 / 全身", _toggle_portrait], ["rotate", "自动旋转", _toggle_rotate], ["camera", "保存透明角色截图", _capture_portrait]]:
		var b := button("", item[0], item[2])
		b.custom_minimum_size = Vector2(40, 40)
		b.add_theme_stylebox_override("normal", box(Color("263e58"), 12, LINE))
		b.tooltip_text = item[1]
		tool_column.add_child(b)
	scene_area.add_child(tool_column)
	var bottom_overlay := VBoxContainer.new()
	bottom_overlay.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_overlay.offset_top = -58
	bottom_overlay.add_theme_constant_override("separation", 9)
	var hint := label("↔  拖动旋转     ·     滚轮缩放", 11, MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_overlay.add_child(hint)
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 4)
	controls.add_child(button("正面", "", _set_view.bind(0.0)))
	controls.add_child(button("侧面", "", _set_view.bind(-PI / 2)))
	controls.add_child(button("背面", "", _set_view.bind(PI)))
	bottom_overlay.add_child(controls)
	scene_area.add_child(bottom_overlay)
	_build_presets(center)

func _build_presets(center: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_child(label("从一份灵感开始", 14))
	row.add_child(margin(display_label("PRESETS", 10, MUTED), 6, 0, 0, 0))
	spacer(row)
	row.add_child(label("05 种初始风格", 11, MUTED))
	center.add_child(margin(row, 8, 0, 8, 1))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 10)
	center.add_child(cards)
	for i in PRESETS.size():
		var b := button("", "", _apply_preset.bind(i))
		b.custom_minimum_size = Vector2(99, 116)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 5)
		var portrait := TextureRect.new()
		portrait.texture = _mini_portrait(PRESETS[i][2], PRESETS[i][3])
		portrait.custom_minimum_size = Vector2(54, 54)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		col.add_child(portrait)
		var name_l := label(PRESETS[i][0], 12)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(name_l)
		var en := display_label(PRESETS[i][1], 8, MUTED)
		en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(en)
		var m := margin(col, 6, 6, 6, 6)
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		cards.add_child(b)
		preset_buttons.append(b)
	_refresh_selection()

func _mini_portrait(hair_color: String, eye_color: String) -> Texture2D:
	for i in PRESETS.size():
		var portrait_path := "res://assets/presets/%d.png" % i
		if PRESETS[i][2] == hair_color and ResourceLoader.exists(portrait_path):
			return load(portrait_path)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><circle cx="40" cy="40" r="38" fill="#29445e"/><path d="M15 72V34Q15 8 40 8t25 26v38Z" fill="%s"/><path d="M17 80q0-24 23-24t23 24" fill="#51495e"/><path d="M33 54h14v12l-7 5-7-5" fill="#f5d3c0"/><path d="M21 33q0-18 19-18t19 18v9q-1 19-19 22-18-3-19-22Z" fill="#faddcb"/><path d="M18 38Q15 12 39 12q30-1 24 31L51 30 42 21q-5 17-24 17" fill="%s"/><path d="M26 41q6-5 10 0m8 0q6-5 10 0" fill="none" stroke="#544355" stroke-width="2.5"/><ellipse cx="31" cy="43" rx="3" ry="4" fill="%s"/><ellipse cx="49" cy="43" rx="3" ry="4" fill="%s"/><path d="M36 54q4 3 8 0" fill="none" stroke="#b58083"/></svg>' % [hair_color, hair_color, eye_color, eye_color]
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)

func _build_parameters_panel(columns: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 318
	panel.add_theme_stylebox_override("panel", box(Color("1b2c46"), 18, Color("405372")))
	columns.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 15)
	panel.add_child(margin(body, 9, 8, 9, 7))
	var title_row := HBoxContainer.new()
	category_heading = label("脸型轮廓", 20)
	title_row.add_child(category_heading)
	spacer(title_row)
	var reset_part := button("", "reset", _reset_category)
	reset_part.tooltip_text = "重置当前部位"
	title_row.add_child(reset_part)
	body.add_child(title_row)
	body.add_child(label("每一处微调，都是你的个性。", 11, MUTED))
	body.add_child(rule())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	panel_host = VBoxContainer.new()
	panel_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel_host)
	body.add_child(rule())
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 8)
	identity.add_child(label("角色名字", 12, MUTED))
	name_field = LineEdit.new()
	name_field.text = data.name
	name_field.placeholder_text = "给角色起个名字"
	name_field.max_length = 24
	name_field.custom_minimum_size.y = 42
	name_field.focus_entered.connect(_push_undo)
	name_field.text_changed.connect(func(value: String):
		data.name = value
		_mark_dirty()
	)
	identity.add_child(name_field)
	body.add_child(identity)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 9)
	var reset_button := button("重置", "reset", _reset_all)
	reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_button.add_theme_stylebox_override("normal", box(Color("30435d"), 9))
	bottom.add_child(reset_button)
	var random_button := button("随机外观", "dice", _randomize_character, true)
	random_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(random_button)
	body.add_child(bottom)

func _build_footer(root: VBoxContainer) -> void:
	root.add_child(rule())
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 39
	row.add_child(display_label("MORPH STUDIO  /  01", 10, MUTED))
	spacer(row)
	status_label = label("●  所有创作保存在本地", 10, MUTED)
	row.add_child(status_label)
	spacer(row)
	row.add_child(label("Ctrl + S 保存    /    Ctrl + Z 撤销", 10, MUTED))
	root.add_child(margin(row, 31, 0, 30, 0))

func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", box(INK, 12))
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.offset_top = -100
	toast_panel.offset_left = -180
	toast_panel.offset_right = 180
	toast_panel.offset_bottom = -52
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = label("", 13, Color.WHITE)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)
	toast_panel.visible = false
	add_child(toast_panel)
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast_panel.hide())
	add_child(toast_timer)

func _build_world() -> void:
	var world := Node3D.new()
	viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e2e7ff")
	environment.ambient_light_energy = 0.59
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = environment
	world.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, -28, 0)
	key.light_color = Color("fff1df")
	key.light_energy = 0.55
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 125, 0)
	fill.light_color = Color("ded6ff")
	fill.light_energy = 0.13
	world.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 170, 0)
	rim.light_color = Color("c7e3ff")
	rim.light_energy = 0.18
	world.add_child(rim)
	camera = Camera3D.new()
	camera.fov = 35
	camera.position = Vector3(0, target_focus, target_zoom)
	world.add_child(camera)
	camera.look_at(Vector3(0, target_focus, 0))
	avatar = Avatar.new()
	world.add_child(avatar)
	avatar.rotation.y = target_rotation
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 1.3
	platform_mesh.bottom_radius = 1.3
	platform_mesh.height = 0.055
	platform_mesh.radial_segments = 96
	var platform := MeshInstance3D.new()
	platform.mesh = platform_mesh
	platform.position.y = -0.04
	var platform_mat := StandardMaterial3D.new()
	platform_mat.albedo_color = Color("425c74")
	platform.material_override = platform_mat
	world.add_child(platform)

func _section(text: String, english: String) -> void:
	var row := HBoxContainer.new()
	row.add_child(label(text, 12, MUTED))
	spacer(row)
	row.add_child(display_label(english, 9, Color("879eb8")))
	parameters.add_child(row)

func _rebuild_parameters() -> void:
	category_heading.text = CATEGORIES[category][1]
	if parameters:
		parameters.hide()
	var values := []
	for key in CATEGORY_KEYS[category]:
		values.append(data[key])
	if category_panels.has(category):
		parameters = category_panels[category]
		if panel_values.get(category) == values:
			parameters.show()
			_refresh_selection()
			return
		panel_host.remove_child(parameters)
		parameters.queue_free()
	parameters = VBoxContainer.new()
	parameters.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parameters.add_theme_constant_override("separation", 18)
	category_panels[category] = parameters
	panel_values[category] = values
	match category:
		0:
			_section("基础轮廓", "CONTOUR")
			_slider("脸部宽度", "face_width", "窄", "宽")
			_slider("脸部长度", "face_length", "短", "长")
			_slider("下颌饱满", "jaw", "柔和", "饱满")
			_slider("下巴长度", "chin", "圆润", "修长")
			parameters.add_child(rule())
			_section("肤色", "SKIN TONE")
			_swatches("skin_color", ["#fce5dc", "#f9dacb", "#efc5ac", "#d9a58a", "#b57d65", "#865c4b"])
		1:
			_section("眼部细节", "EYES")
			_slider("眼睛大小", "eye_size", "精致", "灵动")
			_slider("眼睛间距", "eye_space", "近", "远")
			_slider("眼尾倾斜", "eye_tilt", "下垂", "上扬")
			_slider("眼睛高度", "eye_height", "低", "高")
			_slider("眉毛高度", "brow", "低", "高")
			_section("瞳孔颜色", "IRIS COLOR")
			_swatches("eye_color", ["#6a9d91", "#697fbe", "#a285bf", "#a76c8d", "#ad8954", "#705c50"])
		2:
			_section("鼻唇细节", "DETAILS")
			_slider("鼻子高度", "nose_height", "低", "高")
			_slider("鼻尖大小", "nose_size", "小", "大")
			_slider("嘴唇宽度", "mouth_width", "窄", "宽")
			_slider("微笑弧度", "smile", "平静", "微笑")
			_info("细微的表情，让角色更有温度。")
		3:
			_section("发型原型", "HAIRSTYLE")
			var row := HBoxContainer.new()
			for i in 3:
				var b := button(["长卷发", "长直发", "短卷发"][i], "", _set_bangs.bind(i))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.add_theme_font_size_override("font_size", 12)
				b.add_theme_stylebox_override("normal", box(Color("485672") if int(data.bangs) == i else Color("243752"), 8))
				row.add_child(b)
			parameters.add_child(row)
			_slider("头发长度", "hair_length", "轻盈", "飘逸")
			_slider("发型蓬松", "hair_volume", "服帖", "蓬松")
			parameters.add_child(rule())
			_section("头发颜色", "HAIR COLOR")
			_swatches("hair_color", ["#b1a1c6", "#d3a0ad", "#8b685d", "#94acbe", "#514e68", "#e0cdab"])
			_info("发丝高光会随发色自动变化。")
		4:
			_section("面部妆容", "MAKEUP")
			_slider("腮红浓度", "blush", "自然", "浓郁")
			_section("制服配色", "WARDROBE")
			_swatches("outfit_color", ["#443e59", "#3d5357", "#70515c", "#53657d", "#786d60", "#34343c"])
			_info("幻想风旅装\n层次发丝 · 织纹衣料 · 骨骼待机")
	panel_host.add_child(parameters)
	_refresh_selection()

func _slider(title: String, key: String, low: String, high: String) -> void:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	var row := HBoxContainer.new()
	row.add_child(label(title, 13))
	spacer(row)
	var value_label := display_label("%02d" % data[key], 13, ACCENT)
	row.add_child(value_label)
	group.add_child(row)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.value = float(data[key])
	slider.custom_minimum_size.y = 23
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.drag_started.connect(func():
		_push_undo()
		slider_active = true
	)
	slider.drag_ended.connect(func(_changed: bool): slider_active = false)
	slider.value_changed.connect(func(value: float):
		if not slider_active:
			_push_undo()
		data[key] = value
		panel_values.erase(category)
		value_label.text = "%02d" % value
		_update_avatar()
	)
	group.add_child(slider)
	var extremes := HBoxContainer.new()
	extremes.add_child(label(low, 10, MUTED))
	spacer(extremes)
	extremes.add_child(label(high, 10, MUTED))
	group.add_child(extremes)
	parameters.add_child(group)

func _swatches(key: String, colors: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for hex in colors:
		var b := button("✓" if Color(data[key]).is_equal_approx(Color(hex)) else "")
		b.custom_minimum_size = Vector2(34, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color", Color.WHITE if Color(hex).get_luminance() < 0.4 else Color("574e3e"))
		b.add_theme_stylebox_override("normal", box(Color(hex), 20, ACCENT if Color(data[key]).is_equal_approx(Color(hex)) else Color("e4dce9")))
		b.add_theme_stylebox_override("hover", box(Color(hex).lightened(0.12), 20, ACCENT))
		b.tooltip_text = hex.to_upper()
		b.pressed.connect(func():
			_push_undo()
			data[key] = hex
			_update_avatar()
			_rebuild_parameters()
		)
		row.add_child(b)
	parameters.add_child(row)
	var color_row := HBoxContainer.new()
	color_row.add_child(label("自定义颜色", 11, MUTED))
	spacer(color_row)
	var color_picker := ColorPickerButton.new()
	var picker_category := category
	color_picker.color = Color(data[key])
	color_picker.edit_alpha = false
	color_picker.custom_minimum_size = Vector2(70, 25)
	color_picker.popup_closed.connect(func():
		panel_values.erase(picker_category)
		_rebuild_parameters()
	)
	color_picker.picker_created.connect(func(): _push_undo())
	color_picker.color_changed.connect(func(color: Color):
		data[key] = "#" + color.to_html(false)
		panel_values.erase(picker_category)
		_update_avatar()
	)
	color_row.add_child(color_picker)
	parameters.add_child(color_row)

func _info(text: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color("233c57"), 9))
	var l := label(text, 11, MUTED)
	l.add_theme_constant_override("line_spacing", 7)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	parameters.add_child(p)

func _select_category(index: int) -> void:
	category = index
	_rebuild_parameters()

func _refresh_selection() -> void:
	if is_instance_valid(preset_tag):
		preset_tag.text = "%s · 灵感原型" % PRESETS[int(data.preset)][0] if int(data.preset) >= 0 else "自定义 · 原创角色"
	for i in side_buttons.size():
		side_buttons[i].add_theme_stylebox_override("normal", box(Color("354d67") if category == i else Color.TRANSPARENT, 12))
	for i in preset_buttons.size():
		preset_buttons[i].add_theme_stylebox_override("normal", box(Color("384b61") if int(data.preset) == i else Color("20344e"), 12, ACCENT if int(data.preset) == i else Color.TRANSPARENT))

func _update_avatar() -> void:
	avatar.build(data)
	_mark_dirty()

func _mark_dirty() -> void:
	dirty = true
	status_label.text = "●  有未保存的修改"
	status_label.add_theme_color_override("font_color", ACCENT)

func _push_undo() -> void:
	undo_stack.append(data.duplicate(true))
	if undo_stack.size() > 40:
		undo_stack.pop_front()
	redo_stack.clear()

func _restore_state(state: Dictionary) -> void:
	data = state.duplicate(true)
	name_field.text = data.name
	_update_avatar()
	_rebuild_parameters()

func _undo() -> void:
	if undo_stack.is_empty():
		_toast("还没有可以撤销的修改")
		return
	redo_stack.append(data.duplicate(true))
	_restore_state(undo_stack.pop_back())
	_toast("已撤销上一次修改")

func _redo() -> void:
	if redo_stack.is_empty():
		return
	undo_stack.append(data.duplicate(true))
	_restore_state(redo_stack.pop_back())
	_toast("已重做修改")

func _apply_preset(index: int) -> void:
	_push_undo()
	data = Avatar.defaults()
	data.preset = index
	data.hair_color = PRESETS[index][2]
	data.eye_color = PRESETS[index][3]
	data.skin_color = PRESETS[index][4]
	data.name = PRESETS[index][0]
	data.bangs = 1 if index == 4 else 0
	data.hair_length = [65.0, 85.0, 35.0, 50.0, 90.0][index]
	data.eye_tilt = [55.0, 40.0, 65.0, 70.0, 60.0][index]
	name_field.text = data.name
	_update_avatar()
	_rebuild_parameters()
	_toast("已应用「%s」灵感预设" % PRESETS[index][0])

func _set_bangs(index: int) -> void:
	_push_undo()
	data.bangs = index
	_update_avatar()
	_rebuild_parameters()

func _randomize_character() -> void:
	_push_undo()
	for key in data:
		if data[key] is float:
			data[key] = float(rng.randi_range(20, 85))
	var i := rng.randi_range(0, 4)
	data.hair_color = PRESETS[i][2]
	data.eye_color = PRESETS[rng.randi_range(0, 4)][3]
	data.bangs = rng.randi_range(0, 2)
	data.preset = -1
	_update_avatar()
	_rebuild_parameters()
	_toast("新的灵感诞生了 ✦")

func _reset_category() -> void:
	_push_undo()
	var keys: Array = CATEGORY_KEYS[category]
	var defaults := Avatar.defaults()
	for key in keys:
		data[key] = defaults[key]
	_update_avatar()
	_rebuild_parameters()
	_toast("已重置当前部位")

func _reset_all() -> void:
	_push_undo()
	_restore_state(Avatar.defaults())
	target_rotation = -0.12
	target_zoom = 3.8
	target_focus = 3.12
	view_mode = 0
	portrait_mode = false
	_toast("已恢复初始角色，可通过撤销找回")

func _set_view(angle: float) -> void:
	auto_rotate = false
	target_rotation = angle

func _toggle_portrait() -> void:
	view_mode = (view_mode + 1) % 3
	portrait_mode = view_mode == 1
	target_zoom = [3.8, 2.2, 7.3][view_mode]
	target_focus = [3.12, 3.53, 2.05][view_mode]

func _toggle_rotate() -> void:
	auto_rotate = not auto_rotate
	_toast("自动旋转已开启" if auto_rotate else "自动旋转已暂停")

func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_zoom = maxf(1.5, target_zoom - 0.3)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_zoom = minf(8.5, target_zoom + 0.3)
	if event is InputEventMouseMotion and dragging:
		target_rotation += event.relative.x * 0.009
		auto_rotate = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
		match event.keycode:
			KEY_S:
				_save_character()
				get_viewport().set_input_as_handled()
			KEY_Z:
				if event.shift_pressed:
					_redo()
				else:
					_undo()
				get_viewport().set_input_as_handled()
			KEY_Y:
				_redo()
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	elapsed += delta
	if not is_instance_valid(avatar) or viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if auto_rotate:
		target_rotation += delta * 0.35
	avatar.rotation.y = lerp_angle(avatar.rotation.y, target_rotation, 1.0 - exp(-12 * delta))
	if avatar.has_method("animate"):
		avatar.animate(delta)
	camera.position.z = lerpf(camera.position.z, target_zoom, 1.0 - exp(-8 * delta))
	camera.position.y = lerpf(camera.position.y, target_focus, 1.0 - exp(-8 * delta))
	# Small idle movement, while retaining exact slider-driven geometry.
	if is_instance_valid(avatar.head):
		avatar.head.rotation.z = sin(elapsed * 0.8) * 0.008

func _enter_world() -> void:
	var exploration: Control = load("res://scripts/exploration.gd").new()
	exploration.character_data = data.duplicate(true)
	exploration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(exploration)

func _toast(message: String) -> void:
	toast_label.text = message
	toast_panel.show()
	toast_timer.start(3.0)

func _save_character() -> void:
	if _write_character("user://character.json") != OK:
		_toast("保存失败，请检查目录写入权限")
		return
	_set_saved_status()
	_toast("「%s」已保存 · 在“我的角色”中继续编辑" % data.name)

func _write_character(path: String) -> Error:
	var record := {"format": "morph-character", "version": 1, "character": data.duplicate(true)}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(record, "\t"))
	var result := file.get_error()
	file.close()
	return result

func _set_saved_status() -> void:
	dirty = false
	status_label.text = "●  角色已保存到本地"
	status_label.add_theme_color_override("font_color", Color("869687"))

func _open_library() -> void:
	for child in saved_dialog.get_children():
		if child is VBoxContainer and child.name == "LibraryContent":
			saved_dialog.remove_child(child)
			child.queue_free()
	var body := VBoxContainer.new()
	body.name = "LibraryContent"
	body.add_theme_constant_override("separation", 16)
	saved_dialog.add_child(body)
	if not FileAccess.file_exists("user://character.json"):
		body.add_child(label("还没有保存的角色", 19))
		body.add_child(label("完成创作后，点击右上角“保存角色”。", 13, MUTED))
	else:
		var record = JSON.parse_string(FileAccess.get_file_as_string("user://character.json"))
		if not record is Dictionary or not record.get("character") is Dictionary:
			body.add_child(label("存档格式无法读取。", 14))
		else:
			var character: Dictionary = record.character
			body.add_child(label("%s  /  本地存档 01" % character.get("name", "未命名角色"), 19))
			body.add_child(label("读取后可以继续调整外观。当前修改可撤销。", 12, MUTED))
			body.add_child(button("读取角色", "folder", func():
				_push_undo()
				var safe_data := _validated_data(character)
				_restore_state(safe_data)
				_set_saved_status()
				saved_dialog.hide()
				_toast("已读取本地角色")
			, true))
	var path_label := label("存档目录：" + OS.get_user_data_dir(), 11, MUTED)
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(path_label)
	body.add_child(button("打开存档文件夹", "folder", func(): OS.shell_open(OS.get_user_data_dir())))
	saved_dialog.popup_centered(Vector2i(560, 240))

func _validated_data(record: Dictionary) -> Dictionary:
	var result := Avatar.defaults()
	for key in result:
		if not record.has(key):
			continue
		if result[key] is float and (record[key] is float or record[key] is int):
			result[key] = clampf(float(record[key]), 0, 100)
		elif key.ends_with("_color") and record[key] is String and Color.html_is_valid(record[key]):
			result[key] = record[key]
		elif key == "name" and record[key] is String:
			result[key] = record[key].left(24)
		elif key == "bangs" and (record[key] is float or record[key] is int):
			result[key] = clampi(int(record[key]), 0, 2)
		elif key == "preset" and (record[key] is float or record[key] is int):
			result[key] = clampi(int(record[key]), -1, 4)
	return result

func _capture_portrait() -> void:
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var error := _save_portrait_png(image, "user://portrait.png")
	_toast("透明角色截图已保存到存档目录" if error == OK else "截图保存失败")

func _save_portrait_png(image: Image, path: String) -> Error:
	if avatar.native_geometry and image.get_format() == Image.FORMAT_RGBA8 and not image.has_mipmaps():
		var data: Array = ClassDB.class_call_static(&"MorphClothKernel", &"portrait_png", image.get_data(), image.get_width(), image.get_height())
		if data.size() == 1:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				return FileAccess.get_open_error()
			return OK if file.store_buffer(data[0]) else ERR_FILE_CANT_WRITE
	return image.save_png(path)

func _smoke_test() -> void:
	# Exercise real scene controls, serialization and geometry at extreme values.
	for i in CATEGORIES.size():
		_select_category(i)
		assert(parameters.get_child_count() > 0)
	_select_category(0)
	var initial_width := float(data.face_width)
	var slider := parameters.find_child("face_width", true, false) as HSlider
	slider.value = 71.0 if initial_width != 71.0 else 48.0
	_select_category(1)
	_undo()
	_select_category(0)
	assert(parameters.find_child("face_width", true, false).value == initial_width)
	_redo()
	assert(parameters.find_child("face_width", true, false).value == data.face_width)
	for i in PRESETS.size():
		_apply_preset(i)
		assert(data.preset == i)
	_randomize_character()
	var randomized := data.duplicate(true)
	_undo()
	_redo()
	assert(data == randomized)
	for key in data:
		if data[key] is float:
			data[key] = 100.0
	avatar.build(data)
	for key in data:
		if data[key] is float:
			data[key] = 0.0
	avatar.build(data)
	var parsed = JSON.parse_string(JSON.stringify({"character": data}))
	assert(_validated_data(parsed.character).face_width == 0.0)
	assert(_validated_data({"face_width": 999, "bangs": -3, "hair_color": "bad-color"}).face_width == 100.0)
	assert(_write_character("user://morph_smoke_test.json") == OK)
	var roundtrip = JSON.parse_string(FileAccess.get_file_as_string("user://morph_smoke_test.json"))
	assert(roundtrip.format == "morph-character")
	assert(_validated_data(roundtrip.character) == data)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://morph_smoke_test.json"))
	_reset_all()
	_select_category(0)
	print("MORPH_SMOKE_TEST_OK: categories, presets, undo/redo, mesh extremes, JSON validation, disk roundtrip")
	get_tree().quit()
