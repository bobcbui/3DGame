extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Fit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const Starter := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Lower := preload("res://games/shooter/shooter_lower_body.gd")
const Arms := preload("res://games/shooter/shooter_first_person_arms.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	for style in [0, 1]:
		var data := Profile.defaults().merged({"outfit_base": int(style == 1), "bangs":style, "wardrobe":{"top":"mint_jacket","pants":"cargo","shoes":"cream_shoes"}}, true)
		var lean := MorphAvatar.new()
		var broad := MorphAvatar.new()
		root.add_child(lean)
		root.add_child(broad)
		lean.build(data)
		broad.build(data)
		var jacket := lean.wardrobe_nodes.top as MeshInstance3D
		assert(jacket.mesh == broad.wardrobe_nodes.top.mesh)
		assert(jacket.material_override != broad.wardrobe_nodes.top.material_override)
		data.chest_size = 0.0
		data.hip_size = 20.0
		data.body_build = 5.0
		data.body_height = 15.0
		lean.build(data)
		assert(jacket == lean.wardrobe_nodes.top)
		var shape := lean.body_shape.last_shape
		assert(shape.is_equal_approx(Vector3(-1.0, -0.6, -0.9)))
		for slot in ["top", "pants", "shoes"]:
			var piece: MeshInstance3D = lean.wardrobe_nodes[slot]
			assert(piece.skin == jacket.skin and piece.skin != broad.wardrobe_nodes[slot].skin)
			var cloth: ShaderMaterial = piece.get_active_material(0)
			assert(cloth.get_shader_parameter("fit_shape").is_equal_approx(shape))
			assert(is_equal_approx(cloth.get_shader_parameter("waistband_room"), 0.018))
			assert(broad.wardrobe_nodes[slot].get_active_material(0).get_shader_parameter("fit_shape") == Vector3.ZERO)
		for source in lean.sources:
			for i in source.roles.size():
				if not String(source.roles[i]).contains("CLOTH"): continue
				var paint: ShaderMaterial = source.materials[i]
				assert(paint.get_shader_parameter("original_cut") >= 0)
				assert(paint.next_pass.get_shader_parameter("fit_shape") == shape)
				var rest: PackedFloat32Array = source.node.mesh.surface_get_arrays(i)[Mesh.ARRAY_CUSTOM0]
				assert(rest.size() == source.arrays[i][Mesh.ARRAY_VERTEX].size() * 3)
		var sleeves := Arms._extract_arms(jacket, lean.skeleton)
		assert(sleeves.get_surface_count() > 0 and sleeves.surface_get_material(0) == jacket.material_override)
		if style == 1:
			assert(jacket.mesh.resource_name == "ShinoMintJacket")
			var shell := jacket.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = shell[Mesh.ARRAY_VERTEX]
			var rest_xy: PackedVector2Array = shell[Mesh.ARRAY_TEX_UV]
			var rest_z_piece: PackedVector2Array = shell[Mesh.ARRAY_TEX_UV2]
			for i in vertices.size():
				var rest := Vector3(rest_xy[i].x,rest_xy[i].y,rest_z_piece[i].x)
				assert(rest.distance_to(vertices[i]) < .002, "Jacket fit coordinates must follow the sewn panels")
		var found_pants := false
		for piece in Lower.mount(lean):
			if piece.get_meta("item_id", "") == "cargo":
				found_pants = true
				assert(piece.get_active_material(0) == lean.wardrobe_nodes.pants.material_override)
		assert(found_pants)
		var robe := Fit.mount(lean, "cloud_robe")
		var trousers_mesh := robe.mesh
		assert(robe.skin == jacket.skin and robe.get_blend_shape_value(0) == 1.0 and robe.get_blend_shape_value(1) == 1.0)
		var pouch := Starter.mount(lean.skeleton, "ink_pouch")
		Fit.fit_accessory(lean, pouch, "waist")
		var scroll := Starter.mount(lean.skeleton, "bamboo_scroll")
		Fit.fit_accessory(lean, scroll, "back")
		var slim_anchor: Vector3 = pouch.get_child(0).position
		var slim_back: Vector3 = scroll.get_child(0).position
		data.wardrobe = {}
		data.body_height = 92.0
		data.chest_size = 100.0
		data.body_build = 95.0
		data.hip_size = 100.0
		lean.build(data)
		assert(robe.mesh != trousers_mesh and is_zero_approx(robe.get_blend_shape_value(0)) and is_zero_approx(robe.get_blend_shape_value(1)))
		assert(not slim_anchor.is_equal_approx(pouch.get_child(0).position))
		assert(not slim_back.is_equal_approx(scroll.get_child(0).position))
		var layered := Fit.libraries[style == 1]
		# Several dye variants can share a sewing pattern in this library.
		var skirt_patterns := {}
		for id: String in Fit.Fabric:
			var worn := Fit.mount(lean,id)
			assert(worn.mesh != null, id)
			skirt_patterns[worn.mesh] = true
			worn.free()
		assert(layered.get_item_list().size() == skirt_patterns.size() * 2)
		for item in layered.get_item_list():
			var mesh := layered.get_item_mesh(item)
			assert(mesh.get_blend_shape_count() == 2)
			var used := {}
			for i in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(i)
				var joints: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				for j in range(0, weights.size(), 4):
					var total := 0.0
					for k in 4:
						total += weights[j + k]
						if weights[j + k] > 0.005:
							used[robe.skin.get_bind_name(joints[j + k])] = true
					assert(absf(total - 1.0) < 0.0002)
			assert(used.has(&"J_Bip_C_Hips") and used.has(&"J_Bip_C_UpperChest"), layered.get_item_name(item))
		_check_equipment_updates(lean, style)
		lean.animate(0.016, 4.0)
		lean.free()
		broad.free()
	print("MORPH_GARMENT_FIT_OK: per-wearer cloth, live waist anchors, both rigs, layered costumes and first-person sleeves")
	quit()

func _check_equipment_updates(actor: MorphAvatar, style: int) -> void:
	var data := Profile.defaults()
	data.outfit_base = style
	data.merge(Profile.hair_choice("female", 1), true)
	data.wardrobe = {"top":"cream_knit", "backpack":"forest_pack", "hat":"navy_cap"}
	actor.build(data)
	var before := actor.wardrobe_nodes.duplicate()
	var holder: BoneAttachment3D = before.backpack
	var pack := holder.get_child(0) as MeshInstance3D
	var original := pack.mesh
	data.wardrobe.shoes = "cream_shoes"
	actor.build(data)
	for slot in before:
		assert(actor.wardrobe_nodes[slot] == before[slot])
	assert(pack.mesh == original)
	data.wardrobe.top = "night_jacket"
	actor.build(data)
	assert(actor.wardrobe_nodes.top != before.top and actor.wardrobe_nodes.backpack == holder)
	assert(pack.mesh != original)
	data.wardrobe.top = "cream_knit"
	actor.build(data)
	assert(pack.mesh == original)
	data.wardrobe.pants = "denim"
	actor.build(data)
	assert(not actor.wardrobe_nodes.has("original"))
	assert(is_equal_approx(actor.wardrobe_nodes.top.get_active_material(0).get_shader_parameter("waistband_room"), 0.008))
	for id in ["forest_pack", "violet_pack", "sand_pack", "herb_mugwort"]:
		data.wardrobe.backpack = id
		actor.build(data)
		var item: MeshInstance3D = actor.wardrobe_nodes.backpack.get_child(0)
		assert(item.mesh.get_aabb().has_volume() and item.transform.is_finite())
		for source in actor.sources:
			if not source.node.visible or not source.has("hair_variant"): continue
			assert(source.materials[0].get_shader_parameter("wearing_pack") == (id != "herb_mugwort"))
