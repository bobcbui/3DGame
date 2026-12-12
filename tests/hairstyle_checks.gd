extends SceneTree
## Verify the live attachments, not just the thumbnails or saved IDs.
const Rig := preload("res://games/sdf/hybrid_rig.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	create_timer(45, true, false, true).timeout.connect(quit.bind(1))
	_run.call_deferred()

func _run() -> void:
	var rig := Rig.new()
	rig.render_layer = 2
	root.add_child(rig)
	var peak_triangles := 0
	for gender: String in Profile.GENDERS:
		var data := Profile.defaults(gender)
		for gear: Dictionary in [{}, {"hat":"field_hat"}, {"backpack":"forest_pack"},
				{"hat":"berry_beanie", "backpack":"sand_pack", "glasses":"square_ink"}]:
			data.wardrobe = gear
			var seen := {}
			for cut in Profile.hair_styles(gender).size():
				data.merge(Profile.hair_choice(gender, cut), true)
				rig.build(data)
				var part := rig.hair_accessory
				if cut < 3:
					assert(not is_instance_valid(part.attachment))
					continue
				assert(part.strands.layers == 2 and part.attachment.get_parent() == rig.skeleton)
				assert(part.attachment.bone_idx == rig.skeleton.find_bone("J_Bip_C_Head"))
				var mesh := part.strands.mesh as ArrayMesh
				assert(mesh.get_surface_count() == 1 and mesh.get_aabb().is_finite())
				var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var id := hash(vertices)
				assert(not seen.has(id) and not vertices.is_empty())
				seen[id] = true
				var triangles := mesh.surface_get_array_index_len(0) / 3
				assert(triangles > 0 and triangles <= 15000)
				peak_triangles = maxi(peak_triangles, triangles)
				rig.animate(0.1, 5.0, false, -2.0, 0.4)
				var paint := part.strands.material_override as ShaderMaterial
				var tip: Vector3 = paint.get_shader_parameter("tip_displacement")
				assert(tip.is_finite() and not tip.is_zero_approx())
				rig.animate_swim(0.12, 1.0, 1.2)
				if cut == 9:
					data.hair_color = "#827aad"
					rig.build(data)
					assert(part.strands.mesh == mesh)
					assert(paint.get_shader_parameter("tint") == Color(data.hair_color))
				await process_frame
			assert(seen.size() == 17)
		# Switching back on the same skeleton must also restore the authored tie.
		data.merge(Profile.hair_choice(gender, 3), true)
		rig.build(data)
		var cap: int = data.bangs
		var previous := rig.skeleton
		data.merge(Profile.hair_choice(gender, cap), true)
		rig.build(data)
		assert(not is_instance_valid(rig.hair_accessory.attachment) and rig.skeleton == previous)
		for source in rig.sources:
			if source.node.name == &"Hair001":
				assert(source.node.get_surface_override_material(2) == null)
	rig.free()
	print("HAIRSTYLES_OK: 2 genders x 20 styles x 4 outfits, peak added triangles ", peak_triangles)
	quit()
