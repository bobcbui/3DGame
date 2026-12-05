extends RefCounted
## Indexed survey tiles. Collision uses exactly the same diagonal as the visible surface.
const Kernel := preload("res://games/cultivation/cultivation_native_mesh.gd")
const TILE_CELLS := 24

static func tile_data(heights: PackedFloat32Array, grid: Vector2i, tile: Rect2i, origin: Vector2,
		spacing: float, bed: float, use_native := true) -> Array:
	if use_native and ClassDB.class_exists(Kernel.KERNEL) and ClassDB.class_has_method(Kernel.KERNEL,&"heightfield_tile"):
		return ClassDB.class_call_static(Kernel.KERNEL,&"heightfield_tile",heights,
			PackedInt32Array([grid.x,grid.y,tile.position.x,tile.position.y,tile.size.x,tile.size.y]),
			PackedFloat32Array([origin.x,origin.y,spacing,bed]))
	var stride := tile.size.x + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	points.resize(stride*(tile.size.y+1))
	normals.resize(points.size())
	for z in range(tile.position.y,tile.end.y+1):
		for x in range(tile.position.x,tile.end.x+1):
			var global := z*grid.x+x
			var local := (z-tile.position.y)*stride+x-tile.position.x
			points[local] = Vector3(origin.x+x*spacing,heights[global],origin.y+z*spacing)
			var l := maxi(0,x-1)
			var r := mini(grid.x-1,x+1)
			var n := maxi(0,z-1)
			var s := mini(grid.y-1,z+1)
			normals[local] = Vector3((heights[z*grid.x+l]-heights[z*grid.x+r])/((r-l)*spacing),1,
				(heights[n*grid.x+x]-heights[s*grid.x+x])/((s-n)*spacing)).normalized()
			if x == tile.end.x or z == tile.end.y: continue
			if maxf(maxf(heights[global],heights[global+1]),maxf(heights[global+grid.x],heights[global+grid.x+1])) <= bed: continue
			indices.append_array(PackedInt32Array([local,local+1,local+stride,local+1,local+stride+1,local+stride]))
	return [points,normals,indices]

static func mesh_from_tile(data: Array) -> ArrayMesh:
	if data[2].is_empty(): return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data[0]
	arrays[Mesh.ARRAY_NORMAL] = data[1]
	arrays[Mesh.ARRAY_INDEX] = data[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
