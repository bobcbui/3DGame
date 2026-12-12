extends "res://tests/blender/character_detail/exchange.gd"
## Export face skin and foreground locks from post-import game meshes. Reuse the
## existing binary exchange for vertex, UV, skin and expression attributes.

const MODELS := ["Victoria_Rubin", "Sendagaya_Shino", "Rosewatch_Adventurer"]
const DESTINATION := "res://engine/character/portrait_sculpt.res"
var fringe := {}
var profiles := {}

func run() -> void:
	folder = "res://build/portrait/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	baking = "--install" in OS.get_cmdline_user_args()
	var bank := MeshLibrary.new()
	if baking:
		records = JSON.parse_string(FileAccess.get_file_as_string(folder + "refined.json"))
	stream = FileAccess.open(folder + ("refined.bin" if baking else "source.bin"), FileAccess.READ if baking else FileAccess.WRITE)
	for model: String in MODELS:
		var scene := (load("res://assets/characters/" + model + ".glb") as PackedScene).instantiate()
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var role := part.mesh.surface_get_material(i).resource_name
				if role.contains("Face") and role.ends_with("_SKIN") and part.mesh.get_blend_shape_count() == 4:
					sculpt(bank, model, part.mesh, i)
				elif (model == "Victoria_Rubin" and role.ends_with("_HAIR_02")
						or model == "Sendagaya_Shino" and role.ends_with("_HAIR_01")
						or role == "Rosewatch_Locks_HAIR"):
					sculpt_fringe(model, part.name, part.mesh.surface_get_arrays(i))
		scene.free()
	stream.close()
	if baking:
		assert(bank.get_item_list().size() == MODELS.size())
		assert(fringe.size() == 5 and profiles.size() == 5)
		bank.set_meta("fringe", fringe)
		bank.set_meta("profiles", profiles)
		save(bank, DESTINATION)
	else:
		var manifest := FileAccess.open(folder + "source.json", FileAccess.WRITE)
		manifest.store_string(JSON.stringify(records))
	print("PORTRAIT_EXCHANGE_OK")
	quit()

func sculpt_fringe(model: String, part: String, source: Array) -> void:
	var key := hash(source[Mesh.ARRAY_VERTEX])
	var id := model + "/" + str(key)
	if not baking:
		records[id] = {"base":encode(source), "poses":[], "relative":false}
		return
	var refined := decode(records[id].base)
	assert(refined[Mesh.ARRAY_TANGENT] != null)
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()
	for i in source[Mesh.ARRAY_VERTEX].size():
		if source[Mesh.ARRAY_VERTEX][i] == refined[Mesh.ARRAY_VERTEX][i]: continue
		indices.append(i)
		positions.append(refined[Mesh.ARRAY_VERTEX][i])
		normals.append(refined[Mesh.ARRAY_NORMAL][i])
		tangents.append_array(refined[Mesh.ARRAY_TANGENT].slice(i*4, i*4+4))
	assert(not indices.is_empty())
	fringe[key] = [indices, positions, normals, tangents]
	# Store the lowest visible fringe edge across the forehead. This is
	# shared by all actors with the same haircut, regardless of dye.
	var cut := part if part.begins_with("MasculineHair") else model
	profiles[cut] = PackedByteArray(records[id].profile)
	print(cut, " shadow samples ", profiles[cut].size())
	print(id, " fringe vertices ", indices.size())

func sculpt(bank: MeshLibrary, model: String, mesh: ArrayMesh, i: int) -> void:
	var original := mesh.surface_get_arrays(i)
	var faces: PackedInt32Array = original[Mesh.ARRAY_INDEX]
	if not baking:
		var poses := []
		for pose in mesh.surface_get_blend_shape_arrays(i): poses.append(encode(pose))
		records[model] = {"relative":mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE,
			"base":encode(original), "poses":poses}
		return
	var row: Dictionary = records[model]
	var arrays := decode(row.base)
	var poses: Array[Array] = []
	for pose in row.poses: poses.append(decode(pose))
	var result := ArrayMesh.new()
	result.blend_shape_mode = mesh.blend_shape_mode
	for j in mesh.get_blend_shape_count(): result.add_blend_shape(mesh.get_blend_shape_name(j))
	var levels: Array = mesh.get_meta("character_lods", [])
	var lods: Dictionary = levels[i].duplicate() if i < levels.size() else read_levels(mesh, i)
	add_lower_level(lods, faces, arrays[Mesh.ARRAY_INDEX].size(), NEAR_ERROR * 0.5)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, poses, lods, mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	assert(result.get_surface_count() == 1)
	result.set_meta("lods", lods)
	result.set_meta("bind_hash", hash(original[Mesh.ARRAY_VERTEX]))
	var id := bank.get_last_unused_item_id()
	bank.create_item(id)
	bank.set_item_name(id, model)
	bank.set_item_mesh(id, result)
	print(model, " face skin triangles ", faces.size()/3, " -> ", arrays[Mesh.ARRAY_INDEX].size()/3, ", LODs ", lods.size())
