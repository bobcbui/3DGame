extends RefCounted
## Conversions between the supplied atlas and the continuous Godot XZ terrain.

const DATA := preload("res://games/princess/assets/estate_atlas.json")
const GROUND := preload("res://games/princess/assets/estate_atlas_ground.png")
const WATER := preload("res://games/princess/assets/estate_atlas_water.png")
const ROUTES := preload("res://games/princess/assets/estate_atlas_routes.json")
const COUNTRY := preload("res://games/princess/assets/estate_country_plan.json")
const WINTER := preload("res://games/princess/assets/estate_winter_plan.json")
const COUNTRY_DOCK_WIDTH := 1.84
const WINTER_DOCK_WIDTH := 1.72
const METRES_PER_PIXEL := 3.75
const ORIGIN := Vector2(-3945.5,-1928.5)
const SIZE := Vector2i(1537,1025)
const BOUNDS := Rect2(ORIGIN,Vector2(1536,1024)*METRES_PER_PIXEL)
const CASTLE_CLEARANCE := Rect2(-555,-560,740,854)
const HUNT_CLEARANCE := Rect2(-490,-2085,740,1525)
const HIGHLAND_CLEARANCE := Rect2(-2070,-1260,1950,746)
const WINTER_CLEARANCE := Rect2(-3132,-1640,3642,618)
const RUIN_APPROACH := Rect2(-245,-529,520,389)
const RUIN_PLATEAU := Rect2(103,-1266,1660,1146)
const RUIN_PASS := Rect2(-328,-1210,530,249)
const RUIN_WEST_LINK := Rect2(-737,-267,616,134)
const RUIN_SHORE := Rect2(113,-355,322,589)
const ORIGINAL_WATER := Rect2(-655,59,970,273)
const WATER_NONE := 0
const WATER_SEA := 1
const WATER_LAKE := 2
const WATER_RIVER := 3
const WATER_MARSH := 4
const WATER_GLACIER := 5
const COLOURS := [
	[Color("#557f4b"),Color("#92b66e")],
	[Color("#60816d"),Color("#a7b783")],
	[Color("#778771"),Color("#aab494")],
	[Color("#81904e"),Color("#bbb97d")],
	[Color("#7f9467"),Color("#c5b48d")],
	[Color("#718866"),Color("#b0ae89")],
	[Color("#697b7a"),Color("#8c9d99")],
	[Color("#557447"),Color("#a1b966")],
	[Color("#80979f"),Color("#d0e2e8")],
	[Color("#947d63"),Color("#b7a47b")],
]

static var _surface_bytes: PackedByteArray
static var _water_bytes: PackedByteArray
static var _points: Dictionary[int,Dictionary]
static var _crossings: Array[Crossing]
static var _roads: Array[PackedVector2Array]
static var _deck_cells: Dictionary[Vector2i,Array]
static var _country_dock := PackedVector3Array()
static var _winter_dock := PackedVector3Array()
static var _peat_meadow := position_of(77)

class Crossing extends RefCounted:
	var title: String
	var stone: bool
	var rope: bool
	var half_width: float
	var grade := PackedVector3Array()
	var bounds: Rect2

static func to_world(pixel: Vector2) -> Vector2:
	return ORIGIN+pixel*METRES_PER_PIXEL

static func to_pixel(point: Vector2) -> Vector2:
	return (point-ORIGIN)/METRES_PER_PIXEL

static func bind_water_field(material: ShaderMaterial) -> void:
	material.set_shader_parameter("atlas_ground",GROUND)
	material.set_shader_parameter("atlas_hydrology",WATER)
	material.set_shader_parameter("atlas_origin",ORIGIN)
	material.set_shader_parameter("atlas_spacing",METRES_PER_PIXEL)

static func source_point(id: int) -> Dictionary:
	if _points.is_empty():
		for point: Dictionary in DATA.data.points:
			_points[int(point.id)]=point
	return _points.get(id,{})

static func position_of(id: int) -> Vector2:
	var point:=source_point(id)
	return to_world(Vector2(point.x,point.y)) if not point.is_empty() else Vector2.INF

static func ruin_tree_clearance(point: Vector2) -> bool:
	# The ruin scene supplies hand-dressed ground cover around its landmarks; keep
	# procedural trees out of the architecture and surveyed camera approaches.
	for id in range(51,61):
		if point.distance_squared_to(position_of(id))<44.0*44.0: return true
	return false

static func terrain_weight(point: Vector2) -> float:
	if not BOUNDS.has_point(point): return 0.0
	var edge := (point-BOUNDS.position).min(BOUNDS.end-point)
	var margin := minf(edge.x,edge.y)
	if margin <= 1.0: return 0.0
	var preserve := minf(_distance_to_rect(point,CASTLE_CLEARANCE),_distance_to_rect(point,HUNT_CLEARANCE))
	var interior := (point-HIGHLAND_CLEARANCE.position).min(HIGHLAND_CLEARANCE.end-point)
	var highland := smoothstep(0.0,36.0,interior.x)*smoothstep(0.0,58.0,interior.y)
	var winter := _parcel_weight(point,WINTER_CLEARANCE,47.0)
	var ruins := maxf(_parcel_weight(point,RUIN_APPROACH,33.0),_parcel_weight(point,RUIN_PLATEAU,52.0))
	ruins = maxf(ruins,maxf(_parcel_weight(point,RUIN_PASS,32.0),_parcel_weight(point,RUIN_SHORE,47.0)))
	ruins = maxf(ruins,_parcel_weight(point,RUIN_WEST_LINK,32.0))
	return smoothstep(1.0,110.0,margin)*maxf(smoothstep(0.0,100.0,preserve),maxf(winter,maxf(highland,ruins)))

static func _parcel_weight(point: Vector2,area: Rect2,fade: float) -> float:
	var inside := (point-area.position).min(area.end-point)
	return smoothstep(0.0,fade,minf(inside.x,inside.y))

static func supports_atlas_water(site: Rect2) -> bool:
	if not CASTLE_CLEARANCE.encloses(site) and not HUNT_CLEARANCE.encloses(site): return true
	return HIGHLAND_CLEARANCE.intersects(site) or WINTER_CLEARANCE.intersects(site) or RUIN_APPROACH.intersects(site) \
		or RUIN_PLATEAU.intersects(site) or RUIN_SHORE.intersects(site)

static func height_at(point: Vector2) -> float:
	_prepare()
	var p := _bilinear_pixel(point)
	var whole := Vector2i(p)
	var index := 3*(whole.y*SIZE.x+whole.x)
	var residual := p-Vector2(whole)
	var line := SIZE.x*3
	return lerpf(
		lerpf(_altitude(_surface_bytes,index),_altitude(_surface_bytes,index+3),residual.x),
		lerpf(_altitude(_surface_bytes,index+line),_altitude(_surface_bytes,index+line+3),residual.x),
		residual.y)

static func region_at(point: Vector2) -> int:
	_prepare()
	return _surface_bytes[_index(point)+2]&15

static func road_at(point: Vector2) -> float:
	_prepare()
	return float(_surface_bytes[_index(point)+2]>>4)/15.0

static func road_traces() -> Array[PackedVector2Array]:
	if _roads.is_empty():
		for route: Dictionary in ROUTES.data:
			var visible := PackedVector2Array()
			for i in range(1,route.trace.size()):
				var a := to_world(Vector2(route.trace[i-1][0],route.trace[i-1][1]))
				var b := to_world(Vector2(route.trace[i][0],route.trace[i][1]))
				var steps := maxi(1,ceili(a.distance_to(b)/26.0))
				for j in steps:
					var first := a.lerp(b,float(j)/steps)
					var last := a.lerp(b,float(j+1)/steps)
					var middle := first.lerp(last,.5)
					if terrain_weight(middle)>.62 and road_at(middle)>.45:
						visible.append(first)
						visible.append(last)
			_roads.append(visible)
	return _roads

static func crossings() -> Array[Crossing]:
	if not _crossings.is_empty(): return _crossings
	for route: Dictionary in ROUTES.data:
		for raw: Array in route.crossings:
			var bridge := Crossing.new()
			bridge.title = route.name
			bridge.stone = route.style=="stone"
			bridge.rope = route.style=="rope"
			bridge.half_width = float(route.get("half_width",2.48 if bridge.stone else 1.90))
			for sample: Array in raw:
				var p := to_world(Vector2(sample[0],sample[1]))
				bridge.grade.append(Vector3(p.x,sample[2],p.y))
				bridge.bounds = Rect2(p,Vector2.ZERO) if bridge.grade.size()==1 else bridge.bounds.expand(p)
			bridge.bounds = bridge.bounds.grow(bridge.half_width+1.0)
			for i in range(1,bridge.grade.size()):
				var a := bridge.grade[i-1]
				var b := bridge.grade[i]
				var range_box := Rect2(Vector2(a.x,a.z),Vector2.ZERO).expand(Vector2(b.x,b.z)).grow(bridge.half_width+4.0)
				var first := _deck_key(range_box.position)
				var last := _deck_key(range_box.end)
				for x in range(first.x,last.x+1):
					for z in range(first.y,last.y+1):
						var key := Vector2i(x,z)
						if not _deck_cells.has(key): _deck_cells[key] = []
						_deck_cells[key].append([a,b,bridge.half_width])
			_crossings.append(bridge)
	return _crossings

static func deck_at(point: Vector2, extra := 0.0) -> float:
	if not BOUNDS.has_point(point): return -INF
	if _crossings.is_empty(): crossings()
	var key := _deck_key(point)
	if not _deck_cells.has(key): return -INF
	var height := -INF
	var closest := INF
	for segment: Array in _deck_cells[key]:
		var a: Vector3 = segment[0]
		var b: Vector3 = segment[1]
		var first := Vector2(a.x,a.z)
		var span := Vector2(b.x,b.z)-first
		var reach: float = segment[2]+extra
		var along := clampf((point-first).dot(span)/span.length_squared(),0.0,1.0)
		var distance := point.distance_squared_to(first+span*along)
		if distance <= reach*reach and distance < closest:
			closest = distance
			height = lerpf(a.y,b.y,along)
	return height

static func country_dock_grade() -> PackedVector3Array:
	if _country_dock.is_empty():
		for row: Array in COUNTRY.data.dock:
			var p := to_world(Vector2(row[0],row[1]))
			_country_dock.append(Vector3(p.x,row[2],p.y))
	return _country_dock

static func country_dock_at(point: Vector2,extra := 0.0) -> float:
	return _dock_at(point,country_dock_grade(),COUNTRY_DOCK_WIDTH+extra)

static func winter_dock_grade() -> PackedVector3Array:
	if _winter_dock.is_empty():
		for row: Array in WINTER.data.pier:
			var p := to_world(Vector2(row[0],row[1]))
			_winter_dock.append(Vector3(p.x,row[2],p.y))
	return _winter_dock

static func winter_dock_at(point: Vector2,extra := 0.0) -> float:
	return _dock_at(point,winter_dock_grade(),WINTER_DOCK_WIDTH+extra)

static func _dock_at(point: Vector2,grade: PackedVector3Array,width: float) -> float:
	var first := Vector2(grade[0].x,grade[0].z)
	if first.distance_squared_to(point)>66.0*66.0: return -INF
	var reach_squared := width*width
	var closest := INF
	var height := -INF
	for i in range(1,grade.size()):
		var start := Vector2(grade[i-1].x,grade[i-1].z)
		var span := Vector2(grade[i].x,grade[i].z)-start
		var along := clampf((point-start).dot(span)/span.length_squared(),0.0,1.0)
		var distance := (start+span*along).distance_squared_to(point)
		if distance>reach_squared or distance>=closest: continue
		closest = distance
		height = lerpf(grade[i-1].y,grade[i].y,along)
	return height

static func _deck_key(p: Vector2) -> Vector2i:
	return Vector2i((p/48.0).floor())

static func region_name(point: Vector2) -> String:
	return DATA.data.regions[region_at(point)].name

static func tint_at(point: Vector2,height: float) -> Color:
	var region := region_at(point)
	var colours: Array = COLOURS[region]
	var uneven := sin(point.x*.031+point.y*.022)*.12+cos(point.y*.085-point.x*.018)*.07
	var look: Color = colours[0].lerp(colours[1],.48+uneven)
	if region == 8:
		look = look.lerp(Color("#ecf3f4"),smoothstep(181.0,397.0,height)*.81)
	elif region == 7:
		var meadow := (1.0-smoothstep(27.0,119.0,point.distance_to(_peat_meadow)))*(.76+uneven)
		look = look.lerp(Color("#ad8d4a"),meadow)
	var canyon := (point-Vector2(-450.5,-601.0))/Vector2(162.0,126.0)
	var iron_ore := 1.0-smoothstep(.22,1.32,canyon.length())
	look = look.lerp(Color("b17d59"),iron_ore*.73)
	return look

static func water_kind(point: Vector2) -> int:
	if not BOUNDS.has_point(point) or ORIGINAL_WATER.has_point(point) or terrain_weight(point) < .27:
		return WATER_NONE
	_prepare()
	return int(_water_bytes[_index(point)+2])

static func water_level(point: Vector2) -> float:
	_prepare()
	var p := _bilinear_pixel(point)
	var whole := Vector2i(p)
	var index := 3*(whole.y*SIZE.x+whole.x)
	var residual := p-Vector2(whole)
	var base := _altitude(_water_bytes,index)
	var sum := 0.0
	var weights := 0.0
	for i in 4:
		var offset := Vector2i(i%2,i>>1)
		var sample := index+offset.x*3+offset.y*SIZE.x*3
		if _water_bytes[sample+2]==0: continue
		var weight := (residual.x if offset.x else 1.0-residual.x)*(residual.y if offset.y else 1.0-residual.y)
		sum += _altitude(_water_bytes,sample)*weight
		weights += weight
	return sum/weights if weights > .001 else base

static func _prepare() -> void:
	if _surface_bytes.is_empty():
		var surface := GROUND.get_image()
		var water := WATER.get_image()
		surface.convert(Image.FORMAT_RGB8)
		water.convert(Image.FORMAT_RGB8)
		_surface_bytes = surface.get_data()
		_water_bytes = water.get_data()

static func _bilinear_pixel(point: Vector2) -> Vector2:
	return to_pixel(point).clamp(Vector2.ZERO,Vector2(SIZE-Vector2i.ONE)-Vector2.ONE*.001)

static func _index(point: Vector2) -> int:
	var sample := Vector2i(to_pixel(point).round().clamp(Vector2.ZERO,Vector2(SIZE-Vector2i.ONE)))
	return 3*(sample.y*SIZE.x+sample.x)

static func _altitude(bytes: PackedByteArray,index: int) -> float:
	return float(bytes[index]*256+bytes[index+1])*.025-128.0

static func _distance_to_rect(point: Vector2,rect: Rect2) -> float:
	return ((point-rect.get_center()).abs()-rect.size*.5).max(Vector2.ZERO).length()
