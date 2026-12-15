extends Control

const Map := preload("res://games/harbor/harbor_map.gd")
const Progress := preload("res://games/harbor/harbor_progress.gd")
const INK := Color("#152a31")
const LINE := Color("#38525a")
const WATER := Color("#285760")
const PLAYER := Color("#ffe3a1")
const CARS := Color("#93e2d5")
const RIVALS := Color("#f5a989")
const CITIZENS := Color("#f2d59e")

signal location_chosen(point: Vector2)
var expanded := false
var buildings: Array[Rect2] = []
var point := Vector2.ZERO
var forward := Vector2.UP
var driving := false
var cars: Array[Vector2] = []
var boats: Array[Vector2] = []
var planes: Array[Vector2] = []
var rivals: Array[Vector2] = []
var citizens: Array[Vector2] = []
var party: Array[Vector2] = []
var route := PackedVector2Array()
var destination := Vector2.INF
var discovered := {}
var sea_route := false
var air_route := false
var _background := StyleBoxFlat.new()

func _ready() -> void:
	clip_contents = true
	if not expanded:
		custom_minimum_size = Vector2(173, 174)
	mouse_filter = Control.MOUSE_FILTER_STOP if expanded else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if expanded else CURSOR_ARROW
	_background.bg_color = INK
	_background.set_corner_radius_all(8)

func _draw() -> void:
	var world_bounds := _view_bounds()
	var world_size := world_bounds.size
	var inset := map_rect()
	if not inset.has_area(): return
	var metres_to_pixels := inset.size.x / world_size.x
	var font := get_theme_default_font()
	draw_style_box(_background, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(7,17), "潮汐港", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e5ebe0"))
	draw_string(font, Vector2(size.x-27,17), "北", HORIZONTAL_ALIGNMENT_CENTER, 20, 13, PLAYER)
	if expanded:
		var chart_uv := Rect2((world_bounds.position - Map.BOUNDS.position) / Map.BOUNDS.size,
			world_bounds.size / Map.BOUNDS.size)
		draw_texture_rect_region(Map.chart_texture(), inset, chart_uv)
	else:
		var chart_bounds := Map.mini_chart_bounds(point)
		var chart_uv := Rect2((world_bounds.position - chart_bounds.position) / chart_bounds.size,
			world_bounds.size / chart_bounds.size)
		draw_texture_rect_region(Map.mini_chart_texture(point), inset, chart_uv)
	for footprint in buildings:
		var corner := _project(footprint.position, inset)
		draw_rect(Rect2(corner,_project(footprint.end, inset)-corner), Color("#566765"))
	for edge: Array in Map.ROADS:
		var tint := Color("ecd0a0") if edge[0] == "bridge" and edge[1] == "island_entry" else LINE
		draw_line(_project(Map.JUNCTIONS[edge[0]], inset), _project(Map.JUNCTIONS[edge[1]], inset),
			tint, maxf(1.05, edge[2] * metres_to_pixels * .69), true)
	for road: Array in Map.MACRO_ROUTES:
		for index in road.size() - 1:
			var start: Vector2 = road[index]
			var finish: Vector2 = road[index + 1]
			var closest := Geometry2D.get_closest_point_to_segment(world_bounds.get_center(), start, finish)
			if expanded or world_bounds.get_center().distance_to(closest) < world_bounds.size.length() * .53:
				draw_line(_project(start, inset), _project(finish, inset), Color("b9a483"), maxf(1.4, 9.0 * metres_to_pixels), true)
	var runway_start := _project(Map.AIRFIELD_RUNWAY.position, inset)
	var runway_end := _project(Map.AIRFIELD_RUNWAY.end, inset)
	var runway_rect := Rect2(runway_start, runway_end - runway_start)
	draw_rect(runway_rect, Color("#505c5d"))
	draw_line(runway_rect.position + Vector2(runway_rect.size.x * .5, 0),
		runway_rect.position + Vector2(runway_rect.size.x * .5, runway_rect.size.y), Color("#d8d5be"), maxf(1.0, metres_to_pixels * .34), true)
	for region: Dictionary in Map.REGIONS.values():
		var area := _project(region.point, inset)
		draw_circle(area, 1.65, Color("fcdeaa"), true, -1, true)
		if expanded:
			draw_string_outline(font, area + Vector2(9, -7), region.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, INK)
			draw_string(font, area + Vector2(9, -7), region.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("f5e5bc"))
	if expanded:
		for region: Dictionary in Map.MACRO_REGIONS.values():
			var area := _project(region.point, inset)
			draw_circle(area, 2.0, Color("fcdeaa"), true, -1, true)
			draw_string_outline(font, area + Vector2(8, -7), region.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, INK)
			draw_string(font, area + Vector2(8, -7), region.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f5e5bc"))
	if route.size() > 1:
		var line := PackedVector2Array()
		for stop: Vector2 in route:
			line.append(_project(stop, inset))
		draw_polyline(line, INK, 6.7 if expanded else 4, true)
		var route_color := Color("d6c2ff") if air_route else (Color("99e7ff") if sea_route else Color("ffd393"))
		draw_polyline(line, route_color, 3.4 if expanded else 2.1, true)
	if expanded:
		for id: String in Map.DOCKS:
			var pier := _project(Map.DOCKS[id].berth, inset)
			var ink := Color("c6f0ef")
			var hook := PackedVector2Array([pier + Vector2(-4,-3), pier + Vector2(-4,3), pier + Vector2(4,3), pier + Vector2(4,-3)])
			draw_polyline(hook, INK, 4.3, true)
			draw_polyline(hook, ink, 1.9, true)
			var name_tag := "港口泊位" if id == "harbor" else ("货运泊位" if id == "cargo" else "海岛泊位")
			draw_string_outline(font, pier + Vector2(-70,0), name_tag, HORIZONTAL_ALIGNMENT_RIGHT, 62, 13, 4, INK)
			draw_string(font, pier + Vector2(-70,0), name_tag, HORIZONTAL_ALIGNMENT_RIGHT, 62, 13, ink)
		for course: Dictionary in Progress.CHALLENGES.values():
			var pin := _project(course.gates[0], inset)
			var tint := Color("ffce82") if course.mode == "car" else (Color("d6c2ff") if course.mode == "plane" else Color("a8e9ff"))
			draw_line(pin + Vector2(-3,4), pin + Vector2(-3,-7), INK, 4)
			draw_colored_polygon(PackedVector2Array([pin + Vector2(-3,-7), pin + Vector2(7,-4), pin + Vector2(-3,0)]), tint)
			draw_string_outline(font, pin + Vector2(8, 16), course.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, INK)
			draw_string(font, pin + Vector2(8, 16), course.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
		for id: String in Map.LANDMARKS:
			if not expanded and not world_bounds.grow(40.0).has_point(Map.LANDMARKS[id].point):
				continue
			var pin := _project(Map.LANDMARKS[id].point, inset)
			draw_circle(pin, 6.0, INK, true, -1, true)
			draw_circle(pin, 4.0, Color("a7e0b8") if discovered.has(id) else Color("f5d7a4"), true, -1, true)
			draw_string_outline(font, pin + Vector2(8, 15), Map.LANDMARKS[id].title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, INK)
			draw_string(font, pin + Vector2(8, 15), Map.LANDMARKS[id].title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("fae7c5"))
	if destination.is_finite():
		draw_arc(_project(destination, inset), 8.5 if expanded else 4.3, 0, TAU, 20, Color("ffe1a0"), 1.8, true)
	for target in cars:
		_car_marker(_project(target, inset))
	for target in boats:
		var at := _project(target, inset)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0,-3),at + Vector2(3,2),at + Vector2(-3,2)]), Color("b4e4ff"))
	for target in planes:
		var at := _project(target, inset)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0,-5), at + Vector2(2.1,2.1),
			at + Vector2(0,1.0), at + Vector2(-2.1,2.1)]), Color("ffe3a1"))
	for target in rivals:
		_rival_marker(_project(target, inset))
	for target in citizens:
		var resident := _project(target, inset)
		draw_circle(resident, 3.0, INK, true, -1, true)
		draw_circle(resident, 1.8, CITIZENS, true, -1, true)
	for friend: Vector2 in party:
		draw_circle(_project(friend, inset), 4.1, Color("f8acc6"), true, -1, true)
	var baseline := size.y - 10
	_car_marker(Vector2(15,baseline-3))
	draw_string(font, Vector2(26,baseline+2), "车辆", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CARS)
	var vessel := Vector2(69,baseline-3)
	draw_colored_polygon(PackedVector2Array([vessel + Vector2(0,-3),vessel + Vector2(3,2),vessel + Vector2(-3,2)]), Color("b4e4ff"))
	draw_string(font, Vector2(77,baseline+2), "快艇", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("b4e4ff"))
	_rival_marker(Vector2(120,baseline-3))
	draw_string(font, Vector2(130,baseline+2), "切磋对手" if expanded else "切磋", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, RIVALS)
	if expanded:
		var resident_legend := Vector2(194, baseline - 3)
		draw_circle(resident_legend, 3.0, INK, true, -1, true)
		draw_circle(resident_legend, 1.8, CITIZENS, true, -1, true)
		draw_string(font, resident_legend + Vector2(8, 5), "居民", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CITIZENS)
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
	var bounds := _view_bounds()
	var uv := (at - bounds.position) / bounds.size
	if expanded:
		uv = uv.clamp(Vector2.ZERO, Vector2.ONE)
	return rect.position + rect.size * uv

func map_rect() -> Rect2:
	var available := size - Vector2(14, 50)
	var bounds := _view_bounds()
	var scale_to_fit := minf(available.x / bounds.size.x, available.y / bounds.size.y)
	var extent := bounds.size * maxf(0.0, scale_to_fit)
	return Rect2(Vector2((size.x - extent.x) * .5, 25), extent)

func _view_bounds() -> Rect2:
	if expanded:
		return Map.BOUNDS
	var extent := Vector2(680.0, 680.0)
	var origin := (point - extent * .5).clamp(Map.BOUNDS.position, Map.BOUNDS.end - extent)
	return Rect2(origin, extent)

func _gui_input(event: InputEvent) -> void:
	if not expanded or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var rect := map_rect()
	if rect.has_point(event.position):
		var bounds := _view_bounds()
		location_chosen.emit(bounds.position + (event.position - rect.position) / rect.size * bounds.size)
		accept_event()
