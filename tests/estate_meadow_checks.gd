extends SceneTree

const Stream := preload("res://games/princess/estate_stream.gd")
const Meadow := preload("res://games/princess/estate_meadow.gd")
const Geo := Meadow.Geo

func _initialize() -> void:
	create_timer(30.0).timeout.connect(func(): quit(1))
	_check.call_deferred()

func _check() -> void:
	var stream := Stream.new()
	root.add_child(stream)
	var field := Meadow.new()
	stream.add_child(field)
	var start := Vector2(62,-770)
	# Cross two tile borders, including a negative Z tile.
	var tiles := {}
	for key: Vector2i in [Vector2i(0,-7),Vector2i(0,-6),Vector2i(1,-7),Vector2i(1,-6)]:
		var tile := MeshInstance3D.new()
		tile.mesh = stream._mesh(key)
		stream.add_child(tile)
		tiles[key] = tile
	var bends := [{"a":Vector2(-7,-5),"b":Vector2(7,5),"width":3.2},
		{"a":Vector2(0,-10),"b":Vector2(0,10),"width":4.0}]
	var mask := Meadow.road_mask(bends,Rect2(-10,-10,20,20))
	assert(mask.get_pixel(10,10).r>.95 and mask.get_pixel(4,6).r>.95)
	assert(mask.get_pixel(10,1).r>.95 and mask.get_pixel(3,16).r==0.)
	field.follow(start,tiles,Stream.TILE,Stream.STEPS)
	var details := field.get_node("FloweringGrass") as MultiMeshInstance3D
	assert(details.multimesh.visible_instance_count > 0)
	assert(field.multimesh.visible_instance_count > details.multimesh.visible_instance_count)
	var geometry := details.multimesh.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = geometry[Mesh.ARRAY_TEX_UV]
	var roots: PackedVector2Array = geometry[Mesh.ARRAY_TEX_UV2]
	var grass := {}
	var flowers := {}
	for i in uv.size():
		assert(roots[i].abs().x<=Geo.CELL*.5 and roots[i].abs().y<=Geo.CELL*.5)
		if uv[i].x > 5.5: flowers[roots[i]] = true
		elif uv[i].x < .5: grass[roots[i]] = true
	assert(grass.size() == Meadow.DENSE_ROWS*Meadow.DENSE_ROWS)
	assert(flowers.size() == Meadow.BLOOM_ROWS*Meadow.BLOOM_ROWS)
	var moved := start + Vector2(.2,.1)
	field.follow(moved,tiles,Stream.TILE,Stream.STEPS)
	assert(field.material_override.get_shader_parameter("footsteps") == moved)
	var road := Vector2i(Geo.HUNT_ROAD[2]/Geo.CELL)
	assert(field._corners[road].y == 0.)
	field.follow(Vector2(126,-768),tiles,Stream.TILE,Stream.STEPS)
	assert(field._samples.size() == 4)
	for key: Vector2i in field._corners:
		var at := Vector2(key)*Geo.CELL
		assert(absf(field._corners[key].x-Geo.floor_at(at)) < .002)
	assert(not field._open(null,Geo.CAMPS[0],6.,0.))
	assert(not field._open(null,Geo.CASTLE_ISLAND,16.5,0.))
	assert(not field._open(null,Geo.LAKE_COVE,Geo.LAKE_LEVEL,0.))
	field.follow(Vector2(-600,-700),tiles,Stream.TILE,Stream.STEPS)
	assert(details.multimesh.visible_instance_count == 0 and field.multimesh.visible_instance_count == 0)
	field.follow(start,tiles,Stream.TILE,Stream.STEPS)
	assert(details.multimesh.visible_instance_count > 0)
	stream.free()
	print("ESTATE_MEADOW_OK clumps_per_cell=",grass.size()," bloom_candidates=",flowers.size())
	quit()
