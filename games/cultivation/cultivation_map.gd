extends Control

signal site_selected(site_id: String)
signal site_marked(site_id: String)
signal detail_selected(site_id: String, candidates: Array[String])
signal point_selected(point: Vector2)
signal point_marked(point: Vector2)
signal zoom_changed(value: float)
signal marker_cleared

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Journey := Data.Journey
const Opening := preload("res://games/cultivation/cultivation_opening_book.gd")
const Estate := preload("res://games/cultivation/cultivation_revival_book.gd")
const FONT := preload("res://assets/ui_font.ttc")
const Chart := preload("res://games/cultivation/cultivation_chart_survey.gd")
const Relief := preload("res://games/cultivation/cultivation_map_relief.gd")
const MAP_MIN := Data.Yunling.CHART_BOUNDS.position
const MAP_SIZE := Data.Yunling.CHART_BOUNDS.size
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
const BRIDGE_COLOR := Color("ddb879")

var repaired: Array[String] = []
var opening_active := false
var trestle_raised := false
var player := Vector2.ZERO
var destination := Vector2.INF
var tracked_site := Vector2.INF
var free_marker := false
var preview_point := Vector2.INF
var station_target := Vector2.INF
var sites := Data.atlas_sites()
var routes := Data.Waypoints.routes()
var zoom := 1.0
var hidden_layers: Array[String] = []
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
var _roads: Array[PackedVector2Array] = []

func _ready() -> void:
	clip_contents = true
	for edge: Array in routes:
		_roads.append(Journey.road_path(sites[edge[0]].point, sites[edge[1]].point, str(edge[0])))
	mouse_exited.connect(_set_hover.bind(""))
	resized.connect(_position_titles)
	_position_titles()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MAP_BACKGROUND)
	var map_rect := _map_rect()
	draw_texture_rect(Chart.texture(), map_rect, false)
	var plot_start := _project(Data.Sect.BUILDING_GROUND.position)
	var building_ground := Rect2(plot_start, _project(Data.Sect.BUILDING_GROUND.end) - plot_start)
	draw_rect(building_ground, Color("73956865"))
	draw_rect(building_ground, Color("dabf83"), false, 1.0)
	draw_polyline(_project_polygon(Data.Yunling.approach(sites)), Color("d5bd8a"), 1.6, true)
	for trail: PackedVector2Array in Data.Yunling.trails:
		if trail == Data.Yunling.descent:
			draw_polyline(_project_polygon(trail), Relief.INK, 3.4, true)
			draw_polyline(_project_polygon(trail), Relief.TRAIL, 1.9, true)
		else:
			draw_polyline(_project_polygon(trail), Color("d5bd8a"), 1.6, true)
	if zoom >= 1.45:
		_draw_sect_paths()
	draw_polyline(_project_polygon(Data.Yunling.garden_walk),Relief.INK,3.2,true)
	draw_polyline(_project_polygon(Data.Yunling.garden_walk),Relief.TRAIL,1.75,true)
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
	var bridge_a := _project(Data.Yunling.bridge_start)
	var bridge_b := _project(Data.Yunling.bridge_end)
	draw_line(bridge_a, bridge_b, TEXT_OUTLINE, 4.6, true)
	draw_line(bridge_a, bridge_b, BRIDGE_COLOR, 2.2, true)
	var clip := Rect2(Vector2.ZERO,size)
	Relief.suspension(self,bridge_a,bridge_b,clip,BRIDGE_COLOR)
	for fall in Data.Yunling.cascades:
		Relief.waterfall(self,_project(fall[0]),_project(fall[-1]),clip)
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
		if not _layer_visible(id):
			continue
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
	var key := Vector2(size.x-202,15)
	draw_rect(Rect2(key-Vector2(10,10),Vector2(205,42)),Color("21352fe8"))
	draw_line(key,key+Vector2(14,0),Relief.TRAIL,2.2,true)
	draw_string(FONT,key+Vector2(19,5),"沿溪下山",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Relief.TRAIL)
	Relief.waterfall(self,key+Vector2(8,7),key+Vector2(8,21),clip)
	draw_string(FONT,key+Vector2(19,21),"瀑布流向",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Relief.FLOW)
	draw_line(bridge_legend-Vector2(30,7),bridge_legend-Vector2(14,7),BRIDGE_COLOR,2.2,true)
	Relief.suspension(self,bridge_legend-Vector2(30,7),bridge_legend-Vector2(14,7),clip,BRIDGE_COLOR)
	draw_string(FONT,bridge_legend+Vector2(-8,-2),"桥面",HORIZONTAL_ALIGNMENT_LEFT,-1,12,BRIDGE_COLOR)
	draw_string(FONT,bridge_legend+Vector2(-32,15),"山地每线 6 米",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("d3d6bd"))
	if zoom >= 1.45:
		_draw_terrain_labels(clip)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2.ONE), Color("425447"), false, 1.0)

func _draw_sect_paths() -> void:
	for line: PackedVector2Array in Data.Yunling.sect_paths:
		var path := _project_polygon(line)
		draw_polyline(path,Relief.INK,2.9,true)
		draw_polyline(path,Color("dfc398"),1.45,true)
	for id: String in Estate.BUILDINGS:
		var center: Vector2 = Estate.BUILDINGS[id].point
		var half := Vector2(2.0,2.0) if id=="tower" else Vector2(3.2,2.1)
		var box := Rect2(_project(center-half),_project(center+half)-_project(center-half))
		draw_rect(box,Color("ccae79") if id in repaired else Color("6c7b6b"))
		draw_rect(box,Relief.INK,false,1)
	if opening_active:
		var a := _project(Opening.BRIDGE_A)
		var b := _project(Opening.BRIDGE_B)
		if trestle_raised:
			draw_line(a,b,Relief.INK,4.0,true)
			draw_line(a,b,BRIDGE_COLOR,2.0,true)
		else:
			draw_dashed_line(a,b,Color("bc927a"),1.8,3,true)
		draw_circle(_project(Opening.BELL),2.8,BRIDGE_COLOR,true,-1,true)

func _draw_terrain_labels(clip: Rect2) -> void:
	var bridge := Data.Yunling.bridge_start.lerp(Data.Yunling.bridge_end,.5)
	var watch: Array = Journey.SECT_SPRING.data.lookout
	var entries := [[bridge,"桥面 %d 米 · 谷底 %d 米" % [roundi(Data.Yunling.deck_height(.5)),roundi(Data.Yunling.floor_at(bridge))]],
		[Vector2(watch[0],watch[1]),"观瀑台"],[Data.Yunling.descent[2],"祠后下山口"]]
	if opening_active:
		entries.append([Opening.BRIDGE_A.lerp(Opening.BRIDGE_B,.5),"北麓栈道" if trestle_raised else "北麓断桥"])
		entries.append([Opening.BELL,"开山钟"])
	var occupied: Array[Rect2] = []
	occupied.append(Rect2(Vector2(size.x-215,0),Vector2(215,51)))
	for box: Rect2 in title_rects.values():
		occupied.append(box.grow(2))
	for entry in entries:
		var point := _project(entry[0])
		if not clip.grow(-5).has_point(point):
			continue
		var label := str(entry[1])
		var width := FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+8
		for delta: Vector2 in [Vector2(8,-22),Vector2(-width-8,-23),Vector2(7,8),Vector2(-width-8,8),Vector2(-width*.5,29)]:
			var box := Rect2(point+delta,Vector2(width,18))
			if not clip.encloses(box) or occupied.any(func(other:Rect2) -> bool: return other.intersects(box)):
				continue
			draw_line(point,point.clamp(box.position,box.end),Relief.INK,1.4,true)
			draw_rect(box,Color("293d37ec"))
			draw_string(FONT,box.position+Vector2(4,13),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("e6e7cf"))
			occupied.append(box)
			break

func _project_polygon(points: PackedVector2Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point: Vector2 in points:
		projected.append(_project(point))
	return projected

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

func _layer_visible(id: String) -> bool:
	if hidden_layers.is_empty():
		return true
	if id == "practice":
		return "练功场" not in hidden_layers
	if id in Data.REALM_REWARD_ORDER:
		return "秘境" not in hidden_layers
	if Data.Cities.SITES.has(id):
		return "主城" not in hidden_layers
	return "地面" not in hidden_layers

func refresh_layers() -> void:
	_set_hover("")
	_last_detail_click = Vector2.INF
	_last_detail_candidates.clear()
	_position_titles()

func set_map_zoom(value: float) -> void:
	zoom = clampf(value, 1.0, 2.5)
	refresh_layers()
	zoom_changed.emit(zoom)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		set_map_zoom(zoom + (0.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25))
		return
	if event is InputEventMouseMotion:
		_set_hover(_site_at(event.position))
		if hover.is_empty():
			tooltip_text = _bridge_title_at(event.position)
			if tooltip_text == Data.Yunling.BRIDGE_TITLE:
				var point: Vector2 = _bridge_at_pixel(event.position).point
				tooltip_text += "　桥面 %d 米 / 谷底 %d 米" % [roundi(Data.Yunling.bridge_floor(point)),roundi(Data.Yunling.floor_at(point))]
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.button_index == MOUSE_BUTTON_LEFT and free_marker and tracked_site.is_finite() and event.position.distance_squared_to(_project(tracked_site)) <= 25.0:
			accept_event()
			preview_point = tracked_site
			detail_site = ""
			queue_redraw()
			point_selected.emit(tracked_site)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and free_marker and tracked_site.is_finite() \
				and event.position.distance_squared_to(_project(tracked_site)) <= 25.0:
			accept_event()
			marker_cleared.emit()
			return
		var id := _site_at(event.position)
		var span := _bridge_at_pixel(event.position)
		if not span.is_empty() and (id.is_empty() or event.position.distance_to(_project(sites[id].point)) > MARKER_RADIUS):
			var point: Vector2 = span.point
			accept_event()
			if event.button_index == MOUSE_BUTTON_LEFT:
				preview_point = point
				detail_site = ""
				queue_redraw()
				point_selected.emit(point)
			else:
				point_marked.emit(point)
			return
		if detail_mode and event.button_index == MOUSE_BUTTON_LEFT:
			_inspect_at(event.position)
			return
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
		if not _layer_visible(id):
			continue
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
	return _bridge_at_pixel(pixel).get("title","")

func _bridge_at_pixel(pixel: Vector2) -> Dictionary:
	var on_span := Geometry2D.get_closest_point_to_segment(pixel, _project(Data.Yunling.bridge_start), _project(Data.Yunling.bridge_end))
	if pixel.distance_squared_to(on_span) <= 25.0:
		return {"title":Data.Yunling.BRIDGE_TITLE,"point":_unproject(on_span)}
	for bridge: Dictionary in Journey.BRIDGES:
		var north := _project(Vector2(bridge.x, bridge.north_z))
		var south := _project(Vector2(bridge.x, bridge.south_z))
		var target := Geometry2D.get_closest_point_to_segment(pixel, north, south)
		if pixel.distance_squared_to(target) <= 25.0:
			return {"title":bridge.title,"point":_unproject(target)}
	return {}

func _site_at(position_in_chart: Vector2) -> String:
	var closest := ""
	var distance := 13.0
	for id: String in sites:
		if not _layer_visible(id):
			continue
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
		if not _layer_visible(id):
			continue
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
	var base := Rect2(Vector2(27, 25), (size - Vector2(61, 51)).max(Vector2.ONE))
	var anchor := ((player - MAP_MIN) / MAP_SIZE).clamp(Vector2.ZERO, Vector2.ONE)
	return Rect2(base.position - (zoom - 1.0) * base.size * anchor, base.size * zoom)

func _project(point: Vector2) -> Vector2:
	var map_rect := _map_rect()
	return map_rect.position + (point - MAP_MIN) / MAP_SIZE * map_rect.size

func _unproject(pixel: Vector2) -> Vector2:
	var map_rect := _map_rect()
	if not pixel.is_finite() or not map_rect.has_point(pixel):
		return Vector2.INF
	return MAP_MIN + (pixel - map_rect.position) / map_rect.size * MAP_SIZE
