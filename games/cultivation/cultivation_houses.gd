extends RefCounted
## Metre-scale house patterns and seeded street plots. Local +Z faces the street.

const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Way := Atlas.Huawu
const Streets := preload("res://games/cultivation/cultivation_market_streets.gd")
const Patterns := preload("res://games/cultivation/assets/house_patterns.json")
const DIRECTORY := "res://games/cultivation/assets/houses/house_%s_%d.glb"
const VILLAGES := [
	["cottage","bamboo","forge","stilt","weaver"],
	["weaver","cottage","bamboo","stilt","shop"],
	["bamboo","stilt","cottage","inn","forge"],
]
const TOWNS := [
	["tower","inn","shop","weaver","forge","cottage","shop","bamboo"],
	["stilt","inn","shop","tower","stilt","weaver","cottage","shop"],
	["forge","tower","inn","shop","weaver","cottage","forge","bamboo"],
]
static var _plans := {}
static var _scenes := {}

static func warm_models() -> void:
	for style: String in Patterns.data:
		for variant in 2:
			var path := DIRECTORY % [style,variant]
			if not _scenes.has(path):
				_scenes[path] = load(path)

static func dimensions(style: String, variant: int) -> Vector2:
	var p: Dictionary = Patterns.data[style]
	return Vector2(float(p.width)*(1.0 + .065*variant), float(p.depth))

static func _reserves(id: String) -> Array:
	match id:
		Way.VILLAGE: return [Way.NOTICE, Way.DYE] + Way.FLOWERS
		Way.CITY: return [Way.LEDGER]
		Way.MOUNTAIN_CITY: return [Way.ANVIL, Way.ORE]
		Way.WATER_TOWN: return [Way.DOCK_A, Way.DOCK_B]
	return []

static func map_seed(region: Dictionary) -> int:
	var cell := Atlas.cell_at(region.point)
	return 902113 + cell.x*3413 + cell.y*73117

static func plots(region: Dictionary, seed_override: Variant = null) -> Array:
	if int(region.kind) > 1 or region.id == "home":
		return []
	if seed_override==null and _plans.has(region.id):
		return _plans[region.id]
	var center: Vector2 = region.point
	var cell := Atlas.cell_at(center)
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed(region) if seed_override==null else int(seed_override)
	var theme := posmod(cell.x+cell.y, 3)
	var styles: Array = TOWNS[theme] if int(region.kind)==1 else VILLAGES[theme]
	# Each quadrant offers a main-street frontage and a lane frontage. Shuffle
	# with the settlement's own RNG so unloading a chunk never moves a house.
	var candidates: Array[Vector2] = []
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			for pair: Vector2 in [Vector2(13,12),Vector2(14,26),Vector2(27,11),Vector2(13,39),Vector2(39,11),Vector2(27,25)]:
				candidates.append(Vector2(x*pair.x,z*pair.y)+Vector2(rng.randf_range(-1.2,1.2),rng.randf_range(-1.3,1.3)))
	if region.id==Way.CITY:
		for x: float in [-39,-30,-16,-9,9,20,31,42]:
			for z: float in [-22,-11,26,34]:
				candidates.append(Vector2(x,z))
	# Fill some street corners first so the arrival point looks inhabited.
	var ordered: Array = []
	while not candidates.is_empty():
		var idx := rng.randi_range(0,candidates.size()-1)
		var other := rng.randi_range(0,candidates.size()-1)
		if candidates[other].length_squared() < candidates[idx].length_squared():
			idx = other
		ordered.append(candidates.pop_at(idx))
	var result: Array = []
	var reserved := _reserves(region.id)
	for offset: Vector2 in ordered:
		var style: String = styles[result.size()]
		var variant := rng.randi_range(0,1)
		var point := center + offset
		var yaw := 0.0 if offset.y < 0 else PI
		if absf(offset.x) < absf(offset.y):
			yaw = -signf(offset.x)*PI*.5
		var spans := dimensions(style,variant)
		var frontage := Vector2(sin(yaw),cos(yaw)).round()
		var half := (spans if frontage.x == 0 else Vector2(spans.y,spans.x))*.5
		var site := Rect2(point-half,half*2)
		var yard := site.grow(1.12).expand(point+frontage*(spans.y*.5+3.6))
		if _obstructed(yard,result,reserved,region):
			continue
		var level := ground_level(site,Atlas.height)
		if not is_finite(level):
			continue
		result.append({"style":style,"variant":variant,"point":point,"yaw":yaw,"level":level,"walls":site,"yard":yard})
		if result.size() == styles.size():
			break
	if seed_override==null: _plans[region.id] = result
	return result

static func _obstructed(yard: Rect2, others: Array, reserved: Array, region: Dictionary) -> bool:
	if Streets.occupied(region.id,region.point,yard): return true
	for other: Dictionary in others:
		if yard.grow(1.6).intersects(other.yard):
			return true
	for p: Vector2 in reserved:
		if yard.grow(2.1).has_point(p):
			return true
	# Sample through the lot as the road to the monster camp cuts diagonally.
	for v: float in [0,.5,1]:
		for u: float in [0,.5,1]:
			var p := yard.position + yard.size*Vector2(u,v)
			if Atlas.road_distance(p,region)<3.25 or p.distance_to(region.camp)<13.0 or p.distance_to(region.point)<8.5:
				return true
	return false

static func ground_level(walls: Rect2, sample: Callable, stilts := false) -> float:
	var low := INF
	var high := -INF
	for u: float in [0,.5,1]:
		for v: float in [0,.5,1]:
			var floor_y: float = sample.call(walls.position+walls.size*Vector2(u,v))
			low = minf(low,floor_y)
			high = maxf(high,floor_y)
	var lowest := -2.8 if stilts else -1.4
	return high-.07 if low > lowest and high-low<1.35 else NAN

## In the original handcrafted map the river and mountain terraces pass through
## several former huts. Face the NPC from a dry bank with a reachable threshold.
static func street_plot(style: String, variant: int, center: Vector2, preferred: Vector2, sample: Callable, reserved: Array, occupied: Array[Rect2]) -> Dictionary:
	var span := dimensions(style,variant)
	var best := {}
	var best_score := INF
	for direction: Vector2 in [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP]:
		var side := direction.orthogonal()
		var footprint := span if direction.x==0 else Vector2(span.y,span.x)
		for distance: float in [6.6,8.8,11.4,14.5,17.1,20.4]:
			for lateral: float in [0,-3,3,-6,6]:
				var p := center-direction*distance+side*lateral
				var walls := Rect2(p-footprint*.5,footprint)
				var score := p.distance_squared_to(preferred)*.018 + distance*.16
				if score >= best_score: continue
				var blocked := false
				for other: Rect2 in occupied:
					if walls.intersects(other.grow(2.5)):
						blocked = true
						break
				if blocked: continue
				for keep: Vector3 in reserved:
					if walls.grow(keep.z).has_point(Vector2(keep.x,keep.y)):
						blocked = true
						break
				if blocked: continue
				var grade := ground_level(walls,sample,style=="stilt")
				if not is_finite(grade): continue
				var foot := p+direction*(span.y*.5+(2.7 if style=="stilt" else .85))
				var landing: float = sample.call(foot)
				var step := absf(grade-landing)
				if step>.37 or landing < -1.95: continue
				score += step*8.0
				if score<best_score:
					best_score = score
					best = {"point":p,"level":grade,"yaw":atan2(direction.x,direction.y)}
	return best

static func safe_checkpoint(point: Vector2) -> Vector2:
	if Atlas.exterior(point):
		for plot: Dictionary in plots(Atlas.site(Atlas.cell_at(point))):
			if plot.walls.grow(.32).has_point(point):
				var front := Vector2(sin(plot.yaw),cos(plot.yaw))
				return plot.point + front*(dimensions(plot.style,plot.variant).y*.5+3.25)
	return point

static func place(parent: Node3D, style: String, variant: int, pos: Vector3, yaw: float) -> Node3D:
	var path := DIRECTORY % [style,variant]
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene: PackedScene = _scenes[path]
	var house := scene.instantiate() as Node3D
	house.name = "House_%s_%d" % [style,variant]
	house.position = pos
	house.rotation.y = yaw
	parent.add_child(house,true)
	var body := StaticBody3D.new()
	house.add_child(body)
	var size := dimensions(style,variant)
	house.add_to_group("cultivation_houses")
	house.set_meta("floor_size",size)
	var base := 1.40 if style=="stilt" else .30
	if style=="stilt":
		for x: float in [-.43,0,.43]:
			for z: float in [-.42,.42]:
				_box(body,Vector3(x*size.x,-.15,z*size.y),Vector3(.43,3.0,.43))
	else:
		_box(body,Vector3(0,-.77,0),Vector3(size.x+.30,2.03,size.y+.30))
	_box(body,Vector3(0,base-.10,0),Vector3(size.x+.42,.23,size.y+.42))
	var stairs := 8 if style=="stilt" else 2
	var start := size.y*.5+.12
	var end := size.y*.5+stairs*.31+.22
	var wedge := PackedVector3Array()
	for x: float in [-1.23,1.23]:
		wedge.append(Vector3(x,-.09,start))
		wedge.append(Vector3(x,base,start))
		wedge.append(Vector3(x,-.09,end))
	var ramp := ConvexPolygonShape3D.new()
	ramp.points = wedge
	_shape(body,ramp,Vector3.ZERO)
	var floors := int(Patterns.data[style].storeys)
	if style=="inn": floors += variant
	for i in floors:
		if i==1 and style=="inn":
			_roof_shape(body,size,base-.16,1.08,.30)
			size *= Vector2(.82,.79)
			base += .73
		if i>0 and style=="tower":
			_roof_shape(body,size,base-.18,1.23,.30)
			base += .90
			size *= .85
		var height := 3.56 if i==0 else 3.03
		_box(body,Vector3(0,base+height*.5,0),Vector3(size.x,height,size.y))
		if i>0 and style in ["inn","tower","weaver"]:
			_box(body,Vector3(0,base,size.y*.5+.53),Vector3(size.x+.25,.22,1.35))
		base += height
	var pattern: Dictionary = Patterns.data[style]
	var hip: float = {"hip":.30,"spire":.485,"reed":.08,"gable":.025}[pattern.roof]
	_roof_shape(body,size,base+.16,pattern.rise,hip)
	return house

static func _roof_shape(body: StaticBody3D, span: Vector2, eave: float, rise: float, hip: float) -> void:
	var roof := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for side: float in [-1,1]:
		for end: float in [-1,1]:
			points.append(Vector3(side*(span.x*.5+.8),eave,end*(span.y*.5+.8)))
		points.append(Vector3(side*(span.x+1.6)*(.5-hip),eave+rise,0))
	roof.points = points
	_shape(body,roof,Vector3.ZERO)

static func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_shape(body,box,at)

static func _shape(body: StaticBody3D, geometry: Shape3D, at: Vector3) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	collision.shape = geometry
	collision.position = at
	body.add_child(collision)
	return collision
