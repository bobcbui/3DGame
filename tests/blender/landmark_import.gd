@tool
extends EditorScenePostImport

func _post_import(scene: Node) -> Object:
	# glTF stores our paint in linear COLOR_0, including the first primitive of each mesh.
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var paint := part.mesh.surface_get_material(i) as StandardMaterial3D
			if paint != null and part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				paint.vertex_color_use_as_albedo = true
				paint.vertex_color_is_srgb = false
	return scene

