extends RefCounted
## Adapt a Blender-cut timber or masonry edge to the part's physical dimensions.
const BEAM: ArrayMesh = preload("res://games/cultivation/assets/joinery/beam.obj")
static var distant_box := BoxMesh.new().get_mesh_arrays()
static var shapes: Dictionary[Vector3,ArrayMesh] = {}

static func block(size: Vector3) -> ArrayMesh:
	if shapes.has(size): return shapes[size]
	var arrays := BEAM.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bevel := minf(.065, size[size.min_axis_index()] * .12)
	for i in points.size():
		var corner := points[i].sign()*.5
		points[i] = corner*size + (points[i]-corner)*(bevel/.1)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	for i in points.size():
		var unit: Vector3 = points[i]/size
		match normals[i].abs().max_axis_index():
			Vector3.AXIS_X: uv.append(Vector2(unit.z,-unit.y)+Vector2(.5,.5))
			Vector3.AXIS_Y: uv.append(Vector2(unit.x,unit.z)+Vector2(.5,.5))
			_: uv.append(Vector2(unit.x,-unit.y)+Vector2(.5,.5))
	var distant: PackedInt32Array = distant_box[Mesh.ARRAY_INDEX].duplicate()
	for i in distant.size(): distant[i] += points.size()
	for p: Vector3 in distant_box[Mesh.ARRAY_VERTEX]: points.append(p*size)
	normals.append_array(distant_box[Mesh.ARRAY_NORMAL])
	uv.append_array(distant_box[Mesh.ARRAY_TEX_UV])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = null
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {bevel:distant})
	shapes[size] = shape
	return shape
