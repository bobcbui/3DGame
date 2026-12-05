extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Fabric := preload("res://assets/wardrobe_fabric.gdshader")

static func _tailor(rig: Skeleton3D, body: Dictionary, slot: String, id: String, dye: Color, trim: Color, shino := false) -> ArrayMesh:
	var mint := shino and id == "mint_jacket"
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://assets/shino_mint_jacket.gdshader") if mint else Fabric
	var hip := _rest(rig, "J_Bip_C_Hips")
	var neck := _rest(rig, "J_Bip_C_Neck")
	var foot := _rest(rig, "J_Bip_L_Foot")
	if mint:
		dye = Wardrobe.SHINO_JACKET[2]
		trim = Wardrobe.SHINO_JACKET[3]
	cloth.set_shader_parameter("dye", dye)
	cloth.set_shader_parameter("trim", trim)
	cloth.set_shader_parameter("hip", hip)
	cloth.set_shader_parameter("neck", neck)
	cloth.set_shader_parameter("foot", foot)
	if mint:
		return preload("res://tests/blender/shino_mint_jacket.gd").new().build(body,cloth)
	var sleeve := 0.451 if id == "cream_knit" else 0.510
	var definitions: Array = Wardrobe.ITEMS[slot]
	cloth.set_shader_parameter("design", (Wardrobe.SLOTS.find(slot) - 3) * 3 + definitions.find(Wardrobe.item(slot, id)))
	cloth.set_shader_parameter("sleeve", sleeve)
	var mesh := ArrayMesh.new()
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
					accepted = accepted or (p.y >= hip - 0.12 and (p.y <= neck + 0.04 or absf(p.x) > 0.092) and absf(p.x) < sleeve + 0.035)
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
				var relief := _folds(point, slot, id, hip, foot)
				if slot == "top" and point.z < 0 and absf(point.x) < 0.15:
					var drape := smoothstep(hip-0.06,hip+0.04,point.y)*(1.0-smoothstep(neck-.21,neck-.135,point.y))
					seam_space += drape * .014 * (1.0-smoothstep(.09,.15,absf(point.x)))
				var tailored := point + normal * (thickness + relief) + Vector3.FORWARD * seam_space
				if id == "cream_knit":
					var shoulder := smoothstep(0.105, 0.205, absf(point.x)) * (1.0 - smoothstep(0.235, 0.32, absf(point.x)))
					tailored.y -= 0.011 * shoulder * smoothstep(neck - 0.23, neck - 0.11, point.y)
				vertices.append(tailored)
				var slope := Vector3(
					_folds(point + Vector3.RIGHT * 0.001, slot, id, hip, foot) - relief,
					_folds(point + Vector3.UP * 0.001, slot, id, hip, foot) - relief,
					_folds(point + Vector3.BACK * 0.001, slot, id, hip, foot) - relief) * 1000.0
				directions.append((normal - slope.slide(normal)).normalized())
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

# Fold the rest mesh and its shading normal together. The original vertex's
# bone weights then carry the ridge through running, aiming and face previews.
static func _folds(p: Vector3, slot: String, id: String, hip: float, foot: float) -> float:
	var x := absf(p.x)
	if slot == "top":
		var hem := 1.0 - smoothstep(0.01, 0.13, absf(p.y - hip - 0.01))
		var sleeve := smoothstep(0.16, 0.27, x)
		if id == "mint_jacket":
			# Gather a full sleeve into its narrow cuff, with a little more room across the back.
			var fullness := smoothstep(0.13, 0.255, x) * (1.0 - smoothstep(0.465, 0.488, x))
			var gathers := smoothstep(0.33, 0.44, x) * (0.5 + 0.5 * cos(132.0 * x + 24.0 * p.z))
			var flare := 1.0 - smoothstep(hip - 0.035, hip + 0.095, p.y)
			var back := smoothstep(0.012, 0.083, p.z) * (1.0 - smoothstep(0.13, 0.20, x))
			return fullness * (0.021 + 0.008 * gathers) + flare * 0.022 + back * 0.013
		if id == "cream_knit":
			var elbow := 1.0 - smoothstep(0.012, 0.094, absf(x - 0.347))
			var side := smoothstep(0.048, 0.13, x) * (1.0 - smoothstep(0.15, 0.205, x))
			var waist := 1.0 - smoothstep(0.028, 0.123, absf(p.y - hip - 0.041))
			var elbow_fold := 0.5 + 0.5 * cos(x * 110.0 + p.z * 24.0 - p.y * 17.0)
			var side_fold := 0.5 + 0.5 * cos((p.y - hip) * 98.0 + x * 39.0 + 11.0 * p.z)
			return 0.006 * sleeve + elbow * (0.004 + 0.011 * elbow_fold) + side * waist * (0.004 + 0.013 * side_fold)
		return hem * (0.004 + 0.0035 * sin(p.y*71.0 + x*19.0 + p.z*8.0)) \
			+ sleeve * (0.004 + 0.004 * sin(x*88.0 + p.z*18.0 + p.y*8.0))
	if slot == "pants":
		var height := inverse_lerp(foot, hip, p.y)
		var bunch := exp(-pow((height-.45)/.11, 2.0)) + 0.76*exp(-pow((height-.11)/.10, 2.0))
		var softness := .006 if id == "cargo" else .004
		return softness * bunch * (0.75 + 0.70*cos(p.y*82.0+x*23.0+p.z*21.0))
	return 0.0

static func _rest(rig: Skeleton3D, bone: String) -> float:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin.y

static func _skin_flags(arrays: Array) -> int:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	return Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bones.size() == vertices.size() * 8 else 0
