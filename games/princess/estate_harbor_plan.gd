extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Layout := Atlas.HARBOR
const DECK_Y := 2.35
const WATER_Y := .40
const PASSENGER_Y := .58
const ISLAND_PIER := Rect2(-207,237.8,21,6.4)
const ISLAND_BOARD := Vector2(-203,241)
const PORT_NAME := "暮色湖港"
const ISLAND_NAME := "湖心岛渡口"
const FERRY_RIDE := 3
const MOON_STAIR_HALF_WIDTH := 1.0
const MOON_LANDING_EXTENSION := 1.92
const STREETS := [
	[Vector2(-68,0),Vector2(77,0),Vector2(96,4)],
	[Vector2(-58,-5),Vector2(-55,-31),Vector2(-41,-41),Vector2(-30.5,-43.1),Vector2(49.7,-43.1),
		Vector2(53.8,-28),Vector2(53.6,-21.6),Vector2(49.7,-13),Vector2(50,0)],
	[Vector2(53.6,-18.6),Vector2(50.0,-14.0),Vector2(40.4,-14.0),Vector2(40.4,-23.7)],
	[Vector2(-64,20),Vector2(-34,17),Vector2(5,22),Vector2(51,24),Vector2(78,26)],
	[Vector2(-40,-2),Vector2(-37,18),Vector2(-41,44)],
	[Vector2(0,-16),Vector2.ZERO,Vector2(2,23)],
	[Vector2(-43,44.2),Vector2(-24,44.2),Vector2(-15.5,38),Vector2(1.1,34.6)],
	[Vector2(49,0),Vector2(53.7,11.3),Vector2(55.3,22.7),Vector2(54.3,27.5),Vector2(72,29),Vector2(96,4)],
]
const PLAZAS := [Rect2(-58,8,49,24.8),Rect2(31,-32.5,18.8,18.5),Rect2(35,14,23,21)]

static var town := Atlas.port_center
static var shore := Atlas.to_world(Vector2(Layout.data.shore[0],Layout.data.shore[1]))
static var port_pier := Rect2(shore-Vector2(.5,3.2),Vector2(23,6.4))
static var port_board := port_pier.position+Vector2(14.5,3.2)
static var island_approach := _island_approach()
static var channel := _channel()
static var places := _places()
static var hillside_lane := _hillside_lane()
static var canal_walk := _canal_walk()
static var warehouse_walk := _warehouse_walk()
static var moon_street := Atlas.to_world(Vector2(Layout.data.moon_street.pixels[0],Layout.data.moon_street.pixels[1]))

static func town_point(row: Array) -> Vector2:
	return town+Vector2(row[0],row[1])

static func grade_ground(p: Vector2, natural: float) -> float:
	var local := p-town
	if Rect2(-116,-90,254,170).has_point(local):
		if Atlas.canal_bounds.has_point(p): return Atlas.canal_level-2.2
		return _town_ground(local,natural)
	local = p-moon_street
	if Rect2(-95,-84,190,140).has_point(local):
		return _moon_banks(local,natural)
	return natural

# Work in local metres. The atlas stretches the hills tenfold, while the
# houses, steps and fixed-height walkways retain their original dimensions.
static func _town_ground(at: Vector2, natural: float) -> float:
	var edge := (at-Vector2(2,-5)).abs()-Vector2(98,65)
	var blend := smoothstep(0.0,20.0,edge.max(Vector2.ZERO).length())
	var library := float(Layout.data.library.court[2])-.12
	var square := float(Layout.data.garden.circle[3])
	var height := lerpf(library,square,smoothstep(-1.0,7.0,at.y))
	if at.y<0.0:
		height = _upper_town(at,height)
	# The arcades widen around the southernmost canal house.
	var promenade := float(Layout.data.old_town.promenade[3])
	var arcade := smoothstep(-9.0,3.0,at.y)*(1.0-smoothstep(15.0,27.0,at.y))
	var canal_edge := lerpf(-64.0,-47.5,arcade)-4.0*smoothstep(39.0,47.0,at.y)
	# Carry the promenade to the east bridge sill. End the slope at the
	# first terrain vertex beneath the house on the upper street.
	var landing := Atlas.canal_ends[-1]-town
	var approach := 1.0-smoothstep(3.5,6.0,absf(at.y-landing.y))
	canal_edge = lerpf(canal_edge,landing.x+8.0,approach)
	height = lerpf(promenade,height,smoothstep(canal_edge-4.0,canal_edge,at.x))
	if at.x>-24.0 and at.x<12.0 and at.y>-1.0 and at.y<23.0:
		height = _market_steps(at,height,square)
	height = lerpf(height,natural,blend)
	# The quay floor is an independent mesh with a fixed height.
	var quay: Array = Layout.data.warehouse.quay
	var loading := smoothstep(96.0,112.0,at.x)*(1.0-smoothstep(120.0,138.0,at.x))
	loading *= 1.0-smoothstep(22.0,46.0,absf(at.y-float(quay[1])))
	return lerpf(height,float(quay[2])-.12,loading)

static func _upper_town(at: Vector2, height: float) -> float:
	var roof := float(Layout.data.roof_walk.profile[0][1])
	# North row and roof walk. Keep the reading court apron below its own floor.
	var rise := smoothstep(17.0,25.0,-at.y)*(1.0-smoothstep(-28.0,-24.0,at.x))
	height = lerpf(height,roof,rise)
	var west_row := 1.0-smoothstep(-52.0,-48.0,at.x)
	var west_landing := lerpf(15.25,roof,smoothstep(25.0,29.0,-at.y))
	height = lerpf(height,west_landing,west_row*smoothstep(9.0,17.0,-at.y))
	var crest := smoothstep(-12.0,-8.0,at.x)*(1.0-smoothstep(4.0,16.0,at.x))
	var roof_start := lerpf(33.0,25.0,crest)
	height = lerpf(height,roof,smoothstep(roof_start,roof_start+4.0,-at.y))
	# The old lane rises between the houses. The two stair flights need their
	# own grade even though the adjacent rows have horizontal foundations.
	var lane := (1.0-smoothstep(2.0,6.0,absf(at.x+46.0)))*(1.0-smoothstep(37.0,41.0,-at.y))
	lane *= smoothstep(0.0,1.0,-at.y)
	var steps := lerpf(12.45,15.25,smoothstep(5.0,19.0,-at.y))
	steps = lerpf(steps,16.65,smoothstep(25.0,37.0,-at.y))
	return lerpf(height,steps,lane)

static func _market_steps(at: Vector2, height: float, square: float) -> float:
	# The night market and the well share the upper landing of the market steps.
	var terrace: Array = Layout.data.market.terrace
	var market := square+float(terrace[2])
	var ramp := smoothstep(float(terrace[0])-3.8,float(terrace[0])+4.2,at.x)
	var east := smoothstep(-24.0,-16.0,at.x)*(1.0-smoothstep(4.0,8.0,at.x))
	var plateau := lerpf(square,market,ramp*(1.0-smoothstep(19.0,23.0,at.y)))
	height = lerpf(height,plateau,smoothstep(11.0,19.0,at.y)*east)
	var stalls := smoothstep(-16.0,-12.0,at.x)*east*smoothstep(-1.0,3.0,at.y)
	height = lerpf(height,market,stalls*(1.0-smoothstep(15.0,19.0,at.y)))
	# The garden stairs rise behind the shops. The eastern landing shares
	# a grid cell with the shop wall, so keep the rise on its garden side.
	var landing := smoothstep(0.0,4.0,at.x)*(1.0-smoothstep(4.0,12.0,at.x))
	landing *= smoothstep(7.0,11.0,at.y)*(1.0-smoothstep(15.0,19.0,at.y))
	return height+landing*2.0

static func _moon_banks(at: Vector2, natural: float) -> float:
	# The channel stays open between two level streets. Extend the back of
	# each street into the actual banks of the expanded atlas.
	var plan: Dictionary = Layout.data.moon_street
	var west := at.x<0.0
	var level := float(plan.bridge[0][2])-.08 if west else float(plan.east_steps[0][2])-.1
	var reach := -at.x if west else at.x
	var bank: float
	if west:
		bank = smoothstep(2.0,11.0,reach)
		bank *= 1.0-smoothstep(0.0,18.0,at.y-.6*(reach-17.0))
	else:
		var bend := 4.0*sin(at.y*.14)+1.1*sin(at.y*.40)
		var rim := lerpf(11.3+bend,15.9,smoothstep(0.0,16.0,at.y))
		bank = smoothstep(maxf(1.0,rim-10.0),rim,reach)
		bank *= 1.0-smoothstep(35.0,55.0,at.y)
	var shoulder := smoothstep(28.0,75.0,-at.y+8.0*sin(reach*.16)*smoothstep(24.0,40.0,-at.y))
	var outer := smoothstep(50.0,95.0,reach)
	return lerpf(natural,level,bank*(1.0-shoulder)*(1.0-outer))

static func market_site(name: String) -> Vector2:
	return town_point(Layout.data.market[name])

static func market_pixel(at: Array) -> Vector2:
	return Atlas.to_world(Vector2(at[0],at[1]))

static func garden_site(name: String) -> Vector2:
	return town_point(Layout.data.garden[name])

static func workshop_site(name: String) -> Vector2:
	return town_point(Layout.data.workshops[name])

static func library_site(name: String) -> Vector2:
	return town_point(Layout.data.library[name])

static func inn_site(name: String) -> Vector2:
	return town_point(Layout.data.inn_court[name])

static func warehouse_site(name: String) -> Vector2:
	return town_point(Layout.data.warehouse[name])

static func board(bank: int) -> Vector2:
	return port_board if bank==0 else ISLAND_BOARD

static func within_pier(at: Vector2) -> bool:
	return ISLAND_PIER.has_point(at) or port_pier.has_point(at)

static func on_moon_landing_steps(at: Vector2) -> bool:
	var local := at-moon_street
	var grade: Array = Layout.data.moon_street.east_steps
	var high := Vector2(grade[0][0],grade[0][1])
	var low := Vector2(grade[-1][0],grade[-1][1])
	low += high.direction_to(low)*MOON_LANDING_EXTENSION
	if not Rect2(high,Vector2.ZERO).expand(low).grow(MOON_STAIR_HALF_WIDTH).has_point(local):
		return false
	return Geometry2D.get_closest_point_to_segment(local,high,low).distance_squared_to(local) \
		<= MOON_STAIR_HALF_WIDTH*MOON_STAIR_HALF_WIDTH

static func in_moon_windows(at: Vector2) -> bool:
	var windows: Array = Layout.data.moon_street.rock_windows
	var delta := at-moon_street-Vector2(windows[0],windows[1])
	return absf(delta.x)<10.4 and absf(delta.y)<12.8

static func island_transport_restricted(at: Vector2) -> bool:
	return ISLAND_PIER.grow(3.0).has_point(at)

static func validated_passenger(point: Vector3) -> bool:
	if absf(point.y-(WATER_Y+PASSENGER_Y))>.48: return false
	var at := Vector2(point.x,point.z)
	for i in range(1,channel.size()):
		var a := channel[i-1]
		var b := channel[i]
		if Rect2(a,Vector2.ZERO).expand(b).grow(9).has_point(at) \
				and Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at)<64.0:
			return true
	return false

static func display_name(at: Vector2) -> String:
	if at.distance_squared_to(ISLAND_BOARD)<17.0*17.0: return ISLAND_NAME
	if at.distance_squared_to(port_board)<46.0*46.0: return PORT_NAME
	if at.distance_squared_to(moon_street)<49.0*49.0: return "月下街桥"
	if (at-town).length_squared()>137.0*137.0: return ""
	var closest := 27.0*27.0
	var name := "湖港城镇"
	for title: String in places:
		var distance: float = at.distance_squared_to(places[title])
		if distance<closest:
			name = title
			closest = distance
	return name

static func paving_at(at: Vector2) -> float:
	var harbor := at-shore
	if harbor.x>=-34.0 and harbor.x<1.5 and absf(harbor.y)<9.5:
		var boundary := maxf(maxf(-34.0-harbor.x,harbor.x-.5),absf(harbor.y)-6.4)
		return 1.0-smoothstep(-.60,1.0,boundary)
	var local := at-town
	if not Rect2(-95,-57,232,128).has_point(local): return 0.0
	var circle: Array = Layout.data.garden.circle
	var clearance := local.distance_to(Vector2(circle[0],circle[1]))-float(circle[2])-3.03
	var quay: Array = Layout.data.warehouse.quay
	var quay_edge := (local-Vector2(quay[0],quay[1])).abs()-Vector2(4.24,21.6)
	clearance = minf(clearance,maxf(quay_edge.x,quay_edge.y))
	for access: Array in [Layout.data.warehouse.entry,Layout.data.warehouse.exit]:
		for i in range(1,access.size()):
			var a := Vector2(access[i-1][0],access[i-1][1])
			var b := Vector2(access[i][0],access[i][1])
			if Rect2(a,Vector2.ZERO).expand(b).grow(4.9).has_point(local):
				clearance = minf(clearance,Geometry2D.get_closest_point_to_segment(local,a,b).distance_to(local)-2.40)
	var lane: Array = Layout.data.workshops.street
	var lane_edge := maxf(maxf(float(lane[0])-local.x,local.x-float(lane[1])),absf(local.y-float(lane[2]))-float(lane[3]))
	clearance = minf(clearance,lane_edge)
	for street: Array in STREETS:
		for i in range(1,street.size()):
			var a: Vector2 = street[i-1]
			var b: Vector2 = street[i]
			if not Rect2(a,Vector2.ZERO).expand(b).grow(6).has_point(local): continue
			clearance = minf(clearance,Geometry2D.get_closest_point_to_segment(local,a,b).distance_to(local)-3.8)
	for court: Rect2 in PLAZAS:
		var edge := (local-court.get_center()).abs()-court.size*.5
		clearance = minf(clearance,maxf(edge.x,edge.y))
	for side_street: PackedVector2Array in [hillside_lane,canal_walk]:
		for i in range(1,side_street.size()):
			var a := side_street[i-1]-town
			var b := side_street[i]-town
			if not Rect2(a,Vector2.ZERO).expand(b).grow(4.15).has_point(local): continue
			clearance = minf(clearance,Geometry2D.get_closest_point_to_segment(local,a,b).distance_to(local)-3.0)
	var shelf: Array = Layout.data.garden.shelf
	var grove := (local-Vector2(shelf[0],shelf[1]))/Vector2(shelf[2],shelf[3])
	return (1.0-smoothstep(-.35,1.0,clearance))*smoothstep(.88,1.18,grove.length())

static func _hillside_lane() -> PackedVector2Array:
	var result := PackedVector2Array()
	for row: Array in Layout.data.old_town.lane: result.append(town_point(row))
	return result

static func _canal_walk() -> PackedVector2Array:
	var site: Array = Layout.data.old_town.promenade
	return PackedVector2Array([town+Vector2(site[0],site[2]+.7),town+Vector2(site[0],site[1]-5.2)])

static func _warehouse_walk() -> PackedVector2Array:
	var result := PackedVector2Array([town+Vector2(96,4)])
	for side: Array in [Layout.data.warehouse.entry,Layout.data.warehouse.exit]:
		for row: Array in side:
			result.append(town_point(row))
	return result

static func _island_approach() -> Array:
	var result: Array[Vector3] = []
	for sample: Array in Layout.data.island_approach:
		result.append(Vector3(sample[0],sample[1],sample[2]))
	return result

static func _channel() -> PackedVector2Array:
	var result := PackedVector2Array()
	for p: Array in Layout.data.ferry_channel: result.append(Vector2(p[0],p[1]))
	return result

static func _places() -> Dictionary:
	var result := {}
	for row: Array in Layout.data.places: result[row[3]]=town+Vector2(row[1],row[2])
	return result
