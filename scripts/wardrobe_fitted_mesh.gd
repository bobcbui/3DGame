extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Fabric := preload("res://assets/wardrobe_fabric.gdshader")
static var _catalog: Dictionary[String, ArrayMesh] = {}

static func fitted(rig: Skeleton3D, data: Dictionary, style: int, slot: String, id: String, layer: int) -> MeshInstance3D:
	var entry := Wardrobe.item(slot, id)
	if entry.is_empty():
		return null
	var token := "%d/%s" % [int(style == 1), id]
	if not _catalog.has(token):
		_catalog[token] = _tailor(rig, data, slot, id, entry[2], entry[3])
	return _mount(rig, data.node.skin, _catalog[token], slot, id, layer)

static func original_dress(rig: Skeleton3D, data: Dictionary, keep_skirt: bool, layer: int) -> MeshInstance3D:
	var dress := ArrayMesh.new()
	var waist := _rest(rig, "J_Bip_C_Hips") + (0.052 if keep_skirt else 0.016)
	for i in data.roles.size():
		if not String(data.roles[i]).contains("_Tops_"):
			continue
		var texture_mesh: Array = data.arrays[i].duplicate()
		var vertices: PackedVector3Array = texture_mesh[Mesh.ARRAY_VERTEX]
		var faces: PackedInt32Array = texture_mesh[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for offset in range(0, faces.size(), 3):
			var mid := (vertices[faces[offset]].y + vertices[faces[offset + 1]].y + vertices[faces[offset + 2]].y) / 3.0
			if (mid <= waist) == keep_skirt:
				for j in 3:
					kept.append(faces[offset + j])
		if kept.is_empty():
			continue
		texture_mesh[Mesh.ARRAY_INDEX] = kept
		dress.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, texture_mesh, [], {}, _skin_flags(texture_mesh))
		var paint: ShaderMaterial = data.materials[i].duplicate()
		paint.set_shader_parameter("wardrobe_hidden", false)
		if paint.next_pass:
			paint.next_pass = paint.next_pass.duplicate()
			(paint.next_pass as ShaderMaterial).set_shader_parameter("wardrobe_hidden", false)
		dress.surface_set_material(dress.get_surface_count() - 1, paint)
	return _mount(rig, data.node.skin, dress, "original", "", layer)

static func _mount(rig: Skeleton3D, skin: Skin, mesh: ArrayMesh, slot: String, id: String, layer: int) -> MeshInstance3D:
	if mesh.get_surface_count() == 0:
		return null
	var piece := MeshInstance3D.new()
	piece.name = "Wear%s" % slot.capitalize()
	piece.mesh = mesh
	piece.skin = skin
	piece.skeleton = NodePath("..")
	piece.layers = layer
	piece.extra_cull_margin = 0.45
	piece.set_meta("item_id", id)
	rig.add_child(piece)
	return piece

static func _tailor(rig: Skeleton3D, body: Dictionary, slot: String, id: String, dye: Color, trim: Color) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var cloth := ShaderMaterial.new()
	cloth.shader = Fabric
	var hip := _rest(rig, "J_Bip_C_Hips")
	var neck := _rest(rig, "J_Bip_C_Neck")
	var foot := _rest(rig, "J_Bip_L_Foot")
	var sleeve := 0.451 if id == "cream_knit" else 0.510
	var definitions: Array = Wardrobe.ITEMS[slot]
	cloth.set_shader_parameter("design", (Wardrobe.SLOTS.find(slot) - 3) * 3 + definitions.find(Wardrobe.item(slot, id)))
	cloth.set_shader_parameter("dye", dye)
	cloth.set_shader_parameter("trim", trim)
	cloth.set_shader_parameter("hip", hip)
	cloth.set_shader_parameter("neck", neck)
	cloth.set_shader_parameter("foot", foot)
	cloth.set_shader_parameter("sleeve", sleeve)
	for i in body.roles.size():
		var role: String = body.roles[i]
		if not (role.contains("_Shoes_") if slot == "shoes" else role.contains("Body_00")):
			continue
		var source: Array = body.arrays[i]
		if source[Mesh.ARRAY_BONES] == null:
			continue
		var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
		var faces: PackedInt32Array = source[Mesh.ARRAY_INDEX]
		var binds: PackedInt32Array = source[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
		var stride := int(binds.size() / points.size())
		var cut := PackedInt32Array()
		for offset in range(0, faces.size(), 3):
			var accepted := true
			if slot == "top":
				accepted = false
				for corner in 3:
					var p := points[faces[offset + corner]]
					accepted = accepted or (p.y >= hip - 0.12 and p.y <= neck + 0.04 and absf(p.x) < sleeve + 0.035)
			elif slot == "pants":
				accepted = false
				for corner in 3:
					var p := points[faces[offset + corner]]
					accepted = accepted or (p.y < hip + 0.13 and p.y > foot - 0.05 and absf(p.x) < 0.24)
			if accepted:
				for position in 3:
					cut.append(faces[offset + position])
		if cut.is_empty():
			continue
		var lookup := {}
		var remapped := PackedInt32Array()
		var vertices := PackedVector3Array()
		var directions := PackedVector3Array()
		var fabric_uv := PackedVector2Array()
		var fabric_depth := PackedVector2Array()
		var new_binds := PackedInt32Array()
		var new_weights := PackedFloat32Array()
		for index in cut:
			if not lookup.has(index):
				lookup[index] = vertices.size()
				var point := points[index]
				var normal := normals[index]
				var thickness := 0.010
				var seam_space := 0.0
				if slot == "top":
					thickness = 0.013 if id == "cream_knit" else 0.023
					if point.z < -0.056:
						var chest := 1.0 - smoothstep(0.018, 0.106, absf(point.y - (neck - 0.133)))
						seam_space = chest * (1.0 - smoothstep(0.009, 0.075, absf(point.x))) * 0.041
				elif slot == "pants":
					thickness = 0.020 if id == "cargo" else (0.015 if id == "jogger" else 0.011)
				vertices.append(point + normal * thickness + Vector3.FORWARD * seam_space)
				directions.append(normal)
				fabric_uv.append(Vector2(point.x, point.y))
				fabric_depth.append(Vector2(point.z, 0))
				for column in stride:
					new_binds.append(binds[index * stride + column])
					new_weights.append(weights[index * stride + column])
			remapped.append(lookup[index])
		var surface: Array = []
		surface.resize(Mesh.ARRAY_MAX)
		surface[Mesh.ARRAY_VERTEX] = vertices
		surface[Mesh.ARRAY_NORMAL] = directions
		surface[Mesh.ARRAY_TEX_UV] = fabric_uv
		surface[Mesh.ARRAY_TEX_UV2] = fabric_depth
		surface[Mesh.ARRAY_BONES] = new_binds
		surface[Mesh.ARRAY_WEIGHTS] = new_weights
		surface[Mesh.ARRAY_INDEX] = remapped
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface, [], {}, _skin_flags(surface))
		mesh.surface_set_material(mesh.get_surface_count() - 1, cloth)
	return mesh

static func _rest(rig: Skeleton3D, bone: String) -> float:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin.y

static func _skin_flags(arrays: Array) -> int:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	return Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == vertices.size() * 8 else 0
