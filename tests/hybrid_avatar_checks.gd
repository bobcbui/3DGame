extends SceneTree

const Hybrid := preload("res://games/princess/island/hybrid_avatar.gd")
const DNA := preload("res://scripts/character_dna.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	create_timer(45.0, true, false, true).timeout.connect(func():
		push_error("Hybrid character checks timed out")
		quit(1))
	_run.call_deferred()

func _triangles(actor: Hybrid) -> int:
	var total := 0
	for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree(): continue
		for i in part.mesh.get_surface_count():
			var indices: int = part.mesh.surface_get_array_index_len(i)
			total += (indices if indices else part.mesh.surface_get_array_len(i)) / 3
	return total

func _run() -> void:
	var actor := Hybrid.new()
	root.add_child(actor)
	for gender: String in Profile.GENDERS:
		for cut in 3:
			var data := Profile.defaults(gender)
			data.outfit_base = int(gender == "male" or cut == 1)
			data.merge(Profile.hair_choice(gender, cut), true)
			data.body_build = float(cut * 50)
			data.face_width = float(100 - cut * 50)
			data.wardrobe = {"top":"mint_jacket", "pants":"denim", "shoes":"cream_shoes"}
			if cut != 0:
				data.wardrobe.merge({"hat":"field_hat" if cut == 1 else "navy_cap",
					"glasses":"round_gold" if cut == 1 else "square_ink", "backpack":"forest_pack"})
			var packet := DNA.encode(data, 700 + cut)
			var start := Time.get_ticks_msec()
			assert(actor.build(packet))
			print(gender, " cut=", cut, " rebuild_ms=", Time.get_ticks_msec()-start, " triangles=", _triangles(actor))
			assert(actor.export_dna() == packet)
			assert(actor.settings == data and actor.rig.masculine == (gender == "male"))
			assert(actor.rig.sculpted)
			for slot in ["top", "pants", "shoes"]:
				var item: MeshInstance3D = actor.rig.wardrobe_nodes[slot]
				var fabric := item.material_override as ShaderMaterial
				assert(fabric.get_shader_parameter("illustrated") == true)
				assert(fabric.get_shader_parameter("masculine") == (gender == "male"))
			var face := actor.rig.expression_face.mesh as ArrayMesh
			assert(face.get_blend_shape_count() == 4)
			var swept := false
			for source in actor.rig.sources:
				# Hidden originals are reused on unequip without rebuilding the rig.
				for i in source.roles.size():
					if "_Bottoms_" in source.roles[i] or "_Shoes_" in source.roles[i]:
						var paint: ShaderMaterial = source.materials[i]
						assert(paint.get_shader_parameter("cloth_material") == true)
						assert((paint.get_shader_parameter("masculine") == true) == actor.rig.masculine)
						assert(source.arrays[i][Mesh.ARRAY_CUSTOM0].size() == source.arrays[i][Mesh.ARRAY_VERTEX].size()*3)
				if source.node.visible:
					for i in source.roles.size():
						if "HAIR" not in source.roles[i]: continue
						var positions: PackedVector3Array = source.arrays[i][Mesh.ARRAY_VERTEX]
						var patches: Dictionary = actor.rig.PORTRAITS.get_meta("fringe")
						for patch: Array in patches.values():
							if patch[0][-1] >= positions.size(): continue
							if positions[patch[0][0]] == patch[1][0]:
								swept = true
				if source.node != actor.rig.expression_face: continue
				for i in source.roles.size():
					if not ("Face" in source.roles[i] and source.roles[i].ends_with("_SKIN")): continue
					var profile: Texture2D = source.materials[i].get_shader_parameter("fringe_profile")
					assert(profile.get_width() == 256 and profile.get_height() == 1)
					assert(face.surface_get_array_index_len(i) >= 5000 * 3)
					assert(not source.lods[i].is_empty())
					for pose: Array in face.surface_get_blend_shape_arrays(i):
						assert(pose[Mesh.ARRAY_VERTEX].size() == face.surface_get_array_len(i))
			assert(swept)
			assert(actor.rig.wardrobe_nodes.size() == data.wardrobe.size())
			if cut > 0:
				var glasses := actor.rig.wardrobe_nodes.glasses.get_child(0) as MeshInstance3D
				assert(glasses.mesh.resource_path.is_empty())
				var arrays := glasses.mesh.surface_get_arrays(0)
				for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
					assert(n.is_finite() and n.is_normalized())
			assert(actor.locks.attachment.get_parent() == actor.rig.skeleton)
			assert(actor.locks.attachment.bone_idx == actor.rig.skeleton.find_bone("J_Bip_C_Head"))
			assert(actor.rig.skeleton.global_basis.z.normalized().is_equal_approx(Vector3.BACK))
			var height := (actor.rig.head_y + 0.215) * actor.rig.skeleton.global_basis.get_scale().y
			assert(is_equal_approx(height, 1.90 * Profile.height_factor(data)))
			var hair := actor.locks.strands.mesh as ArrayMesh
			assert(hair.get_surface_count() == 1 and hair.resource_path.is_empty())
			var vertices := hair.surface_get_array_len(0)
			var corners := hair.surface_get_array_index_len(0)
			assert(vertices > 0 and corners > vertices * 3 and corners % 3 == 0)
			print("Lock vertices ", vertices, " for ", corners, " triangle corners")
			for p: Vector3 in hair.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				assert(p.is_finite() and absf(p.x) < 0.20)
			var other := Hybrid.new()
			root.add_child(other)
			assert(other.build(packet))
			assert(other.locks.strands.mesh == hair)
			assert(other.locks.strands.material_override != actor.locks.strands.material_override)
			assert(other.rig.skeleton != actor.rig.skeleton)
			var moving := false
			for i in 100:
				actor.animate(1.0/60.0, 7.15, i < 20 or i > 56, 7.1 - i * 0.22, 3.5)
				var head := actor.rig.skeleton.get_bone_global_pose(actor.locks.attachment.bone_idx)
				assert(head.is_finite() and actor.locks._offset.length() < 0.015)
				moving = moving or actor.locks._offset.length() > 0.0001
			assert(moving and other.locks._offset.is_zero_approx())
			other.free()
			packet.hair.hair_color = "#885544"
			assert(actor.build(packet) and actor.locks.strands.mesh == hair)
			assert(not actor.build({"version":99}) and actor.locks.strands.mesh == hair)
			await process_frame
			assert(actor.find_children("TempleLocks", "BoneAttachment3D", true, false).size() == 1)
	# Refit the same mount in place, then unequip and verify no orphan.
	var look := Profile.defaults()
	look.wardrobe = {"glasses":"oval_teal"}
	look.face_width = 0.0
	assert(actor.build(look))
	var frame := actor.rig.wardrobe_nodes.glasses.get_child(0) as MeshInstance3D
	var width := frame.mesh.get_aabb().size.x
	look.face_width = 100.0
	assert(actor.build(look) and frame.mesh.get_aabb().size.x > width)
	look.wardrobe.clear()
	assert(actor.build(look) and not actor.rig.wardrobe_nodes.has("glasses"))
	actor.free()
	print("HYBRID_AVATAR_OK")
	quit()
