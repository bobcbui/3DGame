extends RefCounted
## Building footprints sampled by the shared terrain heightfield.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const CELL := 128.0
const BLEND := 8.0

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
	[14,Vector2(3.5,-9.4),.12,Vector2(6,4.5)],
	[14,Vector2(-7.9,10.2),2.87,Vector2(5.5,4.5)],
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
	[98,Vector2(-4.13,10.36),2.66,Vector2(6,4.5)],
	[99,Vector2(-5.8,9.4),-.58,Vector2(6.5,5)],
]

static var _grid := {}

static func nearby(point: Vector2) -> Array:
	if _grid.is_empty(): _build_grid()
	return _grid.get(Vector2i((point/CELL).floor()),[])

static func _build_grid() -> void:
	for row: Array in SITES:
		var center := Atlas.position_of(int(row[0]))+(row[1] as Vector2)
		var half: Vector2 = row[3]
		var radius := half.length()+BLEND
		var first := Vector2i(((center-Vector2.ONE*radius)/CELL).floor())
		var last := Vector2i(((center+Vector2.ONE*radius)/CELL).floor())
		# Homes in each compact village share a terrace so overlapping verges do
		# not pull the ground inside neighboring rooms to different heights.
		var reference := Atlas.position_of(int(row[0])) if int(row[0]) in [36,85,88] else center
		var pad := {"center":center,"reference":reference,"yaw":float(row[2]),"half":half}
		for x in range(first.x,last.x+1):
			for z in range(first.y,last.y+1):
				var key := Vector2i(x,z)
				if not _grid.has(key): _grid[key] = []
				_grid[key].append(pad)
