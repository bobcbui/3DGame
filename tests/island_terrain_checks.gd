extends SceneTree
const Terrain := preload("res://games/princess/island/island_terrain.gd")
const Meadow := preload("res://games/princess/island/island_meadow.gd")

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
	_check_grades(field)
	_check_grades(other)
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
			assert(Terrain.courtyard_distance(point.x,point.z) >= -0.001)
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

func _check_grades(field: Terrain) -> void:
	var plots := 0
	var steep := 0
	for row in range(-96,97,2):
		for col in range(-96,97,2):
			var x := col*Terrain.STEP
			var z := row*Terrain.STEP
			var h := field.height_at(x,z)
			if Terrain.HOUSE.has_point(Vector2(x,z)):
				assert(is_equal_approx(h,Terrain.FOUNDATION))
			if h < .64 or Terrain.courtyard_distance(x,z)<0: continue
			assert(h < 3.5)
			var up := field.normal_at(x,z).y
			if Terrain.path_distance(x,z)<0:
				assert(up>cos(deg_to_rad(13.0)))
			else:
				plots += 1
				if up<cos(deg_to_rad(27.0)): steep += 1
	assert(plots>3000 and steep < plots*.05)
	assert(field.height_at(0,26)<field.sea_level)
