extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")

func _initialize() -> void:
	create_timer(25.0).timeout.connect(func(): quit(1))
	_check.call_deferred()

func _check() -> void:
	var defaults := Profile.defaults("male")
	assert(defaults.wardrobe.is_empty())
	var legacy := Profile.validate({
		"gender":"male", "name":"远舟试装", "jaw":65.0,
		"wardrobe":{"top":"cream_knit", "pants":"denim", "hat":"navy_cap"},
	})
	assert(legacy.name == "远舟试装" and legacy.jaw == 65.0 and legacy.wardrobe == {"hat":"navy_cap"})
	var chosen := defaults.merged({"wardrobe":{"top":"cream_knit", "pants":"denim"}}, true)
	assert(Profile.validate(chosen).wardrobe == chosen.wardrobe)
	var rig := Avatar.new()
	root.add_child(rig)
	rig.build(defaults)
	assert(rig.masculine and rig.skeleton.get_bone_count() == 148)
	assert(rig.expression_face.mesh.get_blend_shape_count() == 4)
	assert(rig.wardrobe_nodes.is_empty())
	var coat := _paints(rig, "_Tops_")
	assert(coat.size() >= 4 and _paints(rig, "_Bottoms_").size() == 1 and _paints(rig, "_Shoes_").size() >= 2)
	_check_coat_skin(rig)
	_check_piping_seams(rig)
	for i in 48:
		rig.animate(1.0 / 60.0, 1.65, true)
	assert(rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("J_Bip_R_Hand")).is_finite())
	var fitted := defaults.merged({"body_build":90.0,"hip_size":80.0,"chest_size":55.0}, true)
	rig.build(fitted)
	assert(_paints(rig, "_Tops_")[0].get_shader_parameter("fit_shape").z > 0.5)
	var streetwear := defaults.merged({"wardrobe":{"top":"cream_knit","pants":"denim"}}, true)
	rig.build(Profile.validate(streetwear))
	assert(rig.wardrobe_nodes.has("top") and rig.wardrobe_nodes.has("pants"))
	for paint in _paints(rig, "_Tops_"):
		assert(paint.get_shader_parameter("wardrobe_hidden"))
	for paint in _paints(rig, "_Shoes_"):
		assert(not paint.get_shader_parameter("wardrobe_hidden"))
	rig.build(defaults)
	for paint in _paints(rig, "_Tops_"):
		assert(not paint.get_shader_parameter("wardrobe_hidden"))
	rig.build(Profile.defaults("female"))
	assert(not rig.masculine and _paints(rig, "_Tops_").is_empty())
	print("MALE_STYLE_OK avatar, skinning, legacy outfit, body fit, clothing swaps and female avatar")
	quit()

func _paints(rig: Avatar, part: String) -> Array[ShaderMaterial]:
	var results: Array[ShaderMaterial] = []
	for source: Dictionary in rig.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			if role.begins_with("Rosewatch_Wear_") and role.contains(part):
				results.append(source.materials[i])
	return results

func _check_coat_skin(rig: Avatar) -> void:
	var longer_than_jacket := false
	var uses_panel_bone := false
	for source: Dictionary in rig.sources:
		for i in source.roles.size():
			if source.roles[i] != "Rosewatch_Wear_Tops_Wool_CLOTH":
				continue
			var surface: Array = source.arrays[i]
			var positions: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var joints: PackedInt32Array = surface[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
			var mesh := source.node as MeshInstance3D
			var panel_bone := rig.skeleton.find_bone("J_Sec_R_SkirtSide")
			assert(joints.size() == positions.size() * 4)
			for v in positions.size():
				longer_than_jacket = longer_than_jacket or positions[v].y < .66
				var total := 0.0
				for influence in 4:
					var index := v * 4 + influence
					var joint := joints[index]
					assert(joint >= 0 and joint < mesh.skin.get_bind_count())
					total += weights[index]
					if weights[index] > .001 and mesh.skin.get_bind_name(joint) == rig.skeleton.get_bone_name(panel_bone):
						uses_panel_bone = true
				assert(absf(total - 1.0) < .001)
	assert(longer_than_jacket and uses_panel_bone)

func _check_piping_seams(rig: Avatar) -> void:
	# Gold braid and cloth meet on a single boundary with identical skinning.
	# An overlaid strip leaves the last row of fabric underneath the gold.
	var panels := {}
	for source: Dictionary in rig.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			if role in ["Rosewatch_Wear_Tops_Lapel_DETAIL", "Rosewatch_Wear_Tops_Piping_DETAIL"]:
				var surface: Array = source.arrays[i]
				var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
				var weights: PackedFloat32Array = surface[Mesh.ARRAY_WEIGHTS]
				var bones: PackedInt32Array = surface[Mesh.ARRAY_BONES]
				var seam := {}
				for v in points.size():
					if absf(points[v].x) > .16 or points[v].y < 1.10: continue
					seam[points[v]] = [bones.slice(4*v, 4*v+4), weights.slice(4*v, 4*v+4)]
				panels[role] = seam
	var cloth: Dictionary = panels["Rosewatch_Wear_Tops_Lapel_DETAIL"]
	var gold: Dictionary = panels["Rosewatch_Wear_Tops_Piping_DETAIL"]
	var shared := 0
	for point: Vector3 in cloth:
		assert(point.y < 1.368, "Collar overlaps the upper edge of the braid")
		if gold.has(point):
			assert(gold[point] == cloth[point])
			shared += 1
	print("collar and lapel seam vertices=", shared)
	assert(shared == 49 + 2 * 20)
