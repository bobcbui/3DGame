extends Control

const World := preload("res://games/harbor/harbor_world.gd")
const INK := Color("#152a31")
const LINE := Color("#38525a")
const WATER := Color("#285760")
const PLAYER := Color("#ffe3a1")
const CARS := Color("#93e2d5")
const RIVALS := Color("#f5a989")

var buildings: Array[Rect2] = []
var point := Vector2.ZERO
var forward := Vector2.UP
var driving := false
var cars: Array[Vector2] = []
var rivals: Array[Vector2] = []
var _background := StyleBoxFlat.new()

func _ready() -> void:
	custom_minimum_size = Vector2(173, 174)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.bg_color = INK
	_background.set_corner_radius_all(8)

func _draw() -> void:
	var world_size := Vector2(World.EAST - World.WEST, World.SOUTH - World.NORTH)
	var available := size - Vector2(14, 50)
	var metres_to_pixels := minf(available.x/world_size.x, available.y/world_size.y)
	var extent := world_size * metres_to_pixels
	var inset := Rect2(Vector2((size.x - extent.x)*0.5, 25), extent)
	var font := get_theme_default_font()
	draw_style_box(_background, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(7,17), "港区地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e5ebe0"))
	draw_string(font, Vector2(size.x-27,17), "北", HORIZONTAL_ALIGNMENT_CENTER, 20, 13, PLAYER)
	for footprint in buildings:
		var corner := _project(footprint.position, inset)
		draw_rect(Rect2(corner,_project(footprint.end, inset)-corner), Color("#566765"))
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
		_car_marker(_project(target, inset))
	for target in rivals:
		_rival_marker(_project(target, inset))
	var baseline := size.y - 10
	_car_marker(Vector2(15,baseline-3))
	draw_string(font, Vector2(26,baseline+2), "车辆", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CARS)
	_rival_marker(Vector2(92,baseline-3))
	draw_string(font, Vector2(102,baseline+2), "切磋对手", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, RIVALS)
	var center := _project(point, inset)
	var lateral := forward.orthogonal()
	var arrow := PackedVector2Array([center + forward * 6.6, center - forward * 4.4 + lateral * 4.0,
		center - forward * 2.4, center - forward * 4.4 - lateral * 4.0])
	draw_circle(center, 7.0, INK, true, -1, true)
	if driving:
		draw_arc(center,7.6,0,TAU,24,CARS,1.4,true)
	draw_colored_polygon(arrow, PLAYER)

func _car_marker(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(4.2,2.6),Vector2(8.4,5.2)), CARS)
	draw_line(at - Vector2(1.4,1.7),at - Vector2(1.4,-1.7), INK,1.3)

func _rival_marker(at: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*4.1, at+Vector2.RIGHT*3.5,
		at+Vector2.DOWN*4.1, at+Vector2.LEFT*3.5]), RIVALS)

func _project(at: Vector2, rect: Rect2) -> Vector2:
	var u := clampf(inverse_lerp(World.WEST, World.EAST, at.x), 0.0, 1.0)
	var v := clampf(inverse_lerp(World.NORTH, World.SOUTH, at.y), 0.0, 1.0)
	return rect.position + rect.size * Vector2(u, v)
