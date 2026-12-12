extends RefCounted

const TerrainField := preload("res://engine/geometry/terrain_field.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")
const Harbor := preload("res://games/princess/estate_harbor_plan.gd")
const Layout := preload("res://games/princess/assets/estate_cave_plan.json")
const Field := preload("res://games/princess/assets/estate_cave_field.png")

static var origin := Vector3(Layout.data.origin[0],Layout.data.origin[1],Layout.data.origin[2])
static var field_origin := point(Layout.data.field_origin)
static var grid: float = Layout.data.grid
static var size := Vector2i(Field.get_size())
static var bounds := Rect2(field_origin,Vector2(size-Vector2i.ONE)*grid)
static var rooms := _rooms()
static var corridors := _corridors()
static var _field: PackedByteArray

static func point(pair: Array) -> Vector2:
	return Vector2(pair[0],pair[1])

static func world_xz(at: Vector2) -> Vector2:
	return Vector2(origin.x,origin.z)+at

static func local_xz(pos: Vector3) -> Vector2:
	return Vector2(pos.x-origin.x,pos.z-origin.z)

static func floor_height(at: Vector2) -> float:
	_prepare()
	var p := ((at-field_origin)/grid).clamp(Vector2.ZERO,Vector2(size-Vector2i.ONE)-Vector2.ONE*.001)
	var cell := Vector2i(p)
	var f := p-Vector2(cell)
	var index := 4*(cell.y*size.x+cell.x)
	var under := index+4*size.x
	var b := _height(index+4)
	var c := _height(under)
	var outer := _height(index) if f.x+f.y<=1.0 else _height(under+4)
	return TerrainField.triangle(f.x, f.y, outer, b, c)

static func ceiling(at: Vector2) -> float:
	_prepare()
	return float(_field[_nearest(at)+2])/9.0-4.0

static func clearance(at: Vector2) -> float:
	_prepare()
	if not bounds.has_point(at): return -10.0
	return float(int(_field[_nearest(at)+3])-128)/7.0

static func ground(at: Vector2) -> Vector3:
	return origin + Vector3(at.x,floor_height(at),at.y)

static func has_passenger(world_point: Vector3) -> bool:
	if world_point.y<origin.y-5.0 or world_point.y>origin.y+22.0: return false
	var at := local_xz(world_point)
	var side := clearance(at) + 1.90
	if side <= 0.0: return false
	return TerrainField.cavity(world_point.y, origin.y + floor_height(at) - .65,
			origin.y + ceiling(at) + .80, side) <= 0.0

static func room_name(id: int) -> String:
	return Atlas.source_point(id).name

static func location(at: Vector2) -> String:
	for id: int in rooms:
		var room: Dictionary = rooms[id]
		if ((at-point(room.point))/point(room.radius)).length_squared()<1.0:
			return room_name(id)
	return "地下洞道"

static func surface_at(portal: Dictionary) -> Vector2:
	var place := int(portal.place)
	var source: Vector2 = Harbor.places["港城仓库外廊"] if place==49 else Atlas.position_of(place)
	return source+point(portal.surface)

static func arrival_at(portal: Dictionary) -> Vector2:
	return point(rooms[int(portal.room)].point)+point(portal.inside)

static func basin_surface(at: Vector2) -> float:
	for basin: Dictionary in Layout.data.basins:
		if ((at-point(basin.point))/point(basin.radius)).length_squared()<=1.0:
			return basin.surface
	return -INF

static func _rooms() -> Dictionary:
	var result := {}
	for row: Dictionary in Layout.data.rooms: result[int(row.id)]=row
	return result

static func _corridors() -> Dictionary:
	var result := {}
	for connection: Array in Atlas.DATA.data.connections:
		if connection[2]!="洞道": continue
		var a := int(connection[0])
		var b := int(connection[1])
		var key := "%d:%d" % [a,b]
		var route := PackedVector2Array([point(rooms[a].point)])
		for bend: Array in Layout.data.bends[key]: route.append(point(bend))
		route.append(point(rooms[b].point))
		result[key]=route
	return result

static func _prepare() -> void:
	if _field.is_empty():
		var image := Field.get_image()
		image.convert(Image.FORMAT_RGBA8)
		_field = image.get_data()

static func _nearest(at: Vector2) -> int:
	var p := Vector2i(((at-field_origin)/grid).round().clamp(Vector2.ZERO,Vector2(size-Vector2i.ONE)))
	return 4*(p.y*size.x+p.x)

static func _height(index: int) -> float:
	return float(int(_field[index])*256+int(_field[index+1]))/1250.0-7.0
