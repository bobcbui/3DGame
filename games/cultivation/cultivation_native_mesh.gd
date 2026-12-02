extends RefCounted

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const KERNEL := &"MorphClothKernel"
static var _shape := PackedFloat64Array([Journey.WATER_Y, Journey.COAST_RADIUS, Journey.LAKE_CENTER.x,
	Journey.LAKE_CENTER.y, Journey.LAKE_RADII.x, Journey.LAKE_RADII.y, Journey.BRIDGE_Z])
static var _west := PackedVector2Array(Journey._WEST_BENDS)
static var _east := PackedVector2Array(Journey._EAST_BENDS)
static var _bridge_bounds := _make_bridge_bounds()

static func island_grid(half_cells: int, step: float, horizon := 0.0) -> ArrayMesh:
	return from_batch(island_data(half_cells, step, horizon))

static func island_data(half_cells: int, step: float, horizon := 0.0, collision := false) -> Array:
	if not ClassDB.class_exists(KERNEL) or not ClassDB.class_has_method(KERNEL, &"island_grid"):
		return []
	var shape := _shape.duplicate()
	shape.append(step)
	shape.append(horizon)
	var crossings := PackedFloat64Array([Journey.FERRY_SOUTH.x])
	for bridge: Dictionary in Journey.BRIDGES:
		crossings.append(float(bridge.x))
	return ClassDB.class_call_static(KERNEL, &"island_grid", half_cells, shape, _west, _east, crossings, int(collision))

static func grass_filter(buffer: PackedFloat32Array, zones: int, clearings: PackedVector4Array) -> Array:
	if not ClassDB.class_exists(KERNEL) or not ClassDB.class_has_method(KERNEL, &"island_grass"):
		return []
	return ClassDB.class_call_static(KERNEL, &"island_grass", buffer, zones, _shape, _west, _east, _bridge_bounds, clearings)

static func _make_bridge_bounds() -> PackedVector4Array:
	var bounds := PackedVector4Array()
	for bridge: Dictionary in Journey.BRIDGES:
		bounds.append(Vector4(bridge.x, bridge.north_z, bridge.south_z, bridge.half_width))
	return bounds

static func offshore(islands: PackedVector4Array) -> ArrayMesh:
	if not ClassDB.class_exists(KERNEL) or not ClassDB.class_has_method(KERNEL, &"offshore_mesh"):
		return null
	return from_batch(ClassDB.class_call_static(KERNEL, &"offshore_mesh", islands,
		PackedFloat64Array([Journey.WATER_Y])))

static func from_batch(data: Array) -> ArrayMesh:
	if data.size() not in [4, 5]:
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data[0]
	arrays[Mesh.ARRAY_NORMAL] = data[1]
	arrays[Mesh.ARRAY_COLOR] = data[2]
	arrays[Mesh.ARRAY_INDEX] = data[3]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
