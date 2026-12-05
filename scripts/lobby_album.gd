extends PanelContainer
## Rose-tinted paper and soft stitched edges for the shared character screens.

const MILK := Color("#fff6f1")
const CARD := Color("#fffdfa")
const INK := Color("#512c41")
const TYPE := Color("#775260")
const CHERRY := Color("#a93d65")
const PETAL := Color("#fbe0e6")
const SEAM := Color("#e4a9b7")
const PAPER_EDGE := Color("#ecc6cf")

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
	var border := Color("#933354") if primary else SEAM
	var ink := Color.WHITE if primary else INK
	var normal := paper(base, border, radius, pad)
	normal.shadow_color = Color("#88455d29")
	normal.shadow_size = 2
	normal.shadow_offset = Vector2(0, 2)
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("hover", paper(Color("#bd4971") if primary else Color("#ffe9ef"), CHERRY, radius, pad))
	var pressed := paper(Color("#903050") if primary else Color("#f7c9d6"), CHERRY, radius, pad)
	control.add_theme_stylebox_override("pressed", pressed)
	control.add_theme_stylebox_override("hover_pressed", pressed)
	control.add_theme_stylebox_override("disabled", paper(Color("#f7e9e7"), PAPER_EDGE, radius, pad))
	var focus := paper(Color.TRANSPARENT, Color("#963152"), radius, pad)
	focus.draw_center = false
	focus.set_border_width_all(3)
	control.add_theme_stylebox_override("focus", focus)
	for state in ["normal", "hover", "hover_pressed", "pressed", "focus"]:
		control.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
		control.add_theme_color_override("icon_" + state + "_color", Color.WHITE if primary else CHERRY)
	control.add_theme_color_override("icon_disabled_color", Color("#b595a0"))

func _init() -> void:
	var tray := paper(MILK, SEAM, 21, Vector2(23, 20))
	tray.set_border_width_all(2)
	tray.border_width_bottom = 2
	tray.shadow_color = Color("7044542a")
	tray.shadow_size = 7
	tray.shadow_offset = Vector2(1, 5)
	add_theme_stylebox_override("panel", tray)
