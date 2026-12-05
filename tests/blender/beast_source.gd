extends RefCounted
## Read the Blender sculpt and adopt its animation pivots before packing the native game scene.

static func make(species: String, stage: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var path := stage.path_join(species + ".glb")
	assert(document.append_from_buffer(FileAccess.get_file_as_bytes(path), stage, state) == OK)
	var imported := document.generate_scene(state)
	var animal := imported.get_child(0) as Node3D
	imported.remove_child(animal)
	imported.free()
	# GLTFDocument imports the linear COLOR_0 stream, but runtime-generated
	# materials need vertex color enabled explicitly before saving a PackedScene.
	var coat := ShaderMaterial.new()
	if species == "golem":
		coat.shader = preload("res://games/cultivation/assets/guardian_stone.gdshader")
		coat.set_shader_parameter("stone_paint", preload("res://games/cultivation/assets/yunling_limestone.webp"))
	else:
		coat.shader = preload("res://games/cultivation/assets/beast_coat.gdshader")
	for part: MeshInstance3D in animal.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i) as StandardMaterial3D
			paint.vertex_color_use_as_albedo = true
			if species == "golem" and paint.resource_name == "Runes":
				paint.emission_enabled = true
				paint.emission = Color("71ddda")
				paint.emission_energy_multiplier = 0.22
			if paint.resource_name == "Coat" or (species == "golem" and paint.resource_name == "Horn"):
				part.set_surface_override_material(i, coat)
	if species == "serpent":
		var link := animal.get_node("Tail")
		for i in range(1, 5):
			link = link.get_node("Next%d" % i)
			link.name = "Next"
	return animal
