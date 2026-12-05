extends Control

signal selected(cell: Vector2i)
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const FONT := preload("res://assets/ui_font.ttc")
const INK := Color("243e39")
const GOLD := Color("edcc85")
var focus_cell := Vector2i.ZERO
var player_cell := Vector2i.ZERO
var query := ""
var discovered := {}

func _ready() -> void:
	custom_minimum_size = Vector2(320, 312)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _grid() -> Rect2:
	return Rect2(47, 3, maxf(1, size.x - 50), maxf(1, size.y - 6))

func _cell(p: Vector2) -> Vector2i:
	var rect := _grid()
	return Vector2i(((p - rect.position) * 10.0 / rect.size).floor()).clamp(Vector2i.ZERO, Vector2i(9,9))

func matches(site: Dictionary) -> bool:
	if site.id==Atlas.Huawu.CITY and not query.is_empty():
		for id: String in Atlas.Ridge.MARKS:
			if discovered.has(id) and str(Atlas.Ridge.MARKS[id][1]).containsn(query): return true
	return query.is_empty() or (str(site.province) + str(site.title) + str(Atlas.KINDS[site.kind]) + "Lv." + str(site.level)).containsn(query)

func _get_tooltip(at: Vector2) -> String:
	var site := Atlas.site(_cell(at))
	return "%s · %s  |  %s  Lv.%d" % [site.province, site.title, Atlas.KINDS[site.kind], site.level]

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _grid().has_point(event.position):
		grab_focus()
		selected.emit(_cell(event.position))
		accept_event()
	elif event is InputEventKey and event.pressed:
		var offset: Vector2i = {KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT}.get(event.keycode, Vector2i.ZERO)
		if offset != Vector2i.ZERO:
			selected.emit((focus_cell + offset).clamp(Vector2i.ZERO, Vector2i(9,9)))
			accept_event()

func _draw() -> void:
	var frame := _grid()
	var tile := frame.size / 10.0
	for y in 10:
		var baseline := frame.position.y + tile.y * (y + 0.5) + 5
		draw_string(FONT, Vector2(2,baseline), Atlas.PROVINCES[y], HORIZONTAL_ALIGNMENT_CENTER, 39, 14, GOLD)
		for x in 10:
			var c := Vector2i(x,y)
			var site := Atlas.site(c)
			var rect := Rect2(frame.position + Vector2(c) * tile, tile).grow(-1.25)
			var shade: Color = site.color
			shade = INK.lerp(shade, 0.67 - 0.038 * site.level)
			var match_query := matches(site)
			draw_rect(rect, shade if match_query else shade.darkened(0.57))
			if c==Vector2i(3,0) and discovered.has("fork"):
				draw_circle(rect.end-Vector2(5,5),2.8,GOLD)
			if c == focus_cell:
				draw_rect(rect, GOLD, false, 2.5)
			if c == player_cell:
				draw_circle(rect.position + Vector2(6,6), 2.8, Color("fff0b1"))
			var name_text: String = site.title
			if rect.size.x < 55:
				name_text = name_text.left(2)
			draw_string(FONT, Vector2(rect.position.x,baseline), name_text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, Color.WHITE if match_query else Color("99978b"))
