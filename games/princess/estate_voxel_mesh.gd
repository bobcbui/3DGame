extends RefCounted
## Patch the original tile at its existing sample positions. Only cut 4 m
## squares are subdivided. Unedited triangles keep their original indices.
const Voxels := preload("res://games/princess/estate_voxels.gd")
const Geo := Voxels.Geo
const BASE := &"unmined_mesh"
const BLOCK_BODY := &"EstateBlocks"
const CELL := 4
const STEPS := Voxels.TILE / CELL
var layer: Voxels
var finish := ShaderMaterial.new()
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _types := PackedVector2Array()
var _origin := Vector3.ZERO


func _init(source: Voxels) -> void:
	layer = source
	finish.shader = preload("res://games/princess/assets/estate_blocks.gdshader")


func refresh(stream) -> void:
	for key: Vector2i in layer.dirty:
		var tile: MeshInstance3D = stream.tiles.get(key)
		if tile and not tile.has_meta(&"skyline_grid"):
			rebuild(tile,key)
	layer.dirty.clear()


func rebuild(tile: MeshInstance3D, key: Vector2i) -> void:
	var original: ArrayMesh = tile.get_meta(BASE) if tile.has_meta(BASE) else tile.mesh
	var old := tile.get_node_or_null(NodePath(String(BLOCK_BODY)))
	if old:
		tile.remove_child(old)
		old.queue_free()
	if not layer.chunks.has(key) and not tile.has_meta(BASE): return
	var changed: Dictionary = layer.chunks.get(key,{})
	_origin = tile.position
	var cuts := {}
	var lights: Array[Vector3] = []
	_vertices.clear()
	_types.clear()
	_normals.clear()
	for cell: Vector3i in changed:
		var col := Voxels.column(cell)
		if cell.y == layer.top(col):
			cuts[Vector2i((Vector2(col)/CELL).floor())] = true
		var id := layer.cells[cell]
		if id.is_empty():
			_cavity(cell)
		else:
			_block(cell,id)
			if id == "torch": lights.append(Vector3(cell)-_origin+Vector3.ONE*.5)
	if cuts.is_empty():
		tile.mesh = original
		if tile.has_meta(BASE): tile.remove_meta(BASE)
	else:
		tile.set_meta(BASE, original)
		tile.mesh = _open_surface(original, key, cuts)
	var floor_body := tile.get_node_or_null("Floor")
	if floor_body: floor_body.get_child(0).shape = tile.mesh.create_trimesh_shape()
	if _vertices.is_empty(): return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _types
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var body := StaticBody3D.new()
	body.name = BLOCK_BODY
	tile.add_child(body)
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = finish
	body.add_child(display)
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	for position in lights:
		var lamp := OmniLight3D.new()
		lamp.position = position
		lamp.light_color = Color("ffb656")
		lamp.light_energy = 1.35
		lamp.omni_range = 5.
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 20.
		body.add_child(lamp)


func _open_surface(original: ArrayMesh, key: Vector2i, cuts: Dictionary) -> ArrayMesh:
	var arrays := original.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var roads: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var result := PackedInt32Array()
	for z in STEPS:
		for x in STEPS:
			var col := key * STEPS + Vector2i(x,z)
			if not cuts.has(col):
				var pos := (z*STEPS+x)*6
				for j in 6: result.append(triangles[pos+j])
				continue
			var v := z*(STEPS+1)+x
			for b in CELL:
				for a in CELL:
					if layer.exposed(col*CELL+Vector2i(a,b)): continue
					var i := vertices.size()
					for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
						var u := Vector2(Vector2i(a,b)+offset)/CELL
						var e := v+1
						var s := v+STEPS+1
						var first := v
						if u.x+u.y > 1.:
							first = s+1
							u = Vector2.ONE-u
							e = s
							s = v+1
						var w := 1.-u.x-u.y
						vertices.append(vertices[first]*w+vertices[e]*u.x+vertices[s]*u.y)
						normals.append((normals[first]*w+normals[e]*u.x+normals[s]*u.y).normalized())
						colors.append(colors[first]*w+colors[e]*u.x+colors[s]*u.y)
						roads.append(roads[first]*w+roads[e]*u.x+roads[s]*u.y)
					result.append_array(PackedInt32Array([i,i+1,i+2,i+1,i+3,i+2]))
	# Recompute implicit tangents for the new vertices.
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = roads
	arrays[Mesh.ARRAY_INDEX] = result
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return surface


func _cavity(cell: Vector3i) -> void:
	var cut_top := cell.y == layer.top(Voxels.column(cell))
	for offset: Vector3i in [Vector3i.DOWN,Vector3i.UP,Vector3i.FORWARD,Vector3i.BACK,Vector3i.LEFT,Vector3i.RIGHT]:
		var other := cell + offset
		if layer.cells.has(other): continue # authored faces are emitted by _block
		var id := layer.at(other)
		if id.is_empty():
			if not cut_top or offset.y != 0 or layer.exposed(Voxels.column(other)): continue
			id = "soil"
		_face(cell, offset, -Vector3(offset), id, cut_top and offset.y == 0, false)


func _block(cell: Vector3i, id: String) -> void:
	for offset: Vector3i in [Vector3i.DOWN,Vector3i.UP,Vector3i.FORWARD,Vector3i.BACK,Vector3i.LEFT,Vector3i.RIGHT]:
		var other := cell + offset
		if not layer.at(other).is_empty():
			if layer.cells.has(other) or offset.y != 0 or cell.y < layer.top(Voxels.column(cell)): continue
		var plinth := cell.y == layer.top(Voxels.column(cell))+1 and not layer.exposed(Voxels.column(cell))
		_face(cell,offset,Vector3(offset),id,false,plinth and offset.y == 0)


func _face(cell: Vector3i, side: Vector3i, normal: Vector3, id: String, rim: bool, plinth: bool) -> void:
	var center := Vector3(cell)+Vector3.ONE*.5+Vector3(side)*.5
	var up := Vector3.FORWARD if side.y else Vector3.UP
	var right := normal.cross(up)
	var corners := [center-(right+up)*.5,center+(right-up)*.5,center+(right+up)*.5,center+(up-right)*.5]
	if rim or plinth:
		for index in range(2 if rim else 0,4 if rim else 2):
			var p: Vector3 = corners[index]
			var h := Geo.floor_at(Vector2(p.x,p.z))
			p.y = maxf(cell.y,h) if rim else minf(p.y,h-.03)
			corners[index] = p
	var kind := Vector2(Voxels.BLOCKS.find(id),0.)
	for i in [0,1,2,0,2,3]:
		_vertices.append(corners[i] - _origin)
		_normals.append(normal)
		_types.append(kind)
