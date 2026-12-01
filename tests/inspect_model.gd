extends SceneTree

func _initialize() -> void:
	var scene = load("res://assets/characters/Victoria_Rubin.glb").instantiate()
	root.add_child(scene)
	inspect(scene)
	quit()

func inspect(node: Node) -> void:
	if node is MeshInstance3D:
		print(node.name, " bounds=", node.mesh.get_aabb(), " shapes=", node.mesh.get_blend_shape_count())
		print("SHAPES ", Array(range(node.mesh.get_blend_shape_count())).map(func(i): return node.mesh.get_blend_shape_name(i)))
		for i in node.mesh.get_surface_count():
			var m = node.mesh.surface_get_material(i)
			print("  ", i, " ", m.resource_name if m else "none", " tex=", m.albedo_texture != null if m is StandardMaterial3D else false)
	if node is Skeleton3D:
		print("HEAD ", node.get_bone_global_rest(node.find_bone("J_Bip_C_Head")))
	for c in node.get_children():
		inspect(c)
