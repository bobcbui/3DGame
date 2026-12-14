extends SceneTree

const Stream := preload("res://games/princess/estate_stream.gd")

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var stream := Stream.new()
	root.add_child(stream)
	var key := Vector2i(-4,-6)
	var full := stream._mesh(key).surface_get_arrays(0)
	var far := stream._mesh(key,true).surface_get_arrays(0)
	var vertices: PackedVector3Array = far[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = far[Mesh.ARRAY_INDEX]
	assert(vertices.size() < full[Mesh.ARRAY_VERTEX].size()/3.0)
	var area := 0.0
	for i in range(0,indices.size(),3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var c := vertices[indices[i+2]]
		var twice := (c-a).cross(b-a).y
		assert(twice>0.0)
		area += twice*.5
	assert(area==Stream.TILE*Stream.TILE)
	var rim := {}
	for i in vertices.size():
		var v := vertices[i]
		if v.x>0 and v.z>0 and v.x<Stream.TILE and v.z<Stream.TILE: continue
		var j := roundi(v.z/Stream.Survey.CELL)*(Stream.STEPS+1)+roundi(v.x/Stream.Survey.CELL)
		rim[j] = true
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV2]:
			assert(full[channel][j]==far[channel][i])
	assert(rim.size()==Stream.STEPS*4)
	_check_grove(stream,key,indices)
	var point := Vector2(key*Stream.TILE)+Vector2.ONE*8
	var remote := Vector3(point.x,0,point.y)
	var distance := point+Vector2.RIGHT*Stream.TILE*8
	stream.plan(distance)
	stream._load(key)
	assert(stream.tiles[key].has_meta(Stream.SKYLINE))
	var next := remote+Vector3.RIGHT*Stream.TILE*30
	var next_key := Stream.key_for(Vector2(next.x,next.z))
	stream.remote_floors([remote,next])
	stream.plan(distance)
	# The guests' centers must beat both neighborhoods and all host scenery,
	# including after movement re-ranks the queue.
	for step in 2:
		stream.plan(distance+Vector2.UP*Stream.TILE*step)
		var centers := stream.queue.slice(Stream.LANDING_TILES,Stream.LANDING_TILES+2)
		assert(key in centers and next_key in centers)
		for j in range(Stream.LANDING_TILES*3):
			assert(stream.needs_floor.has(stream.queue[j]))
	stream.follow(distance,true)
	assert(stream.landing_chunks_pending()==0)
	for j in 2: stream.follow(distance)
	assert(stream.tiles[key].has_node("Floor"))
	assert(stream.tiles[next_key].has_node("Floor"))
	assert(not stream.tiles[key].has_meta(Stream.SKYLINE))
	assert(stream.tiles[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==full[Mesh.ARRAY_VERTEX])
	_check_late_planting(stream)
	await _check_stream_pacing(stream,distance)
	stream.free()
	print("TERRAIN_LOD_OK full=",Stream._walking.coords.size()," distant=",vertices.size(),
		" samples=",Stream._walking.taps.size(),"/",Stream._skyline.taps.size()," rim=",rim.size())
	quit()

func _check_stream_pacing(stream: Stream, point: Vector2) -> void:
	stream.remote_floors([])
	stream.follow(point,true,true)
	stream.follow_player(point)
	var remaining := stream.queue.size()
	assert(remaining>0 and not stream.needs_floor.has(stream.queue.front()))
	for i in 6: stream.follow_player(point)
	assert(stream.queue.size()==remaining)
	# A guest arriving on the very same frame must still receive a floor.
	var visitor := point+Vector2(32*Stream.TILE,0)
	stream.remote_floors([Vector3(visitor.x,0,visitor.y)])
	stream.follow_player(point)
	assert(stream.tiles[Stream.key_for(visitor)].has_node("Floor"))
	stream.remote_floors([])
	stream.plan(point)
	var pending := stream.queue.size()
	var key:=stream.queue.front() as Vector2i
	for i in 64:
		await process_frame
		stream.follow_player(point)
		if stream.queue.size()<pending: break
	assert(stream.queue.size()<pending)
	var phased: Array=stream.tiles[key].mesh.surface_get_arrays(0)
	var reference:=stream._mesh(key).surface_get_arrays(0)
	assert(phased[Mesh.ARRAY_VERTEX]==reference[Mesh.ARRAY_VERTEX])
	assert(phased[Mesh.ARRAY_NORMAL]==reference[Mesh.ARRAY_NORMAL])

func _check_grove(stream: Stream,key: Vector2i,base_indices: PackedInt32Array) -> void:
	# Repeated splits in one cell, a seam cell and an exact diagonal. A fresh
	# landscape must not inherit this tile's per-instance triangle indices.
	var roots := PackedVector3Array([Vector3(18,40,19),Vector3(26,58,19),
		Vector3(21,37,25),Vector3(6,52,8),Vector3(40,61,40)])
	var planted := stream._mesh(key,true,roots).surface_get_arrays(0)
	var v: PackedVector3Array = planted[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = planted[Mesh.ARRAY_INDEX]
	assert(v.size()==Stream._skyline.coords.size()+roots.size())
	assert(indices.size()==base_indices.size()+roots.size()*6)
	for i in roots.size():
		var pin := v[Stream._skyline.coords.size()+i]
		assert(pin.distance_to(roots[i])<.04)
	var area := 0.0
	for i in range(0,indices.size(),3):
		var a := v[indices[i]]
		var b := v[indices[i+1]]
		var c := v[indices[i+2]]
		var twice := (c-a).cross(b-a).y
		assert(twice>0.0)
		area += twice*.5
	assert(is_equal_approx(area,float(Stream.TILE*Stream.TILE)))
	assert(stream._mesh(key,true).surface_get_arrays(0)[Mesh.ARRAY_INDEX]==base_indices)

func _check_late_planting(stream: Stream) -> void:
	# Enter the forest radius after the bare surface has already been uploaded.
	# Read the actual rerendered triangles, independent of GPU instancing.
	var point := Vector2(48,-1900)
	var key := Stream.key_for(point)
	stream.plan(point+Vector2.RIGHT*Stream.TILE*8)
	stream._load(key)
	var tile: MeshInstance3D = stream.tiles[key]
	assert(tile.has_meta(Stream.SKYLINE) and not tile.has_node("Decoration"))
	stream.plan(point+Vector2.RIGHT*Stream.TILE*5)
	stream._load(key)
	assert(tile.has_meta(Stream.SKYLINE) and tile.has_node("Decoration"))
	var roots := PackedVector3Array()
	var probe := MeshInstance3D.new()
	stream._decorate(probe,key,true,roots)
	probe.free()
	assert(not roots.is_empty())
	var arrays := tile.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert(v.size()<=Stream._skyline.coords.size()+roots.size())
	for tree in roots:
		var gap := INF
		for j in range(0,ids.size(),3):
			var hit = Geometry3D.ray_intersects_triangle(tree+Vector3.UP*100.0,
				Vector3.DOWN,v[ids[j]],v[ids[j+1]],v[ids[j+2]])
			if hit != null:
				gap = absf(tree.y-hit.y)
				break
		assert(gap<=.041,"Unsupported tree at %s, gap %s m" % [tree,gap])
