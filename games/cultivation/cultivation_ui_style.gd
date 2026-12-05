extends "res://scripts/island_hud_style.gd"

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
