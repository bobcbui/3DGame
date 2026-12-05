extends RefCounted

const FERRY_SOUTH := Vector2(-12.5, -10.4)
const FERRY_NORTH := Vector2(-12.5, -23.0)
const FERRY_SECONDS := 4.2
const WATER_Y := -2.1
const SECT_SPRING := preload("res://games/cultivation/assets/sect_spring.json")
static var spring_center := Vector2(SECT_SPRING.data.pool.center[0], SECT_SPRING.data.pool.center[1])
static var spring_radii := Vector2(SECT_SPRING.data.pool.radii[0], SECT_SPRING.data.pool.radii[1])
static var brook_bounds := _brook_bounds(SECT_SPRING.data.brook)
static var seep_bounds := _brook_bounds(SECT_SPRING.data.seep)
static var spring_level := float(SECT_SPRING.data.pool.level)

const SWIM_LIMIT := 108.0
const SHALLOW_LIMIT := 0.68
const SWIM_DRAFT := 1.34
const COAST_RADIUS := 89.0
const LAKE_CENTER := Vector2(-60.0, 21.0)
const LAKE_RADII := Vector2(8.9, 7.4)
const RIVER_LEFT := -91.0
const RIVER_RIGHT := 91.0
const BASIN_LEFT := -31.5
const BASIN_RIGHT := -4.5
const BRIDGE_X := -23.0
const BRIDGE_Z := -16.5
const BRIDGE_SOUTH_Z := -10.6
const BRIDGE_NORTH_Z := -22.7
const BRIDGE_HALF_WIDTH := 1.04
const BRIDGE_SOUTH_Y := -1.25
const BRIDGE_NORTH_Y := 0.17
const ROAD_START := Vector2(-23.0, -7.6)
const ROAD_AMBUSH := Vector2(-23.0, -10.2)
const ROAD_END := Vector2(-23.0, -26.0)
const ROAD_TRACK := Vector2(-17.5, -7.1)
const ROAD_SIGIL := Vector2(-26.0, -4.4)
const ROAD_STONES := 24
const ROAD_XP := 24
const ROAD_SECONDS := 38.0

const _WEST_BENDS := [Vector2(RIVER_LEFT, -21.0), Vector2(-77.37, -15.0),
	Vector2(-62.47, -16.0), Vector2(-46.18, -20.0), Vector2(-36.0, -17.0), Vector2(BASIN_LEFT, -16.603)]
const _EAST_BENDS := [Vector2(BASIN_RIGHT, -16.720), Vector2(3.0, -22.0), Vector2(10.0, -25.0),
	Vector2(19.67, -28.0), Vector2(29.0, -22.0), Vector2(44.29, -14.0),
	Vector2(59.0, -13.0), Vector2(71.62, -12.0), Vector2(RIVER_RIGHT, -16.0)]
# Preserve the reference's west-to-east sequence, with WestBridge as the basin anchor.
const _BRIDGE_LAYOUT := [
	["west_reach", "暮岭桥", -77.37], ["mist", "雾峡桥", -62.47], ["stone", "叠石桥", -46.18],
	["bamboo", "青篁桥", -32.65], ["west", "西桥", BRIDGE_X], ["bell", "回声桥", -4.61],
	["reed", "风汀桥", 19.67], ["tide", "镜潮桥", 44.29], ["east_reach", "东湾桥", 71.62],
]
const _DECK_BANK_OVERLAP := 1.75
const _BRIDGE_APPROACH := 0.90

static var BRIDGES: Array[Dictionary] = _build_bridges()

static func river_center(x: float) -> float:
	if x >= BASIN_LEFT and x <= BASIN_RIGHT:
		return BRIDGE_Z + 0.56 * sin((x + 15.0) * 0.56)
	var bends := _WEST_BENDS if x < BASIN_LEFT else _EAST_BENDS
	for index in range(1, bends.size()):
		var finish: Vector2 = bends[index]
		if x <= finish.x:
			var start: Vector2 = bends[index - 1]
			return lerpf(start.y, finish.y, clampf(inverse_lerp(start.x, finish.x, x), 0.0, 1.0))
	return bends[-1].y

static func river_half_width(x: float) -> float:
	if x < RIVER_LEFT or x > RIVER_RIGHT:
		return 0.0
	return maxf(2.85 + 0.24 * sin(x * 0.23), basin_half_width(x))

static func basin_half_width(x: float) -> float:
	return 4.24 * smoothstep(BASIN_LEFT, -27.0, x) * (1.0 - smoothstep(-8.0, BASIN_RIGHT, x))

static func carve_height(x: float, z: float, original: float) -> float:
	var point := Vector2(x, z)
	var height := original
	var width := river_half_width(x)
	var river_distance := absf(z - river_center(x)) if width > 0.0 else INF
	var bank := width + 0.25
	if river_distance < bank + 1.9:
		var basin := smoothstep(2.95, 4.24, basin_half_width(x))
		var depth := lerpf(1.53, 2.82, basin)
		var channel := depth * smoothstep(bank, width * 0.23, river_distance)
		var rise := smoothstep(bank, bank + 1.9, river_distance)
		var crossing := absf(x - FERRY_SOUTH.x)
		for bridge: Array in _BRIDGE_LAYOUT:
			crossing = minf(crossing, absf(x - float(bridge[2])))
		rise = lerpf(smoothstep(bank - 0.6, bank + 0.70, river_distance), rise, smoothstep(1.3, 3.0, crossing))
		height = minf(height, lerpf(WATER_Y - channel, original, rise))
	var lake := lake_distance(point)
	if lake < 1.29:
		var basin := 3.28 * smoothstep(0.86, 0.18, lake)
		height = minf(height, lerpf(WATER_Y - basin, original, smoothstep(0.86, 1.29, lake)))
	var coast := coast_distance(point)
	if coast > -5.0:
		height = minf(height, lerpf(original, WATER_Y - 4.65, smoothstep(-5.0, 8.5, coast)))
	return height

static func lake_distance(point: Vector2) -> float:
	var offset := (point - LAKE_CENTER) / LAKE_RADII
	var angle := offset.angle()
	return offset.length() / (1.0 + sin(angle * 3.0) * 0.077 + cos(angle * 5.0) * 0.044)

static func lake_outline() -> PackedVector2Array:
	var outline := PackedVector2Array()
	for index in 56:
		var angle := TAU * float(index) / 56
		var edge := 0.86 * (1.0 + sin(angle * 3.0) * 0.077 + cos(angle * 5.0) * 0.044)
		outline.append(LAKE_CENTER + Vector2.from_angle(angle) * LAKE_RADII * edge)
	return outline

static func coast_distance(point: Vector2) -> float:
	# An irregular rounded shoreline keeps the inland roads and the corner settlements dry.
	var p := point.abs()
	return pow(pow(p.x, 6) + pow(p.y, 6), 1.0 / 6.0) - _coast_radius(point.angle())

static func coast_outline() -> PackedVector2Array:
	var outline := PackedVector2Array()
	for index in 128:
		var angle := TAU * float(index) / 128
		var direction := Vector2.from_angle(angle)
		var unit := direction.abs()
		var radial := _coast_radius(angle) / pow(pow(unit.x, 6) + pow(unit.y, 6), 1.0 / 6.0)
		outline.append(direction * radial)
	return outline

static func _coast_radius(angle: float) -> float:
	return COAST_RADIUS + sin(angle * 3.0 + 0.16) * 2.90 + cos(angle * 6.0 - 0.52) * 2.30 + sin(angle * 11.0) * 0.68

static func in_spring_pool(point: Vector2) -> bool:
	return ((point - spring_center) / spring_radii).length_squared() <= 1.12 * 1.12

static func _brook_bounds(rows: Array) -> Rect2:
	var bounds := Rect2(Vector2(rows[0][0],rows[0][1]),Vector2.ZERO)
	for row: Array in rows:
		bounds = bounds.expand(Vector2(row[0] - row[3],row[1])).expand(Vector2(row[0] + row[3],row[1]))
	return bounds.grow(.01)

static func water_level(point: Vector2) -> float:
	const W := preload("res://games/cultivation/cultivation_waterworks.gd")
	if point.distance_squared_to(W.POND)<110 and W.basin(point)<1.12: return W.WATER
	if in_spring_pool(point):
		return spring_level
	if point.y < -194.0 and point.y > -200.0 and absf(point.x+94.0) < 3.0:
		# The eastern lip of the brook turns diagonally before the free fall.
		point.y -= .88*clampf(point.x+94.0,-2.0,2.0)*(1.0-smoothstep(-198.0,-194.0,point.y))
	var rows: Array
	if brook_bounds.has_point(point):
		rows = SECT_SPRING.data.brook
	elif seep_bounds.has_point(point):
		rows = SECT_SPRING.data.seep
	else:
		return WATER_Y
	for i in range(1,rows.size()):
		var a: Array = rows[i-1]
		var b: Array = rows[i]
		var t := inverse_lerp(a[1],b[1],point.y)
		if t >= 0.0 and t <= 1.0 and absf(point.x-lerpf(a[0],b[0],t)) <= lerpf(a[3],b[3],t):
			return lerpf(a[2],b[2],t)
	return WATER_Y

static func water_depth_at_height(point: Vector3, bed: float, swimming := false) -> float:
	var level := water_level(Vector2(point.x, point.z))
	if bed < level - 0.035 and point.y < level + (0.20 if swimming else 0.13):
		return level - bed
	return 0.0

static func is_water_bank(point: Vector2) -> bool:
	var width := river_half_width(point.x)
	return (width > 0.0 and absf(point.y - river_center(point.x)) < width + 2.4) \
		or lake_distance(point) < 1.34 or coast_distance(point) > -5.5

static func bridge_height(z: float) -> float:
	var across := inverse_lerp(BRIDGE_SOUTH_Z, BRIDGE_NORTH_Z, z)
	return lerpf(BRIDGE_SOUTH_Y, BRIDGE_NORTH_Y, clampf(across, 0.0, 1.0))

static func _build_bridges() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for entry: Array in _BRIDGE_LAYOUT:
		var x: float = entry[2]
		var center := river_center(x)
		var reach := river_half_width(x) + _DECK_BANK_OVERLAP
		rows.append({"id": entry[0], "title": entry[1], "x": x, "half_width": BRIDGE_HALF_WIDTH,
			"north_z": BRIDGE_NORTH_Z if entry[0] == "west" else center - reach,
			"south_z": BRIDGE_SOUTH_Z if entry[0] == "west" else center + reach})
	return rows

static func bridge_at(point: Vector2) -> Dictionary:
	for bridge: Dictionary in BRIDGES:
		if absf(point.x - float(bridge.x)) <= float(bridge.half_width) \
				and point.y >= float(bridge.north_z) and point.y <= float(bridge.south_z):
			return bridge
	return {}

static func bridge_approach(bridge: Dictionary, side: int) -> Vector2:
	var edge: float = bridge.south_z if side > 0 else bridge.north_z
	return Vector2(bridge.x, edge + _BRIDGE_APPROACH * side)

static func bridge_floor(bridge: Dictionary, z: float, ground: Callable) -> float:
	if bridge.id == "west":
		return bridge_height(z)
	var north: float = bridge.north_z
	var south: float = bridge.south_z
	var t := clampf(inverse_lerp(north, south, z), 0.0, 1.0)
	return lerpf(float(ground.call(bridge.x, north)), float(ground.call(bridge.x, south)), t) + 0.015

static func river_side(point: Vector2) -> int:
	return 1 if point.y >= river_center(point.x) else -1

static func river_outline(left: float, right: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var south := PackedVector2Array()
	var steps := maxi(2, ceili((right - left) / 0.86))
	for index in range(steps + 1):
		var x := lerpf(left, right, float(index) / steps)
		var z := river_center(x)
		var half := river_half_width(x)
		points.append(Vector2(x, z - half))
		south.append(Vector2(x, z + half))
	south.reverse()
	points.append_array(south)
	return points

static func road_path(start: Vector2, finish: Vector2, seed: String) -> PackedVector2Array:
	var path := PackedVector2Array([start])
	var side := river_side(start)
	if side == river_side(finish):
		_append_bank_road(path, start, finish, side, seed)
		return path
	var best_from := Vector2.INF
	var best_to := Vector2.INF
	var best_cost := INF
	for bridge: Dictionary in BRIDGES:
		var from_bank := bridge_approach(bridge, side)
		var to_bank := bridge_approach(bridge, -side)
		var cost := start.distance_to(from_bank) + from_bank.distance_to(to_bank) + to_bank.distance_to(finish)
		if cost < best_cost:
			best_cost = cost
			best_from = from_bank
			best_to = to_bank
	_append_bank_road(path, start, best_from, side, seed)
	var steps := maxi(2, ceili(best_from.distance_to(best_to) / 1.0))
	for i in range(1, steps + 1):
		path.append(best_from.lerp(best_to, float(i) / steps))
	_append_bank_road(path, best_to, finish, -side, seed)
	return path

static func _append_bank_road(path: PackedVector2Array, start: Vector2, finish: Vector2, side: int, seed: String) -> void:
	var distance := start.distance_to(finish)
	var steps := maxi(4, ceili(distance / 1.35))
	var normal := (finish - start).orthogonal().normalized()
	var bend := minf(2.3, distance * 0.09) * (1.0 if seed.hash() % 2 == 0 else -1.0)
	for index in range(1, steps):
		var t := float(index) / steps
		var point := start.lerp(finish, t) + normal * sin(PI * t) * bend
		var offset := river_half_width(point.x) + 1.35
		var bank := river_center(point.x) + offset * side
		point.y = maxf(point.y, bank) if side > 0 else minf(point.y, bank)
		path.append(point)
	path.append(finish)

static func landing(side: int) -> Vector2:
	return FERRY_SOUTH if side > 0 else FERRY_NORTH

static func ferry_side(point: Vector2) -> int:
	for side: int in [1, -1]:
		if point.distance_squared_to(landing(side)) <= 2.15 * 2.15:
			return side
	return 0

static func dry_bank(point: Vector2) -> Vector2:
	return Vector2(point.x, river_center(point.x) + (river_half_width(point.x) + 1.75) * river_side(point))
