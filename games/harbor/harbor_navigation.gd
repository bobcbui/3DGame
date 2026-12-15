extends RefCounted

const Map := preload("res://games/harbor/harbor_map.gd")
const Progress := preload("res://games/harbor/harbor_progress.gd")
const SEA_POINTS := {
	"harbor": Vector2(29.5,42.5), "harbor_exit": Vector2(29.5,53), "bay_marker": Vector2(34,61), "offshore": Vector2(42,81),
	"west_offshore": Vector2(-82,78), "west_bay": Vector2(-143,66), "cargo_approach": Vector2(-174,55), "cargo": Vector2(-187,45),
	"island_approach": Vector2(43,93), "island": Vector2(44,101),
	"island_west": Vector2(34,112), "island_southwest": Vector2(35,148), "south_channel": Vector2(96,184),
	"island_southeast": Vector2(157,168), "east_channel": Vector2(178,145), "east_channel_buoy": Vector2(192,130),
	"bridge_west": Vector2(56,57), "bridge_east": Vector2(81,58), "wetland_mouth": Vector2(112,55),
}
const SEA_LINKS := [["harbor","harbor_exit"], ["harbor_exit","bay_marker"], ["bay_marker","offshore"], ["offshore","island_approach"],
	["island_approach","island"], ["bay_marker","bridge_west"], ["bridge_west","bridge_east"],
	["bridge_east","wetland_mouth"], ["bridge_west","offshore"], ["bay_marker","west_offshore"],
	["west_offshore","west_bay"], ["west_bay","cargo_approach"], ["cargo_approach","cargo"],
	["island","island_west"], ["island_west","island_southwest"], ["island_southwest","south_channel"],
	["south_channel","island_southeast"], ["island_southeast","east_channel"], ["east_channel","east_channel_buoy"]]
const SNAP_ID := 1000
const MACRO_START_ID := 1000
const MACRO_FINISH_ID := 1001

var target := ""
var _road_graph := AStar2D.new()
var _sea_graph := AStar2D.new()
var _macro_graph := AStar2D.new()
var _road_ids := {}
var _sea_ids := {}
var _macro_ids := {}
var _macro_edges: Array[Dictionary] = []

func _init() -> void:
	_build(_road_graph, _road_ids, Map.JUNCTIONS, Map.ROADS)
	_build(_sea_graph, _sea_ids, SEA_POINTS, SEA_LINKS)
	_build_macro_roads()

func choose(point: Vector2) -> String:
	var gap := INF
	var selected := ""
	for id: String in Map.LANDMARKS:
		var distance: float = point.distance_squared_to(Map.LANDMARKS[id].point)
		if distance < gap:
			selected = id
			gap = distance
	for id: String in Progress.CHALLENGES:
		var start: Vector2 = Progress.CHALLENGES[id].gates[0]
		var distance := point.distance_squared_to(start)
		if distance < gap:
			selected = id
			gap = distance
	var region_gap := INF
	var region_id := ""
	for id: String in Map.MACRO_REGIONS:
		var distance: float = point.distance_squared_to(Map.MACRO_REGIONS[id].point)
		if distance < region_gap:
			region_id = id
			region_gap = distance
	if region_gap < 1800.0 * 1800.0 and region_gap < gap:
		selected = "macro_" + region_id
		gap = region_gap
	if gap < 25.0 * 25.0:
		target = selected
	elif selected.begins_with("macro_") and region_gap < 1800.0 * 1800.0:
		target = selected
	return target

func destination() -> Dictionary:
	if target.begins_with("macro_"):
		return Map.MACRO_REGIONS.get(target.trim_prefix("macro_"), {})
	if Progress.CHALLENGES.has(target):
		var course: Dictionary = Progress.CHALLENGES[target]
		return {"title": course.title, "point": course.gates[0], "road": course.road, "dock": course.dock}
	return Map.LANDMARKS.get(target, {})

func path(from: Vector2, afloat: bool, airborne := false) -> PackedVector2Array:
	var site := destination()
	if site.is_empty():
		return PackedVector2Array()
	if airborne:
		return PackedVector2Array([from, site.point])
	if site.get("open_world", false):
		if afloat:
			var nearest := Map.MACRO_BOAT_SPOTS[0]
			var gap := INF
			for shore: Dictionary in Map.MACRO_BOAT_SPOTS:
				var distance: float = site.point.distance_squared_to(shore.point)
				if distance < gap:
					nearest = shore
					gap = distance
			if not _open_water(from, nearest.point):
				return PackedVector2Array()
			return PackedVector2Array([from, nearest.point])
		return _macro_route(from, site.point)
	if not afloat and site.get("footpath", false):
		return _footpath(from, site.point)
	if afloat:
		return _route(from, _sea_graph, _sea_ids, SEA_POINTS, SEA_LINKS, site.dock, true)
	return _route(from, _road_graph, _road_ids, Map.JUNCTIONS, Map.ROADS, site.road, false)

func _build_macro_roads() -> void:
	for route: Array in Map.MACRO_ROUTES:
		for i in route.size() - 1:
			var a: Vector2 = route[i]
			var b: Vector2 = route[i + 1]
			var a_id := _macro_node(a)
			var b_id := _macro_node(b)
			if not _macro_graph.are_points_connected(a_id, b_id):
				_macro_graph.connect_points(a_id, b_id)
			_macro_edges.append({"a": a, "b": b, "a_id": a_id, "b_id": b_id})

func _macro_node(point: Vector2) -> int:
	if _macro_ids.has(point):
		return int(_macro_ids[point])
	var id := _macro_graph.get_available_point_id()
	_macro_ids[point] = id
	_macro_graph.add_point(id, point)
	return id

func _macro_route(from: Vector2, destination: Vector2) -> PackedVector2Array:
	var start := _nearest_macro_edge(from)
	var finish := _nearest_macro_edge(destination)
	if start.is_empty() or finish.is_empty():
		return PackedVector2Array([from, destination])
	var route := PackedVector2Array([from])
	var start_point: Vector2 = start.point
	var finish_point: Vector2 = finish.point
	if from.distance_squared_to(start_point) > .01:
		route.append(start_point)
	if start.a_id == finish.a_id and start.b_id == finish.b_id:
		if finish_point.distance_squared_to(start_point) > .01:
			route.append(finish_point)
	else:
		_macro_graph.add_point(MACRO_START_ID, start_point)
		_macro_graph.add_point(MACRO_FINISH_ID, finish_point)
		_macro_graph.connect_points(MACRO_START_ID, start.a_id)
		_macro_graph.connect_points(MACRO_START_ID, start.b_id)
		_macro_graph.connect_points(MACRO_FINISH_ID, finish.a_id)
		_macro_graph.connect_points(MACRO_FINISH_ID, finish.b_id)
		var graph_path := _macro_graph.get_point_path(MACRO_START_ID, MACRO_FINISH_ID)
		_macro_graph.remove_point(MACRO_FINISH_ID)
		_macro_graph.remove_point(MACRO_START_ID)
		for i in range(1, graph_path.size() - 1):
			var point: Vector2 = graph_path[i]
			if route[-1].distance_squared_to(point) > .01:
				route.append(point)
		if route[-1].distance_squared_to(finish_point) > .01:
			route.append(finish_point)
	if route[-1].distance_squared_to(destination) > .01:
		route.append(destination)
	return route

func _nearest_macro_edge(point: Vector2) -> Dictionary:
	var best := {}
	var gap := INF
	for edge: Dictionary in _macro_edges:
		var closest := Geometry2D.get_closest_point_to_segment(point, edge.a, edge.b)
		var distance := point.distance_squared_to(closest)
		if distance < gap:
			gap = distance
			best = {"point": closest, "a_id": edge.a_id, "b_id": edge.b_id}
	return best

func _footpath(from: Vector2, destination: Vector2) -> PackedVector2Array:
	var closest_index := 0
	var best_distance := INF
	for i in Map.FOOTHILL_TRAIL.size():
		var distance := from.distance_squared_to(Map.FOOTHILL_TRAIL[i])
		if distance < best_distance:
			best_distance = distance
			closest_index = i
	var route := PackedVector2Array([from])
	for i in range(closest_index, Map.FOOTHILL_TRAIL.size()):
		route.append(Map.FOOTHILL_TRAIL[i])
	if route[route.size() - 1].distance_squared_to(destination) > .25:
		route.append(destination)
	return route

func _build(graph: AStar2D, ids: Dictionary, points: Dictionary, edges: Array) -> void:
	for name: String in points:
		var id := graph.get_available_point_id()
		ids[name] = id
		graph.add_point(id, points[name])
	for edge: Array in edges:
		graph.connect_points(ids[edge[0]], ids[edge[1]])

func _route(from: Vector2, graph: AStar2D, ids: Dictionary, points: Dictionary, edges: Array, finish: String, afloat: bool) -> PackedVector2Array:
	var distance := INF
	var start := Vector2.ZERO
	var picked: Array = []
	for edge: Array in edges:
		var position := Geometry2D.get_closest_point_to_segment(from, points[edge[0]], points[edge[1]])
		var gap := from.distance_squared_to(position)
		if gap < distance and (not afloat or _open_water(from, position)):
			distance = gap
			start = position
			picked = edge
	if picked.is_empty():
		return PackedVector2Array()
	graph.add_point(SNAP_ID, start)
	graph.connect_points(SNAP_ID, ids[picked[0]])
	graph.connect_points(SNAP_ID, ids[picked[1]])
	var result := graph.get_point_path(SNAP_ID, ids[finish])
	graph.remove_point(SNAP_ID)
	if not result.is_empty() and ((afloat and distance > .09) or (not afloat and distance < 9.0 and distance > .09)):
		result.insert(0, from)
	return result

func _open_water(from: Vector2, to: Vector2) -> bool:
	var distance := from.distance_to(to)
	# Keep metre-scale clearance checks near piers; broad offshore legs need fewer samples.
	var sample_stride := 1.0 if distance <= 1200.0 else 12.0
	var steps := maxi(1, ceili(distance / sample_stride))
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		if not Map.navigable_water(at):
			return false
	return true
