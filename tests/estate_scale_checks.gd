extends SceneTree
## Regression checks in world metres. Run with --headless --script res://tests/estate_scale_checks.gd.
const World := preload("res://games/princess/princess_world.gd")
const Land := World.Landmark
const Rocks := preload("res://games/princess/estate_outcrop.gd")
const Marsh := preload("res://games/princess/estate_wetlands.gd")
const Country := preload("res://games/princess/estate_country.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	var yard := Node3D.new()
	world.add_child(yard)
	for key: String in Land.SHELLS:
		var asset := load("res://games/princess/assets/%s.glb" % key) as PackedScene
		var house := Land.building(world,yard,asset,Vector3.ZERO,.6,.48)
		# The plank courses in the Blender recipes are 2.22 m tall.
		assert(2.22 * house.scale.y >= 2.32)
		var collider := house.find_children("*","CollisionShape3D",true,false)[0] as CollisionShape3D
		var box := collider.shape as BoxShape3D
		assert(box.size.is_equal_approx(Land.SHELLS[key]))
		assert(collider.global_basis.get_scale().is_equal_approx(house.scale))
		assert(collider.global_position.y - box.size.y*house.scale.y*.5 <= .001)
		house.free()
	var label := Land.waymarker(world,yard,Vector3.ZERO,.3,"里程碑",Color.WHITE,24.)
	var sign := yard.get_child(0) as Node3D
	var highest := -INF
	for part: MeshInstance3D in sign.find_children("*","MeshInstance3D",true,false):
		var bounds := part.global_transform * part.get_aabb()
		highest = maxf(highest,bounds.end.y)
	assert(highest > 2.80 and highest < 2.95 and label.position.y > highest)
	for form in [Rocks.Form.RIDGE, Rocks.Form.STACKS]:
		var mesh := Rocks.mesh(world.models,form)
		var bounds := mesh.get_aabb()
		assert(bounds.position.y < 0.0 and bounds.end.y > 6.0)
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			assert(vertex.is_finite() and absf(vertex.x) > 1.0)
		assert(Rocks.mesh(world.models,form) == mesh)
	for plot: Array in Country.Plan.data.plots:
		assert(Country._plot_center(plot).distance_to(Atlas.position_of(int(plot[0]))) < 85.)
	var site := Atlas.position_of(78)
	Marsh._pavilion(world,yard,site)
	var bridge := yard.get_node("LakeFogTimberBoardwalk") as Node3D
	var shapes := bridge.find_children("*","CollisionShape3D",true,false)
	assert(shapes.size() == 3)
	for part: CollisionShape3D in shapes:
		assert(part.global_basis.get_scale().is_equal_approx(Vector3.ONE))
		var box := part.shape as BoxShape3D
		if box.size.y > .3:
			assert(is_equal_approx(box.size.y,1.10) and absf(part.get_parent().position.z)>1.45)
		else:
			assert(is_equal_approx(box.size.x,16.8))
	print("ESTATE_SCALE_OK shells=",Land.SHELLS.size()," sign=",highest," plots=",Country.Plan.data.plots.size()," rail=1.10")
	world.free()
	quit()
