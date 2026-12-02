extends Control

const World := preload("res://games/harbor/harbor_world.gd")
const INK := Color("#152a31")
const LINE := Color("#38525a")
const WATER := Color("#285760")
const PLAYER := Color("#ffe3a1")
const CARS := Color("#93e2d5")
const RIVALS := Color("#f5a989")

var point := Vector2.ZERO
var forward := Vector2.UP
var driving := false
var cars: Array[Vector2] = []
var rivals: Array[Vector2] = []
var _background := StyleBoxFlat.new()

func _ready() -> void:
	custom_minimum_size = Vector2(173, 152)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.bg_color = INK
	_background.set_corner_radius_all(8)

func _draw() -> void:
	var inset := Rect2(Vector2(7, 7), size - Vector2(14, 14))
	draw_style_box(_background, Rect2(Vector2.ZERO, size))
	var coast := _project(Vector2(0, 22.0), inset).y
	draw_rect(Rect2(Vector2(inset.position.x, coast), Vector2(inset.size.x, inset.end.y - coast)), WATER)
	for x in [-51.0, 0.0, 47.0]:
		draw_line(_project(Vector2(x, World.NORTH), inset), _project(Vector2(x, 19), inset), LINE, 4.2)
	for z in [-24.0, 11.0]:
		draw_line(_project(Vector2(World.WEST, z), inset), _project(Vector2(World.EAST, z), inset), LINE, 4.2)
	for x in [-49.0, 33.0]:
		draw_line(_project(Vector2(x, 19), inset), _project(Vector2(x, 44), inset), LINE.lightened(0.28), 3.4)
	draw_line(Vector2(inset.position.x, coast), Vector2(inset.end.x, coast), Color("#668781"), 1.0)
	for target in cars:
		draw_circle(_project(target, inset), 3.3, CARS)
	for target in rivals:
		draw_circle(_project(target, inset), 2.8, RIVALS)
	var center := _project(point, inset)
	var lateral := forward.orthogonal()
	var arrow := PackedVector2Array([center + forward * 6.6, center - forward * 4.4 + lateral * 4.0,
		center - forward * 2.4, center - forward * 4.4 - lateral * 4.0])
	draw_colored_polygon(arrow, CARS if driving else PLAYER)

func _project(at: Vector2, rect: Rect2) -> Vector2:
	var u := clampf(inverse_lerp(World.WEST, World.EAST, at.x), 0.0, 1.0)
	var v := clampf(inverse_lerp(World.NORTH, World.SOUTH, at.y), 0.0, 1.0)
	return rect.position + rect.size * Vector2(u, v)
