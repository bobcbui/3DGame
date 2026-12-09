extends RefCounted
## Render the player's torso and legs on the same rig that drives world movement.

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Arms := preload("res://games/shooter/shooter_first_person_arms.gd")

static func mount(avatar: Avatar, arms_only := false) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var chest := avatar.skeleton.find_bone("J_Bip_C_UpperChest")
	var neckline := avatar.skeleton.get_bone_global_rest(chest).origin.y + 0.055
	for part: Dictionary in avatar.sources:
		_mount_piece(part.node, part.roles, avatar.skeleton, neckline, meshes, arms_only)
	for slot: String in ["top", "pants", "shoes", "original"]:
		var piece := avatar.wardrobe_nodes.get(slot) as MeshInstance3D
		if is_instance_valid(piece):
			var roles := []
			roles.resize(piece.mesh.get_surface_count())
			roles.fill("")
			_mount_piece(piece, roles, avatar.skeleton, neckline, meshes, arms_only)
	return meshes

static func _mount_piece(source: MeshInstance3D, roles: Array, skeleton: Skeleton3D, neckline: float,
		meshes: Array[MeshInstance3D], arms_only: bool) -> void:
	if source.skin == null:
		return
	var arm_binds := Arms.skin_arm_binds(source.skin, skeleton)
	var lower := _body_mesh(source, roles, neckline, arm_binds, arms_only)
	if lower.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = "FirstPersonLowerBody"
	instance.mesh = lower
	instance.skin = source.skin
	instance.skeleton = source.skeleton
	instance.transform = source.transform
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = source.extra_cull_margin
	instance.set_meta("item_id", source.get_meta("item_id", ""))
	source.get_parent().add_child(instance, true)
	meshes.append(instance)

static func _body_mesh(piece: MeshInstance3D, roles: Array, neckline: float, arm_binds: PackedByteArray, arms_only: bool) -> ArrayMesh:
	var source := piece.mesh as ArrayMesh
	var lower := ArrayMesh.new()
	for surface in source.get_surface_count():
		if "_HAIR" in roles[surface]:
			continue
		var arrays := source.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
			continue
		var body_vertices := _visible_vertices(arrays, neckline, arm_binds, arms_only)
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var indices := PackedInt32Array()
		for face in range(0, faces.size(), 3):
			var a := faces[face]
			var b := faces[face + 1]
			var c := faces[face + 2]
			if body_vertices[a] and body_vertices[b] and body_vertices[c]:
				indices.append(a)
				indices.append(b)
				indices.append(c)
		if indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = indices
		var flags := source.surface_get_format(surface) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		lower.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		lower.surface_set_material(lower.get_surface_count() - 1, piece.get_active_material(surface))
	return lower

static func _visible_vertices(arrays: Array, neckline: float, arm_binds: PackedByteArray, arms_only: bool) -> PackedByteArray:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var influences := int(weights.size() / vertices.size())
	var visible := PackedByteArray()
	visible.resize(vertices.size())
	for vertex in vertices.size():
		if vertices[vertex].y > neckline:
			continue
		var arm_weight := 0.0
		for offset in influences:
			var index := vertex * influences + offset
			arm_weight += weights[index] * arm_binds[bones[index]]
		visible[vertex] = int(arm_weight>=.05 if arms_only else arm_weight<.05)
	return visible
