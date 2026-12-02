extends Control

signal site_selected(site_id: String)
signal site_marked(site_id: String)
signal detail_selected(site_id: String, candidates: Array[String])
signal point_selected(point: Vector2)
signal point_marked(point: Vector2)
signal marker_cleared

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Journey := Data.Journey
const FONT := preload("res://assets/ui_font.ttc")
const MAP_MIN := Vector2.ONE * -Journey.SWIM_LIMIT
const MAP_SIZE := Vector2.ONE * (2.0 * Journey.SWIM_LIMIT)
const MARKER_RADIUS := 7.5
const DETAIL_CANDIDATE_RADIUS := 16.0
const DETAIL_REPEAT_RADIUS := 4.0
const GROUND_COLOR := Color("9dd0ae")
const CITY_COLOR := Color("e9c481")
const REALM_COLOR := Color("c5bee7")
const PRACTICE_COLOR := Color("e9ac82")
const TRACKED_COLOR := Color("8cc8d2")
const STATION_ORDER_COLOR := Color("e1a88e")
const MAP_BACKGROUND := Color("202d29")
const TEXT_OUTLINE := Color("18221e")
const ACTIVE_COLOR := Color("ffce77")
const HOVER_COLOR := Color("fff2d9")
const DETAIL_COLOR := Color("bee7c8")
const RIVER_COLOR := Color("385e60")
const SEA_COLOR := Color("2e484b")
const BRIDGE_COLOR := Color("ddb879")

var player := Vector2.ZERO
var destination := Vector2.INF
var tracked_site := Vector2.INF
var free_marker := false
var preview_point := Vector2.INF
var station_target := Vector2.INF
var sites := Data.atlas_sites()
var routes := Data.Waypoints.routes()
var hover := ""
var detail_mode := false:
	set(value):
		if detail_mode != value:
			detail_mode = value
			_last_detail_click = Vector2.INF
			if is_node_ready():
				_position_titles()
var detail_site := "":
	set(value):
		if detail_site != value:
			detail_site = value
			if detail_mode and is_node_ready():
				_position_titles()
var title_rects: Dictionary[String, Rect2] = {}
var _last_detail_click := Vector2.INF
var _last_detail_candidates: Array[String] = []
var _river := Journey.river_outline(Journey.RIVER_LEFT, Journey.RIVER_RIGHT)
var _coast := Journey.coast_outline()
var _lake := Journey.lake_outline()
var _roads: Array[PackedVector2Array] = []

func _ready() -> void:
	for edge: Array in routes:
		_roads.append(Journey.road_path(sites[edge[0]].point, sites[edge[1]].point, str(edge[0])))
	mouse_exited.connect(_set_hover.bind(""))
	resized.connect(_position_titles)
	_position_titles()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MAP_BACKGROUND)
	var map_rect := _map_rect()
	draw_rect(map_rect, SEA_COLOR)
	var shore := _project_polygon(_coast)
	draw_colored_polygon(shore, MAP_BACKGROUND)
	_draw_contours(map_rect)
	shore.append(shore[0])
	draw_polyline(shore, Color("6e8a76"), 1.2, true)
	draw_colored_polygon(_project_polygon(_river), RIVER_COLOR)
	draw_colored_polygon(_project_polygon(_lake), RIVER_COLOR)
	draw_string(FONT, _project(Journey.LAKE_CENTER) + Vector2(-18, 4), "云汀湖",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("a8ccc8"))
	for index in routes.size():
		var edge: Array = routes[index]
		var selected := hover in edge or (detail_mode and detail_site in edge)
		var hub := Data.Cities.SITES.has(edge[0]) and Data.Cities.SITES.has(edge[1])
		var route_color := Color("665e4a") if hub else Color("515348")
		var path := PackedVector2Array()
		for point: Vector2 in _roads[index]:
			path.append(_project(point))
		draw_polyline(path,
			Color("bda379") if selected else route_color, 1.85 if selected else 1.1, true)
	for bridge: Dictionary in Journey.BRIDGES:
		var north := _project(Vector2(bridge.x, bridge.north_z))
		var south := _project(Vector2(bridge.x, bridge.south_z))
		draw_line(north, south, TEXT_OUTLINE, 5.0, true)
		draw_line(north, south, BRIDGE_COLOR, 2.4, true)
	draw_dashed_line(_project(Data.GATE), _project(sites.trial.point), Color("648275"), 1.15, 5.0)
	var here := _project(player.clamp(MAP_MIN, MAP_MIN + MAP_SIZE))
	_draw_guides(here)
	for id: String in title_rects:
		var point := _project(sites[id].point)
		var title := title_rects[id]
		var anchor := point.clamp(title.position, title.end)
		if anchor.distance_squared_to(point) > 18.0 * 18.0:
			var tip := point.move_toward(anchor, 7.0)
			draw_line(tip, anchor, Color("6e7b68"), 1.0, true)
	for id: String in sites:
		_draw_marker(id, _project(sites[id].point))
	_draw_targets()
	for id: String in title_rects:
		if id != hover:
			_draw_title(id)
	if title_rects.has(hover):
		_draw_title(hover)
	draw_circle(here, 6.8, TEXT_OUTLINE, true, -1.0, true)
	draw_circle(here, 4.1, Color("b5ffe1"), true, -1.0, true)
	draw_string(FONT, Vector2(18, 27), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("dbc396"))
	var bridge_legend := Vector2(size.x - 70.0, 20.0)
	draw_line(bridge_legend - Vector2(0, 6), bridge_legend + Vector2(0, 6), BRIDGE_COLOR, 2.4, true)
	draw_string(FONT, bridge_legend + Vector2(8, 5), "陆桥", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, BRIDGE_COLOR)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("425447"), false, 1.0)

func _project_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point: Vector2 in points:
		projected.append(_project(point))
	return projected

func _draw_contours(map_rect: Rect2) -> void:
	var center := map_rect.get_center()
	for i in 6:
		var outline := PackedVector2Array()
		for n in 73:
			var a := TAU * n / 72.0
			var edge := 0.92 + 0.10 * sin(a * 3.0 + i * 0.17) + 0.07 * cos(a * 5.0 + i * 0.21)
			var radius := 0.49 + i * 0.053
			outline.append(center + map_rect.size * Vector2(cos(a) * 0.51, sin(a) * 0.45) * edge * radius)
		draw_polyline(outline, Color("37473d"), 0.9, true)

func _draw_guides(here: Vector2) -> void:
	if station_target != Vector2.INF:
		draw_dashed_line(here, _project(station_target), Color(STATION_ORDER_COLOR, 0.58), 1.3, 5.0, true, true)
	if tracked_site != Vector2.INF:
		draw_dashed_line(here, _project(tracked_site), Color(TRACKED_COLOR, 0.55), 1.25, 7.0, true, true)

func _draw_targets() -> void:
	if destination != Vector2.INF:
		var target := _project(destination)
		draw_arc(target, 11.6, 0, TAU, 36, TEXT_OUTLINE, 4.0, true)
		draw_arc(target, 11.6, 0, TAU, 36, ACTIVE_COLOR, 2.0, true)
	if station_target != Vector2.INF:
		var order := _project(station_target)
		var corners := PackedVector2Array([order + Vector2.UP * 15, order + Vector2.RIGHT * 15,
			order + Vector2.DOWN * 15, order + Vector2.LEFT * 15, order + Vector2.UP * 15])
		draw_polyline(corners, TEXT_OUTLINE, 3.2, true)
		draw_polyline(corners, STATION_ORDER_COLOR, 1.65, true)
	if tracked_site != Vector2.INF:
		var marker := _project(tracked_site)
		for quadrant in 4:
			var start := quadrant * PI * 0.5 + 0.16
			var finish := start + PI * 0.5 - 0.32
			draw_arc(marker, 16.8, start, finish, 12, TEXT_OUTLINE, 3.6, true)
			draw_arc(marker, 16.8, start, finish, 12, TRACKED_COLOR, 1.75, true)
	if detail_mode and sites.has(detail_site):
		var inspected := _project(sites[detail_site].point)
		draw_circle(inspected, 9.7, TEXT_OUTLINE, false, 3.25, true)
		draw_circle(inspected, 9.7, DETAIL_COLOR, false, 1.5, true)
	if preview_point.is_finite():
		var preview := _project(preview_point)
		draw_circle(preview, 6.6, TEXT_OUTLINE, false, 3.6, true)
		draw_circle(preview, 6.6, HOVER_COLOR, false, 1.45, true)
		draw_circle(preview, 1.45, HOVER_COLOR, true, -1.0, true)

func _draw_title(id: String) -> void:
	var label_rect := title_rects[id]
	var marker_font := _marker_font(id)
	var title: String = sites[id].title
	var baseline := label_rect.position + Vector2(0, marker_font)
	var tint := _title_color(id)
	var emphasized := hover == id or _title_priority(id) < 2
	if emphasized:
		var chip := label_rect.grow(2.5)
		draw_rect(chip, Color("303d32"))
		draw_rect(chip, Color(tint, 0.42), false, 1.0)
	draw_string_outline(FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, marker_font, 3, TEXT_OUTLINE)
	draw_string(FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, marker_font, tint)

func _title_color(id: String) -> Color:
	var point: Vector2 = sites[id].point
	if hover == id:
		return HOVER_COLOR
	if detail_mode and detail_site == id:
		return DETAIL_COLOR
	if point == destination:
		return ACTIVE_COLOR
	if point == tracked_site:
		return TRACKED_COLOR
	if point == station_target:
		return STATION_ORDER_COLOR
	if Data.Cities.SITES.has(id):
		return CITY_COLOR
	if id in Data.REALM_REWARD_ORDER:
		return REALM_COLOR
	if id == "practice":
		return PRACTICE_COLOR
	return Color("d1dac5")

func _draw_marker(id: String, point: Vector2) -> void:
	var radius := 6.2 if hover == id else 5.2
	draw_circle(point, 7.4, MAP_BACKGROUND, true, -1.0, true)
	if hover == id:
		draw_circle(point, MARKER_RADIUS + 0.75, Color("b8a787"), false, 1.2, true)
	if id in Data.REALM_REWARD_ORDER:
		var diamond := PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius,
			point + Vector2.DOWN * radius, point + Vector2.LEFT * radius])
		draw_colored_polygon(diamond, HOVER_COLOR if hover == id else REALM_COLOR)
	elif id == "practice":
		var span := Vector2.ONE * radius * 0.78
		draw_rect(Rect2(point - span, span * 2.0), HOVER_COLOR if hover == id else PRACTICE_COLOR)
	elif Data.Cities.SITES.has(id):
		var tint := HOVER_COLOR if hover == id else CITY_COLOR
		draw_circle(point, radius, tint, false, 1.8, true)
		draw_circle(point, 2.0, tint, true, -1.0, true)
	else:
		draw_circle(point, radius * 0.83, HOVER_COLOR if hover == id else GROUND_COLOR, true, -1.0, true)

func _get_cursor_shape(at_position: Vector2) -> int:
	return Control.CURSOR_ARROW if _site_at(at_position).is_empty() else Control.CURSOR_POINTING_HAND

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(_site_at(event.position))
		if hover.is_empty():
			tooltip_text = _bridge_title_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if detail_mode and event.button_index == MOUSE_BUTTON_LEFT:
			_inspect_at(event.position)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and free_marker and tracked_site.is_finite() \
				and event.position.distance_squared_to(_project(tracked_site)) <= 25.0:
			accept_event()
			marker_cleared.emit()
			return
		var id := _site_at(event.position)
		if not id.is_empty():
			accept_event()
			if event.button_index == MOUSE_BUTTON_LEFT:
				site_selected.emit(id)
			else:
				site_marked.emit(id)
			return
		var point := _unproject(event.position)
		if not point.is_finite():
			return
		accept_event()
		if event.button_index == MOUSE_BUTTON_LEFT:
			preview_point = point
			queue_redraw()
			point_selected.emit(point)
		else:
			point_marked.emit(point)

func detail_candidates_at(pixel: Vector2) -> Array[String]:
	var distances: Dictionary[String, float] = {}
	var candidates: Array[String] = []
	for id: String in sites:
		var distance := _project(sites[id].point).distance_squared_to(pixel)
		if distance <= DETAIL_CANDIDATE_RADIUS * DETAIL_CANDIDATE_RADIUS:
			distances[id] = distance
			candidates.append(id)
	candidates.sort_custom(func(a: String, b: String) -> bool:
		return a < b if distances[a] == distances[b] else distances[a] < distances[b])
	var direct := _site_at(pixel)
	if not direct.is_empty():
		candidates.erase(direct)
		candidates.push_front(direct)
	return candidates

func _inspect_at(pixel: Vector2) -> void:
	var repeat := _last_detail_click.distance_squared_to(pixel) <= DETAIL_REPEAT_RADIUS * DETAIL_REPEAT_RADIUS
	var candidates := _last_detail_candidates if repeat else detail_candidates_at(pixel)
	if not candidates.is_empty():
		accept_event()
		var next := (candidates.find(detail_site) + 1) % candidates.size() if repeat else 0
		_last_detail_click = pixel
		_last_detail_candidates = candidates
		preview_point = Vector2.INF
		detail_site = candidates[next]
		queue_redraw()
		detail_selected.emit(detail_site, candidates)
		return
	var point := _unproject(pixel)
	if point.is_finite():
		accept_event()
		_last_detail_click = Vector2.INF
		_last_detail_candidates = []
		detail_site = ""
		preview_point = point
		queue_redraw()
		point_selected.emit(point)

func _set_hover(id: String) -> void:
	if id == hover:
		return
	hover = id
	tooltip_text = "" if id.is_empty() else sites[id].title
	queue_redraw()

func _bridge_title_at(pixel: Vector2) -> String:
	for bridge: Dictionary in Journey.BRIDGES:
		var north := _project(Vector2(bridge.x, bridge.north_z))
		var south := _project(Vector2(bridge.x, bridge.south_z))
		var target := Geometry2D.get_closest_point_to_segment(pixel, north, south)
		if pixel.distance_squared_to(target) <= 25.0:
			return str(bridge.title)
	return ""

func _site_at(position_in_chart: Vector2) -> String:
	var closest := ""
	var distance := 13.0
	for id: String in sites:
		var current := _project(sites[id].point).distance_to(position_in_chart)
		if current < distance:
			distance = current
			closest = id
	if distance <= MARKER_RADIUS:
		return closest
	for id: String in title_rects:
		if title_rects[id].grow(2).has_point(position_in_chart):
			return id
	return closest

func _position_titles() -> void:
	title_rects.clear()
	if size.x < 100 or size.y < 100:
		return
	var occupied: Array[Rect2] = [Rect2(12, 9, 40, 26)]
	for site: Dictionary in sites.values():
		occupied.append(Rect2(_project(site.point) - Vector2.ONE * 7.0, Vector2.ONE * 14.0))
	var bounds := Rect2(Vector2.ONE * 4.0, size - Vector2.ONE * 8.0)
	var ordered := sites.keys()
	ordered.sort_custom(func(a: String, b: String):
		var rank := _title_priority(a) - _title_priority(b)
		return a < b if rank == 0 else rank < 0
	)
	for id: String in ordered:
		var point := _project(sites[id].point)
		var marker_font := _marker_font(id)
		var width := FONT.get_string_size(sites[id].title, HORIZONTAL_ALIGNMENT_LEFT, -1, marker_font).x
		var extent := Vector2(width, marker_font + 2)
		var gap := 14.0 if _title_priority(id) < 2 else 11.0
		var middle := -extent.y * 0.5
		var above := -extent.y - 10.0
		var offsets := [Vector2(gap, middle), Vector2(-width - gap, middle),
			Vector2(9, 9), Vector2(-width - 9, 9), Vector2(9, above), Vector2(-width - 9, above),
			Vector2(-width * 0.5, 11), Vector2(-width * 0.5, above),
			Vector2(12, 25), Vector2(-width - 12, 25), Vector2(12, above - 16), Vector2(-width - 12, above - 16)]
		for offset: Vector2 in offsets:
			var label_rect := Rect2(point + offset, extent)
			if not bounds.encloses(label_rect):
				continue
			var blocked := false
			for area in occupied:
				if area.intersects(label_rect.grow(2)):
					blocked = true
					break
			if not blocked:
				title_rects[id] = label_rect
				occupied.append(label_rect.grow(2))
				break
	queue_redraw()

func _marker_font(id: String) -> int:
	var compact := 1 if size.x < 740.0 or size.y < 320.0 else 0
	return 14 - compact + int(_title_priority(id) < 3)

func _title_priority(id: String) -> int:
	var point: Vector2 = sites[id].point
	if detail_mode and detail_site == id:
		return -1
	if point == destination:
		return 0
	if point == tracked_site or point == station_target:
		return 1
	if Data.Cities.SITES.has(id) or id in Data.REALM_REWARD_ORDER or id == "practice":
		return 2
	return 3

func _map_rect() -> Rect2:
	return Rect2(Vector2(27, 25), size - Vector2(61, 51))

func _project(point: Vector2) -> Vector2:
	var map_rect := _map_rect()
	return map_rect.position + (point - MAP_MIN) / MAP_SIZE * map_rect.size

func _unproject(pixel: Vector2) -> Vector2:
	var map_rect := _map_rect()
	if not pixel.is_finite() or not map_rect.has_point(pixel):
		return Vector2.INF
	return MAP_MIN + (pixel - map_rect.position) / map_rect.size * MAP_SIZE
