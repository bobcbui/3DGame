extends RefCounted

const PAPER := Color("f2e8d2")
const MUTED := Color("adbbb0")
const GOLD := Color("d9b77e")
const JADE := Color("a6cfb0")
const INK := Color("151e1d")
const EDGE := Color("667262")
const GLASS := Color("131c1bea")
const SURFACE := Color("1c2825")
const HUD_GLASS := Color("17352be8")
const HUD_FRAME := Color("dfc48e")
const HUD_LIGHT := Color("ffe6ab")

static func surface(fill: Color, stroke: Color, radius := 5, pad := Vector2(10, 6)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1 if stroke.a > 0.0 else 0)
	style.border_color = stroke
	style.content_margin_left = pad.x
	style.content_margin_right = pad.x
	style.content_margin_top = pad.y
	style.content_margin_bottom = pad.y
	return style

static func panel(tint := GLASS, frame := Color("7e816867"), pad := Vector2(13, 10)) -> StyleBoxFlat:
	var style := surface(tint, frame, 6, pad)
	style.shadow_color = Color(0.02, 0.045, 0.04, 0.39)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style

static func hud_panel(pad := Vector2(14, 10)) -> StyleBoxFlat:
	var style := surface(HUD_GLASS, HUD_FRAME, 13, pad)
	style.set_border_width_all(2)
	style.shadow_color = Color("0b1e17a8")
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 2)
	return style

static func draw_hud_corners(canvas: CanvasItem, extent: Vector2) -> void:
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var origin := corner * extent
		var inward := Vector2.ONE - 2.0 * corner
		var points := PackedVector2Array()
		for point: Vector2 in [Vector2(3, 17), Vector2(4, 11), Vector2(7, 8), Vector2(11, 4), Vector2(17, 3)]:
			points.append(origin + point * inward)
		canvas.draw_polyline(points, HUD_LIGHT, 1.25, true)

static func hud_button_skin(control: BaseButton, emphasis := false, pad := Vector2(9, 4), radius := 8) -> void:
	button_skin(control, emphasis, pad)
	var base := Color("efdb9e") if emphasis else Color("19372ceb")
	var border := HUD_LIGHT if emphasis else HUD_FRAME
	control.add_theme_stylebox_override("normal", surface(base, border, radius, pad))
	control.add_theme_stylebox_override("hover", surface(base.lightened(0.13), HUD_LIGHT, radius, pad))
	control.add_theme_stylebox_override("pressed", surface(base.darkened(0.16), HUD_LIGHT, radius, pad))
	control.add_theme_stylebox_override("hover_pressed", surface(base.darkened(0.08), HUD_LIGHT, radius, pad))
	control.add_theme_stylebox_override("disabled", surface(Color("1d332bdc"), Color("968763"), radius, pad))
	var focus := surface(Color.TRANSPARENT, HUD_LIGHT, radius, pad)
	focus.draw_center = false
	focus.set_border_width_all(2)
	control.add_theme_stylebox_override("focus", focus)

static func button_skin(control: BaseButton, emphasis := false, pad := Vector2(10, 6)) -> void:
	var normal := SURFACE if not emphasis else GOLD
	var edge := Color("596453") if not emphasis else Color("e8ce9b")
	var ink := PAPER if not emphasis else INK
	control.add_theme_stylebox_override("normal", surface(normal, edge, 4, pad))
	control.add_theme_stylebox_override("hover", surface(normal.lightened(0.11), JADE.lerp(edge, 0.4), 4, pad))
	control.add_theme_stylebox_override("pressed", surface(normal.darkened(0.2), GOLD, 4, pad))
	control.add_theme_stylebox_override("hover_pressed", surface(normal.darkened(0.12), GOLD, 4, pad))
	control.add_theme_stylebox_override("disabled", surface(Color("19221f"), Color("384239"), 4, pad))
	var focus := surface(Color.TRANSPARENT, JADE, 5, pad)
	focus.draw_center = false
	control.add_theme_stylebox_override("focus", focus)
	control.add_theme_color_override("font_color", ink)
	control.add_theme_color_override("font_hover_color", ink)
	control.add_theme_color_override("font_pressed_color", ink)
	control.add_theme_color_override("font_hover_pressed_color", ink)
	control.add_theme_color_override("font_focus_color", ink)
	control.add_theme_color_override("font_disabled_color", Color("879488"))

static func apply_theme(theme: Theme) -> void:
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_color("caret_color", "LineEdit", GOLD)
	theme.set_color("selection_color", "LineEdit", Color("4d6956"))
	theme.set_stylebox("normal", "LineEdit", surface(Color("101917"), EDGE, 4))
	theme.set_stylebox("read_only", "LineEdit", surface(INK, Color("384239"), 4))
	var search_focus := surface(Color.TRANSPARENT, JADE, 4)
	search_focus.draw_center = false
	theme.set_stylebox("focus", "LineEdit", search_focus)
	for kind: String in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", kind, surface(Color("121b19"), Color("344239"), 3, Vector2(5, 5)))
		theme.set_stylebox("grabber", kind, surface(Color("65796b"), Color.TRANSPARENT, 3, Vector2.ZERO))
		theme.set_stylebox("grabber_highlight", kind, surface(JADE.darkened(0.25), Color.TRANSPARENT, 3, Vector2.ZERO))
		theme.set_stylebox("grabber_pressed", kind, surface(JADE, Color.TRANSPARENT, 3, Vector2.ZERO))
	theme.set_stylebox("panel", "PopupMenu", panel(INK))
	theme.set_stylebox("hover", "PopupMenu", surface(Color("314638"), Color.TRANSPARENT, 3))
	theme.set_color("font_color", "PopupMenu", PAPER)
	theme.set_color("font_hover_color", "PopupMenu", PAPER)
