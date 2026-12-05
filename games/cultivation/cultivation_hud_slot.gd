extends Button

const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")

static var _glow_texture: GradientTexture2D

var _art_id := "uninitialized"
var _key: Label
var _glow: TextureRect
var _glyph: TextureRect
var _caption: Label
var _cooldown: Label
var _badge: Label
var _tint := UiStyle.JADE
var _remaining := 0.0
var _duration := 0.0
var _enough_qi := true

func setup(key: String, cast: Callable) -> void:
	custom_minimum_size = Vector2(47, 73)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(cast)
	_glow = _center_art(_skill_glow(), Vector2(68, 68))
	_glow.hide()
	_key = _label(key, 16, UiStyle.PAPER)
	_key.name = "Key"
	_key.position = Vector2(9, 4)
	_glyph = _center_art(null, Vector2(38, 38))
	_caption = _label("", 15, UiStyle.PAPER)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_left = 2
	_caption.offset_right = -2
	_caption.offset_top = -23
	_caption.offset_bottom = -4
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cooldown = _label("", 19, UiStyle.PAPER)
	_cooldown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cooldown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cooldown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cooldown.add_theme_color_override("font_outline_color", UiStyle.INK)
	_cooldown.add_theme_constant_override("outline_size", 6)
	_cooldown.hide()

func set_badge(caption: String) -> void:
	if not _badge:
		if caption.is_empty(): return
		_badge = _label("", 12, UiStyle.HUD_LIGHT)
		_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_badge.offset_top = 5
		_badge.offset_right = -6
		_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_badge.text = caption
	_badge.visible = not caption.is_empty()

func update_art(id: String, art: Dictionary, remaining: float, qi: float, learned := true) -> void:
	if id != _art_id:
		_art_id = id
		_duration = float(art.get("cooldown", 0.0))
		_tint = art.get("color", Color("758478"))
		var empty := id.is_empty()
		_glyph.texture = Glyphs.get_icon("empty" if empty else id)
		_place_art(_glyph, Vector2(25, 25) if empty else Vector2(38, 38), 0.0 if empty else -8.0)
		_caption.text = str(art.get("name", "空槽"))
		_caption.visible = not empty
		tooltip_text = "空槽 · 点击装配" if empty else _caption.text + (" · 受击自动触发" if art.has("trigger") else "")
		_apply_skin()
	var enough_qi := qi >= float(art.get("cost", 0.0))
	var visual_changed := not is_equal_approx(remaining, _remaining) or enough_qi != _enough_qi
	_remaining = remaining
	_enough_qi = enough_qi
	_cooldown.visible = remaining > 0.0
	if _cooldown.visible:
		_cooldown.text = str(ceili(remaining)) if remaining >= 1.0 else "%.1f" % remaining
	var ready_to_cast := learned and enough_qi and remaining <= 0.0
	_glyph.modulate = _tint if ready_to_cast else _tint.darkened(0.53)
	_glow.visible = ready_to_cast and not id.is_empty()
	_glow.modulate = Color(_tint, 0.78)
	if visual_changed:
		queue_redraw()

func _draw() -> void:
	if _remaining > 0.0 and _duration > 0.0:
		var progress := clampf(_remaining / _duration, 0.0, 1.0)
		draw_rect(Rect2(3, size.y - 3, (size.x - 6) * progress, 2), _tint)

func _center_art(texture: Texture2D, extent: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_place_art(art, extent, -8.0)
	return art

func _place_art(art: TextureRect, extent: Vector2, vertical_offset: float) -> void:
	art.offset_left = -extent.x * 0.5
	art.offset_right = extent.x * 0.5
	art.offset_top = -extent.y * 0.5 + vertical_offset
	art.offset_bottom = extent.y * 0.5 + vertical_offset

static func _skill_glow() -> GradientTexture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.43, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0.83), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0)])
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = gradient
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(1.0, 0.5)
	return _glow_texture

func _label(text: String, points: int, color: Color) -> Label:
	var control := Label.new()
	control.text = text
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_theme_font_size_override("font_size", points)
	control.add_theme_color_override("font_color", color)
	control.add_theme_color_override("font_outline_color", Color("0d261fc7"))
	control.add_theme_constant_override("outline_size", 3)
	add_child(control)
	return control

func _apply_skin() -> void:
	var empty := _art_id.is_empty()
	var edge := Color("c7b986") if empty else UiStyle.HUD_LIGHT.lerp(_tint, 0.42)
	var normal := Color("133b2be3") if empty else Color("12352c").lerp(_tint, 0.13)
	for state: String in ["normal", "hover", "pressed"]:
		var fill := normal if state == "normal" else normal.lightened(0.11) if state == "hover" else normal.darkened(0.20)
		add_theme_stylebox_override(state, UiStyle.surface(fill, edge if state == "normal" else UiStyle.HUD_LIGHT, 10, Vector2.ZERO))
