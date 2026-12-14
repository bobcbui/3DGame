extends RefCounted
## Conversions between the supplied atlas and the continuous Godot XZ terrain.

const DATA := preload("res://games/princess/assets/estate_atlas.json")
const GROUND := preload("res://games/princess/assets/estate_atlas_ground.png")
const WATER := preload("res://games/princess/assets/estate_atlas_water.png")
const ROUTES := preload("res://games/princess/assets/estate_atlas_routes.json")
const LakeSteps := preload("res://games/princess/estate_lake_steps.gd")
const HARBOR := preload("res://games/princess/assets/estate_harbor_plan.json")
const COUNTRY := preload("res://games/princess/assets/estate_country_plan.json")
const WINTER := preload("res://games/princess/assets/estate_winter_plan.json")
const WETLANDS := preload("res://games/princess/assets/estate_wetlands_plan.json")
const HIGHLANDS := preload("res://games/princess/assets/estate_highland_plan.json")
const RIVER := preload("res://games/princess/assets/estate_river_plan.json")
const LANE_PLANS := [COUNTRY, WINTER, WETLANDS,
	preload("res://games/princess/assets/estate_woodland_plan.json"),
	LakeSteps.PLAN,
	preload("res://games/princess/assets/estate_frontier_plan.json"),
	RIVER]
const LANE_CELL := 128.0
const VERGE := 5.0
static var _lanes: Dictionary[Vector2i, PackedVector4Array] = {}
const COUNTRY_DOCK_WIDTH := 1.84
const WINTER_DOCK_WIDTH := 1.72
const METRES_PER_PIXEL := 37.5 # Tenfold world span; placed models retain their authored scale.
const MAP_METRES_PER_PIXEL := METRES_PER_PIXEL
const DETAIL_METRES_PER_PIXEL := 3.75 # Local dimensions authored in metres inside landmark plans.
const MAP_ANCHOR_PIXEL := Vector2(1018.0,566.0)
const MAP_ANCHOR_WORLD := Vector2(-128.0,194.0)
const ORIGIN := MAP_ANCHOR_WORLD-MAP_ANCHOR_PIXEL*MAP_METRES_PER_PIXEL
const SIZE := Vector2i(1537,1025)
const BOUNDS := Rect2(ORIGIN,Vector2(1536,1024)*MAP_METRES_PER_PIXEL)
const CASTLE_CLEARANCE := Rect2(-555,-560,740,854)
const HUNT_CLEARANCE := Rect2(-490,-2085,740,1525)
# Use the same map origin as the upland trails when the island span changes.
const HIGHLAND_CLEARANCE := Rect2(ORIGIN+Vector2(498,178)*METRES_PER_PIXEL,Vector2(522,225)*METRES_PER_PIXEL)
const WINTER_CLEARANCE := Rect2(-3132,-1640,3642,618)
const RUIN_APPROACH := Rect2(-245,-529,520,389)
const RUIN_PLATEAU := Rect2(103,-1266,1660,1146)
const RUIN_PASS := Rect2(-328,-1210,530,249)
const RUIN_WEST_LINK := Rect2(-737,-267,616,134)
const RUIN_SHORE := Rect2(113,-355,322,589)
const ORIGINAL_WATER := Rect2(-655,59,970,273)
# The west arm of the lake continues into a low valley beyond the atlas blend.
const WEST_INLET := Rect2(-510,-1350,190,240)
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
# This narrow cut belongs to the built-up port, in local metres. A single
# atlas texel now spans more than four times the channel width.
static var port_center := to_world(Vector2(HARBOR.data.center[0],HARBOR.data.center[1]))
static var canal_bounds := _local_canal(HARBOR.data.old_town.canal)
static var canal_level := float(HARBOR.data.old_town.canal[4])
static var canal_ends := _local_crossing(HARBOR.data.old_town.crossing)
static var _roads: Array[PackedVector2Array]
static var _deck_cells: Dictionary[Vector2i,Array]
static var _country_dock := PackedVector3Array()
static var _winter_dock := PackedVector3Array()
static var _country_dock_bounds := Rect2()
static var _winter_dock_bounds := Rect2()
static var irrigation_gate := to_world(Vector2(COUNTRY.data.irrigation_gate[0],COUNTRY.data.irrigation_gate[1]))
static var river_mill := to_world(Vector2(RIVER.data.mill[0],RIVER.data.mill[1]))
static var _peat_meadow := position_of(77)
static var _warm_valley := position_of(90)
static var _frontier_meadows := [position_of(93),position_of(94)]
static var _canyon := position_of(27)
static var _tide_pools := position_of(13)
static var tide_inlet := _tide_pools + Vector2(22,30)
const TIDE_LEVEL := 1.26
static var lake_steps := LakeSteps.new(position_of(18), METRES_PER_PIXEL)
static var sea_lookout := position_of(20)+Vector2(-46,33)

# Keep climate transitions outside the named meadows. The coarse northern
# snow biome overlaps several alpine pastures on the chart.
static func upland_meadow(p: Vector2) -> float:
	var d := p-HIGHLAND_CLEARANCE.position
	var margin := d.min(HIGHLAND_CLEARANCE.size-d)
	var northern_limit := smoothstep(192.,202.,to_pixel(p).y)
	return northern_limit*smoothstep(0.,90.,minf(margin.x,margin.y))*smoothstep(80.,220.,p.distance_to(_warm_valley))

static func tidal_shelf_distance(p: Vector2) -> float:
	return ((p-_tide_pools-Vector2(34,18))/Vector2(65,46)).length()

static func pool_distance(p: Vector2) -> float:
	var delta := p-tide_inlet
	return ((delta+Vector2(0,2.1*sin(delta.x*.33)))/Vector2(23,9.5)).length()

static func promontory(p: Vector2) -> float:
	# A continuous, turf-topped spur connects the western sea path and its
	# lookout. At the tip the seabed used to be 3.2 m below the surface.
	var d := p-sea_lookout
	var t := clampf(-d.x/182.,0.,1.)
	var reach := Vector2(d.x+t*182.,d.y+sin(PI*t)*14.-9.*t)
	return (1.-smoothstep(4.2,16.+12.*t,reach.length())) * (1.-smoothstep(.83,1.,t))


class Crossing extends RefCounted:
	var title: String
	var stone: bool
	var rope: bool
	var half_width: float
	var grade := PackedVector3Array()
	var bounds: Rect2

static func to_world(pixel: Vector2) -> Vector2:
	return ORIGIN+pixel*MAP_METRES_PER_PIXEL

static func to_pixel(point: Vector2) -> Vector2:
	return (point-ORIGIN)/MAP_METRES_PER_PIXEL

static func bind_water_field(material: ShaderMaterial) -> void:
	preload("res://games/princess/estate_water_pattern.gd").bind(material)
	material.set_shader_parameter("atlas_ground",GROUND)
	material.set_shader_parameter("atlas_hydrology",WATER)
	material.set_shader_parameter("atlas_origin",ORIGIN)
	material.set_shader_parameter("atlas_spacing",MAP_METRES_PER_PIXEL)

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
	var preserve := minf(_distance_to_rect(point,CASTLE_CLEARANCE),_distance_to_rect(point,HUNT_CLEARANCE))
	return smoothstep(0.0,100.0,preserve)

static func _parcel_weight(point: Vector2,area: Rect2,fade: float) -> float:
	var inside := (point-area.position).min(area.end-point)
	return smoothstep(0.0,fade,minf(inside.x,inside.y))

static func supports_atlas_water(site: Rect2) -> bool:
	return BOUNDS.intersects(site)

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

# The chart encodes a thick navigation line in 37.5 m pixels. Reconstruct
# its surveyed centreline in metres for dirt, meadow cover and tree setbacks.
static func _index_lane(trace: Array, origin := Vector2.INF) -> void:
	for index in range(1,trace.size()):
		var start := Vector2(trace[index-1][0],trace[index-1][1])
		var end := Vector2(trace[index][0],trace[index][1])
		var a := origin+start if origin.is_finite() else to_world(start)
		var b := origin+end if origin.is_finite() else to_world(end)
		if a.is_equal_approx(b): continue
		var edge := Vector4(a.x,a.y,b.x,b.y)
		# Clip the binning bounds of long diagonals to avoid indexing whole valleys.
		var count := maxi(1,ceili(a.distance_to(b)/LANE_CELL))
		for step in count:
			var first := a.lerp(b,float(step)/count)
			var last := a.lerp(b,float(step+1)/count)
			var lo := Vector2i(((first.min(last)-Vector2.ONE*VERGE)/LANE_CELL).floor())
			var hi := Vector2i(((first.max(last)+Vector2.ONE*VERGE)/LANE_CELL).floor())
			for y in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var cell := Vector2i(x,y)
					if not _lanes.has(cell): _lanes[cell] = PackedVector4Array()
					if not _lanes[cell].has(edge): _lanes[cell].append(edge)

static func _lane_distance_squared(point: Vector2, key: Vector2i) -> float:
	if _lanes.is_empty():
		for route: Dictionary in ROUTES.data: _index_lane(route.trace)
		for plan: JSON in LANE_PLANS:
			for row: Array in plan.data.routes: _index_lane(row[2])
		_index_lane(COUNTRY.data.dock)
		_index_lane(HIGHLANDS.data.main)
		for branch: Array in HIGHLANDS.data.branches: _index_lane(branch)
		_index_lane([[-2,-34],[1,-11],[2,0],[6,11],[7,25]],irrigation_gate)
		_index_lane([[-21,-17],[-11,-10],[-3,-8],[1,-5]],river_mill)
		# Paths through the glades and from the carriage routes to the doors.
		for row in [
			[1, [[-16,23],[-7,10],[-6,3],[-2,-6],[10,-16],[16,-30]]],
			[5, [[0,22],[-4,9],[-10,-8],[-12,-23]]],
			[6, [[4,20],[-1,10],[-9,1],[-12,-8],[-22,-14]]],
			[8, [[116,122],[110,84],[99,66],[90,41],[91,20],[110,-3],[96,-27]]],
			[16,[[-53,37],[-39,25],[-24,21],[-12,17],[-11,10],[-10,1]]],
			[17,[[-32,22],[-21,12],[-18,3],[-9,-1],[2,-4]]],
			[22,[[-45,16],[-18,2],[0,0],[13,-6]]],
			[23,[[1,0],[3,7],[9,11],[11,22]]],
			[28,[[-22,12],[-6,8],[0,3],[1,-12]]],
			[31,[[-20,7],[-9,4],[4,1],[21,-1],[32,-4]]],
			[32,[[-18,19],[-9,10],[3,1],[16,2],[25,6]]],
			[33,[[19,18],[7,9],[-4,0],[-12,-4]]],
			[34,[[-15,15],[-7,9],[-3,3],[1,-4]]],
			[35,[[-46,-10.5],[-21,-9.5],[-6,-8.9],[3,-6],[5,3]]],
			[37,[[0,-26],[2,-11],[2,0],[-3,7],[-9,17]]],
			[74,[[6,52],[2,29],[-1,20],[-1,12],[-4,8]]],
			[79,[[19,14],[9,4],[1,-5],[-5,-14],[-10,-19]]],
			[81,[[-141,-11],[-87,-9],[-37,-6],[0,0],[65,4],[127,12]]],
			[92,[[-3,36],[-6,23],[-9,16],[-11,11]]],
			[93,[[-17,-15],[1,-16],[19,-14],[40,-10]]]]:
			var origin := position_of(row[0])
			# The summit, pasture doorway and shelter sit away from region pins.
			match int(row[0]):
				22: origin = to_world(Vector2(806,209))
				23: origin = to_world(Vector2(720,230))
				28: origin = to_world(Vector2(652.4,238))
			_index_lane(row[1],origin)
	if not _lanes.has(key): return INF
	var nearest := INF
	for segment in _lanes[key]:
		var foot := Geometry2D.get_closest_point_to_segment(point,Vector2(segment.x,segment.y),Vector2(segment.z,segment.w))
		nearest = minf(nearest,point.distance_squared_to(foot))
	return nearest

static func road_at(point: Vector2) -> float:
	var nearest := _lane_distance_squared(point,Vector2i((point/LANE_CELL).floor()))
	return 1.0-smoothstep(1.62,VERGE,sqrt(nearest)) if nearest < VERGE*VERGE else 0.0

static func overlaps_road(point: Vector2, radius: float) -> bool:
	# Segments are indexed with the verge included. A building may reach into
	# a neighbouring bin even when the centre of its footprint is clear.
	var extent := Vector2.ONE*radius
	var lo := Vector2i(((point-extent)/LANE_CELL).floor())
	var hi := Vector2i(((point+extent)/LANE_CELL).floor())
	var reach := VERGE+radius
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			if _lane_distance_squared(point,Vector2i(x,y)) < reach*reach: return true
	return false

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

static func _local_canal(row: Array) -> Rect2:
	return Rect2(port_center+Vector2(row[0]-row[1],row[2]),Vector2(2.0*row[1],row[3]-row[2]))

static func _local_crossing(rows: Array) -> PackedVector2Array:
	var ends := PackedVector2Array()
	for row: Array in rows: ends.append(port_center+Vector2(row[0],row[1]))
	return ends

static func _canal_bridge() -> Crossing:
	var bridge := Crossing.new()
	bridge.title = "青渠石桥"
	bridge.stone = true
	bridge.half_width = 1.94
	var bank := float(HARBOR.data.old_town.promenade[3])+.012
	for i in 25:
		var fraction := i/24.0
		var p := canal_ends[0].lerp(canal_ends[1],fraction)
		bridge.grade.append(Vector3(p.x,bank+.91*sin(PI*fraction),p.y))
	return bridge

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
			# Keep the full-scale river crossing west of the port as well.
			if bridge.title=="青渠石桥": bridge.title="港西河桥"
			_register_crossing(bridge)
	_register_crossing(_canal_bridge())
	return _crossings

static func _register_crossing(bridge: Crossing) -> void:
	var first_point := bridge.grade[0]
	bridge.bounds = Rect2(Vector2(first_point.x,first_point.z),Vector2.ZERO)
	for p in bridge.grade: bridge.bounds = bridge.bounds.expand(Vector2(p.x,p.z))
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
			_country_dock_bounds = Rect2(p,Vector2.ZERO) if _country_dock.is_empty() else _country_dock_bounds.expand(p)
			_country_dock.append(Vector3(p.x,row[2],p.y))
	return _country_dock

static func country_dock_at(point: Vector2,extra := 0.0) -> float:
	var grade := country_dock_grade()
	return _dock_at(point,grade,COUNTRY_DOCK_WIDTH+extra,_country_dock_bounds)

static func winter_dock_grade() -> PackedVector3Array:
	if _winter_dock.is_empty():
		for row: Array in WINTER.data.pier:
			var p := to_world(Vector2(row[0],row[1]))
			_winter_dock_bounds = Rect2(p,Vector2.ZERO) if _winter_dock.is_empty() else _winter_dock_bounds.expand(p)
			_winter_dock.append(Vector3(p.x,row[2],p.y))
	return _winter_dock

static func winter_dock_at(point: Vector2,extra := 0.0) -> float:
	var grade := winter_dock_grade()
	return _dock_at(point,grade,WINTER_DOCK_WIDTH+extra,_winter_dock_bounds)

static func _dock_at(point: Vector2,grade: PackedVector3Array,width: float,bounds: Rect2) -> float:
	if not bounds.grow(width+.01).has_point(point): return -INF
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
		look = look.lerp(Color("86ac55"),upland_meadow(point))
		look = look.lerp(Color("93b556"),1.-smoothstep(16.,62.,point.distance_to(_warm_valley)))
	elif region == 9:
		for site: Vector2 in _frontier_meadows:
			look = look.lerp(Color("88a958"),1.-smoothstep(55.,146.,point.distance_to(site)))
	elif region == 7:
		var meadow := (1.0-smoothstep(27.0,119.0,point.distance_to(_peat_meadow)))*(.76+uneven)
		look = look.lerp(Color("#ad8d4a"),meadow)
	var canyon := (point-_canyon)/Vector2(162.0,126.0)
	var iron_ore := 1.0-smoothstep(.22,1.32,canyon.length())
	look = look.lerp(Color("b17d59"),iron_ore*.73)
	return look

static func water_kind(point: Vector2) -> int:
	if lake_steps.bounds.has_point(point) and lake_steps.channel(point): return WATER_LAKE
	if canal_bounds.has_point(point): return WATER_RIVER
	if WEST_INLET.has_point(point): return WATER_LAKE
	# Bays reach into the blended estate and valley edges. Keep the water
	# until the bank, not just the outer part of the terrain transition.
	if not BOUNDS.has_point(point) or ORIGINAL_WATER.has_point(point) or terrain_weight(point) < .02:
		return WATER_NONE
	_prepare()
	return int(_water_bytes[_index(point)+2])

static func water_level(point: Vector2) -> float:
	if canal_bounds.has_point(point): return canal_level
	if WEST_INLET.has_point(point): return .4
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

## Read the same terrain/water pixels as height_at, without converting the
## textures or doing four bilinear lookups for each integer planning node.
static func planning_layers() -> Array[PackedByteArray]:
	_prepare()
	return [_surface_bytes, _water_bytes]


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
