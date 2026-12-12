extends RefCounted
## The survey is the shared heightfield for terrain, walking, water and the map.
const HEIGHTS := preload("res://games/cultivation/assets/yunling_heights.png")
const RELIEF := preload("res://games/cultivation/assets/yunling_relief.png")
const TRAIL_DATA := preload("res://games/cultivation/assets/yunling_trails.json")
const CROSSING := preload("res://games/cultivation/assets/yunling_chain_bridge.json")
const BRIDGE_TITLE := "凌云锁链桥"
const SECT_PATHS := preload("res://games/cultivation/assets/sect_footpaths.json")
const SUMMIT := preload("res://games/cultivation/assets/yunling_snow_summit.json")
const GINKGO_SITE := Vector2(-77, -221.5)
const ORIGIN := Vector2(-154, -310)
const SPAN := Vector2(308, 246)
const GRID := 2.0
const NORTH_SEA := Rect2(-162, -320, 324, 216)
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const CHART_BOUNDS := Rect2(NORTH_SEA.position, Vector2(NORTH_SEA.size.x, Journey.SWIM_LIMIT - NORTH_SEA.position.y))
const PASS := Rect2(-42, -106, 84, 30)
const LINKS := [["way_snow_inn", "yunling_pass"], ["yunling_pass", "yunling_falls"],
	["yunling_falls", "yunling_peak"], ["yunling_falls", "yunling_shrine"], ["yunling_shrine", "home"],
	["home", "yunling_star"], ["home", "yunling_pines"], ["yunling_pines", "yunling_snow"]]
const SITES := {
	"yunling_pass": {"title": "云岭古道", "point": Vector2(2, -106), "region": "云岭", "description": "北岸的六角庭灯照着上山的路。沿松林往东北走，能听见悬泉落入深潭的声音。"},
	"yunling_falls": {"title": "听瀑潭", "point": Vector2(32, -172), "arrival_yaw": 0.79, "region": "云岭", "description": "雪脊的泉水越过青石崖，坠入可游泳的碧潭。东岸的山路通往望海亭。"},
	"yunling_peak": {"title": "望海亭", "point": Vector2(87, -216), "region": "云岭", "description": "顺东坡折返登顶，可从朱柱青瓦的小亭俯瞰瀑布、旧岛与外海。"},
	"yunling_shrine": {"title": "栖云台", "point": Vector2(-16, -259), "region": "云岭", "description": "在听瀑潭以北的岔路向西，沿泉源绕上古台。石碑西北的山道通往萝莉宗主峰。"},
	"yunling_star": {"title": "摘星峰", "point": Vector2(-94, -272), "region": "云岭", "description": "沿主峰北侧的石脊跨过鞍口，峰顶比宗门殿脊还高，脚下可见云岭外海。"},
	"yunling_snow": {"title": "凌霄雪顶", "point": Vector2(-54, -140), "region": "云岭", "description": "从松涛峰绕过南侧雪脊便是云岭最高处。祠后沿融雪溪下山，经观瀑台和映泉荷池可回萝莉宗。"},
	"yunling_pines": {"title": "松涛峰", "point": Vector2(-66, -146), "region": "云岭", "description": "从宗门东南的凌云锁链桥过峡，或沿山道绕上南脊，过松林走到峰头，回望能看见主峰的青瓦和映泉潭，南侧的折返小径继续通往凌霄雪顶。"},
}
static var bridge_start := Vector2(CROSSING.data.start[0], CROSSING.data.start[2])
static var bridge_end := Vector2(CROSSING.data.end[0], CROSSING.data.end[2])
static var bridge_span := bridge_start.distance_to(bridge_end)
static var bridge_direction := bridge_start.direction_to(bridge_end)
static var bridge_width := float(CROSSING.data.width)
static var bridge_bounds := Rect2(bridge_start, Vector2.ZERO).expand(bridge_end).grow(bridge_width)
const MASKS := preload("res://games/cultivation/assets/yunling_ground_masks.png")
static var _texture: ImageTexture
static var _heights: Image
static var _elevations := PackedFloat32Array()
static var descent := _polyline(Journey.SECT_SPRING.data.return_trail)
static var garden_walk := _polyline(Journey.SECT_SPRING.data.garden_walk)
static var cascades: Array[PackedVector2Array] = [_polyline(Journey.SECT_SPRING.data.falls),
	PackedVector2Array([Vector2(8,-196),Vector2(8,-191)])]
static var trails: Array[PackedVector2Array] = _read_trails()

static var sect_paths: Array[PackedVector2Array] = _read_sect_paths()

static func _read_sect_paths() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for trail: Dictionary in SECT_PATHS.data.paths:
		lines.append(_polyline(trail.points))
	return lines

static func _read_trails() -> Array[PackedVector2Array]:
	var rows: Array[PackedVector2Array] = []
	for line: Array in TRAIL_DATA.data:
		rows.append(_polyline(line))
	rows.append(descent)
	return rows

static func _polyline(stations: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for station: Array in stations:
		points.append(Vector2(station[0], station[1]))
	return points

static func approach(sites: Dictionary) -> PackedVector2Array:
	return PackedVector2Array([sites.way_snow_inn.point, trails[0][0]])

static func floor_at(point: Vector2) -> float:
	if not Rect2(ORIGIN, SPAN).has_point(point):
		return -7.0
	var local := (point - ORIGIN) / GRID
	var cell := Vector2i(local.floor())
	var uv := local - Vector2(cell)
	var b := _sample(cell + Vector2i.RIGHT)
	var c := _sample(cell + Vector2i.DOWN)
	if uv.x + uv.y <= 1.0:
		var a := _sample(cell)
		return a + uv.x * (b - a) + uv.y * (c - a)
	var d := _sample(cell + Vector2i.ONE)
	return d + (1.0 - uv.y) * (b - d) + (1.0 - uv.x) * (c - d)

static func deck_height(t: float) -> float:
	return lerpf(CROSSING.data.start[1], CROSSING.data.end[1], t) - 4.0 * CROSSING.data.sag * t * (1.0 - t)

static func bridge_floor(point: Vector2) -> float:
	if not bridge_bounds.has_point(point):
		return -INF
	var offset := point - bridge_start
	var along := offset.dot(bridge_direction)
	if along < 0.0 or along > bridge_span or absf(offset.cross(bridge_direction)) > bridge_width * 0.5:
		return -INF
	return deck_height(along / bridge_span)

static func _survey() -> Image:
	if _heights != null: return _heights
	var source := HEIGHTS.get_image()
	source.convert(Image.FORMAT_RGB8)
	var pixels := source.get_data()
	var masks := MASKS.get_image()
	masks.convert(Image.FORMAT_RGBA8)
	var weights := masks.get_data()
	var width := source.get_width()
	_elevations.resize(width*source.get_height())
	for i in _elevations.size():
		var at := i*3
		var code := pixels[at]*256+pixels[at+1]
		var weight := weights[i*4+3]/255.0
		if weight>0.0:
			var x := ORIGIN.x+(i%width)*GRID
			var z := ORIGIN.y+floori(float(i)/width)*GRID
			code = clampi(code+roundi(Frontier.Landform.relief(x,z)*weight*256),256,65535)
			pixels[at] = code>>8
			pixels[at+1] = code&255
		_elevations[i] = code/256.0-8.0
	_heights = Image.create_from_data(width,source.get_height(),false,Image.FORMAT_RGB8,pixels)
	return _heights

static func configure_seed(value: int) -> bool:
	if value==Frontier.Landform.world_seed: return false
	Frontier.Landform.configure(value)
	_elevations = PackedFloat32Array()
	_heights = null
	_texture = null
	return true

static func survey_texture() -> Texture2D:
	if not _texture: _texture = ImageTexture.create_from_image(_survey())
	return _texture

static func trail_clearance(point: Vector2) -> float:
	var cell := Vector2i(((point - ORIGIN) / GRID).round())
	if not Rect2i(Vector2i.ZERO, _survey().get_size()).has_point(cell):
		return INF
	return _survey().get_pixelv(cell).b8 * 0.25

## The collision mesh splits each survey cell from its northeast to southwest corner.
static func floor_normal(point: Vector2) -> Vector3:
	if not Rect2(ORIGIN, SPAN).has_point(point):
		return Vector3.UP
	var local := (point - ORIGIN) / GRID
	var cell := Vector2i(local.floor())
	var uv := local - Vector2(cell)
	var east := _sample(cell + Vector2i.RIGHT)
	var south := _sample(cell + Vector2i.DOWN)
	if uv.x + uv.y <= 1.0:
		var corner := _sample(cell)
		return Vector3(corner - east, GRID, corner - south).normalized()
	var corner := _sample(cell + Vector2i.ONE)
	return Vector3(south - corner, GRID, east - corner).normalized()

static func _sample(cell: Vector2i) -> float:
	if _elevations.is_empty(): elevation_grid()
	return _elevations[cell.y * HEIGHTS.get_width() + cell.x]

static func elevation_grid() -> PackedFloat32Array:
	if _elevations.is_empty():
		_survey()
	return _elevations

static func _clamp_rect(point: Vector2, area: Rect2) -> Vector2:
	return point.clamp(area.position, area.end)

static func _nearest_clamp(point: Vector2, a: Vector2, b: Vector2) -> Vector2:
	return a if point.distance_squared_to(a) <= point.distance_squared_to(b) else b

const Frontier := preload("res://games/cultivation/cultivation_frontier.gd")

static func clamp_travel(point: Vector2, island_limit: float, inset := 0.0) -> Vector2:
	if point.x >= CHART_BOUNDS.end.x or point.y >= CHART_BOUNDS.end.y:
		return Frontier.limit(point, inset)
	var extent := Vector2.ONE * (island_limit - inset)
	var island := point.clamp(-extent, extent)
	return _nearest_clamp(point, island, _clamp_rect(point, NORTH_SEA.grow(-inset)))

static func clamp_ground(point: Vector2, island_limit: float) -> Vector2:
	if point.x >= CHART_BOUNDS.end.x or point.y >= CHART_BOUNDS.end.y:
		return Frontier.limit(point, 0)
	var island := point.clamp(-Vector2.ONE * island_limit, Vector2.ONE * island_limit)
	var north := _clamp_rect(point, Rect2(ORIGIN, Vector2(SPAN.x, 206)))
	var pass_point := _clamp_rect(point, PASS)
	return _nearest_clamp(point, island, _nearest_clamp(point, pass_point, north))

static func on_ground_chart(point: Vector2, island_limit: float) -> bool:
	return point.is_finite() and point == clamp_ground(point, island_limit)

static func area_name(point: Vector2) -> String:
	var nearby := ""
	var nearest := 15.0 * 15.0
	for site: Dictionary in SITES.values():
		var distance := point.distance_squared_to(site.point)
		if distance < nearest:
			nearest = distance
			nearby = site.title
	if not nearby.is_empty():
		return nearby
	if point.distance_squared_to(Vector2(8, -177)) < 26.0 * 26.0:
		return "听瀑潭"
	return "云岭山脉"

