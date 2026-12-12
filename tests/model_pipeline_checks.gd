extends SceneTree

const Models := preload("res://engine/geometry/model_pipeline.gd")
const Materials := Models.Surfaces
const Recipe := Models.Recipe
const Kind := Recipe.Kind

func _initialize() -> void:
	var models := Models.new(2)
	var fallback := BoxMesh.new()
	var bounds := AABB(-Vector3.ONE, Vector3.ONE * 2)
	var field := {"op":"union", "children":[{"op":"sphere", "radius":.48}]}
	var sphere := models.resolve(field, bounds, .14, fallback)
	assert(sphere is ArrayMesh and sphere != fallback)
	assert(models.resolve(field.duplicate(true), bounds, .14) == sphere)
	field.children[0].radius = .72
	var larger := models.resolve(field, bounds, .14)
	assert(larger.get_aabb().size.x > sphere.get_aabb().size.x)
	field.children[0].radius = .48
	assert(models.resolve(field, bounds, .14) == sphere)
	assert(models.resolve(field, bounds, .0001, fallback) == fallback)
	assert(models.resolve(field, AABB(), .14, fallback) == fallback)
	assert(models.resolve({}, bounds, .14, fallback) == fallback)
	assert(models.resolve({}, bounds, .14) == null)
	assert(models.resolve(field, bounds, .12) != sphere)
	assert(models.resolve(field, bounds, .14) != sphere) # oldest entry evicted
	var path := [Vector3.LEFT * .4, Vector3.UP * .15, Vector3.RIGHT * .4]
	var tube := Models.CurveSweep.field(path, func(_t: float): return Vector2(.1, .08), Vector3.BACK)
	assert(tube.spine.size() == 25 and tube.bounds.has_point(path[1]))
	var cpu := Models.new(0, false)
	assert(cpu.resolve(tube, bounds, .08).get_surface_count() == 1)
	assert(models.resolve(tube, bounds, .08).get_surface_count() == 1)
	var parent := Node3D.new()
	var a := models.place(parent, "Solid", sphere, Materials.painted(), Vector3.RIGHT, true)
	var b := models.place(parent, "Visual", sphere, Materials.painted(), Vector3.LEFT)
	assert(a.get_parent() is StaticBody3D and a.get_parent().position == Vector3.RIGHT)
	assert(a.get_parent().get_child(0).shape.get_faces().size() == sphere.get_faces().size())
	assert(b.get_parent() == parent and b.position == Vector3.LEFT)
	assert(a.mesh == b.mesh and a.material_override != b.material_override)
	_check_terrain(models, fallback)
	_check_routing(models, parent, fallback)
	parent.free()
	print("MODEL_PIPELINE_OK")
	quit()


func _check_routing(models: Models, parent: Node3D, fallback: Mesh) -> void:
	var recipe := Recipe.new()
	recipe.mesh = fallback
	recipe.field = {"op":"difference", "children":[
		{"op":"box", "size":Vector3(1.5, 1.5, 1.5)},
		{"op":"ellipsoid", "radii":Vector3(.34, .45, 1.6)}]}
	recipe.bounds = AABB(-Vector3.ONE, Vector3.ONE * 2)
	recipe.solid = true
	var field_mesh: Mesh
	for kind in [Kind.BUILDING, Kind.TERRAIN, Kind.CAVE, Kind.ROCK]:
		recipe.kind = kind
		var solid := models.spawn(parent, str(kind), recipe) as MeshInstance3D
		assert(solid.get_parent() is StaticBody3D and solid.mesh is ArrayMesh)
		if not field_mesh: field_mesh = solid.mesh
		assert(solid.mesh == field_mesh)
	for kind in [Kind.CHARACTER, Kind.VEHICLE, Kind.WEAPON, Kind.INTERACTIVE]:
		recipe.kind = kind
		var movable := models.spawn(parent, str(kind), recipe) as MeshInstance3D
		assert(movable.get_parent() == parent and movable.mesh == fallback)
	for kind in [Kind.SCAN, Kind.DISTANT_BUILDING, Kind.COMPLEX_LANDSCAPE, Kind.STATIC_DECORATION]:
		recipe.kind = kind
		recipe.scan_path = "user://no-such-tile.splat"
		var visual := models.spawn(parent, str(kind), recipe) as MeshInstance3D
		assert(recipe.preferred() == Recipe.Backend.GAUSSIAN)
		assert(visual.get_parent() == parent and visual.mesh == fallback)


func _check_terrain(models: Models, fallback: Mesh) -> void:
	var field := Models.Terrain.field(PackedFloat32Array([0, 1, 1, 0]), Vector2i(2, 2), 1.0)
	var other := Models.Terrain.field(PackedFloat32Array([1, 2, 0, 1]), Vector2i(2, 2), 1.0, Vector3.RIGHT)
	# A saddle distinguishes triangular interpolation from bilinear filtering.
	assert(is_zero_approx(Models.SDF.distance(field, Vector3(.5, 1, .5))))
	assert(is_zero_approx(Models.SDF.distance(field, Vector3(.75, .5, .75))))
	for j in 17:
		var point := Vector3(1, .25, j / 16.0)
		assert(is_equal_approx(Models.SDF.distance(field, point), Models.SDF.distance(other, point)))
	var chamber := {"op":"difference", "children":[field, {"op":"sphere", "radius":.15,
		"offset":Vector3(.5,.3,.5)}]}
	assert(Models.SDF.distance(chamber, Vector3(.5,.3,.5)) > 0.0)
	assert(Models.SDF.distance(chamber, Vector3(.5,.6,.5)) < 0.0)
	assert(Models.Terrain.cavity(.3, .15, .45, .15) < 0.0)
	assert(Models.Terrain.cavity(.6, .15, .45, .15) > 0.0)
	var bounds := AABB(Vector3(0,-.1,0), Vector3(1,1.2,1))
	assert(models.resolve(chamber, bounds, .05, fallback) is ArrayMesh)
	field.samples = PackedFloat32Array([1,2])
	assert(models.resolve(chamber, bounds, .05, fallback) == fallback)
