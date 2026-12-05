extends SceneTree

const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const PATH := "res://games/cultivation/assets/models/landscape.res"

func _initialize() -> void:
	var library := load(PATH) as MeshLibrary
	for model in Field.Model.values():
		for variant in Field.VARIANTS:
			var mesh := Field.source_mesh(model, variant)
			var bake := ImporterMesh.new()
			for i in mesh.get_surface_count():
				bake.add_surface(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i), [], {}, mesh.surface_get_material(i))
			bake.generate_lods(35.0, 0.2, [])
			var result := bake.get_mesh()
			result.resource_name = mesh.resource_name
			library.set_item_mesh(model * Field.VARIANTS + variant, result)
	var error := ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS)
	print("FIELD_TREES_BAKED ", error)
	quit(error)

