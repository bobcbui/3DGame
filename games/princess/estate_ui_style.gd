extends RefCounted
## Shared palette for the estate, including floating panels and the map.
const Base := preload("res://scripts/island_hud_style.gd")
const PAPER := Color("f5f8ff")
const MUTED := Color("c0cce3")
const GOLD := Color("fbd690")
const JADE := Color("77f2d4")
const INK := Color("0c142a")
const HUD_LIGHT := Color("9bf2e7")
const EDGE := Color("bdcfff4d")
const GLASS := Color("10182ff9")
const HUD_GLASS := Color("101a34e8")
const ACCENT := Color("b8c0ff")

static func surface(fill: Color, stroke: Color, radius := 10, pad := Vector2(10,6)) -> StyleBoxFlat:
	var style := Base.surface(fill,stroke,radius,pad)
	style.set_corner_radius_all(radius)
	return style

static func panel(tint := GLASS, frame := EDGE, pad := Vector2(13,10)) -> StyleBoxFlat:
	var style := surface(tint,frame,15,pad)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0,3)
	style.shadow_color = Color("0610265c")
	return style

static func hud_panel(pad := Vector2(14,10)) -> StyleBoxFlat:
	return panel(HUD_GLASS,EDGE,pad)

static func hud_button_skin(control: BaseButton, emphasis := false) -> void:
	var fill := JADE if emphasis else Color("182543ed")
	var ink := INK if emphasis else PAPER
	var frame := Color("adfff1") if emphasis else EDGE
	for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var color := fill
		match state:
			"hover": color = fill.lightened(.14)
			"pressed","hover_pressed": color = fill.darkened(.12)
			"disabled": color = Color("1c2441c0")
		var box := surface(color,frame if state in ["normal","disabled"] else JADE,10,Vector2(10,5))
		if state == "focus": box.draw_center = false
		control.add_theme_stylebox_override(state,box)
	for state: String in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		control.add_theme_color_override(state,ink)
	control.add_theme_color_override("font_disabled_color",MUTED.darkened(.32))

static func apply_theme(theme: Theme) -> void:
	theme.set_color("font_color","Label",PAPER)
	theme.set_color("font_color","LineEdit",PAPER)
	theme.set_color("font_placeholder_color","LineEdit",MUTED)
	theme.set_color("caret_color","LineEdit",JADE)
	theme.set_color("selection_color","LineEdit",Color("484c86"))
	theme.set_stylebox("normal","LineEdit",surface(INK,EDGE))
	theme.set_stylebox("read_only","LineEdit",surface(INK,EDGE))
	var focus := surface(Color.TRANSPARENT,JADE)
	focus.draw_center = false
	theme.set_stylebox("focus","LineEdit",focus)
	for kind: String in ["VScrollBar","HScrollBar"]:
		theme.set_stylebox("scroll",kind,surface(INK,Color.TRANSPARENT,4,Vector2(4,4)))
		for state: String in ["grabber","grabber_highlight","grabber_pressed"]:
			theme.set_stylebox(state,kind,surface(ACCENT if state=="grabber" else JADE,Color.TRANSPARENT,4,Vector2.ZERO))
	theme.set_stylebox("panel","PopupMenu",panel())
	theme.set_stylebox("hover","PopupMenu",surface(Color("354268"),Color.TRANSPARENT))
	theme.set_color("font_color","PopupMenu",PAPER)
	theme.set_color("font_hover_color","PopupMenu",JADE)
