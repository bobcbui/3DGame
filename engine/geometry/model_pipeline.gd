extends RefCounted
## One instance per game session. Geometry is immutable after construction.
## A supplied mesh retains its UVs, blend shapes and skinning data on fallback.

const SDF := preload("res://engine/geometry/sdf_mesher.gd")
const CurveSweep := preload("res://engine/geometry/curve_sweep.gd")
const Surfaces := preload("res://engine/rendering/surfaces.gd")

var _meshes: Dictionary[Array, Mesh] = {}
var _limit: int
var _use_native: bool


func _init(capacity := 32, use_native := true) -> void:
	_limit = maxi(0, capacity)
	_use_native = use_native


func resolve(field: Dictionary, bounds: AABB, step: float, fallback: Mesh = null) -> Mesh:
	if field.is_empty(): return fallback
	var key := [field, bounds, step]
	if _meshes.has(key): return _meshes[key]
	var mesh := SDF.build_mesh(field, bounds, step, _use_native)
	if mesh == null or mesh.get_surface_count() == 0: return fallback
	if _limit > 0:
		if _meshes.size() >= _limit: _meshes.erase(_meshes.keys()[0])
		# Recipes often reuse and modify a nested array for the next part.
		_meshes[key.duplicate(true)] = mesh
	return mesh


## Static scenery only. Keep the visual and collision in the same local frame.
## Animated characters and moving doors provide their own collision shapes.
func place(parent: Node3D, label: String, mesh: Mesh, material: Material,
		origin := Vector3.ZERO, solid := false) -> MeshInstance3D:
	if mesh == null or mesh.get_surface_count() == 0: return null
	var root := parent
	if solid:
		var faces := mesh.get_faces()
		if faces.is_empty(): return null
		var body := StaticBody3D.new()
		body.name = label + "Body"
		body.position = origin
		parent.add_child(body)
		var collision := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		collision.shape = shape
		body.add_child(collision)
		root = body
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = material
	instance.position = Vector3.ZERO if solid else origin
	root.add_child(instance)
	return instance
