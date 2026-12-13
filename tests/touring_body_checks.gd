extends SceneTree
const Touring := preload("res://engine/vehicles/touring_body.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const Model := preload("res://games/harbor/assets/models/car.scn")

func _initialize() -> void:
	_test.call_deferred()

func _test() -> void:
	assert(Car.BODY_SCENE == Model)
	var visual := Touring.new()
	root.add_child(visual)
	visual.mount_body(Model, Color.TEAL)
	assert(visual.collision_layer == 0 and visual.collision_mask == 0)
	assert(visual.find_children("*", "CollisionShape3D", true, false).is_empty())
	assert(visual.find_children("*", "SpotLight3D", true, false).is_empty())
	assert(visual.find_children("*", "CPUParticles3D", true, false).is_empty())
	assert(not visual.is_in_group("harbor_headlight_vehicles"))
	var managed := Car.new()
	root.add_child(managed)
	managed.build(Color.CORAL)
	assert(managed.collision_layer == Car.BODY_LAYER and managed.collision_mask == 1 | Car.Harbor.DRIVING_LIMIT | Car.BODY_LAYER)
	assert(managed.is_in_group("harbor_headlight_vehicles"))
	assert(managed.find_children("*", "CollisionShape3D", true, false).size() == 1)
	assert(managed._headlights.size() == 2 and is_instance_valid(managed._smoke))
	managed.set_environment_night(1.0, 2.0)
	assert(managed._headlights[0].visible)
	for model: Touring in [visual,managed]:
		assert(model.front_wheels.size()==2 and model.rollers.size()==4 and model.brake_lamps.size()==2)
		assert(not model._windows.is_empty() and not model._cabin_occupied)
	var body1 := visual.get_node("CarBody/Geometry") as MeshInstance3D
	var body2 := managed.get_node("CarBody/Geometry") as MeshInstance3D
	assert(body1.mesh == body2.mesh)
	var paints:=0
	for i in body1.mesh.get_surface_count():
		if body1.mesh.surface_get_material(i).resource_name == "BodyPaint":
			paints+=1
			assert(body1.get_active_material(i).albedo_color == Color.TEAL)
			assert(body2.get_active_material(i).albedo_color == Color.CORAL)
	assert(paints > 0)
	assert(visual._windows[0] != managed._windows[0])
	visual.show_occupants(true)
	assert(visual._windows[0].transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert(managed._windows[0].transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	managed.show_occupants(true)
	visual.show_occupants(false)
	assert(managed._windows[0].transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
	assert(visual._windows[0].transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	var before := visual.rollers[0].basis
	visual.step_wheels(.1,3.,-.39)
	assert(is_equal_approx(visual.front_wheels[0].rotation.y,-.39))
	assert(not before.is_equal_approx(visual.rollers[0].basis))
	visual.step_wheels(.1,-3.,.39)
	assert(before.is_equal_approx(visual.rollers[0].basis))
	managed.step_wheels(.1,3.,.45)
	assert(is_equal_approx(managed.front_wheels[0].rotation.y,.45))
	print("TOURING_BODY_OK shared_mesh=1 isolated_paint=",paints," windows=",visual._windows.size()," wheels=",visual.rollers.size()," collision_shapes=0/1 lamps=0/2")
	managed.free()
	visual.free()
	quit()
