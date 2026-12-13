extends PanelContainer
## Shared surfaces and controls for the shared character screens.

const MILK := Color("#f3f5fc")
const CARD := Color("#ffffff")
const INK := Color("#1a2242")
const TYPE := Color("#495272")
const CHERRY := Color("#594bba")
const PETAL := Color("#e5e5ff")
const SEAM := Color("#b8bfda")
const PAPER_EDGE := Color("#ccd1e7")

const SHELL := Color("#11172dee")
const INDIGO := Color("#323958")
const MINT := Color("#76efdb")
const MUTED := Color("#c3cbe9")

static func night_button(button: BaseButton, active := false, pad := Vector2(16, 8)) -> void:
	var fill := MINT if active else Color("#262e4a")
	var ink := Color("#102537") if active else Color("#edf3ff")
	var stroke := MINT if active else Color("#424e70")
	button.add_theme_stylebox_override("normal", paper(fill, stroke, 11, pad))
	button.add_theme_stylebox_override("hover", paper(fill.lightened(.12), MINT, 11, pad))
	button.add_theme_stylebox_override("pressed", paper(fill.darkened(.12), MINT, 11, pad))
	button.add_theme_stylebox_override("disabled", paper(SHELL, INDIGO, 11, pad))
	var focus := paper(Color.TRANSPARENT, Color.WHITE, 11, pad)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
		button.add_theme_color_override("icon_" + state + "_color", ink)
	button.add_theme_color_override("icon_disabled_color", Color("#657190"))

static func input_skin(field: LineEdit) -> void:
	field.add_theme_stylebox_override("normal", paper(Color("#0e142a"), INDIGO, 11, Vector2(15, 8)))
	field.add_theme_stylebox_override("focus", paper(Color("#0e142a"), MINT, 11, Vector2(15, 8)))
	field.add_theme_color_override("font_color", Color.WHITE)
	field.add_theme_color_override("font_placeholder_color", MUTED)
	field.add_theme_color_override("caret_color", MINT)
	field.add_theme_color_override("clear_button_color", MUTED)
	field.add_theme_color_override("clear_button_color_pressed", MINT)
	field.add_theme_color_override("selection_color", INDIGO)

static func paper(fill: Color, edge: Color, radius: int, pad := Vector2.ZERO) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	return box

static func button_skin(control: BaseButton, primary := false, pad := Vector2(15, 7), radius := 18) -> void:
	var base := CHERRY if primary else CARD
	var border := Color("#5243a1") if primary else SEAM
	var ink := Color.WHITE if primary else INK
	var normal := paper(base, border, radius, pad)
	normal.shadow_color = Color("#27345b20")
	normal.shadow_size = 2
	normal.shadow_offset = Vector2(0, 2)
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("hover", paper(Color("#6b59c7") if primary else Color("#e6ebff"), CHERRY, radius, pad))
	var pressed := paper(Color("#453897") if primary else Color("#d4daff"), CHERRY, radius, pad)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", paper(Color("#e9ebf4"), PAPER_EDGE, radius, pad))
	var focus := paper(Color.TRANSPARENT, Color("#5b59e7"), radius, pad)
	focus.draw_center = false
	focus.set_border_width_all(3)
	control.add_theme_stylebox_override("focus", focus)
	for state in ["normal", "hover", "hover_pressed", "pressed", "focus"]:
		control.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
		control.add_theme_color_override("icon_" + state + "_color", Color.WHITE if primary else CHERRY)
	control.add_theme_color_override("icon_disabled_color", Color("#989fba"))

func _init() -> void:
	var tray := paper(MILK, SEAM, 21, Vector2(23, 20))
	tray.set_border_width_all(2)
	tray.border_width_bottom = 2
	tray.shadow_color = Color("11173041")
	tray.shadow_size = 7
	tray.shadow_offset = Vector2(1, 5)
	add_theme_stylebox_override("panel", tray)
