extends SceneTree
const Terrain := preload("res://games/sdf/island_terrain.gd")
const Meadow := preload("res://games/sdf/island_meadow.gd")

func _initialize() -> void:
	create_timer(30.0).timeout.connect(func(): quit(1))
	_check.call_deferred()

func _check() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var field := Terrain.new(108071)
	var other := Terrain.new(108072)
	var copy := Terrain.new(108071)
	assert(field.height_at(-14.5,7.3) == copy.height_at(-14.5,7.3))
	assert(absf(field.height_at(-14.5,7.3)-other.height_at(-14.5,7.3)) > 0.01)
	field.build_surface(host)
	var disks: Array[Vector3] = [Vector3(-4.1, 15.2, 1.8)]
	var blades := 0
	var flowers := 0
	for patch: Dictionary in Meadow.scatter(field, disks):
		assert(patch.shades.size() == patch.frames.size())
		if patch.title == "Daisies": flowers += patch.frames.size()
		else: blades += patch.frames.size()
		for frame: Transform3D in patch.frames:
			var point := frame.origin
			assert(absf(point.y-field.height_at(point.x,point.z)) < 0.001)
			assert(point.y > field.sea_level+0.56 and Terrain.path_distance(point.x,point.z) >= -0.081)
			assert(Terrain.castle_distance(point.x,point.z) >= -0.001)
			assert(field.normal_at(point.x,point.z).y > 0.73)
			assert(Vector2(point.x,point.z).distance_to(Vector2(-4.1,15.2)) > 1.799)
	assert(blades > 9000 and flowers > 80)
	await physics_frame
	await physics_frame
	var space := host.get_world_3d().direct_space_state
	for row in 31:
		for col in 31:
			var pos := Vector3(col * 1.87 - 28,0,row * 1.83 - 27)
			var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP*12, pos - Vector3.UP*5)
			var hit := space.intersect_ray(query)
			assert(not hit.is_empty())
			assert(absf(hit.position.y - field.height_at(pos.x,pos.z)) < 0.002)
	var previous := Terrain.GATE_SILL
	for i in 190:
		var z := 3.2+i*0.1
		var surface := field.height_at(Terrain.path_center(z),z)
		assert(absf(surface-previous) < 0.07 and surface > field.sea_level)
		previous = surface
	host.free()
	print("ISLAND_TERRAIN_OK samples=961 tufts=",blades," flowers=",flowers)
	quit()
