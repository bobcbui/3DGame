extends RefCounted
## All distances are metres in the shared Godot XZ plane. North is negative Z.

const Plan := preload("res://games/princess/estate_world_plan.gd")
const Villages := preload("res://games/princess/estate_village_plan.gd")
const TerrainField := preload("res://engine/geometry/terrain_field.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")
const Harbor := preload("res://games/princess/estate_harbor_plan.gd")
const FRONTIER:=preload("res://games/princess/assets/estate_frontier_plan.json")
const Foundations := preload("res://games/princess/estate_foundations.gd")
const YunlanTerrain := preload("res://games/princess/island/island_terrain.gd")
const RACE := Rect2(-520, -540, 500, 500)
const HUNT := Rect2(-2500, -5610, 5000, 5050)
const TARN := Rect2(-1450, -2900, 500, 300)
const CLIFF := Rect2(920, -4180, 500, 200)
const GROUNDS := Rect2(-555, -560, 730, 638)
const PIER := Rect2(-1.8,68,3.6,22)
const BOUNDS := Atlas.BOUNDS
const GATE := Vector2(0, -560)
const CAMPS := [Vector2(0,-576), Vector2(-380,-1510), Vector2(490,-3030), Vector2(120,-4740)]
const BRIDGE := Vector2(-251,-1590)
const FORD := Vector2(-262,-1640)
const FORK := Vector2(-345,-1560)
const EAST_FORK := Vector2(-150,-1700)
const DRINK := Vector2(29,-612)
const FORD_ROAD := [FORK,Vector2(-299,-1640),FORD,Vector2(-226,-1640),EAST_FORK]
const HUNT_ROAD := [GATE,CAMPS[0],Vector2(88,-800),Vector2(65,-1040),Vector2(-230,-1270),CAMPS[1],
	FORK,BRIDGE-Vector2(37,0),BRIDGE,BRIDGE+Vector2(37,0),EAST_FORK,Vector2(-70,-2010),Vector2(65,-2240),Vector2(130,-2420),Vector2(490,-2690),CAMPS[2],
	Vector2(345,-3290),Vector2(25,-3570),Vector2(-195,-3810),Vector2(-90,-4090),Vector2(175,-4420),CAMPS[3]]
const NAMES := ["风铃草原", "深林河谷", "赤岩峡谷", "群峰巢穴"]
const LEVELS := [Vector2i(1,5),Vector2i(6,10),Vector2i(11,15),Vector2i(16,20)]
const WHITE_CRAG := Vector2(-218,-990)
const TIGER_TRAIL := [Vector2(78,-790),Vector2(-15,-846),Vector2(-121,-932),WHITE_CRAG]
const CELL := Foundations.TERRAIN_CELL
const LAKE_LEVEL := .4
const YUNLAN_CENTER := Vector2(55,190)
const YUNLAN_GATE := YUNLAN_CENTER + Vector2(0,YunlanTerrain.GATE_Z)
const YUNLAN_BOUNDS := Rect2(YUNLAN_CENTER-Vector2.ONE*YunlanTerrain.HALF,Vector2.ONE*YunlanTerrain.HALF*2.0)
const YUNLAN_COURT := Rect2(YUNLAN_CENTER+YunlanTerrain.COURT.position,YunlanTerrain.COURT.size)
static var YUNLAN_LANDING := YUNLAN_CENTER + Vector2(YunlanTerrain.path_center(18.0),18.0)
static var _yunlan: YunlanTerrain
const LAKE_OVERLOOK := Vector2(-75,54)
const LAKE_COVE := Vector2(-23,72)
const LAKE_COVE_WATER := Rect2(-61,62,54,47)
const LAKE_WADING := Rect2(-38,70,28,18)
const CASTLE_ISLAND := Vector2(-128,194)
const CASTLE_PLAN := preload("res://games/princess/assets/villa_layout.json")
const CASTLE_FLOOR := 16.5
static var _tower_verge := ceilf((float(CASTLE_PLAN.data.front_tower_x)+float(CASTLE_PLAN.data.front_tower_radius))/CELL)*CELL
static var _keep_verge := ceilf(float(CASTLE_PLAN.data.keep_width)*.5/CELL)*CELL
const LAKE_BRIDGE_WEST := Vector2(-174,123)
const LAKE_BRIDGE_EAST := Vector2(-144,156)
const LAKE_BRIDGE_PATH := [LAKE_BRIDGE_WEST,LAKE_BRIDGE_EAST]
const BRIDGE_WEST_Y := 6.75
const BRIDGE_EAST_Y := 9.95
const ISLAND_GROUNDS := Rect2(-191,148,124,114)
const LAKE_HEADLAND := Rect2(-226,38,155,103)
const BRIDGE_HALF_WIDTH := 2.72
const PEDESTRIAN_APPROACH := [Vector2(-174,111),LAKE_BRIDGE_WEST,LAKE_BRIDGE_EAST]
const HEADLAND_GRADE := [
	Vector3(-75,9.65,54),Vector3(-92,9.35,49),Vector3(-118,7.8,50),
	Vector3(-147,12.7,62),Vector3(-167,15.3,79),Vector3(-174,10.4,106),Vector3(-174,BRIDGE_WEST_Y,123),
]
const ISLAND_GRADE := [
	Vector3(-144,BRIDGE_EAST_Y,156),Vector3(-144,12.8,166),Vector3(-136,14.0,175),
	Vector3(-128,CASTLE_FLOOR,182),Vector3(-128,CASTLE_FLOOR,188),
]
const RIVER_SHORE_SAMPLE_STEP := .5
const RIVER_MOUTH := -2096.
const RIVER_SOURCE := -1296.
const SEED := 79483
static var world_plan := Plan.new()

static func generate_world(value: int) -> void:
	clear_terrain_noise_cache()
	_foundation_heights.clear()
	_river_surface_bounds_cache.clear()
	world_plan = Plan.new()
	var anchors := CAMPS + [WHITE_CRAG, BRIDGE, DRINK, YUNLAN_CENTER, Atlas.port_center,
		Atlas.river_mill, Atlas.irrigation_gate, Atlas.to_world(Vector2(720,230)), Atlas.to_world(Vector2(943,350))]
	# Fixed-height cable platforms must stay above every seeded ground mesh.
	for station:Array in FRONTIER.data.stations:
		anchors.append(Atlas.to_world(Vector2(station[0],station[1])))
	# Trails are built once alongside the bridges. Keep their entire length
	# level with the same foundations when joining a different island.
	for i in range(1,HUNT_ROAD.size()):
		var a: Vector2 = HUNT_ROAD[i-1]
		var b: Vector2 = HUNT_ROAD[i]
		var steps := ceili(a.distance_to(b)/180.)
		for j in steps: anchors.append(a.lerp(b,float(j)/steps))
	world_plan.generate_relief(value, anchors)
	var settlements := Villages.generate(value, _ungraded_elevation, HUNT_ROAD)
	world_plan.layout(settlements, _ungraded_elevation)

static var _terrain_noise_layers: Dictionary = {}
static var _river_surface_bounds_cache: Dictionary = {}
static var _foundation_heights: Dictionary = {}

static func polygon_area(rect: Rect2) -> float:
	var vertices := PackedVector2Array([rect.position, Vector2(rect.end.x,rect.position.y), rect.end, Vector2(rect.position.x,rect.end.y)])
	var twice := 0.0
	for i in vertices.size():
		twice += vertices[i].cross(vertices[(i+1)%vertices.size()])
	return absf(twice) * .5

static func hunt_area() -> float:
	return polygon_area(HUNT) - polygon_area(TARN) - polygon_area(CLIFF)

static func hunt_contains(p: Vector2) -> bool:
	return HUNT.has_point(p) and not TARN.has_point(p) and not CLIFF.has_point(p)

static func yunlan_terrain() -> YunlanTerrain:
	# Returning players need the same grid before the estate scene is attached.
	if _yunlan == null: _yunlan = YunlanTerrain.new()
	return _yunlan

static func yunlan_origin() -> Vector3:
	return Vector3(YUNLAN_CENTER.x,LAKE_LEVEL-yunlan_terrain().sea_level,YUNLAN_CENTER.y)

static func on_yunlan(point: Vector2) -> bool:
	return YUNLAN_BOUNDS.has_point(point)

## The atlas bounds are the only horizontal limit on foot. Land placement,
## grazing and vehicle routes still need the narrower dry-land test below.
static func can_explore(p: Vector2) -> bool:
	return p.is_finite() and BOUNDS.has_point(p)

## Shared outdoor footprint check, independent of loaded scenery and of
## activity-specific rules (e.g. replanting is allowed in the hunting area).
static func land_protection(point: Vector2, radius: float) -> String:
	if world_plan.occupied(point,radius): return "请给村庄房屋和街巷留出空间"
	for pad: Dictionary in Foundations.nearby(point):
		if Foundations.distance_to_plot(point,pad) <= radius: return "请给建筑地基留出空间"
	if Atlas.terrain_weight(point) > .001 and Atlas.overlaps_road(point,radius):
		return "请给野外主路留出空间"
	return ""

## World Y of the water mesh, even over the lake bed below a bridge. Compare
## it with the actual feet as well as the bed before enabling buoyancy.
static func surface_water(p: Vector2) -> float:
	if not can_explore(p): return -INF
	if Atlas.ORIGINAL_WATER.has_point(p) or TARN.grow(10.).has_point(p): return LAKE_LEVEL
	if p.distance_squared_to(Atlas.tide_inlet)<28.*28. and Atlas.pool_distance(p)<1.: return Atlas.TIDE_LEVEL
	if Rect2(DRINK-Vector2(20.,15.5),Vector2(40.,31.)).has_point(p): return 2.5
	if p.y>=RIVER_MOUTH and p.y<=RIVER_SOURCE and absf(p.x-river_x(p.y))<96. and river_surface_contains(p):
		return river_level(p.y)
	return Atlas.water_level(p) if Atlas.water_kind(p)!=Atlas.WATER_NONE else -INF

static func playable(p: Vector2) -> bool:
	if on_yunlan(p): return floor_at(p) >= LAKE_LEVEL-1.0
	if Harbor.within_pier(p) or Harbor.on_moon_landing_steps(p): return true
	if is_finite(Atlas.country_dock_at(p)): return true
	if is_finite(Atlas.winter_dock_at(p)): return true
	if is_finite(Atlas.deck_at(p)): return true
	if Atlas.WEST_INLET.has_point(p) and surface_water(p)-floor_at(p)>1.: return false
	if Atlas.terrain_weight(p) > .65:
		var water := Atlas.water_kind(p)
		return floor_at(p) > (Atlas.water_level(p)-1.0 if water != Atlas.WATER_NONE else -1.4)
	return GROUNDS.has_point(p) or PIER.has_point(p) or hunt_contains(p) or wading_depth(p) > 0.0 \
		or on_road(p,LAKE_BRIDGE_PATH,BRIDGE_HALF_WIDTH) or island_land(p)

static func island_land(p: Vector2) -> bool:
	return (ISLAND_GROUNDS.has_point(p) or LAKE_HEADLAND.has_point(p)) and floor_at(p) > LAKE_LEVEL+.18

static func pedestrian_only(point: Vector2) -> bool:
	return on_yunlan(point) or ISLAND_GROUNDS.has_point(point) or Harbor.island_transport_restricted(point) \
		or Harbor.on_moon_landing_steps(point) or on_road(point,PEDESTRIAN_APPROACH,5.0)

static func route_points(grade: Array) -> Array:
	var points: Array[Vector2] = []
	for sample: Vector3 in grade:
		points.append(Vector2(sample.x,sample.z))
	return points

static func wading_depth(p: Vector2) -> float:
	var lakeside := LAKE_WADING.has_point(p) or on_yunlan(p)
	if p.distance_squared_to(Atlas.tide_inlet)<28.*28. and Atlas.pool_distance(p)<1.0:
		return maxf(0.0,Atlas.TIDE_LEVEL-floor_at(p))
	if not lakeside and Atlas.water_kind(p)==Atlas.WATER_NONE: return 0.0
	var water_y := LAKE_LEVEL if lakeside else Atlas.water_level(p)
	var depth := water_y - floor_at(p)
	return depth if depth > 0.0 and depth <= 1.0 else 0.0

static func biome(p: Vector2) -> int:
	if not hunt_contains(p): return -1
	if p.y < -4060: return 3
	if p.y < -2500: return 2
	if p.y < -1250: return 1
	return 0

static func region_title(region: int) -> String:
	var band: Vector2i=LEVELS[region]
	return "%s  Lv.%d–%d" % [NAMES[region],band.x,band.y]

static func beast_level(region: int, seed_id: int, hunter: int) -> int:
	var band: Vector2i=LEVELS[region]
	var spread:=band.y-band.x
	return clampi(band.x+posmod(seed_id,spread+1)+maxi(0,hunter-band.x)/4,band.x,band.y)

static func _edge_distance(p: Vector2, rect: Rect2) -> float:
	var d := (p-rect.get_center()).abs()-rect.size*.5
	return Vector2(maxf(0,d.x),maxf(0,d.y)).length()+minf(maxf(d.x,d.y),0)

static func river_x(z: float) -> float:
	return -185.0 + 173.0*sin((z+1350)*.0045) + 91.0*sin((z+1100)*.009)

static func river_weight(z: float) -> float:
	return smoothstep(1290,1410,-z)*(1.0-smoothstep(2250,2390,-z))

static func river_level(z: float) -> float:
	# Grade the bed and surface together, meeting the wider lake before
	# the surveyed valley hands over to the atlas mesh.
	return lerpf(8.0+(-z-1300)*.0024,LAKE_LEVEL,smoothstep(1875.,-RIVER_MOUTH,-z))

static func river_half_width(z: float) -> float:
	return 10.5+2.0*sin(z*.024)

static func river_surface_bounds(z: float) -> Vector2:
	var row := floori(z/RIVER_SHORE_SAMPLE_STEP)
	var blend := z/RIVER_SHORE_SAMPLE_STEP-float(row)
	var lower := _river_surface_bounds_at_row(row)
	if blend<=0.0001: return lower
	return lower.lerp(_river_surface_bounds_at_row(row+1),blend)

static func _river_surface_bounds_at_row(row: int) -> Vector2:
	if _river_surface_bounds_cache.has(row): return _river_surface_bounds_cache[row]
	var sample_z := float(row)*RIVER_SHORE_SAMPLE_STEP
	var flow := river_weight(sample_z)
	var channel_width := river_half_width(sample_z)
	if flow<.05:
		var fading_width := (channel_width+4.5)*flow
		var fading := Vector2(fading_width,fading_width)
		_river_surface_bounds_cache[row]=fading
		return fading
	var center_x := river_x(sample_z)
	var level := river_level(sample_z)
	if floor_at(Vector2(center_x,sample_z))>=level:
		var channel := Vector2((channel_width+4.5)*flow,(channel_width+4.5)*flow)
		_river_surface_bounds_cache[row]=channel
		return channel
	var shore_limit := channel_width+56.0
	var left := _river_surface_extent(center_x,sample_z,level,channel_width,shore_limit,-1.0)
	var right := _river_surface_extent(center_x,sample_z,level,channel_width,shore_limit,1.0)
	var bounds := Vector2(left,right)
	_river_surface_bounds_cache[row]=bounds
	return bounds

static func _river_surface_extent(center_x: float,z: float,level: float,channel_width: float,shore_limit: float,direction: float) -> float:
	if floor_at(Vector2(center_x+direction*shore_limit,z))<level: return shore_limit+.08
	var shore_start := channel_width
	var shore_end := shore_limit
	for iteration in 11:
		var midpoint := (shore_start+shore_end)*.5
		if floor_at(Vector2(center_x+direction*midpoint,z))<level:
			shore_start=midpoint
		else:
			shore_end=midpoint
	return (shore_start+shore_end)*.5+.04

static func river_surface_contains(p: Vector2,margin: float=0.0) -> bool:
	if p.y<RIVER_MOUTH or p.y>RIVER_SOURCE or river_weight(p.y)<=.01: return false
	var bounds := river_surface_bounds(p.y)
	var offset := p.x-river_x(p.y)
	return offset>=-bounds.x-margin and offset<=bounds.y+margin

static func elevation(p: Vector2) -> float:
	var height := Harbor.grade_ground(p,_ungraded_elevation(p))
	if Atlas.lake_steps.bounds.has_point(p):
		height = Atlas.lake_steps.grade(p, height)
	if not world_plan.villages.is_empty():
		height = world_plan.grade_at(p, height)
	var total := 0.0
	var target := 0.0
	var blend := 0.0
	for pad: Dictionary in Foundations.nearby(p):
		var center: Vector2 = pad.center
		var distance := Foundations.distance_to_plot(p,pad)-Foundations.VERGE
		if distance >= Foundations.BLEND: continue
		var grade := float(pad.grade)
		if is_nan(grade):
			if not _foundation_heights.has(center):
				var base := _ungraded_elevation(center)
				if Atlas.water_kind(center)!=Atlas.WATER_NONE:
					base = maxf(base,Atlas.water_level(center)+.65)
				_foundation_heights[center] = base
			grade = _foundation_heights[center]
		if pad.wheel_channel and p.x-center.x>5.0:
			# The wheel overhangs the bank. Leave the channel below the water
			# surface while keeping the entire mill and porch on dry ground.
			var offset := p-center
			var race := 1.0-smoothstep(3.0,9.0,absf(offset.y))
			var bed := minf(height,grade-3.85*race)
			grade = lerpf(bed,height,smoothstep(9.0,15.0,offset.x))
		if distance <= 0.0: return grade
		var weight := 1.0-smoothstep(0.0,Foundations.BLEND,distance)
		# At intersecting shoulders, approach each protected plot continuously.
		blend = maxf(blend,weight)
		var influence := weight / maxf(1.0-weight,.00001)
		target += grade*influence
		total += influence
	return lerpf(height,target/total,blend) if total>0.0 else height

static func _ungraded_elevation(p: Vector2) -> float:
	# Boundary triangles straddle the map by up to one cell. Continue the
	# clamped atlas there instead of sampling the estate hills below the ocean.
	if not BOUNDS.has_point(p): p=p.clamp(BOUNDS.position,BOUNDS.end-Vector2.ONE*.01)
	var weight := Atlas.terrain_weight(p)
	var height := Atlas.height_at(p) if weight>=.999 else _estate_elevation(p)
	if weight>.001 and weight<.999:
		height = lerpf(height,Atlas.height_at(p),weight)
	if weight > .001:
		if world_plan.world_seed != 0:
			height += weight * world_plan.relief_at(p)
		# Restore metre-scale surface detail after the atlas expands tenfold in world space.
		var strength := 1.0
		# Preserve the surveyed bed of fords and wet paths across the entire
		# walking width, including the neighbouring vertices of a 4 m cell.
		if Atlas.water_kind(p)!=Atlas.WATER_NONE:
			strength = smoothstep(.55,2.0,absf(height-Atlas.water_level(p)))
		height += ((_terrain_noise(p,.032)-.5)*1.65+(_terrain_noise(p,.11)-.5)*.28)*weight*strength
	if absf(p.x-Atlas.sea_lookout.x)<218.0:
		var spur := Atlas.promontory(p)
		if spur>0.0: height = lerpf(height,maxf(height,4.58+.23*sin(p.x*.31)),spur)
	if p.distance_squared_to(Atlas.tide_inlet)<32.*32.:
		# Shallow tidal pool inside the broad sandy terrace.
		var radius := Atlas.pool_distance(p)
		var rim := Atlas.TIDE_LEVEL-.48+.82*smoothstep(.14,.92,radius)
		height = lerpf(rim,height,smoothstep(.96,1.20,radius))
	return height

static func _estate_elevation(p: Vector2) -> float:
	# The estate, track and adjoining roads sit on one gently terraced lakeshore.
	var inland := smoothstep(-50,470,-p.y-545)
	var south := smoothstep(70,120,p.y)
	if inland <= 0:
		var coast_land := 3.0 - 7.8*south
		var height := coast_land + _estate_undulation(p) + lakefront_relief(p)
		return _castle_shore_height(p,height)
	var x := p.x + float(SEED%137)
	var z := p.y
	var rolling := 11.0 + 7.5*sin(x*.0091+z*.0032) + 5.2*cos(z*.014-x*.003)
	var ridge := smoothstep(1450,4200,-z) * (42.0+125.0*pow(.5+.5*cos(x*.0029-z*.0021),2.2))
	var summit := smoothstep(3700,5300,-z) * (70 + 118*pow(.5+.5*sin(x*.0031+z*.0016),3))
	var seed_phase := float(SEED % 103)*.031
	var west_run := z+2160.0
	var west_spine_x := -615.0 + 60.0*sin(west_run*.004+seed_phase)
	var west_spine_height := 232.0 + 26.0*sin(west_run*.011+seed_phase*1.7)
	var west_spine := west_spine_height*exp(-pow((x-west_spine_x)/150.0,2.0)-pow(west_run/470.0,2.0))
	var east_run := z+2460.0
	var east_spine_x := 420.0 + 95.0*sin(east_run*.0032+seed_phase*.8)
	var east_spine_height := 258.0 + 34.0*cos(east_run*.008+seed_phase)
	var east_spine := east_spine_height*exp(-pow((x-east_spine_x)/184.0,2.0)-pow(east_run/620.0,2.0))
	var terrain_point := Vector2(x,z)
	var mountain_noise := _terrain_noise(terrain_point,.00155)
	var broad_noise := _terrain_noise(terrain_point,.0032)
	var middle_noise := _terrain_noise(terrain_point,.012)
	var fine_noise := _terrain_noise(terrain_point,.038)
	var surface_detail := (broad_noise-.5)*20.0+(middle_noise-.5)*6.0+(fine_noise-.5)*1.5
	# Break the broad, rounded hill silhouettes into long, seeded mountain ridges.
	# The ridged profiles stay continuous so collision, water and map share this same heightfield.
	var mountain_belt := smoothstep(1220.0,1840.0,-z)*(1.0-smoothstep(4320.0,5010.0,-z))
	var broad_ridges := pow(maxf(0.0,1.0-absf(mountain_noise*2.0-1.0)),1.14)
	var middle_ridges := pow(maxf(0.0,1.0-absf(broad_noise*2.0-1.0)),1.55)
	var mountain_relief := ((broad_ridges-.38)*84.0+(middle_ridges-.34)*13.0)*mountain_belt
	var land := 3.0 + inland*(rolling+ridge+summit+west_spine+east_spine+surface_detail+mountain_relief)
	if world_plan.world_seed != 0 and z < -615. and z > -1460.:
		land += world_plan.meadow_relief(p, [HUNT_ROAD, TIGER_TRAIL]) * smoothstep(80.,125.,p.distance_to(WHITE_CRAG))
	if absf(p.x-WHITE_CRAG.x)<90 and absf(p.y-WHITE_CRAG.y)<70:
		var crag := ((p-WHITE_CRAG)/Vector2(80,53)).length()
		land = lerpf(land,28.4+.012*(p.y-WHITE_CRAG.y),1.0-smoothstep(.35,1.0,crag))
		land += 7.2*(1.0-smoothstep(0.0,1.0,((p-WHITE_CRAG-Vector2(-27,-10))/Vector2(21,32)).length()))
	var river := river_weight(z)
	if river>0:
		var bank := absf(p.x-river_x(z))-river_half_width(z)
		land = lerpf(land,river_level(z)-.65,river*(1.0-smoothstep(-.6,56.0,bank)))
	var approach: Vector2=(p-BRIDGE).abs()
	if approach.x<58 and approach.y<21:
		var reach:=smoothstep(4,9,approach.x)*(1.0-smoothstep(34,58,approach.x))*(1.0-smoothstep(10,21,approach.y))
		land=lerpf(land,river_level(BRIDGE.y)+1.13,reach)
	var ford_gap:=absf(z-FORD.y)
	if ford_gap<22 and absf(p.x-river_x(z))<32:
		land=lerpf(land,river_level(z)-.16,(1.0-smoothstep(6,22,ford_gap))*(1.0-smoothstep(14,32,absf(p.x-river_x(z)))))
	var pool:=(p-DRINK)/Vector2(11,7)
	if pool.length_squared()<2.56: land=lerpf(2.08,land,smoothstep(.52,1.6,pool.length()))
	var canyon := smoothstep(2510,2740,-z)*(1.0-smoothstep(3780,4050,-z))
	if canyon>0:
		var wall := absf(p.x-(290.0+210.0*sin(z*.0028)+75.0*sin(z*.008)))
		land += canyon*(30.0*smoothstep(42,160,wall)-18.0)*(1.0-smoothstep(240,470,wall))
	land = lerpf(land,-5.0,1-smoothstep(-32,24,_edge_distance(p,TARN)))
	return land + _estate_undulation(p) + _scenic_ridge(p)

static func lakefront_relief(p: Vector2) -> float:
	if p.y < 12.0 or p.y > 960.0 or absf(p.x) > 780.0:
		return 0.0
	var land := 0.0
	if p.y < 300.0:
		# This cut leaves the road approach at its original level and carries water under the pier.
		var pier_inlet := (1.0-smoothstep(6.0,20.0,absf(p.x)))*smoothstep(76.0,89.0,p.y)*(1.0-smoothstep(100.0,127.0,p.y))
		land -= pier_inlet * 2.9
		var cove_center := LAKE_COVE.x + 3.6*sin((p.y-70.0)*.17)
		var cove_width := 1.0-smoothstep(5.0,18.0,absf(p.x-cove_center))
		var cove_bed := smoothstep(64.0,77.0,p.y)*(1.0-smoothstep(86.0,107.0,p.y))
		land -= cove_width*cove_bed*2.7
		var view_slope := (p-Vector2(-86,59))/Vector2(31,30)
		land += 10.3 * (1.0-smoothstep(0.1,1.32,view_slope.length()))
		var cove_ledge := ((p-Vector2(-54,66))/Vector2(21,12)).length()
		land += 4.2*(1.0-smoothstep(.52,1.1,cove_ledge+.11*sin(p.x*.33+p.y*.12)))
		var bluff := (p-Vector2(-174,90))/Vector2(79,54)
		var bluff_edge := bluff.length()+.055*sin(p.x*.113+p.y*.083)+.031*cos(p.y*.183-p.x*.157)
		land += 12.5*(1.0-smoothstep(.64,1.15,bluff_edge))+4.0*(1.0-smoothstep(.51,.73,bluff_edge))
		var island := (p-CASTLE_ISLAND)/Vector2(68,59)
		var island_edge := island.length()+.047*sin(p.x*.081+p.y*.137)+.029*cos(p.y*.22+p.x*.065)
		land += 19.4*(1.0-smoothstep(.47,1.13,island_edge))
		var shoulder := smoothstep(.48,.65,island_edge)*(1.0-smoothstep(.87,1.08,island_edge))
		land += 2.8*shoulder*(.35+.65*cos(p.x*.137-p.y*.033))
		var east_bank := (p-Vector2(125,82))/Vector2(74,59)
		land += 13.7*(1.0-smoothstep(.34,1.15,east_bank.length()+.065*sin(p.x*.116+p.y*.101)))
	if p.y > 235.0:
		var run := p.y-482.0
		var spine := -365.0+82.0*sin(run*.009)
		var edge := (p-Vector2(spine,482.0))/Vector2(210,168)
		land += (42.0+35.0*pow(.5+.5*cos(p.x*.022+p.y*.012),1.7))*(1.0-smoothstep(.13,1.12,edge.length()))
		var run_far := p.y-693.0
		var spine_far := 130.0+113.0*sin(run_far*.008)
		var distant := (p-Vector2(spine_far,693.0))/Vector2(321,231)
		land += (52.0+49.0*pow(.5+.5*sin(p.x*.017-p.y*.012),2.4))*(1.0-smoothstep(.12,1.10,distant.length()))
	return land

static func _castle_shore_height(p: Vector2,height: float) -> float:
	if not Rect2(-208,39,148,242).has_point(p): return height
	var graded := _road_grade(p,height,HEADLAND_GRADE) if p.y < 135.0 else _castle_bank(p,height)
	if not Rect2(-186,119,53,44).has_point(p): return graded
	var span := LAKE_BRIDGE_EAST-LAKE_BRIDGE_WEST
	var offset := p-LAKE_BRIDGE_WEST
	var fraction := offset.dot(span)/span.length_squared()
	if fraction <= 0.0 or fraction >= 1.0: return graded
	var across := offset.distance_to(span*fraction)
	var crossfall := 1.0-smoothstep(4.8,8.0,across)
	var abutment := smoothstep(0.0,.14,minf(fraction,1.0-fraction))
	var deck := lerpf(BRIDGE_WEST_Y,BRIDGE_EAST_Y,fraction)
	return lerpf(graded,minf(graded,deck-.91),crossfall*abutment)

static func _castle_bank(p: Vector2,height: float) -> float:
	var local := p-CASTLE_ISLAND
	# Keep the full grid cells under the towers and rear shops level. Blend
	# out to the shoreline by slope, not by a fixed width on a 20 m drop.
	var side := lerpf(_tower_verge,_keep_verge,smoothstep(6.0,20.0,local.y))
	var rear := -float(CASTLE_PLAN.data.district.back)
	var pad_edge := Vector2(maxf(absf(local.x)-side,0.0),maxf(maxf(-local.y-11.8,local.y-rear),0.0))
	# The dock road brushes the west tower. The footprint takes priority.
	if pad_edge == Vector2.ZERO: return CASTLE_FLOOR
	var distance := pad_edge.length()
	var bank := CASTLE_FLOOR-.82*(sqrt(distance*distance+16.0)-4.0)
	var seam := maxf(0.0,2.0-absf(bank-height))
	var graded := maxf(bank,height)+seam*seam*.125
	if p.y < 196.0:
		graded = _road_grade(p,graded,ISLAND_GRADE)
	if p.x < -112.0 and p.y > 148.0 and p.y < 268.0:
		graded = _island_dock_grade(p,graded)
	return lerpf(CASTLE_FLOOR,graded,smoothstep(0.0,3.0,distance))

static func _island_dock_grade(p: Vector2,height: float) -> float:
	var approach := _road_grade(p,height,Harbor.island_approach,true)
	var apron := ((p-Vector2(-188.0,241.0))/Vector2(6.0,7.0)).length()
	return lerpf(Harbor.DECK_Y,approach,smoothstep(.66,1.94,apron))

static func _road_grade(p: Vector2, height: float, profile: Array, fill_shoulder := false) -> float:
	var nearest := 7.5*7.5
	var finish := height
	for i in range(1,profile.size()):
		var a: Vector3 = profile[i-1]
		var b: Vector3 = profile[i]
		var from := Vector2(a.x,a.z)
		var to := Vector2(b.x,b.z)
		var at := Geometry2D.get_closest_point_to_segment(p,from,to)
		var distance := p.distance_squared_to(at)
		if not fill_shoulder and distance >= nearest: continue
		var target := lerpf(a.y,b.y,from.distance_to(at)/from.distance_to(to))
		if fill_shoulder:
			# At the switchback, support both legs instead of dropping the
			# higher shoulder where their nearest segments swap.
			height = maxf(height,target-.75*maxf(0.0,sqrt(distance)-1.8))
		if distance < nearest:
			nearest = distance
			finish = target
	return lerpf(finish,height,smoothstep(1.8,7.5,sqrt(nearest)))

static func _scenic_ridge(p: Vector2) -> float:
	# The old rectangular cliff read as a flat cutout from the estate.
	# Seeded, overlapping ridge spines keep this boundary scenic while staying heightfield based.
	var seed_shift := float(SEED % 83)
	var run := p.y + 4080.0
	var center_x := 1175.0 + 76.0*sin(run*.024 + seed_shift*.03) + 26.0*sin(run*.061 + 2.4)
	var width := 88.0 + 15.0*sin(run*.036 + .3)
	var ridge_length := 1.0-smoothstep(128.0,228.0,absf(run))
	var shoulder := 4.0*sin(p.x*.026 + run*.052) + 2.5*sin(p.x*.043 - run*.031)
	var crest := 42.0 + 8.0*sin(run*.049 + seed_shift*.1) + shoulder
	var main_spine := maxf(0.0,crest)*exp(-pow((p.x-center_x)/width,2.0))*ridge_length
	var spur_run := p.y + 4096.0
	var spur_center := 1342.0 + 53.0*sin(spur_run*.031 + seed_shift*.04)
	var spur_width := 64.0 + 10.0*sin(spur_run*.044)
	var spur_length := 1.0-smoothstep(78.0,170.0,absf(spur_run))
	var spur_crest := 31.0 + 6.0*cos(spur_run*.057 + p.x*.011)
	var secondary_spur := maxf(0.0,spur_crest)*exp(-pow((p.x-spur_center)/spur_width,2.0))*spur_length
	var ridge_blend := sqrt(pow(main_spine-secondary_spur,2.0)+16.0)
	return 0.5*(main_spine+secondary_spur+ridge_blend-4.0)

static func _estate_undulation(p: Vector2) -> float:
	var extent := maxf(absf(p.x),absf(p.y))
	if extent > 560.0: return 0.0
	var edge_fade := 1.0-smoothstep(430.0,560.0,extent)
	var outer_meadow := smoothstep(20.0,56.0,extent)
	var platform := 1.0
	for site: Vector2 in [Vector2.ZERO,Vector2(-36,0),Vector2(36,0),Vector2(16,-46),Vector2(0,28),Vector2(-42,-63)]:
		platform = minf(platform,smoothstep(12.0,25.0,p.distance_to(site)))
	var rolling := 2.7*sin(p.x*.012+p.y*.008)+1.65*cos(p.y*.017-p.x*.013)+.55*sin(p.x*.038+p.y*.026)
	for knoll: Vector4 in [Vector4(-122,-134,8.0,100),Vector4(108,-156,10.0,110),Vector4(-178,-24,7.0,88),Vector4(128,52,5.0,78)]:
		var contour := Vector2((p.x-knoll.x)/knoll.w,(p.y-knoll.y)/(knoll.w*.84))
		rolling += knoll.z*exp(-contour.length_squared()*1.45)
	return rolling*outer_meadow*edge_fade*platform*lerpf(.47,1.0,smoothstep(12.0,46.0,p.y))

static func _terrain_noise(p: Vector2, frequency: float) -> float:
	var key := snappedf(frequency,0.000001)
	var noise := _terrain_noise_layers.get(key) as FastNoiseLite
	if noise == null:
		noise=FastNoiseLite.new()
		noise.seed=SEED+roundi(key*100000.0)
		noise.frequency=key
		noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type=FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves=2
		noise.fractal_gain=.43
		_terrain_noise_layers[key]=noise
	return clampf(noise.get_noise_2d(p.x,p.y)*.5+.5,0.0,1.0)

# Fixed-size window of world-space grid samples (4 MiB). Streaming, floor
# contacts, foliage and area indicators often query the same three corners.
# Tag every entry with its world coordinate so wrapping and teleports are safe.
const GRID_WINDOW := 512
static var _grid_points := PackedVector2Array()
static var _grid_heights := PackedFloat64Array()

static func grid_height(p: Vector2) -> float:
	if _grid_points.is_empty():
		_grid_points.resize(GRID_WINDOW*GRID_WINDOW)
		_grid_points.fill(Vector2.INF)
		_grid_heights.resize(_grid_points.size())
	var grid := Vector2i(p/CELL)
	var index := (grid.x & (GRID_WINDOW-1))+GRID_WINDOW*(grid.y & (GRID_WINDOW-1))
	if _grid_points[index] != p:
		_grid_heights[index] = elevation(p)
		_grid_points[index] = p
	return _grid_heights[index]

static func clear_terrain_noise_cache() -> void:
	_terrain_noise_layers.clear()
	_grid_points.clear()
	_grid_heights.clear()

static func floor_at(p: Vector2) -> float:
	# Keep the 4 m stream mesh on the lake bed. The island owns the finer surface
	# and collision, including the raised courtyard floor immediately behind the gate.
	if on_yunlan(p):
		var local := p-YUNLAN_CENTER
		var y := yunlan_terrain().height_at(local.x,local.y)
		if YUNLAN_COURT.has_point(p): y = maxf(y,YunlanTerrain.GATE_SILL)
		return yunlan_origin().y+y
	var cell := (p / CELL).floor()*CELL
	var f := (p-cell)/CELL
	var b := grid_height(cell+Vector2(CELL,0))
	var c := grid_height(cell+Vector2(0,CELL))
	var outer := grid_height(cell) if f.x+f.y <= 1.0 else grid_height(cell+Vector2.ONE*CELL)
	return TerrainField.triangle(f.x, f.y, outer, b, c)

static func floor_normal(p: Vector2) -> Vector3:
	return Vector3(floor_at(p-Vector2.RIGHT)-floor_at(p+Vector2.RIGHT),2.0,floor_at(p-Vector2.DOWN)-floor_at(p+Vector2.DOWN)).normalized()

static func camp_at(p: Vector2, radius: float) -> int:
	for i in CAMPS.size():
		if CAMPS[i].distance_squared_to(p) <= radius*radius: return i
	return -1

static func plant_tint(p: Vector2, h: float) -> Color:
	var weight := Atlas.terrain_weight(p)
	if weight >= .999:
		var atlas_color := Atlas.tint_at(p,h)
		atlas_color.a = 1.0
		return atlas_color
	var v := .5+.28*sin(p.x*.0047+p.y*.0029)*cos(p.y*.0081)+.22*cos(p.x*.012-p.y*.0093)
	var col := Color("688d55").lerp(Color("9eb579"),v)
	if p.y >= 12.0:
		var coastal := smoothstep(12.0,59.0,p.y)
		col = col.lerp(Color("65975c").lerp(Color("b1c780"),v), coastal)
	match biome(p):
		1: col = Color("618b66").lerp(Color("92ad70"),v)
		2: col = Color("ad8771").lerp(Color("c4aa80"),v)
		3: col = Color("848d84").lerp(Color("bac1aa"),v)
	if p.distance_squared_to(WHITE_CRAG)<80*80:
		var shelf:=(p-WHITE_CRAG+Vector2(7,3))/Vector2(50,33)
		var seams:=.5+.5*sin(p.x*.23+p.y*.37+sin(p.y*.21)*1.4)
		var chalk:=1.0-smoothstep(.26,1.18,shelf.length()+.16*seams)
		col=col.lerp(Color("b9bbac").lerp(Color("dbd4bf"),seams),chalk*.95)
	if river_weight(p.y)>.65 and river_surface_contains(p): col=Color("608d85")
	if h < 2.8: col = col.lerp(Color("dbcda7"),1.0-smoothstep(-.3,2.8,h))
	if weight > .001: col = col.lerp(Atlas.tint_at(p,h),weight)
	col.a = weight
	return col


static func on_road(p: Vector2,line: Array,width: float) -> bool:
	for i in range(1,line.size()):
		var a: Vector2=line[i-1]
		var b: Vector2=line[i]
		if not Rect2(a,Vector2.ZERO).expand(b).grow(width).has_point(p): continue
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p)<=width*width: return true
	return false
