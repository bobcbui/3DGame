extends RefCounted
## One instance per game session. Geometry is immutable after construction.
## A supplied mesh retains its UVs, blend shapes and skinning data on fallback.

const Recipe := preload("res://engine/geometry/model_recipe.gd")
const GaussianView := preload("res://engine/gaussian/gaussian_view.gd")
const SDF := preload("res://engine/geometry/sdf_mesher.gd")
const Terrain := preload("res://engine/geometry/terrain_field.gd")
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


## One game-facing dispatch point. A scene can carry its own skeleton, scripts
## and authored collision. A missing optional scan never removes that fallback.
func spawn(parent: Node3D, label: String, recipe: Recipe, origin := Vector3.ZERO) -> Node3D:
	var selected := recipe.preferred()
	if selected == Recipe.Backend.GAUSSIAN:
		var source := recipe.scan_source()
		var cloud := GaussianView.Cloud.read(source) as GaussianView.Cloud if not source.is_empty() else null
		if cloud != null:
			var view := GaussianView.new()
			view.name = label
			view.position = origin
			view.configure(cloud)
			parent.add_child(view)
			return view
	var mesh := recipe.mesh
	if selected == Recipe.Backend.SDF:
		mesh = resolve(recipe.field, recipe.bounds, recipe.step, mesh)
	if mesh:
		var static_collision := recipe.solid and selected == Recipe.Backend.SDF
		return place(parent, label, mesh, recipe.material, origin, static_collision)
	if recipe.scene:
		return instantiate_scene(parent, recipe.scene, origin, 0.0, 1.0, label)
	return null


static func instantiate_scene(parent: Node3D, asset: PackedScene, point: Vector3,
		yaw := 0.0, size := 1.0, label := "") -> Node3D:
	var node := asset.instantiate()
	if not node is Node3D:
		if node: node.free()
		return null
	var model := node as Node3D
	if not label.is_empty(): model.name = label
	model.position = point
	model.rotation.y = yaw
	model.scale = Vector3.ONE * size
	parent.add_child(model)
	return model
