extends "res://scripts/interface.gd"

const SURFACE := Color("#fcf3e4")
const RECESSED := Color("#eee0cb")
const TILE := Color("#f8eddb")
const EDGE := Color("#c0a779")
const PAPER := Color("#203531")
const SOFT := Color("#56574a")
const MINT := Color("#396049")
const GOLD := Color("#d7ad60")
const CREAM := Color("#fff3d7")
const JADE := Color("#244840")
const NIGHT := Color("#1b3432")
const TERRACE := preload("res://assets/terrace/terrace-panorama.png")
const PARCHMENT := preload("res://assets/terrace/parchment.webp")
const PLAQUE := preload("res://assets/terrace/title-plaque.png")
const MASK := preload("res://assets/terrace/picture_mask.gdshader")
const CREST := preload("res://assets/terrace/crest.svg")
const SYMBOLS := {
	"gamepad": "device-gamepad-2", "backpack": "backpack", "users": "users", "settings": "settings",
	"hanger": "hanger", "face": "user", "play": "player-play", "swords": "swords", "back": "arrow-left",
	"previous": "chevron-left", "chevron": "chevron-right", "mouse": "mouse", "camera": "camera",
	"rotate": "rotate", "undo": "arrow-back-up", "redo": "arrow-forward-up", "reset": "rotate",
	"check": "check", "save": "check", "dice": "dice", "hat": "chef-hat", "glasses": "eyeglass",
	"top": "shirt", "pants": "hanger", "shoes": "shoe",
	"spark": "sparkles", "none": "circle-off",
}

var _terrace_display: Font
var _brand_font: Font

func _build_theme() -> void:
	super._build_theme()
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Noto Serif SC", "Source Han Serif SC", "SimSun", "Microsoft YaHei"])
	serif.font_weight = 700
	serif.fallbacks = [theme.default_font]
	_terrace_display = serif
	var latin := SystemFont.new()
	latin.font_names = PackedStringArray(["Georgia", "Cambria"])
	latin.font_weight = 700
	latin.fallbacks = [serif]
	var spaced := FontVariation.new()
	spaced.base_font = latin
	spaced.spacing_glyph = 3
	_brand_font = spaced
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", NIGHT)
	theme.set_color("font_pressed_color", "Button", NIGHT)
	theme.set_color("font_disabled_color", "Button", Color("#928774"))
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("font_placeholder_color", "LineEdit", SOFT)
	theme.set_color("caret_color", "LineEdit", MINT)
	theme.set_color("selection_color", "LineEdit", Color("#e2c489"))
	theme.set_stylebox("normal", "LineEdit", workshop_box(Color("#fffaf0"), 10, EDGE, 13))
	theme.set_stylebox("focus", "LineEdit", workshop_box(Color("#fff9e9"), 10, GOLD, 13))
	theme.set_stylebox("focus", "Button", _focus())
	theme.set_stylebox("panel", "PopupPanel", workshop_box(SURFACE, 12, EDGE, 10))
	theme.set_stylebox("panel", "AcceptDialog", workshop_box(SURFACE, 14, EDGE, 14))
	theme.set_color("font_color", "AcceptDialog", PAPER)
	var window_border := workshop_box(SURFACE, 15, GOLD, 16)
	window_border.content_margin_top = 39
	theme.set_stylebox("embedded_border", "Window", window_border)
	theme.set_stylebox("embedded_unfocused_border", "Window", window_border)
	theme.set_color("title_color", "Window", PAPER)
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := box(Color("#d7c6aa") if part == "slider" else MINT, 6)
		track.set_content_margin_all(0)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		theme.set_stylebox(part, "HSlider", track)
	for state in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var bar := workshop_box(Color("#eddfc7") if state == "scroll" else EDGE, 5, Color.TRANSPARENT, 4)
		theme.set_stylebox(state, "VScrollBar", bar)

func workshop_box(color: Color, radius := 12, border := EDGE, padding := 0) -> StyleBoxFlat:
	var style := box(color, radius, border)
	style.set_content_margin_all(padding)
	return style

func workshop_card(tint := SURFACE, radius := 14, padding := 0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", workshop_box(tint, radius, EDGE, padding))
	return panel

func workshop_paper(content: Control, hills := false, padding := 23, radius := 30) -> PanelContainer:
	var panel := PanelContainer.new()
	var frame := workshop_box(SURFACE, radius, GOLD, 4)
	frame.set_border_width_all(2)
	frame.shadow_color = Color("#4c351a42")
	frame.shadow_size = 8
	frame.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", frame)
	var paper: Texture2D = PARCHMENT
	if not hills:
		var sheet := AtlasTexture.new()
		sheet.atlas = PARCHMENT
		sheet.region = Rect2(0, 0, PARCHMENT.get_width(), PARCHMENT.get_height() * 0.84)
		paper = sheet
	var art := workshop_picture(paper, radius - 5)
	art.stretch_mode = TextureRect.STRETCH_SCALE
	(art.material as ShaderMaterial).set_shader_parameter(&"paper_balance", 0.43)
	panel.add_child(art)
	var inset := Panel.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_theme_stylebox_override("panel", workshop_box(Color.TRANSPARENT, radius - 5, Color("#d5b477ad")))
	panel.add_child(inset)
	panel.add_child(margin(content, padding, padding, padding, padding))
	return panel

func workshop_picture(texture: Texture2D, radius := 0, shade := false) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if radius > 0 or shade:
		var paint := ShaderMaterial.new()
		paint.shader = MASK
		paint.set_shader_parameter(&"radius", float(radius))
		paint.set_shader_parameter(&"shade_bottom", shade)
		art.material = paint
		art.resized.connect(func(): paint.set_shader_parameter(&"extent", art.size))
	return art

func workshop_symbol(kind: String) -> Texture2D:
	var path := "res://assets/terrace/icons/%s.svg" % SYMBOLS.get(kind, "")
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path)
	return icon(kind, Color.WHITE, 24)

func workshop_button(caption: String, symbol: String = "", action := Callable(), primary := false) -> Button:
	var control := button(caption, "", action)
	control.custom_minimum_size.y = 44
	control.add_theme_font_size_override("font_size", 17)
	if not symbol.is_empty():
		control.icon = workshop_symbol(symbol)
		control.add_theme_constant_override("icon_max_width", 23)
	workshop_button_style(control, primary)
	return control

func workshop_button_style(control: Button, primary: bool, glass := false) -> void:
	var foreground := CREAM if primary or glass else PAPER
	var fill := (NIGHT if glass else JADE) if primary or glass else TILE
	var border := GOLD if primary else (Color.TRANSPARENT if glass else EDGE)
	var face := workshop_box(Color.TRANSPARENT if glass else fill, 12, border, 10)
	face.set_border_width_all(2 if primary else (0 if glass else 1))
	control.add_theme_stylebox_override("normal", face)
	var hover := workshop_box(fill.lightened(0.12), 12, GOLD if glass else border, 10)
	var pressed := workshop_box(fill.darkened(0.10), 12, border, 10)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", workshop_box(Color.TRANSPARENT if glass else RECESSED, 12, Color.TRANSPARENT, 10))
	control.add_theme_stylebox_override("focus", _focus())
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var text_key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		control.add_theme_color_override(text_key, foreground)
		control.add_theme_color_override("icon_" + state + "_color", foreground)
	control.add_theme_color_override("icon_disabled_color", Color("#9c9a89"))

func label(text: String, font_size: int = 14, color: Color = PAPER) -> Label:
	return super.label(text, font_size, color)

func workshop_title(text: String, font_size: int, tint := PAPER) -> Label:
	var title := label(text, font_size, tint)
	title.add_theme_font_override("font", _terrace_display)
	return title

func workshop_brand() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 17)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var mark := workshop_picture(CREST)
	mark.custom_minimum_size = Vector2(43, 43)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(mark)
	var word := label("MORPH", 30, CREAM)
	word.add_theme_font_override("font", _brand_font)
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(word)
	return row

func workshop_laurel() -> TextureRect:
	var art := workshop_picture(load("res://assets/terrace/laurel.png"))
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(97, 29)
	return art

func _title_plaque() -> AtlasTexture:
	var plaque := AtlasTexture.new()
	plaque.atlas = PLAQUE
	plaque.region = Rect2(12, 223, 2148, 278)
	return plaque

func workshop_plaque_button(control: Button) -> void:
	var art := workshop_picture(_title_plaque())
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.show_behind_parent = true
	workshop_place(control, art)
	var face := workshop_box(Color.TRANSPARENT, 10, Color.TRANSPARENT, 10)
	var hover := workshop_box(Color("#f3e6b925"), 11, Color.TRANSPARENT, 10)
	var pressed := workshop_box(Color("#15262544"), 11, Color.TRANSPARENT, 10)
	control.add_theme_stylebox_override("normal", face)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", pressed)

func workshop_header(left: HBoxContainer, right: HBoxContainer, title: Label, symbol := "") -> Control:
	var header := Control.new()
	header.custom_minimum_size.y = 59
	var bar := Panel.new()
	var finish := workshop_box(NIGHT, 0, GOLD, 0)
	finish.set_border_width_all(0)
	finish.border_width_bottom = 2
	bar.add_theme_stylebox_override("panel", finish)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	workshop_place(header, bar)
	var row := HBoxContainer.new()
	row.add_child(left)
	spacer(row)
	row.add_child(right)
	workshop_place(header, margin(row, 44, 5, 32, 6))
	var plate := workshop_picture(_title_plaque())
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	var center := Rect2(0.5, 0.5, 0, 0)
	var span := Vector4(-112, -23, 112, 23)
	workshop_place(header, plate, center, span)
	var badge := HBoxContainer.new()
	badge.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_constant_override("separation", 12)
	if not symbol.is_empty():
		var glyph := workshop_picture(workshop_symbol(symbol))
		glyph.custom_minimum_size = Vector2(27, 27)
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.modulate = CREAM
		badge.add_child(glyph)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(title)
	workshop_place(header, badge, center, span)
	for offset in [-131.0, 131.0]:
		var star := workshop_picture(workshop_symbol("spark"))
		star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star.modulate = Color("#f0d192")
		workshop_place(header, star, center, Vector4(offset - 9, -9, offset + 9, 9))
	return header

func workshop_background() -> void:
	workshop_place(self, workshop_picture(TERRACE))

func workshop_place(parent: Control, child: Control, rect := Rect2(0, 0, 1, 1), offsets := Vector4.ZERO) -> void:
	parent.add_child(child)
	child.set_anchor(SIDE_LEFT, rect.position.x)
	child.set_anchor(SIDE_TOP, rect.position.y)
	child.set_anchor(SIDE_RIGHT, rect.end.x)
	child.set_anchor(SIDE_BOTTOM, rect.end.y)
	child.offset_left = offsets.x
	child.offset_top = offsets.y
	child.offset_right = offsets.z
	child.offset_bottom = offsets.w

func rule() -> HSeparator:
	var line := HSeparator.new()
	var style := StyleBoxLine.new()
	style.color = Color("#c3a97d")
	style.thickness = 1
	line.add_theme_stylebox_override("separator", style)
	return line

func _focus() -> StyleBoxFlat:
	var ring := workshop_box(Color.TRANSPARENT, 11, Color("#d19836"))
	ring.set_border_width_all(2)
	ring.set_expand_margin_all(2)
	return ring
