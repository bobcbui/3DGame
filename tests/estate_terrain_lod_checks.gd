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
	var point := Vector2(key*Stream.TILE)+Vector2.ONE*8
	var remote := Vector3(point.x,0,point.y)
	var distance := point+Vector2.RIGHT*Stream.TILE*8
	stream.plan(distance)
	stream._load(key)
	assert(stream.tiles[key].has_meta(Stream.SKYLINE))
	stream.remote_floors([remote])
	stream.plan(distance)
	assert(key in stream.queue)
	stream._load(key)
	assert(stream.tiles[key].has_node("Floor"))
	assert(not stream.tiles[key].has_meta(Stream.SKYLINE))
	assert(stream.tiles[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==full[Mesh.ARRAY_VERTEX])
	stream.free()
	print("TERRAIN_LOD_OK full=",Stream._walking.coords.size()," distant=",vertices.size(),
		" samples=",Stream._walking.taps.size(),"/",Stream._skyline.taps.size()," rim=",rim.size())
	quit()
