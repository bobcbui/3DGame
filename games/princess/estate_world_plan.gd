extends RefCounted
## Stage one: an immutable world-space relief raster and a vector street/plot
## layer. No scenes, collision queries or dependence on chunk visitation order.

const Villages := preload("res://games/princess/estate_village_plan.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")
const STRIDE := 4
const PITCH := STRIDE * Atlas.METRES_PER_PIXEL
const SIZE := (Atlas.SIZE - Vector2i.ONE) / STRIDE + Vector2i.ONE
const BIN := 128.0
const VERGE := 6.0 # includes every 4 m triangle that can touch a building
const BLEND := 15.0

var world_seed := 0
var relief := PackedFloat32Array()
var villages: Array[Dictionary] = []
var _lots: Dictionary[Vector2i, Array] = {}
var _streets: Dictionary[Vector2i, Array] = {}
var _hills := FastNoiseLite.new()


func generate_relief(value: int, anchors: Array) -> void:
	world_seed = value
	var uplands := _noise(value, .00071, 4)
	var folds := _noise(value ^ 0x36a77, .00154, 3)
	_hills = _noise(value ^ 0x61ab3, .0054, 3)
	var layers := Atlas.planning_layers()
	var land := layers[0]
	var water := layers[1]
	relief.resize(SIZE.x * SIZE.y)
	# Use the island silhouette, drainage and regional altitude as constraints.
	# Dilating wet pixels in plan space keeps dry samples along banks at rest.
	relief.fill(1.0)
	for z in Atlas.SIZE.y:
		var row := z * Atlas.SIZE.x * 3 + 2
		for x in Atlas.SIZE.x:
			if water[row + x * 3] == 0: continue
			var i := (z / STRIDE) * SIZE.x + x / STRIDE
			relief[i] = 0.0
			if x % STRIDE: relief[i + 1] = 0.0
			if z % STRIDE:
				relief[i + SIZE.x] = 0.0
				if x % STRIDE: relief[i + SIZE.x + 1] = 0.0
	for point: Dictionary in Atlas.DATA.data.points:
		_reserve(Atlas.to_world(Vector2(point.x, point.y)), 265.0)
	for site: Vector2 in anchors:
		_reserve(site, 170.0)
	for bridge in Atlas.crossings():
		for abutment: Vector3 in [bridge.grade[0], bridge.grade[-1]]:
			_reserve(Vector2(abutment.x, abutment.z), 110.0)
	for z in SIZE.y:
		for x in SIZE.x:
			var i := z * SIZE.x + x
			if relief[i] == 0.0: continue
			var source := (z * Atlas.SIZE.x + x) * STRIDE * 3
			var altitude := (land[source] * 256 + land[source + 1]) * .025 - 128.0
			var p := Atlas.ORIGIN + Vector2(x, z) * PITCH
			var ridge := 1.0 - absf(folds.get_noise_2dv(p))
			var envelope := smoothstep(1.5, 19.0, altitude) * lerpf(14.0, 66.0, smoothstep(24., 165., altitude))
			relief[i] *= envelope * (.76 * uplands.get_noise_2dv(p) + .56 * (ridge * ridge - .52))


func _noise(value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var layer := FastNoiseLite.new()
	layer.seed = value
	layer.frequency = frequency
	layer.fractal_octaves = octaves
	layer.fractal_type = FastNoiseLite.FRACTAL_FBM
	return layer


func _reserve(point: Vector2, radius: float) -> void:
	var node := (point - Atlas.ORIGIN) / PITCH
	var pad := radius / PITCH + 1.42
	var n := ceili(pad + 1.0)
	for z in range(maxi(0, floori(node.y) - n), mini(SIZE.y, ceili(node.y) + n + 1)):
		for x in range(maxi(0, floori(node.x) - n), mini(SIZE.x, ceili(node.x) + n + 1)):
			relief[z * SIZE.x + x] *= smoothstep(pad, pad + 1.0, node.distance_to(Vector2(x, z)))


func relief_at(point: Vector2) -> float:
	if world_seed == 0 or not Atlas.BOUNDS.has_point(point): return 0.0
	var uv := (point - Atlas.ORIGIN) / PITCH
	var x := mini(floori(uv.x), SIZE.x - 2)
	var z := mini(floori(uv.y), SIZE.y - 2)
	var i := z * SIZE.x + x
	var u := smoothstep(0., 1., uv.x - x)
	var v := smoothstep(0., 1., uv.y - z)
	return lerpf(lerpf(relief[i], relief[i+1], u), lerpf(relief[i+SIZE.x], relief[i+SIZE.x+1], u), v)


func meadow_relief(point: Vector2, roads: Array) -> float:
	# The playable estate replaces the atlas here. Keep its existing trails
	# and the shoulders of their ground triangles independent of the seed.
	var reach := smoothstep(615., 735., -point.y) * (1.0 - smoothstep(1340., 1460., -point.y))
	if reach <= 0.0: return 0.0
	for line: Array in roads:
		for i in range(1, line.size()):
			var a: Vector2 = line[i-1]
			var b: Vector2 = line[i]
			if point.y < minf(a.y,b.y)-42. or point.y > maxf(a.y,b.y)+42.: continue
			var nearest := Geometry2D.get_closest_point_to_segment(point, a, b)
			reach = minf(reach, smoothstep(12., 42., point.distance_to(nearest)))
	return reach * 4.8 * _hills.get_noise_2dv(point)


func layout(settlements: Array[Dictionary], height_at: Callable) -> void:
	villages = settlements
	for village in villages:
		var center: Vector2 = village.center
		var grade: float = height_at.call(center)
		var entry: Vector2 = village.paths[0][0]
		var link_grade: float = height_at.call(entry)
		for plot: Dictionary in village.plots:
			var site: Vector2 = plot.center
			var radius: float = plot.half.length() + VERGE + BLEND
			_index(_lots, Rect2(site, Vector2.ZERO).grow(radius), {
				"plot":plot, "grade":grade
			})
		for index in village.paths.size():
			var path: PackedVector2Array = village.paths[index]
			var width := Villages.road_half_width(index)
			for j in range(1, path.size()):
				var a := path[j-1]
				var b := path[j]
				var edge := Rect2(a, b-a).abs().grow(14.0)
				_index(_streets, edge, {
					"a":a, "b":b, "width":width, "grade":grade,
					"entry":entry, "start":link_grade, "link":index == 0,
					"axis":entry.direction_to(center), "length":entry.distance_to(center)
				})


func _index(grid: Dictionary, area: Rect2, data: Dictionary) -> void:
	var first := Vector2i((area.position / BIN).floor())
	var last := Vector2i((area.end / BIN).floor())
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key := Vector2i(x, z)
			if not grid.has(key): grid[key] = []
			grid[key].append(data)


func _street_distance(p: Vector2, edge: Dictionary) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, edge.a, edge.b))


func grade_at(p: Vector2, original: float) -> float:
	var key := Vector2i((p / BIN).floor())
	var pad_weight := 0.0
	var grade := original
	if _lots.has(key):
		for lot: Dictionary in _lots[key]:
			var d := Villages.plot_distance(p, lot.plot)
			if d <= VERGE: return lot.grade
			pad_weight = maxf(pad_weight, 1.0 - smoothstep(VERGE, VERGE + BLEND, d))
			grade = lot.grade
	var target := original
	var cover := 0.0
	if _streets.has(key):
		for edge: Dictionary in _streets[key]:
			var distance := _street_distance(p, edge)
			var influence := 1.0 - smoothstep(edge.width + 2., 14., distance)
			if influence <= cover: continue
			target = edge.grade
			if edge.link:
				var t := (p - Vector2(edge.entry)).dot(edge.axis)
				# Retain the main road grade. Transition along the approach
				# before the first thresholds, never across the house floors.
				influence *= smoothstep(6., 16., t)
				target = lerpf(edge.start, edge.grade, smoothstep(0., edge.length * .82, t))
			cover = influence
	return lerpf(lerpf(original, target, cover), grade, pad_weight)


func road_at(p: Vector2) -> float:
	var key := Vector2i((p / BIN).floor())
	if not _streets.has(key): return 0.0
	var mask := 0.0
	for edge: Dictionary in _streets[key]:
		var d := _street_distance(p, edge)
		mask = maxf(mask, 1.0 - smoothstep(edge.width * .65, edge.width + 2.65, d))
	return mask


func occupied(p: Vector2, margin := 0.0) -> bool:
	var key := Vector2i((p / BIN).floor())
	if _lots.has(key):
		for lot: Dictionary in _lots[key]:
			if Villages.plot_distance(p, lot.plot) <= margin: return true
	if _streets.has(key):
		for edge: Dictionary in _streets[key]:
			if _street_distance(p, edge) <= edge.width + margin: return true
	return false
