extends RefCounted

const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const TERRAIN_MASK := 1
const SKIN_MOTION_MARGIN := 0.32

static func pick(camera: Camera3D, pointer: Vector2, candidates: Array[Enemy], excluded: RID) -> Enemy:
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not pointer.is_finite():
		return null
	if not camera.get_viewport().get_visible_rect().has_point(pointer):
		return null
	var origin := camera.project_position(pointer, camera.near)
	var end := camera.project_position(pointer, camera.far)
	var direction := origin.direction_to(end)
	var world := camera.get_world_3d()
	var query := PhysicsRayQueryParameters3D.create(origin, end, TERRAIN_MASK)
	if excluded.is_valid():
		query.exclude = [excluded]
	var wall := world.direct_space_state.intersect_ray(query)
	var closest := origin.distance_to(wall.get("position", end))
	var selected: Enemy
	for foe: Enemy in candidates:
		if not is_instance_valid(foe) or foe.is_queued_for_deletion() or foe.health <= 0:
			continue
		if not is_instance_valid(foe.body) or not foe.body.is_visible_in_tree() or foe.get_world_3d() != world:
			continue
		var depth := _body_hit(foe.body, origin, direction, closest, camera.cull_mask)
		if depth < closest:
			closest = depth
			selected = foe
	return selected

static func _body_hit(node: Node, origin: Vector3, direction: Vector3, depth: float, layers: int) -> float:
	if node is Node3D and not node.is_visible_in_tree():
		return depth
	if node is MeshInstance3D and node.mesh != null and (node.layers & layers) != 0:
		depth = _mesh_hit(node, origin, direction, depth)
	for child: Node in node.get_children():
		depth = _body_hit(child, origin, direction, depth, layers)
	return depth

static func _mesh_hit(instance: MeshInstance3D, origin: Vector3, direction: Vector3, depth: float) -> float:
	var transform := instance.global_transform
	if is_zero_approx(transform.basis.determinant()):
		return depth
	var inverse := transform.affine_inverse()
	var start := inverse * origin
	var end := inverse * (origin + direction * depth)
	var mesh := instance.mesh
	var bounds := mesh.get_aabb()
	if instance.skin != null:
		bounds = bounds.grow(SKIN_MOTION_MARGIN)
	if bounds.intersects_segment(start, end) == null:
		return depth
	if instance.skin != null and DisplayServer.get_name() != "headless" and instance.get_node_or_null(instance.skeleton) is Skeleton3D:
		var posed := instance.bake_mesh_from_current_skeleton_pose()
		if posed != null:
			mesh = posed
	var triangles := mesh.generate_triangle_mesh()
	if triangles == null:
		return depth
	var contact := triangles.intersect_segment(start, end)
	if contact.is_empty():
		return depth
	var world_point: Vector3 = transform * contact.position
	return clampf((world_point - origin).dot(direction), 0.0, depth)

static func make_marker(parent: Node3D) -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	marker.name = "EnemySelection"
	_set_ring(marker, 0.425, 0.505, Color("d97c5f"))
	var inset := MeshInstance3D.new()
	_set_ring(inset, 0.356, 0.385, Color("f2c581"))
	inset.position.y = 0.006
	marker.add_child(inset)
	marker.hide()
	parent.add_child(marker)
	return marker

static func _set_ring(instance: MeshInstance3D, inner: float, outer: float, tint: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 32
	ring.ring_segments = 6
	instance.mesh = ring
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = tint
	instance.material_override = ink
