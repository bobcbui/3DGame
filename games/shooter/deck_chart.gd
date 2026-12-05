extends Control

const CargoShip := preload("res://games/shooter/cargo_ship.gd")
const BOW_Z := -45.2
const STERN_Z := 40.1
const PAPER := Color("#a9c6c4")
const YOU := Color("#ffc976")

var ship: CargoShip
var point := Vector2.ZERO
var heading := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(80, 131)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func locate(world_point: Vector3, yaw: float) -> bool:
	var next := Vector2(world_point.x, world_point.z)
	var moved := point.distance_squared_to(next) >= 0.0004
	if not moved and absf(angle_difference(heading, yaw)) < 0.003:
		return false
	point = next
	heading = yaw
	queue_redraw()
	return moved

func section() -> String:
	var lengthwise := "船尾" if point.y > 10.0 else ("船首" if point.y < -10.0 else "中段")
	var crosswise := "中线"
	if absf(point.x) > 4.0:
		crosswise = "左舷" if point.x < 0.0 else "右舷"
	return "%s · %s" % [lengthwise, crosswise]

func _draw() -> void:
	if not ship:
		return
	var deck := CargoShip.PLAY_DECK
	var metres := minf((size.y - 8) / (STERN_Z - BOW_Z), (size.x - 10) / deck.size.x)
	var zero := Vector2(size.x * 0.5, size.y * 0.5 - (BOW_Z + STERN_Z) * 0.5 * metres)
	var outline := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, BOW_Z), Vector2(12.4,-36.7), Vector2(deck.end.x,deck.position.y),
			deck.end, Vector2(14.7,STERN_Z), Vector2(-14.7,STERN_Z), Vector2(deck.position.x,deck.end.y),
			deck.position, Vector2(-12.4,-36.7)]:
		outline.append(zero + corner * metres)
	draw_colored_polygon(outline, Color("#32525c"))
	outline.append(outline[0])
	draw_polyline(outline, PAPER, 1.25, true)
	for footprint in ship.containers:
		draw_rect(Rect2(zero + footprint.position * metres, footprint.size * metres), Color("#87adb0"))
	for footprint in ship.cases:
		draw_rect(Rect2(zero + footprint.position * metres, footprint.size * metres), Color("#bcaa86"))
	draw_line(zero + Vector2(deck.position.x,deck.end.y)*metres, zero + deck.end*metres, PAPER, 1.0)
	var position_on_map := zero + point * metres
	var forward := Vector2(-sin(heading), -cos(heading))
	var side := forward.orthogonal()
	draw_circle(position_on_map, 6.6, Color("#203941"), true, -1, true)
	draw_colored_polygon(PackedVector2Array([position_on_map + forward*7.1,
		position_on_map - forward*4.3 + side*4.4, position_on_map - forward*2.0,
		position_on_map - forward*4.3 - side*4.4]), YOU)
