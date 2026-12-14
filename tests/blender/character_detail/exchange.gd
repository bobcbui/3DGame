extends SceneTree
## Pass native Godot skin, textile and expression channels through the offline Blender bake.
const DETAIL_VERSION := 2
const AVATARS := ["Victoria_Rubin", "Sendagaya_Shino"]
const NEAR_ERROR := 0.003
var folder: String
var baking: bool
var stream: FileAccess
var records := {}
var total_before := 0
var total_after := 0

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	baking = args[0] == "install"
	folder = args[1]
	if baking:
		records = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("refined.json")))
	stream = FileAccess.open(folder.path_join("refined.bin" if baking else "source.bin"), FileAccess.READ if baking else FileAccess.WRITE)
	assert(stream)
	for name: String in AVATARS:
		var base_path := "res://assets/characters/"+name+".glb"
		var scene := (load(base_path) as PackedScene).instantiate()
		var high := MeshLibrary.new()
		for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			var refined := process_mesh(name+"/"+str(node.name), node.mesh, "avatar")
			if baking:
				var slot := high.get_last_unused_item_id()
				high.create_item(slot)
				high.set_item_name(slot,node.name)
				high.set_item_mesh(slot,refined)
		scene.free()
		if baking:
			high.set_meta("source_sha256",FileAccess.get_sha256(base_path))
			save(high,folder.path_join(name+".res"))
		var suffix := "shino" if name == "Sendagaya_Shino" else "victoria"
		for path: String in ["res://assets/characters/equipment/"+suffix+".res", "res://games/cultivation/assets/models/wardrobe_"+suffix+".res"]:
			var bank := load(path) as MeshLibrary
			for id in bank.get_item_list():
				var mesh := bank.get_item_mesh(id) as ArrayMesh
				if mesh.get_meta("character_detail_version", 0) >= DETAIL_VERSION: continue
				var category := "robe" if "wardrobe_" in path else "fitted"
				var item := bank.get_item_name(id)
				var out := process_mesh(name+"/"+category+"/"+item,mesh,category)
				if baking: bank.set_item_mesh(id,out)
			if baking: save(bank,folder.path_join(path.get_file()))
	if not baking:
		var manifest := FileAccess.open(folder.path_join("source.json"), FileAccess.WRITE)
		manifest.store_string(JSON.stringify(records))
	stream.close()
	print("CHARACTER_DETAIL_OK ", args[0], " ", total_before, " -> ",total_after)
	quit()

func save(resource: Resource,path: String) -> void:
	assert(ResourceSaver.save(resource,path,ResourceSaver.FLAG_COMPRESS)==OK, path)

func process_mesh(key: String, old: ArrayMesh, category: String) -> ArrayMesh:
	var source_version := int(old.get_meta("character_detail_version", int(old.get_meta("character_detail_v1", false))))
	assert(source_version < DETAIL_VERSION, "Mesh already has the requested detail")
	assert(category != "avatar" or source_version == 0, "Capture the source GLBs before refining")
	var result := ArrayMesh.new()
	result.resource_name = old.resource_name
	result.blend_shape_mode = old.blend_shape_mode
	for j in old.get_blend_shape_count(): result.add_blend_shape(old.get_blend_shape_name(j))
	var surfaces := []
	var avatar_levels := []
	for i in old.get_surface_count():
		var original := old.surface_get_arrays(i)
		assert(original[Mesh.ARRAY_INDEX]!=null)
		total_before += original[Mesh.ARRAY_INDEX].size()/3
		if not baking:
			var poses := []
			for pose in old.surface_get_blend_shape_arrays(i): poses.append(encode(pose))
			surfaces.append({"base":encode(original),"poses":poses})
			continue
		var row: Dictionary = records[key].surfaces[i]
		var arrays := decode(row.base)
		var targets: Array[Array] = []
		for pose in row.poses: targets.append(decode(pose))
		var levels := read_levels(old,i)
		var near: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var middle: PackedInt32Array = original[Mesh.ARRAY_INDEX]
		if row.has("middle_indices"):
			stream.seek(int(row.middle_indices[0]))
			middle = stream.get_buffer(int(row.middle_indices[1])).to_int32_array()
			add_lower_level(levels, original[Mesh.ARRAY_INDEX], middle.size(), NEAR_ERROR)
		add_lower_level(levels, middle, near.size(), NEAR_ERROR * .5)
		var flags := old.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,targets,levels,flags)
		result.surface_set_name(i,old.surface_get_name(i))
		if category == "avatar": avatar_levels.append(levels)
		else: result.surface_set_material(i,old.surface_get_material(i))
		total_after += arrays[Mesh.ARRAY_INDEX].size()/3
	if baking:
		result.set_meta("character_detail_version",DETAIL_VERSION)
		if category == "avatar": result.set_meta("character_lods",avatar_levels)
	else:
		records[key] = {"source_version":source_version,"category":category,"relative":old.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_RELATIVE,"surfaces":surfaces}
	return result

func add_lower_level(levels: Dictionary, indices: PackedInt32Array, finer_size: int, error: float) -> void:
	if indices.size() >= finer_size: return
	for existing: float in levels: error = minf(error, existing * .5)
	levels[error] = indices

func read_levels(mesh: ArrayMesh, surface: int) -> Dictionary:
	var saved: Array = mesh.get("_surfaces")[surface].get("lods",[])
	var result := {}
	for i in range(0,saved.size(),2):
		var buffer: PackedByteArray = saved[i+1]
		var indices: PackedInt32Array
		if mesh.surface_get_array_len(surface)>65536: indices = buffer.to_int32_array()
		else:
			indices.resize(buffer.size()/2)
			for j in indices.size(): indices[j] = buffer.decode_u16(j*2)
		result[saved[i]] = indices
	return result

func encode(arrays: Array) -> Array:
	var fields := []
	for data in arrays:
		if data == null: fields.append(null); continue
		var bytes: PackedByteArray = data.to_byte_array()
		fields.append([typeof(data),stream.get_position(),bytes.size()])
		stream.store_buffer(bytes)
	return fields

func decode(fields: Array) -> Array:
	var arrays := []
	for f: Variant in fields:
		if f == null: arrays.append(null); continue
		stream.seek(int(f[1]))
		var bytes := stream.get_buffer(int(f[2]))
		match int(f[0]):
			TYPE_PACKED_FLOAT32_ARRAY: arrays.append(bytes.to_float32_array())
			TYPE_PACKED_INT32_ARRAY: arrays.append(bytes.to_int32_array())
			TYPE_PACKED_VECTOR2_ARRAY: arrays.append(bytes.to_vector2_array())
			TYPE_PACKED_VECTOR3_ARRAY: arrays.append(bytes.to_vector3_array())
			TYPE_PACKED_COLOR_ARRAY: arrays.append(bytes.to_color_array())
			_: assert(false,"Unexpected mesh channel type")
	return arrays
