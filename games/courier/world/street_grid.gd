extends RefCounted

const AVENUES := [-51.0, 0.0, 53.0]
const STREETS := [0.0, 32.0, 57.0]
const STREET_NAMES := ["桂花街", "槐安路", "南门街"]
const HALF_WIDTH := 4.15
const BOUNDS := Rect2(-58, -8, 118, 73)

var segments: Array[PackedVector2Array] = []
var _links: Array[Vector2i] = []
var _graph := AStar2D.new()

func _init() -> void:
	for row in STREETS.size():
		for col in AVENUES.size():
			var id := row * AVENUES.size() + col
			_graph.add_point(id, Vector2(AVENUES[col], STREETS[row]))
			if col > 0:
				_connect(id - 1, id)
			if row > 0:
				_connect(id - AVENUES.size(), id)

func _connect(a: int, b: int) -> void:
	_graph.connect_points(a, b)
	_links.append(Vector2i(a, b))
	segments.append(PackedVector2Array([_graph.get_point_position(a), _graph.get_point_position(b)]))

func route(from: Vector2, to: Vector2, to_street: Vector2) -> PackedVector2Array:
	if from.distance_to(to) <= 6.0:
		return PackedVector2Array([from, to])
	var start_segment := _nearest_segment(from)
	var end_segment := _nearest_segment(to_street)
	var start := Geometry2D.get_closest_point_to_segment(from, segments[start_segment][0], segments[start_segment][1])
	var finish := Geometry2D.get_closest_point_to_segment(to_street, segments[end_segment][0], segments[end_segment][1])
	var start_id := _graph.get_available_point_id()
	_graph.add_point(start_id, start)
	var end_id := _graph.get_available_point_id()
	_graph.add_point(end_id, finish)
	var a := _links[start_segment]
	var b := _links[end_segment]
	_graph.connect_points(start_id, a.x)
	_graph.connect_points(start_id, a.y)
	_graph.connect_points(end_id, b.x)
	_graph.connect_points(end_id, b.y)
	if start_segment == end_segment:
		_graph.connect_points(start_id, end_id)
	var path := _graph.get_point_path(start_id, end_id)
	_graph.remove_point(end_id)
	_graph.remove_point(start_id)
	path.insert(0, from)
	path.append(to)
	return path

func _nearest_segment(point: Vector2) -> int:
	var index := 0
	var best := INF
	for i in segments.size():
		var line := segments[i]
		var foot := Geometry2D.get_closest_point_to_segment(point, line[0], line[1])
		var distance := foot.distance_squared_to(point)
		if distance < best:
			best = distance
			index = i
	return index
