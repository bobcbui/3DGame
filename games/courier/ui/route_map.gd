extends Control

const Grid = preload("res://games/courier/world/street_grid.gd")
const INK := Color("#20372f")
const PAPER := Color("#fff5df")
const PICKUP := Color("#ffc754")
const DELIVERY := Color("#68e3c3")
const SCALE := 1.64
const MAP_ORIGIN := Vector2(20, 32)

var grid: Grid
var route := PackedVector2Array()
var rider := Vector2.ZERO
var heading := 0.0
var target := Vector2.ZERO
var carrying := false
var _font := SystemFont.new()
var _background := StyleBoxFlat.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	position += Vector2(-253, 134)
	size = Vector2(229, 164)
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Arial"])
	_background.bg_color = Color("#20372ff5")
	_background.set_corner_radius_all(7)
	_background.border_color = Color("#627669")
	_background.set_border_width_all(1)

func update_route(player: Vector2, yaw: float, goal: Vector2, path: PackedVector2Array, has_food: bool) -> void:
	rider = player
	heading = yaw
	target = goal
	route = path
	carrying = has_food
	queue_redraw()

func _map(point: Vector2) -> Vector2:
	return MAP_ORIGIN + (point - Grid.BOUNDS.position) * SCALE

func _draw() -> void:
	if not grid:
		return
	var accent := DELIVERY if carrying else PICKUP
	draw_style_box(_background, Rect2(Vector2.ZERO, size))
	draw_string(_font, Vector2(15, 22), "街区路线", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PAPER)
	draw_string(_font, Vector2(200, 22), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PAPER)
	for segment in grid.segments:
		draw_line(_map(segment[0]), _map(segment[1]), Color("#75867a"), 12, true)
	for row in range(3):
		draw_string(_font, _map(Vector2(57.0, Grid.STREETS[row])) + Vector2(4, 4), str(row + 1),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#c9d5c8"))
	if route.size() >= 2:
		var line := PackedVector2Array()
		for point in route:
			line.append(_map(point))
		draw_polyline(line, accent, 3.0, true)
	draw_circle(_map(target), 5.0, INK, true, -1, true)
	draw_circle(_map(target), 3.8, accent, true, -1, true)
	var direction := Vector2(sin(heading), cos(heading))
	var side := direction.orthogonal()
	var icon := _map(rider)
	var pointer := PackedVector2Array([icon + direction * 9.0, icon - direction * 5.0 + side * 5.4,
		icon - direction * 2.5, icon - direction * 5.0 - side * 5.4])
	draw_colored_polygon(pointer, PAPER)
	pointer.append(pointer[0])
	draw_polyline(pointer, INK, 1.2, true)
	draw_string(_font, Vector2(14, 153), "1 桂花街   2 槐安路   3 南门街", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PAPER)
