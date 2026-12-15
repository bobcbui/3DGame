extends RefCounted
## Roads, terrain, survey and travel destinations use the same world coordinates.

const BOUNDS := Rect2(-38303, -21031, 57600, 38400)
const GRID := 2.0
const MACRO_GRID := 75.0
const SURVEY_GRID := 75.0
const DETAIL_CELLS := Vector2i(8, 10)
const MACRO_MAINLAND_CENTER := Vector2(-9500, -2500)
const MACRO_MAINLAND_RADII := Vector2(28500, 18500)
const CORE_CENTER := Vector2(0, -100)
const CORE_BLEND_START := 250.0
const CORE_BLEND_END := 850.0
const WATER_LEVEL := -1.10
const PROFILE := [Vector2(-144, 0), Vector2(19, 0), Vector2(24, -.46),
	Vector2(28, -1.40), Vector2(34, -3.38), Vector2(43, -5.25), Vector2(216, -5.25)]
const ISLAND_CENTER := Vector2(96, 124)
const ISLAND_RADIUS := Vector2(57, 52)
const MAINLAND_CENTER := Vector2(0, -166)
const MAINLAND_RADII := Vector2(258, 220)
const BRIDGE_X := 67.0
const BRIDGE_START := Vector2(BRIDGE_X, 11.0)
const BRIDGE_END := Vector2(BRIDGE_X, 105.0)
const BRIDGE_RAMP_START := 15.0
const BRIDGE_WIDTH := 10.8
const BRIDGE_HEIGHT := 4.4
const BRIDGE_PIER_Z := [31.0, 47.0, 71.0, 91.0]
const MAIN_PIERS := [Vector2(33,32), Vector2(-49,31.5)]
const PIER_SIZE := Vector2(4.3,28)
const ISLAND_QUAY := Rect2(45.2,103.85,14.6,4.9)
const CARGO_PIER := Rect2(-190.6, 23.0, 8.2, 19.0)
const AIRFIELD_RUNWAY := Rect2(137.0, -139.0, 18.0, 78.0)
const WETLAND_POOLS := [Vector3(129, -5, 11), Vector3(153, -24, 15), Vector3(181, -44, 9)]
const NORTH_PEAKS := [Vector2(-184,-216), Vector2(-126,-230), Vector2(-74,-213), Vector2(-14,-228),
	Vector2(51,-212), Vector2(116,-228), Vector2(174,-214)]
const FOOTHILL_TRAIL := [Vector2(156, -151), Vector2(124, -161), Vector2(92, -171), Vector2(58, -182),
	Vector2(24, -193), Vector2(-10, -200), Vector2(-28, -209)]
const REGIONS := {
	"city": {"title": "主城", "point": Vector2(3,-95)},
	"bay": {"title": "滨海湾", "point": Vector2(-139,-24)},
	"harbor": {"title": "港口", "point": Vector2(6,5)},
	"cargo": {"title": "碧湾货运港", "point": Vector2(-195,-5)},
	"island": {"title": "近海岛", "point": Vector2(105,124)},
	"wetland": {"title": "湿地", "point": Vector2(154,-39)},
	"airfield": {"title": "北湾飞行场", "point": Vector2(165,-104)},
	"mountains": {"title": "北岭山道", "point": Vector2(-28,-209)},
}
const JUNCTIONS := {
	"gate": Vector2(0,-124), "market": Vector2(-35,-100), "main": Vector2(0,-94), "east_city": Vector2(46,-94),
	"w_north": Vector2(-51,-60), "c_north": Vector2(0,-60), "e_north": Vector2(47,-60),
	"w_mid": Vector2(-51,-24), "c_mid": Vector2(0,-24), "e_mid": Vector2(47,-24), "bridge_road": Vector2(BRIDGE_X,-24),
	"w_coast": Vector2(-51,11), "c_coast": Vector2(0,11), "e_coast": Vector2(47,11), "bridge": BRIDGE_START,
	"bay_w": Vector2(-175,-23), "bay_mid": Vector2(-132,-24), "bay_n": Vector2(-117,-67), "bay_s": Vector2(-126,4),
	"cargo_gate": Vector2(-187,-12), "cargo_yard": Vector2(-187,5), "cargo_quay": Vector2(-187,21),
	"reed_gate": Vector2(101,-24), "reed_n": Vector2(131,-61), "reed_e": Vector2(187,-62), "reed_bend": Vector2(203,-24),
	"reed_s": Vector2(176,3), "reed_w": Vector2(112,9),
	"airfield_gate": Vector2(130,-76), "airfield_apron": Vector2(141,-74),
	"island_entry": BRIDGE_END, "island_village": Vector2(95,110), "island_park": Vector2(128,122),
	"island_hill": Vector2(108,154), "island_w": Vector2(75,143), "island_quay": Vector2(65,117),
}
# Widths include both traffic directions. The bridge shares these end nodes.
const ROADS := [
	["gate","main",13.0], ["market","main",10.0], ["market","w_north",10.0], ["main","east_city",10.0],
	["main","c_north",13.0], ["east_city","e_north",10.0], ["w_north","w_mid",9.0],
	["c_north","c_mid",12.0], ["e_north","e_mid",9.0], ["w_mid","c_mid",10.8], ["c_mid","e_mid",10.8],
	["e_mid","bridge_road",10.8], ["w_mid","w_coast",9.0], ["c_mid","c_coast",12.0], ["e_mid","e_coast",9.0],
	["w_coast","c_coast",10.8], ["c_coast","e_coast",10.8], ["e_coast","bridge",10.8], ["bridge_road","bridge",11.0],
	["w_mid","bay_mid",10.0], ["bay_mid","bay_w",9.5], ["bay_w","bay_s",8.5], ["bay_s","w_coast",9.5],
	["bay_w","cargo_gate",8.5], ["cargo_gate","cargo_yard",8.5], ["cargo_yard","cargo_quay",8.0],
	["bay_mid","bay_n",8.5], ["bay_n","w_north",8.5],
	["bridge_road","reed_gate",10.0], ["reed_gate","reed_n",8.5], ["reed_n","reed_e",8.0],
	["reed_e","reed_bend",8.0], ["reed_bend","reed_s",8.0], ["reed_s","reed_w",8.0], ["reed_w","bridge",9.0],
	["reed_n","airfield_gate",8.5], ["airfield_gate","airfield_apron",8.5],
	["bridge","island_entry",BRIDGE_WIDTH], ["island_entry","island_village",9.2], ["island_village","island_park",8.0],
	["island_park","island_hill",8.0], ["island_hill","island_w",7.2], ["island_w","island_quay",7.8],
	["island_quay","island_entry",7.6], ["island_quay","island_village",7.3],
]
const DOCKS := {
	"harbor": {"berth": Vector2(29.5, 42.5), "parking": Vector2(29.5, 42.5), "landing": Vector3(33, .08, 41), "heading": PI},
	"cargo": {"berth": Vector2(-187.0, 45.0), "parking": Vector2(-187.0, 45.0), "landing": Vector3(-184.7, .27, 42.5), "heading": PI},
	"island": {"berth": Vector2(44, 101), "parking": Vector2(48.9, 101.5), "landing": Vector3(47.2, .09, 104.1), "heading": PI},
}
const LANDMARKS := {
	"harbor_square": {"title": "码头广场", "point": Vector2(-23,-.65), "road": "w_coast", "dock": "harbor"},
	"boardwalk": {"title": "金沙湾步道", "point": Vector2(-137,12), "road": "bay_s", "dock": "harbor"},
	"port_azure": {"title": "碧湾货运港", "point": Vector2(-198,-4), "road": "cargo_yard", "dock": "cargo"},
	"civic": {"title": "观潮车站", "point": Vector2(-11,-98), "road": "main", "dock": "harbor"},
	"neon_streetcar_stop": {"title": "霓光电车站", "point": Vector2(-9.5,-59.0), "road": "c_north", "dock": "harbor"},
	"island_light": {"title": "听潮灯塔", "point": Vector2(108,151), "road": "island_hill", "dock": "island"},
	"reed_watch": {"title": "芦汀观测站", "point": Vector2(153,-8), "road": "reed_s", "dock": "harbor"},
	"airfield": {"title": "北湾飞行场", "point": Vector2(165,-104), "road": "airfield_apron", "dock": "harbor"},
	"tide_hotel": {"title": "潮汐大酒店", "point": Vector2(27,-115), "road": "east_city", "dock": "harbor"},
	"bridge_overlook": {"title": "潮湾桥观景点", "point": Vector2(67,55), "road": "bridge", "dock": "bridge_east"},
	"island_village": {"title": "海岛渔村", "point": Vector2(95,110), "road": "island_village", "dock": "island"},
	"reed_sanctuary": {"title": "芦苇湿地栈道", "point": Vector2(187,-24), "road": "reed_bend", "dock": "wetland_mouth"},
	"north_lookout": {"title": "木岭观景台", "point": Vector2(-28,-209), "road": "airfield_apron", "dock": "harbor", "footpath": true},
	"east_channel_buoy": {"title": "东航道浮标", "point": Vector2(192,130), "road": "e_coast", "dock": "east_channel_buoy"},
	"ocean_drive_pier": {"title": "海滨大道邮亭", "point": Vector2(-2,-130), "road": "main", "dock": "harbor"},
	"port_azure_west_pier": {"title": "碧湾港西栈桥", "point": Vector2(-187,21), "road": "cargo_quay", "dock": "cargo"},
	"first_aid_station": {"title": "海滨急救站", "point": Vector2(-26,-69), "road": "market", "dock": "harbor"},
}
const SAFE_POINTS := {
	"port": Vector2(-11,3.2), "city": Vector2(7,-100), "bay": Vector2(-130,-16),
	"cargo": Vector2(-187,18),
	"wetland": Vector2(150,-57), "bridge_north": Vector2(60,5),
	"island": Vector2(93,117), "island_dock": Vector2(62,108), "port_dock": Vector2(36,15.5),
	"airfield": Vector2(146,-68),
}
const MACRO_REGIONS := {
	"west_coast": {"title":"西岬渔村", "point":Vector2(-35500,-2500), "height":72.0, "open_world":true},
	"west_woods": {"title":"风杉林地", "point":Vector2(-24500,-10000), "height":350.0, "open_world":true},
	"north_range": {"title":"北境山麓", "point":Vector2(-9500,-17600), "height":420.0, "open_world":true},
	"east_highland": {"title":"东部高地镇", "point":Vector2(14500,-5500), "height":92.0, "open_world":true},
	"south_shore": {"title":"南湾草原镇", "point":Vector2(-9500,14000), "height":105.0, "open_world":true},
}
const MACRO_GROVES := [
	{"center":Vector2(-32200,-7000), "radius":Vector2(1650,1100), "species":["oak","willow","cherry"], "spacing":95.0, "scale":1.9, "clusters":3},
	{"center":Vector2(-25400,-11800), "radius":Vector2(2850,1900), "species":["oak","pine","cedar"], "spacing":105.0, "scale":2.3, "clusters":4},
	{"center":Vector2(-9500,-14500), "radius":Vector2(1900,1400), "species":["pine","cedar","oak"], "spacing":115.0, "scale":2.2, "clusters":3},
	{"center":Vector2(10200,-11200), "radius":Vector2(2350,1550), "species":["oak","willow","pine"], "spacing":105.0, "scale":2.0, "clusters":3},
	{"center":Vector2(-13000,10200), "radius":Vector2(2100,1450), "species":["oak","cherry","willow"], "spacing":100.0, "scale":1.9, "clusters":3},
]
const MACRO_ROUTES := [
	[Vector2(0,-30),Vector2(-3900,-1900),Vector2(-9400,-3100),Vector2(-15300,-3400),Vector2(-21600,-3000),Vector2(-28500,-1800),Vector2(-35500,-2500)],
	[Vector2(-35500,-2500),Vector2(-33000,-5300),Vector2(-30200,-8200),Vector2(-27400,-10100),Vector2(-24500,-10000)],
	[Vector2(-24500,-10000),Vector2(-20600,-11700),Vector2(-16500,-12900),Vector2(-12500,-14500),Vector2(-9500,-17600)],
	[Vector2(-9500,-17600),Vector2(-5400,-15000),Vector2(-800,-11700),Vector2(5500,-8500),Vector2(10300,-7900),Vector2(14500,-5500)],
	[Vector2(14500,-5500),Vector2(11700,-500),Vector2(6500,5300),Vector2(1400,10400),Vector2(-4200,13100),Vector2(-9500,14000)],
	[Vector2(-9500,14000),Vector2(-8100,9300),Vector2(-5800,4300),Vector2(-2900,900),Vector2(0,-30)],
]
const MACRO_BOAT_SPOTS := [
	{"name":"Tidefin_WestCape", "point":Vector2(-38290,-3000), "heading":-PI * .5, "landing":Vector2(-38165,-3000)},
	{"name":"Tidefin_EastCape", "point":Vector2(19150,-2500), "heading":PI * .5, "landing":Vector2(17150,-3175)},
	{"name":"Tidefin_NorthCape", "point":Vector2(-9500,-21000), "heading":PI, "landing":Vector2(-9500,-20825)},
	{"name":"Tidefin_SouthCape", "point":Vector2(-9500,17150), "heading":0.0, "landing":Vector2(-9650,16225)},
]
const CORE_WATERWAYS := [
	[Vector2(29.5,42.5), Vector2(29.5,53.0)], [Vector2(29.5,53.0), Vector2(34,61)],
	[Vector2(34,61), Vector2(42,81)], [Vector2(42,81), Vector2(43,93)], [Vector2(43,93), Vector2(44,101)],
	[Vector2(34,61), Vector2(56,57)], [Vector2(56,57), Vector2(81,58)], [Vector2(81,58), Vector2(112,55)],
	[Vector2(56,57), Vector2(42,81)], [Vector2(34,61), Vector2(-82,78)], [Vector2(-82,78), Vector2(-143,66)],
	[Vector2(-143,66), Vector2(-174,55)], [Vector2(-174,55), Vector2(-187,45)],
	[Vector2(44,101), Vector2(34,112)], [Vector2(34,112), Vector2(35,148)], [Vector2(35,148), Vector2(96,184)],
	[Vector2(96,184), Vector2(157,168)], [Vector2(157,168), Vector2(178,145)], [Vector2(178,145), Vector2(192,130)],
]
static var _chart: ImageTexture
static var _depth_texture: ImageTexture
static var _mini_chart: ImageTexture
static var _mini_chart_cell := Vector2i(0x7fffffff, 0x7fffffff)
static var _detail_regions: Array[Rect2] = []

static func xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

static func _shore_profile(z: float) -> float:
	for i in PROFILE.size() - 1:
		var a: Vector2 = PROFILE[i]
		var b: Vector2 = PROFILE[i + 1]
		if z <= b.x:
			return lerpf(a.y, b.y, clampf(inverse_lerp(a.x, b.x, z), 0.0, 1.0))
	return PROFILE.back().y

static func detail_bounds() -> Rect2:
	return _detail_bounds_at(CORE_CENTER)

static func detail_regions() -> Array[Rect2]:
	if _detail_regions.is_empty():
		_detail_regions.append(detail_bounds())
		for settlement: Dictionary in MACRO_REGIONS.values():
			_detail_regions.append(_detail_bounds_at(settlement.point))
	return _detail_regions

static func _detail_bounds_at(center: Vector2) -> Rect2:
	var cell := ((center - BOUNDS.position) / MACRO_GRID).floor()
	var start := cell - Vector2(DETAIL_CELLS) * 0.5
	var origin := BOUNDS.position + start * MACRO_GRID
	return Rect2(origin, Vector2(DETAIL_CELLS) * MACRO_GRID)

static func is_detail(point: Vector2) -> bool:
	for bounds: Rect2 in detail_regions():
		if bounds.has_point(point):
			return true
	return false

static func sample(point: Vector2) -> float:
	var wide := _macro_sample(point)
	var distance := point.distance_to(CORE_CENTER)
	if distance >= CORE_BLEND_END:
		return wide
	var core := _core_sample(point)
	# The legacy harbour chart marks open water outside its authored districts.
	# Do not blend that water through the centre of the new continuous island.
	var core_falloff := 1.0 - smoothstep(CORE_BLEND_START, CORE_BLEND_END, distance)
	var weight := core_falloff * smoothstep(WATER_LEVEL - .04, WATER_LEVEL + .42, core)
	var channel_weight := _core_waterway_weight(point) * core_falloff \
		* (1.0 - smoothstep(WATER_LEVEL - .3, WATER_LEVEL + 1.0, core))
	weight = maxf(weight, channel_weight)
	return lerpf(wide, core, weight)

static func _core_waterway_weight(point: Vector2) -> float:
	var nearest := INF
	for channel: Array in CORE_WATERWAYS:
		var closest := Geometry2D.get_closest_point_to_segment(point, channel[0], channel[1])
		nearest = minf(nearest, point.distance_to(closest))
	return 1.0 - smoothstep(14.0, 38.0, nearest)

static func _core_sample(point: Vector2) -> float:
	var west := smoothstep(74.0, 172.0, -point.x)
	var east := smoothstep(78.0, 182.0, point.x)
	var shift := west * (11.0 + sin(point.x * .052) * 4.1) + east * (8.5 + sin(point.x * .051) * 5.4)
	var coastal := _shore_profile(point.y - shift)
	var island_radius := ((point - ISLAND_CENTER) / ISLAND_RADIUS).length()
	var island := lerpf(.72, -5.45, smoothstep(.66, 1.19, island_radius))
	island += sin(point.x * .099) * cos(point.y * .072) * .15
	var mainland := coastal
	for pool: Vector3 in WETLAND_POOLS:
		var distance := point.distance_to(Vector2(pool.x, pool.y))
		var cut := (1.0 - smoothstep(pool.z * .38, pool.z, distance)) * 2.65
		mainland -= cut
	mainland = maxf(mainland, _north_range(point))
	# The former rectangular terrain boundary cut the mainland off at the edge
	# of the playable grid. Shape a continuous, irregular shoreline instead.
	var island_distance := ((point - MAINLAND_CENTER) / MAINLAND_RADII).length()
	var coast_warp := sin(point.x * .026) * .014 + cos(point.y * .022) * .018
	var shore := smoothstep(.875 + coast_warp, 1.075 + coast_warp, island_distance)
	mainland = lerpf(mainland, -5.25, shore)
	return maxf(mainland, island)

static func _macro_sample(point: Vector2) -> float:
	var normalized := ((point - MACRO_MAINLAND_CENTER) / MACRO_MAINLAND_RADII).length()
	var radius := minf(MACRO_MAINLAND_RADII.x, MACRO_MAINLAND_RADII.y)
	var inland := (1.0 - normalized) * radius
	var coast_warp := sin(point.x * .00037 + point.y * .00015) * 165.0 \
		+ cos(point.y * .00031 - point.x * .00011) * 105.0
	var signed_shore := inland + coast_warp
	var dry := smoothstep(-760.0, 360.0, signed_shore)
	var basin := 1.0 - smoothstep(1100.0, 3600.0, point.distance_to(CORE_CENTER))
	var lowland := clampf(maxf(0.0, signed_shore) * .055, 0.0, 1050.0) * (1.0 - basin)
	var ridge_axis := -14300.0 + sin(point.x * .00022) * 1350.0 + sin(point.x * .00051) * 420.0
	var ridge_gap := absf(point.y - ridge_axis)
	var north_ridge := 1.0 - smoothstep(1700.0, 5200.0, ridge_gap)
	var ridge_peaks := 620.0 + 440.0 * (0.5 + 0.5 * sin(point.x * .00079 + 1.1))
	var southern_gap := absf(point.y - (5900.0 + sin(point.x * .00028) * 1050.0))
	var south_ridge := 1.0 - smoothstep(900.0, 3300.0, southern_gap)
	var broad_relief := (sin(point.x * .00031 + point.y * .00017) * cos(point.y * .00026) * 84.0)
	var elevation := lowland + north_ridge * ridge_peaks + south_ridge * 250.0 + broad_relief * (1.0 - basin)
	for settlement: Dictionary in MACRO_REGIONS.values():
		var delta: Vector2 = point - settlement.point
		if delta.length_squared() < 980.0 * 980.0:
			var blend := 1.0 - smoothstep(420.0, 980.0, delta.length())
			elevation = lerpf(elevation, float(settlement.height), blend)
	var ocean_floor := -5.25 - clampf((normalized - 1.0) * 34.0, 0.0, 64.0)
	return lerpf(ocean_floor, maxf(WATER_LEVEL + .08, elevation), dry)

static func _north_range(point: Vector2) -> float:
	var rise := clampf((-point.y - 149.0) / 25.0, 0.0, 1.0)
	rise = rise * rise * (3.0 - 2.0 * rise)
	if rise <= 0.0:
		# Outside its footprint the range must not fill negative seabed heights.
		return -INF
	var spine_z := -218.0 + sin(point.x * .019) * 10.0 + sin(point.x * .047) * 4.0
	var spine_gap := (point.y - spine_z) / 45.0
	var height := 4.5 + 19.0 * exp(-spine_gap * spine_gap)
	for i in NORTH_PEAKS.size():
		var peak: Vector2 = NORTH_PEAKS[i]
		var dx := (point.x - peak.x) / (29.0 if i % 2 == 0 else 36.0)
		var dz := (point.y - peak.y) / 38.0
		var height_factor := 32.0 + float(i % 3) * 5.0
		height = maxf(height, 4.5 + height_factor * exp(-0.5 * (dx * dx + dz * dz)))
	var rear_gap := (point.y - (spine_z - 68.0)) / 36.0
	height = maxf(height, 4.0 + 18.0 * exp(-rear_gap * rear_gap))
	var lookout_blend := 1.0 - smoothstep(7.0, 30.0, point.distance_to(Vector2(-28, -209)))
	height = lerpf(height, 34.0, lookout_blend)
	var relief := sin(point.x * .088 + point.y * .031) * cos(point.y * .074 - point.x * .024) * 1.35
	return maxf(0.0, height + relief) * rise

static func trail_distance(point: Vector2) -> float:
	var nearest := INF
	for i in range(FOOTHILL_TRAIL.size() - 1):
		var on_segment := Geometry2D.get_closest_point_to_segment(point, FOOTHILL_TRAIL[i], FOOTHILL_TRAIL[i + 1])
		nearest = minf(nearest, point.distance_to(on_segment))
	return nearest

static func ground(point: Vector2) -> float:
	var detail := Rect2()
	for bounds: Rect2 in detail_regions():
		if bounds.has_point(point):
			detail = bounds
			break
	var step := GRID if detail.has_area() else MACRO_GRID
	var origin := detail.position if detail.has_area() else BOUNDS.position
	var local := (point - origin) / step
	var cell := local.floor()
	var corner := origin + cell * step
	var uv := local - cell
	var east := sample(corner + Vector2.RIGHT * step)
	var south := sample(corner + Vector2.DOWN * step)
	if uv.x + uv.y <= 1.0:
		var a := sample(corner)
		return a + uv.x * (east - a) + uv.y * (south - a)
	var b := sample(corner + Vector2.ONE * step)
	return b + (1.0 - uv.x) * (south - b) + (1.0 - uv.y) * (east - b)

static func on_bridge(point: Vector2, margin := 0.0) -> bool:
	return absf(point.x - BRIDGE_X) <= BRIDGE_WIDTH * .5 + margin \
		and point.y >= BRIDGE_START.y - margin and point.y <= BRIDGE_END.y + margin

static func on_airfield_runway(point: Vector2, margin := 0.0) -> bool:
	return AIRFIELD_RUNWAY.grow(margin).has_point(point)

static func deck(z: float) -> float:
	if z <= 36.0:
		return lerpf(ground(BRIDGE_START), BRIDGE_HEIGHT, clampf(inverse_lerp(BRIDGE_RAMP_START, 36.0, z), 0.0, 1.0))
	if z >= 77.0:
		return lerpf(BRIDGE_HEIGHT, ground(BRIDGE_END), clampf(inverse_lerp(77.0, BRIDGE_END.y, z), 0.0, 1.0))
	return BRIDGE_HEIGHT

static func road_height(point: Vector2) -> float:
	return maxf(ground(point), deck(point.y)) if on_bridge(point) else ground(point)

static func depth(point: Vector2) -> float:
	return WATER_LEVEL - ground(point)

static func navigable_water(point: Vector2) -> bool:
	if depth(point) < .69 or ISLAND_QUAY.grow(.74).has_point(point) or CARGO_PIER.grow(.74).has_point(point):
		return false
	for center: Vector2 in MAIN_PIERS:
		if Rect2(center - PIER_SIZE * .5, PIER_SIZE).grow(.74).has_point(point):
			return false
	for z: float in BRIDGE_PIER_Z:
		if absf(point.y - z) < 1.65 and absf(absf(point.x - BRIDGE_X) - 3.5) < 1.48:
			return false
	return true

static func region(point: Vector2) -> String:
	if point.distance_to(CORE_CENTER) > CORE_BLEND_END:
		var nearest := "west_coast"
		var distance := INF
		for id: String in MACRO_REGIONS:
			var gap: float = point.distance_squared_to(MACRO_REGIONS[id].point)
			if gap < distance:
				nearest = id
				distance = gap
		return MACRO_REGIONS[nearest].title
	if point.y < -151.0:
		return REGIONS.mountains.title
	if AIRFIELD_RUNWAY.grow(42.0).has_point(point):
		return REGIONS.airfield.title
	if point.x < -177.0 and point.y < 24.0:
		return REGIONS.cargo.title
	if point.y > 60.0 and ((point - ISLAND_CENTER) / ISLAND_RADIUS).length() < 1.2:
		return REGIONS.island.title
	if point.x > 98.0 and point.y < 24.0:
		return REGIONS.wetland.title
	if point.x < -81.0:
		return REGIONS.bay.title
	if point.y < -58.0:
		return REGIONS.city.title
	return REGIONS.harbor.title

static func chart_texture() -> ImageTexture:
	if _chart == null:
		_bake_survey()
	return _chart

static func depth_texture() -> ImageTexture:
	if _depth_texture == null:
		_bake_survey()
	return _depth_texture

static func mini_chart_texture(center: Vector2) -> ImageTexture:
	var cell := Vector2i(floori(center.x / 360.0), floori(center.y / 360.0))
	if _mini_chart and cell == _mini_chart_cell:
		return _mini_chart
	_mini_chart_cell = cell
	var size := Vector2i(60, 60)
	var chart := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var origin := Vector2(cell) * 360.0 - Vector2(540.0, 540.0)
	for y in size.y:
		for x in size.x:
			var height := sample(origin + Vector2(x, y) * 24.0)
			var tint := Color("537769").lerp(Color("bcc3a0"), clampf((height + .3) * .6, 0.0, 1.0))
			if height < WATER_LEVEL:
				tint = Color("4d8c91").lerp(Color("255663"), clampf((WATER_LEVEL - height) / 48.0, 0.0, .78))
			chart.set_pixel(x, y, tint)
	_mini_chart = ImageTexture.create_from_image(chart)
	return _mini_chart

static func mini_chart_bounds(center: Vector2) -> Rect2:
	var cell := Vector2i(floori(center.x / 360.0), floori(center.y / 360.0))
	return Rect2(Vector2(cell) * 360.0 - Vector2(540.0, 540.0), Vector2(1440.0, 1440.0))

static func _bake_survey() -> void:
	var size := Vector2i(BOUNDS.size / SURVEY_GRID) + Vector2i.ONE
	var chart := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var water := Image.create_empty(size.x, size.y, false, Image.FORMAT_RF)
	for y in size.y:
		for x in size.x:
			var at := BOUNDS.position + Vector2(x, y) * SURVEY_GRID
			var h := sample(at)
			var tint := Color("537769").lerp(Color("bcc3a0"), clampf((h + .3) * .6, 0.0, 1.0))
			if h < WATER_LEVEL:
				tint = Color("4d8c91").lerp(Color("255663"), clampf((WATER_LEVEL - h) / 4.2, 0.0, 1.0))
			chart.set_pixel(x, y, tint)
			water.set_pixel(x, y, Color(WATER_LEVEL - h, 0, 0))
	_chart = ImageTexture.create_from_image(chart)
	_depth_texture = ImageTexture.create_from_image(water)

static func nearest_safe(from: Vector3, water_arrival := false) -> String:
	if water_arrival:
		var water_points := {"island_dock": Vector3(55, 0, 108), "port_dock": Vector3(36, 0, 15.5),
			"cargo": Vector3(DOCKS.cargo.berth.x, 0, DOCKS.cargo.berth.y)}
		var water_best := INF
		var water_picked := "port_dock"
		for id: String in water_points:
			var distance := from.distance_squared_to(water_points[id])
			if distance < water_best:
				water_best = distance
				water_picked = id
		return water_picked
	var best := INF
	var picked := "port"
	for id: String in SAFE_POINTS:
		var gap := xz(from).distance_squared_to(SAFE_POINTS[id])
		if gap < best:
			best = gap
			picked = id
	return picked

static func safe_position(id: String) -> Vector3:
	var point: Vector2 = SAFE_POINTS.get(id, SAFE_POINTS.port)
	return Vector3(point.x, road_height(point) + .085, point.y)
