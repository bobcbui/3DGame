extends SceneTree

const Models := preload("res://engine/geometry/model_pipeline.gd")
const Materials := Models.Surfaces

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
	parent.free()
	print("MODEL_PIPELINE_OK")
	quit()
