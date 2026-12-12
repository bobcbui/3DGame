extends RefCounted
## Building footprints sampled by the shared terrain heightfield.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const River := preload("res://games/princess/assets/estate_river_plan.json")
const CELL := 128.0
const TERRAIN_CELL := 4.0
# Protect every vertex of a ground triangle that touches the walls or doorstep.
const VERGE := TERRAIN_CELL*sqrt(2.0)+1.5
const BLEND := 18.0
const ARCH_HOUSE := Vector2(-165,-65)
# The east wall lands on a lattice column. The next column is in the river.
const IRIS_MILL := Vector2(-59,-34)

# Landmark, offset, yaw, and half-size including a small level verge. These
# locations match the houses in the woodland, countryside, wetlands and north.
const SITES := [
	[1,Vector2(-17,-25),-.48,Vector2(5.5,4.5)],
	[2,Vector2(-15,-16),-.54,Vector2(5,4)],
	[3,Vector2(-25,4.8),.18,Vector2(5,4)],
	[4,Vector2(-17,-32),.18,Vector2(6,4.5)],
	[5,Vector2(-25,-16),-.32,Vector2(5,4)],
	[6,Vector2(-28,-8),.18,Vector2(5.5,4)],
	[7,Vector2(-4,8),.18,Vector2(5,4)],
	[13,Vector2(-32,6.5),1.52,Vector2(4,3.5)],
	[14,Vector2(3.5,-9.4),.12,Vector2(6,4.5)],
	[14,Vector2(-7.9,10.2),2.87,Vector2(5.5,4.5)],
	[16,Vector2(-17.26,9.3),1.18,Vector2(4,3.5)],
	[20,ARCH_HOUSE,1.52,Vector2(4,3.5)],
	[31,Vector2(17.8,-15.69),.31,Vector2(7.5,5)],
	[32,Vector2(-11,-11.1),-.14,Vector2(6.5,4.5)],
	[33,Vector2(-20.1,9.12),.41,Vector2(5.5,4)],
	[34,Vector2(13.8,-10.4),-.40,Vector2(8,5.5)],
	[34,Vector2(-12.95,10.7),2.14,Vector2(5.5,4)],
	[35,Vector2(-8.8,11.6),1.88,Vector2(6,4.5)],
	[36,Vector2(-14.4,-4),1.02,Vector2(7,5)],
	[36,Vector2(-13.1,13.3),-.40,Vector2(7,5)],
	[36,Vector2(13.95,-9.7),-.61,Vector2(7,5)],
	[36,Vector2(26.9,-16.92),-1.05,Vector2(7,5)],
	[36,Vector2(-25,3.77),.10,Vector2(5,4)],
	[37,Vector2(-14.6,-5.4),.76,Vector2(5.5,4)],
	[38,Vector2(-13.75,1.72),-.52,Vector2(6,4.5)],
	[39,Vector2(13.3,-16.3),-.44,Vector2(5.5,4)],
	[40,Vector2(-8.1,-9.5),-.33,Vector2(7.5,5.5)],
	[40,Vector2(10.7,10.1),2.84,Vector2(8,5.5)],
	[40,Vector2(19.6,-15.56),-.17,Vector2(5.5,4)],
	[71,Vector2(-12.9,-11.7),-.62,Vector2(5.5,4)],
	[74,Vector2(-6,7.5),-1.39,Vector2(5.5,4)],
	[76,IRIS_MILL,PI,Vector2(5,6.5)],
	[77,Vector2(7.3,9.4),.75,Vector2(6,4.5)],
	[81,Vector2(-7.4,-10.3),.58,Vector2(5,4)],
	[82,Vector2(-10.1,-5.7),.73,Vector2(5.5,4.5)],
	[83,Vector2(-6,-12.1),.16,Vector2(6.5,5)],
	[85,Vector2(-3.7,13.7),2.98,Vector2(5.5,4.5)],
	[85,Vector2(14.92,16.18),2.98,Vector2(5.5,4.5)],
	[86,Vector2(-5,-8.1),.84,Vector2(5,4)],
	[87,Vector2(9.3,-4.3),-1.65,Vector2(5,4)],
	[88,Vector2(-9.9,-10.58),.28,Vector2(6,4.5)],
	[88,Vector2(.6,12.9),2.84,Vector2(5.5,4.5)],
	[88,Vector2(13.46,-10.8),-.61,Vector2(5.5,4.5)],
	[88,Vector2(27.72,9.9),2.78,Vector2(6,4.5)],
	[88,Vector2(-23,12.8),2.93,Vector2(5.5,4)],
	[89,Vector2(5.4,9.1),2.88,Vector2(6,4.5)],
	[90,Vector2(13,-8),.33,Vector2(6.5,4.5)],
	[91,Vector2(-6.6,-11.1),.46,Vector2(6.5,4.5)],
	[92,Vector2(-13.2,7.9),.61,Vector2(5.5,4)],
	[93,Vector2(-8.2,-13.2),-.48,Vector2(6,4.5)],
	[94,Vector2(6.42,16.8),1.78,Vector2(6,4.5)],
	[95,Vector2(35,0),.68,Vector2(5.5,4)],
	[97,Vector2(-24,12),-2.15,Vector2(5.5,4)],
	[98,Vector2(-4.13,10.36),1.25,Vector2(6,4.5)],
	[99,Vector2(-5.8,9.4),-.58,Vector2(6.5,5)],
]

static var _grid := {}

static func nearby(point: Vector2) -> Array:
	if _grid.is_empty(): _build_grid()
	return _grid.get(Vector2i((point/CELL).floor()),[])

static func _build_grid() -> void:
	# A continuous terrace covers each village street, including gaps between
	# houses. Isolated cottages keep a rotated footprint to spare the hillsides.
	var blocks := {}
	for row: Array in SITES:
		var id := int(row[0])
		var center := Atlas.position_of(id)+(row[1] as Vector2)
		var half: Vector2 = row[3]
		var yaw := float(row[2])
		if id in [14,34,36,40,85,88]:
			var extent := Vector2(half.x,0).rotated(-yaw).abs()+Vector2(0,half.y).rotated(-yaw).abs()
			var plot := Rect2(center-extent,extent*2.0)
			blocks[id] = plot if not blocks.has(id) else (blocks[id] as Rect2).merge(plot)
		elif id==76:
			_add_plot(center,half,yaw,Atlas.water_level(center+Vector2(7.5,0))+1.32,true)
		else:
			_add_plot(center,half,yaw)
	for id: int in blocks:
		var block: Rect2 = blocks[id]
		_add_plot(block.get_center(),block.size*.5,0.0)
	_add_plot(Atlas.to_world(Vector2(720,230)),Vector2(7,6),.24)
	_add_plot(Atlas.to_world(Vector2(943,350)),Vector2(4,3.5),.48)
	var mill: Array = River.data.mill
	_add_plot(Atlas.to_world(Vector2(mill[0],mill[1])),Vector2(5.4,6.2),0.0,float(mill[2])-.09)
	# Bridge decks have authored absolute heights, independent of terrain noise.
	for bridge: Atlas.Crossing in Atlas.crossings():
		# The port's local bridge sits on the quay profile. A world-scale
		# landing pad would fill the entire channel and tilt adjacent lots.
		if bridge.title=="青渠石桥": continue
		for end: Vector3 in [bridge.grade[0],bridge.grade[-1]]:
			var landing := Vector2(end.x,end.z)
			# A house right beside a landing belongs on the same terrace.
			for plot: Dictionary in _grid.get(Vector2i((landing/CELL).floor()),[]):
				if plot.half == Vector2.ZERO: continue
				if distance_to_plot(landing,plot)<VERGE*2.0: plot.grade = end.y
			_add_plot(landing,Vector2.ZERO,0.0,end.y)

static func distance_to_plot(p: Vector2, plot: Dictionary) -> float:
	var local := (p-(plot.center as Vector2)).rotated(float(plot.yaw)).abs()-(plot.half as Vector2)
	return local.max(Vector2.ZERO).length()

static func _add_plot(center: Vector2, half: Vector2, yaw: float, grade := NAN, wheel_channel := false) -> void:
	var radius := half.length()+VERGE+BLEND
	var first := Vector2i(((center-Vector2.ONE*radius)/CELL).floor())
	var last := Vector2i(((center+Vector2.ONE*radius)/CELL).floor())
	var pad := {"center":center,"yaw":yaw,"half":half,"grade":grade,"wheel_channel":wheel_channel}
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			var key := Vector2i(x,z)
			if not _grid.has(key): _grid[key] = []
			_grid[key].append(pad)
