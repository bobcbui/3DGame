extends Control

const ROOM := preload("res://games/cultivation/cultivation_trial_collision.gd")
const FONT := preload("res://assets/ui_font.ttc")
const FLOOR := Color("233a35")
const BORDER := Color("769387")
const PLAYER := Color("b7f2d4")
const EXIT := Color("88e8e2")
const GUARDIAN := Color("f2ae97")
const REWARD := Color("f1d29c")

var _state: Dictionary = {}

func _init() -> void:
	custom_minimum_size.y = 345.0
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func present(state: Dictionary) -> void:
	_state = state
	queue_redraw()

func _draw() -> void:
	if _state.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("142421"))
	var meters := Vector2(ROOM.DECK_SIZE.x, ROOM.DECK_SIZE.z)
	var scale_to_map := minf((size.x - 98.0) / meters.x, (size.y - 62.0) / meters.y)
	var room := Rect2((size - meters * scale_to_map) * 0.5, meters * scale_to_map)
	draw_rect(room, FLOOR)
	draw_rect(room, BORDER, false, 2.0)
	for x in [-4.0, 0.0, 4.0]:
		draw_line(room.get_center() + Vector2(x * scale_to_map, -room.size.y * 0.5),
			room.get_center() + Vector2(x * scale_to_map, room.size.y * 0.5), Color("304b43"))
	for z in [-4.0, 0.0, 4.0]:
		draw_line(room.get_center() + Vector2(-room.size.x * 0.5, z * scale_to_map),
			room.get_center() + Vector2(room.size.x * 0.5, z * scale_to_map), Color("304b43"))
	draw_string(FONT, Vector2(room.get_center().x - 8.0, room.position.y - 10.0), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, BORDER)
	_mark(room, scale_to_map, _state.exit, "归山阵", EXIT)
	_mark(room, scale_to_map, _state.guardian, "首领", GUARDIAN)
	_mark(room, scale_to_map, _state.reward, "宝匣", REWARD)
	var here := room.get_center() + Vector2(_state.player) * scale_to_map
	var facing := Vector2(sin(float(_state.facing)), cos(float(_state.facing)))
	var edge := facing.orthogonal()
	draw_colored_polygon(PackedVector2Array([here + facing * 12, here - facing * 6 + edge * 7,
		here - facing * 2, here - facing * 6 - edge * 7]), PLAYER)
	draw_string(FONT, here + Vector2(13, -9), "你", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PLAYER)

func _mark(room: Rect2, scale_to_map: float, point: Vector2, caption: String, tint: Color) -> void:
	if not point.is_finite():
		return
	var at := room.get_center() + point * scale_to_map
	draw_colored_polygon(PackedVector2Array([at + Vector2.UP * 7, at + Vector2.RIGHT * 7,
		at + Vector2.DOWN * 7, at + Vector2.LEFT * 7]), tint)
	draw_string(FONT, at + Vector2(12, 5), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tint)
