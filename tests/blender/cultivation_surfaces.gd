extends SceneTree
## Exchange only color bytes with Blender. Keep Godot LODs, skinning, morphs and UVs.
const MODELS := "res://games/cultivation/assets/models/"
const BANKS := ["landscape.res", "props.res", "ornaments.res", "weapons.res",
	"wardrobe_shino.res", "wardrobe_victoria.res", "crane.scn", "stag.scn", "wolf.scn", "serpent.scn", "golem.scn"]
const VERSION := 1
var exporting := false
var directory := ""
var manifest: Array = []
var cursor := 0
var stream: FileAccess
var failed := false
var coatings := {}
const CERAMICS := ["pill_0","salve_0","jade_draught_0","pine_dew_0","ember_elixir_0","pine_balm_0"]
const POLISH := {
	"jade_pin":.36, "jade_charm":.32, "frost_crown":.40, "tide_halo":.38, "star_bells":.39,
	"mirror_glass":.24, "bamboo_scroll":.69, "herbal_gourd":.59, "ink_pouch":.72,
	"silver_flow":.60, "ink_ponytail":.62, "auburn_braid":.64, "crane_plume":.65,
	"red_blindfold":.77, "willow_veil":.73, "cloud_cap":.76, "fox_mask":.56, "sect_blossom":.68
}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() == 2 and args[0] in ["capture","apply","verify"])
	if args[0] == "verify":
		var checked := 0
		for file: String in BANKS:
			var staged := args[1].path_join(file)
			if not FileAccess.file_exists(staged): continue
			var original := MODELS+file
			if ResourceLoader.get_resource_uid(original) != ResourceLoader.get_resource_uid(staged) or not verify(load(original),load(staged)):
				push_error("Cultivation structure differs in "+file)
				quit(1)
				return
			checked += 1
		print("CULTIVATION_SURFACES verify banks=",checked)
		quit()
		return
	exporting = args[0] == "capture"
	directory = args[1]
	stream = FileAccess.open(directory.path_join("surface-input.bin" if exporting else "surface-output.bin"), FileAccess.WRITE if exporting else FileAccess.READ)
	assert(stream != null)
	if not exporting:
		manifest = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("surfaces.json")))
	for file: String in BANKS:
		var resource := load(MODELS+file)
		if resource.get_meta("cultivation_finish", 0) == VERSION: continue
		var scene: Node
		var seen := {}
		if resource is MeshLibrary:
			for item in resource.get_item_list():
				visit(file, resource.get_item_name(item), resource.get_item_mesh(item), seen)
		else:
			scene = resource.instantiate()
			for part: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
				visit(file, str(scene.get_path_to(part)), part.mesh, seen)
		if scene: scene.free()
		if failed:
			quit(1)
			return
		if not exporting:
			resource.set_meta("cultivation_finish",VERSION)
			var staged := directory.path_join(file)
			if ResourceSaver.save(resource, staged, ResourceSaver.FLAG_COMPRESS) != OK:
				push_error("Could not stage "+file)
				quit(1)
				return
			var uid := ResourceLoader.get_resource_uid(MODELS+file)
			if uid != ResourceUID.INVALID_ID and ResourceSaver.set_uid(staged,uid) != OK:
				push_error("Could not retain resource UID for "+file)
				quit(1)
				return
	if exporting:
		var json := FileAccess.open(directory.path_join("surfaces.json"), FileAccess.WRITE)
		json.store_string(JSON.stringify(manifest))
	elif cursor != manifest.size() or stream.get_position() != stream.get_length():
		push_error("Unmatched Blender color records")
		quit(1)
		return
	print("CULTIVATION_SURFACES ",args[0]," records=",manifest.size())
	quit()

func visit(file: String, item: String, mesh: ArrayMesh, seen: Dictionary) -> void:
	if seen.has(mesh): return
	seen[mesh] = true
	var surfaces: Array = mesh.get("_surfaces")
	var changed := false
	for i in surfaces.size():
		var s: Dictionary = surfaces[i]
		var fmt := mesh.surface_get_format(i)
		if not (fmt & Mesh.ARRAY_FORMAT_COLOR): continue
		var count := mesh.surface_get_array_len(i)
		var stride := RenderingServer.mesh_surface_get_format_attribute_stride(fmt, count)
		var offset := RenderingServer.mesh_surface_get_format_offset(fmt, count, Mesh.ARRAY_COLOR)
		var attr: PackedByteArray = s["attribute_data"]
		var key := "%s#%s/%d" % [file,item,i]
		if exporting:
			var arrays := mesh.surface_get_arrays(i)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var mat := mesh.surface_get_material(i)
			var material := mat.resource_name if mat else ""
			if mat is ShaderMaterial: material = mat.shader.resource_path.get_file()
			manifest.append({"key":key,"material":material,"count":count,"normals":normals.size(),
				"indices":indices.size(),"stride":stride,"offset":offset,"bytes":attr.size()})
			for bytes: PackedByteArray in [positions.to_byte_array(),normals.to_byte_array(),indices.to_byte_array(),attr]: stream.store_buffer(bytes)
		else:
			if cursor >= manifest.size() or manifest[cursor].key != key or int(manifest[cursor].bytes) != attr.size():
				push_error("Stale Blender data for "+key)
				failed = true
				return
			var updated := stream.get_buffer(attr.size())
			if updated.size() != attr.size():
				push_error("Truncated color data for "+key)
				failed = true
				return
			s["attribute_data"] = updated
			var paint := mesh.surface_get_material(i) as StandardMaterial3D
			if paint and (file == "ornaments.res" or (file == "props.res" and item in CERAMICS)):
				var roughness := float(POLISH.get(item,.34))
				var coating_key := [paint,roughness]
				if not coatings.has(coating_key):
					var coating := paint.duplicate() as StandardMaterial3D
					coating.roughness = roughness
					coatings[coating_key] = coating
				s["material"] = coatings[coating_key]
			changed = true
			cursor += 1
	if changed:
		mesh.clear_surfaces()
		mesh.set("_surfaces",surfaces)

func verify(original: Resource, staged: Resource) -> bool:
	if not original or not staged: return false
	var pairs: Array = []
	if original is MeshLibrary:
		if original.get_item_list() != staged.get_item_list(): return false
		for item in original.get_item_list():
			if original.get_item_name(item) != staged.get_item_name(item): return false
			pairs.append([original.get_item_mesh(item),staged.get_item_mesh(item)])
	else:
		var a: Node3D = original.instantiate()
		var b: Node3D = staged.instantiate()
		var nodes := a.find_children("*","Node3D",true,false)
		if nodes.size() != b.find_children("*","Node3D",true,false).size(): return false
		for part: Node3D in nodes:
			var match_part := b.get_node_or_null(a.get_path_to(part)) as Node3D
			if not match_part or part.transform != match_part.transform: return false
			if part is MeshInstance3D: pairs.append([part.mesh,match_part.mesh])
		a.free()
		b.free()
	for pair: Array in pairs:
		var old: ArrayMesh = pair[0]
		var new_mesh: ArrayMesh = pair[1]
		if old.get_aabb() != new_mesh.get_aabb() or old.get_blend_shape_count() != new_mesh.get_blend_shape_count(): return false
		if old.get_surface_count() != new_mesh.get_surface_count(): return false
		for shape in old.get_blend_shape_count():
			if old.get_blend_shape_name(shape) != new_mesh.get_blend_shape_name(shape): return false
		var before: Array = old.get("_surfaces")
		var after: Array = new_mesh.get("_surfaces")
		for i in before.size():
			var old_mat := old.surface_get_material(i)
			var new_mat := new_mesh.surface_get_material(i)
			if old_mat and (not new_mat or old_mat.get_class() != new_mat.get_class() or old_mat.resource_name != new_mat.resource_name): return false
			for key in ["material","attribute_data"]:
				before[i].erase(key)
				after[i].erase(key)
			if before[i] != after[i]: return false
	return true
