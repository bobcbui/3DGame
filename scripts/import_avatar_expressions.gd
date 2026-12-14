@tool
extends EditorScenePostImport
## VRM 0.x stores the artist's shape names on primitives instead of the glTF mesh.
## Keep just the expressions animated by the game in the imported scene.
const EXPRESSIONS := {
	"Blink": "_Fcl_EYE_Close", "EyesWide": "_Fcl_EYE_Surprised",
	"BrowLift": "_Fcl_BRW_Surprised", "BrowKnit": "_Fcl_BRW_Angry",
}

func _post_import(scene: Node) -> Object:
	var file := FileAccess.open(get_source_file(), FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	if file.get_32() != 0x4e4f534a:
		push_error("Expected a glTF JSON chunk in " + get_source_file())
		return scene
	var document: Dictionary = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	var indices: Array[int] = []
	for mesh: Dictionary in document.meshes:
		var names: Array = mesh.primitives[0].get("extras", {}).get("targetNames", [])
		if names.is_empty():
			continue
		for suffix: String in EXPRESSIONS.values():
			for i in names.size():
				if String(names[i]).ends_with(suffix):
					indices.append(i)
					break
		break
	if indices.size() != EXPRESSIONS.size():
		push_error("Missing facial pose in " + get_source_file())
		return scene
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var original := part.mesh as ArrayMesh
		if not original or original.get_blend_shape_count() == 0:
			continue
		var face := ArrayMesh.new()
		face.resource_name = original.resource_name
		face.blend_shape_mode = original.blend_shape_mode
		for label: String in EXPRESSIONS:
			face.add_blend_shape(label)
		for i in original.get_surface_count():
			var shapes := original.surface_get_blend_shape_arrays(i)
			var selected: Array[Array] = []
			for index in indices:
				selected.append(shapes[index])
			var flags := original.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			face.add_surface_from_arrays(original.surface_get_primitive_type(i), original.surface_get_arrays(i), selected, {}, flags)
			face.surface_set_material(i, original.surface_get_material(i))
			face.surface_set_name(i, original.surface_get_name(i))
		part.mesh = face
	if OS.get_environment("MORPH_IMPORT_SOURCE_MESH") != "1":
		_apply_character_detail(scene)
	return scene

func _apply_character_detail(scene: Node) -> void:
	var name := get_source_file().get_file().get_basename()
	var bank_path := "res://tests/blender/character_detail/" + name + ".res"
	if not ResourceLoader.exists(bank_path): return
	var bank := ResourceLoader.load(bank_path, "MeshLibrary", ResourceLoader.CACHE_MODE_IGNORE) as MeshLibrary
	if bank.get_meta("source_sha256", "") != FileAccess.get_sha256(get_source_file()):
		push_warning(name + " changed. Rebuild the character detail bake to update its close-up meshes.")
		return
	for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		var slot := bank.find_item_by_name(part.name)
		assert(slot >= 0, str(part.name))
		var original := part.mesh as ArrayMesh
		# Embed a material-bound copy in the imported scene. The offline mesh
		# library is excluded from exports and never loaded by a running game.
		var mesh := bank.get_item_mesh(slot).duplicate() as ArrayMesh
		assert(mesh.get_surface_count() == original.get_surface_count())
		assert(mesh.get_blend_shape_count() == original.get_blend_shape_count())
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i,original.surface_get_material(i))
		part.mesh = mesh
