extends RefCounted
## First-pass layout in world XZ metres. Only sample the unmodified terrain here.
## Rendering, path surfacing and ground levelling all consume the same plan.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const HOUSE_SCALE := 1.064
# Footprints include the eaves. Last column is the local +Z threshold, before scaling.
# Keep this data independent of the 3D scene and its dependencies on the survey.
const HOUSES := [
	["atlas_country_tall_cottage", Vector2(5.8,4.3), 3.32],
	["atlas_country_farmhouse", Vector2(6.5,4.2), 3.12],
	["atlas_highland_pasture_hut", Vector2(5.9,4.4), 3.28],
	["atlas_winter_watchhouse", Vector2(5.1,4.0), 3.04],
	["atlas_winter_cottage", Vector2(4.0,3.6), 2.66],
]
const PLACE_NAMES := [
	["榆荫里","鹿苔村"], ["潮声里","白帆村"], ["云杉里","山岚村"], ["麦穗里","杏花村"],
	["青瓦里","晚钟村"], ["石阶里","古亭村"], ["泉眼里","流萤村"], ["芦花里","白鹭村"],
	["霜松里","暖炉村"], ["风车里","远星村"],
]
const HUNT_RESERVE := Rect2(-2500,-5610,5000,5050)
const MIN_PLOT_GAP := 16.0
const MAX_GRADE := .24
const MAX_RELIEF := 5.5


static func road_half_width(index: int) -> float:
	# The access road and high street precede the narrower door paths.
	return 2.5 if index < 2 else 1.4


static func plot_distance(p: Vector2, plot: Dictionary) -> float:
	var outside := (p - Vector2(plot.center)).rotated(plot.yaw).abs() - Vector2(plot.half)
	return outside.max(Vector2.ZERO).length()


static func generate(seed_value: int, height_at: Callable, hunt_road: Array = []) -> Array[Dictionary]:
	var villages: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# A sheltered meadow west of the first hunting road, beyond the camp and
	# watering hole but before the first roaming herd. Reserve the rest of the hunt.
	if hunt_road.size() >= 3:
		var start: Vector2 = hunt_road[1]
		var tangent := start.direction_to(hunt_road[2])
		for attempt in 6:
			var entry := start + tangent*rng.randf_range(143.,172.)
			var village := _layout(entry,tangent,tangent.orthogonal(),0,rng,height_at)
			if village.is_empty(): continue
			village.name = "铃风村"
			villages.append(village)
			break

	# Sample the actual road centrelines. A regional quota prevents long lowland
	# roads from crowding out the small mountain and coast regions.
	var segments: Array[Array] = []
	for region in PLACE_NAMES.size(): segments.append([])
	for route: Dictionary in Atlas.ROUTES.data:
		var trace: Array = route.trace
		for i in range(1,trace.size()):
			var a := Atlas.to_world(Vector2(trace[i-1][0],trace[i-1][1]))
			var b := Atlas.to_world(Vector2(trace[i][0],trace[i][1]))
			if a.distance_squared_to(b) < 500.*500.: continue
			var region := Atlas.region_at(a.lerp(b,.5))
			if region < segments.size(): segments[region].append([a,b])

	# The mill, highland houses and irrigation canal are offset from their pins.
	var protected := PackedVector2Array([Atlas.river_mill, Atlas.irrigation_gate,
		Atlas.to_world(Vector2(720,230)), Atlas.to_world(Vector2(943,350))])
	for point: Dictionary in Atlas.DATA.data.points:
		protected.append(Atlas.position_of(int(point.id)))
	for region in segments.size():
		var roads := segments[region]
		if roads.is_empty(): continue
		rng.seed = seed_value ^ ((region+1)*0x9e3779b9)
		var offset := rng.randi_range(0,roads.size()-1)
		var count := 0
		for attempt in mini(24,roads.size()*3):
			var pair: Array = roads[(offset+attempt)%roads.size()]
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			var along := a.direction_to(b)
			# One spur near a junction, another in the middle of an open stretch.
			var t := rng.randf_range(.28,.72)
			if count == 0:
				t = minf(.48,rng.randf_range(265.,415.)/a.distance_to(b))
				if rng.randi()%2: t = 1.-t
			var entry := a.lerp(b,t)
			if Atlas.region_at(entry) != region or not _available(entry,villages,protected): continue
			var side := along.orthogonal() if rng.randi()%2 else -along.orthogonal()
			var village := _layout(entry,along,side,region,rng,height_at)
			if village.is_empty(): continue
			village.name = PLACE_NAMES[region][count]
			villages.append(village)
			count += 1
			if count == 2: break
	return villages


static func _available(entry: Vector2, villages: Array[Dictionary], protected: PackedVector2Array) -> bool:
	# Reserve the whole site (up to 90 m either side of the junction), not
	# just the house centres. This also protects the approaches to bridges.
	if HUNT_RESERVE.grow(100.).has_point(entry) or Atlas.CASTLE_CLEARANCE.grow(150.).has_point(entry): return false
	if Atlas.ORIGINAL_WATER.grow(100.).has_point(entry) or entry.distance_to(Atlas.port_center)<400.: return false
	if not Atlas.BOUNDS.grow(-100.).has_point(entry) or Atlas.water_kind(entry)!=Atlas.WATER_NONE: return false
	for other in villages:
		if entry.distance_squared_to(other.center) < 1100.*1100.: return false
	for point in protected:
		if entry.distance_squared_to(point) < 260.*260.: return false
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.bounds.grow(95.).has_point(entry): return false
	return true


static func _layout(entry: Vector2, along: Vector2, side: Vector2, region: int,
		rng: RandomNumberGenerator, height_at: Callable) -> Dictionary:
	var center := entry + side*rng.randf_range(44.,52.)
	var grade: float = height_at.call(center)
	if not is_finite(grade) or grade < .8: return {}
	var bend := along*rng.randf_range(-4.,4.)
	var link := PackedVector2Array([entry,entry.lerp(center,.32)+bend,entry.lerp(center,.68)+bend,center])
	var street := PackedVector2Array()
	# Let the street fan away from the bend, instead of repeating parallel rows.
	var turn := bend.dot(along)*.055
	var axis := along.rotated(turn)
	var across := side.rotated(turn)
	for index in range(-2,3):
		var offset := index * 10.5
		if index != 0: offset += rng.randf_range(-1.25,1.25)
		var sway := 0. if index == 0 else rng.randf_range(-2.2,2.2)
		street.append(center+axis*offset+across*sway)
	if not _walkable(link,height_at,grade) or not _walkable(street,height_at,grade): return {}

	var paths: Array[PackedVector2Array] = [link,street]
	var plots: Array[Dictionary] = []
	var palette := [3,4] if region == 8 else [0,1,2]
	var first := rng.randi_range(0,palette.size()-1)
	# Keep the near centre open for the connector. Vary front gardens and
	# rotate each facade toward its own junction with the winding main street.
	var slots := [Vector2i(2,1),Vector2i(0,1),Vector2i(4,1),Vector2i(0,-1),Vector2i(4,-1)]
	var target := rng.randi_range(3,5)
	if rng.randi()%2: slots.reverse()
	for slot: Vector2i in slots:
		var junction := street[slot.x]
		var front := (-across*slot.y).rotated(rng.randf_range(-.15,.15))
		var lot := junction-front*rng.randf_range(12.5,16.5)
		var model: Array = HOUSES[palette[(first+plots.size())%palette.size()]]
		if not _suitable(lot,front,model[1],plots,height_at,grade): continue
		var door := lot+front*float(model[2])*HOUSE_SCALE
		var approach := PackedVector2Array([junction,door])
		if not _walkable(approach,height_at,grade): continue
		plots.append({"center":lot,"yaw":atan2(front.x,front.y),"half":model[1],"model":model[0]})
		paths.append(approach)
		if plots.size()==target: break
	if plots.size()<3: return {}
	return {"center":center,"name":"","plots":plots,"paths":paths}


static func _walkable(path: PackedVector2Array, height_at: Callable, grade: float) -> bool:
	var last := NAN
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var steps := ceili(a.distance_to(b)/6.)
		var rise := MAX_GRADE*a.distance_to(b)/steps
		for j in range(0 if i==1 else 1,steps+1):
			var point := a.lerp(b,float(j)/steps)
			if Atlas.water_kind(point)!=Atlas.WATER_NONE: return false
			var h: float = height_at.call(point)
			if not is_finite(h) or h<.8 or absf(h-grade)>MAX_RELIEF: return false
			if not is_nan(last) and absf(h-last)>rise: return false
			last = h
	return true


static func _suitable(lot: Vector2, front: Vector2, half: Vector2, plots: Array[Dictionary],
		height_at: Callable, grade: float) -> bool:
	for other in plots:
		if lot.distance_squared_to(other.center)<MIN_PLOT_GAP*MIN_PLOT_GAP: return false
	var right := front.orthogonal()*half.x
	var depth := front*half.y
	var low := INF
	var high := -INF
	for p: Vector2 in [lot,lot+right,lot-right,lot+depth,lot-depth,
			lot+right+depth,lot+right-depth,lot-right+depth,lot-right-depth]:
		if Atlas.water_kind(p)!=Atlas.WATER_NONE or Atlas.road_at(p)>0.: return false
		var h: float = height_at.call(p)
		if not is_finite(h) or h<.8 or absf(h-grade)>MAX_RELIEF: return false
		low = minf(low,h)
		high = maxf(high,h)
	return high-low <= 2.5
