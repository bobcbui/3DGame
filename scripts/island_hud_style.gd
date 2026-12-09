extends RefCounted

const PAPER := Color("f5eddb")
const MUTED := Color("b6c3b2")
const GOLD := Color("ead095")
const JADE := Color("a4e6bc")
const INK := Color("10241c")
const EDGE := Color("667262")
const GLASS := Color("10271fef")
const SURFACE := Color("1c362a")
const HUD_GLASS := Color("203647ec")
const HUD_FRAME := Color("83c7bd")
const HUD_LIGHT := Color("ffda91")

static func surface(fill: Color, stroke: Color, radius := 5, pad := Vector2(10, 6)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(mini(radius, 5))
	style.set_border_width_all(1 if stroke.a > 0.0 else 0)
	style.border_color = stroke
	style.content_margin_left = pad.x
	style.content_margin_right = pad.x
	style.content_margin_top = pad.y
	style.content_margin_bottom = pad.y
	return style

static func panel(tint := GLASS, frame := Color("a087585c"), pad := Vector2(13, 10)) -> StyleBoxFlat:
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
		var base := origin + Vector2(6, 6) * inward
		var blade := PackedVector2Array()
		for p: Vector2 in [Vector2(0,0), Vector2(1,5), Vector2(4,8), Vector2(5,5), Vector2(8,4), Vector2(5,1)]:
			blade.append(base + p * inward)
		canvas.draw_colored_polygon(blade, Color("c7aa70b0"))
		canvas.draw_line(base, base + Vector2(4,4) * inward, Color("f7e4aa"), 0.9, true)

static func draw_location_sprig(canvas: Control) -> void:
	canvas.draw_polyline(PackedVector2Array([Vector2(2, 18), Vector2(22, 17), Vector2(38, 13), Vector2(50, 6)]), HUD_FRAME, 1.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(25, 16), Vector2(32, 8), Vector2(42, 6), Vector2(35, 13)]), HUD_FRAME)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(38, 13), Vector2(45, 10), Vector2(52, 11), Vector2(47, 14)]), HUD_FRAME)

static func hud_button_skin(control: BaseButton, emphasis := false, pad := Vector2(9, 4), radius := 8) -> void:
	button_skin(control, emphasis, pad)
	var base := Color("ffcf83") if emphasis else Color("244957ee")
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
	var edge := Color("746848") if not emphasis else Color("e8ce9b")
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

static func clear_shortcut_surface(control: Button) -> void:
	control.flat = true
	control.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		control.add_theme_stylebox_override(state, empty)
