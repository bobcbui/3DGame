extends RefCounted
## Collapse nearby vertices only within a joint and colour group. Keep original
## indices so expression and garment blend shapes share the full vertex buffer.
static func levels(arrays: Array, cell: float) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if cell <= 0. or vertices.size() < 80: return {}
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var remap := PackedInt32Array()
	var cells := {}
	for i in vertices.size():
		var best := i*4
		for k in range(1,4):
			if weights[i*4+k] > weights[best]: best = i*4+k
		var key := Vector3i((vertices[i]/cell).round())
		var group := Vector4i(key.x,key.y,key.z,bones[best])
		var candidate: int = cells.get(group,-1)
		if candidate < 0 or normals[i].dot(normals[candidate]) < .74 or (not colors.is_empty() and colors[i]!=colors[candidate]):
			candidate = i
			cells[group] = i
		remap.append(candidate)
	var low := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a := remap[indices[i]]
		var b := remap[indices[i+1]]
		var c := remap[indices[i+2]]
		if a==b or b==c or a==c: continue
		low.append(a)
		low.append(b)
		low.append(c)
	if low.is_empty() or low.size() >= indices.size()*.96: return {}
	return {cell*.35:low}
