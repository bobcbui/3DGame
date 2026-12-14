extends SceneTree
## Verify the live attachments, not just the thumbnails or saved IDs.
const Rig := preload("res://engine/character/hybrid_rig.gd")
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
				var surface := mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
				var flex: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV2]
				assert(flex.size() == vertices.size() and flex[0].is_equal_approx(Vector2(0, 1)))
				if cut in [20, 21, 22, 23]:
					# Rigid pins and earrings follow the head. Only the clasps
					# should sway with the braid. A hat replaces the ornaments.
					var rigid := false
					var clasp := false
					for weight: Vector2 in flex:
						if weight.y < 1.5: continue
						if weight.x > .0: clasp = true
						else: rigid = true
					assert(rigid == (not gear.has("hat")))
					assert(clasp == (not gear.has("hat") and cut in [20, 22]))
				if cut in [3, 8, 17]:
					var free_tip := false
					for i in range(0, flex.size(), 8):
						assert(flex[i].x >= 0.0 and flex[i].x <= 1.0)
						if flex[i].x > 0.8: free_tip = true
					assert(free_tip)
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
				if cut == 3 and gear.is_empty():
					_check_motion(rig, paint)
				if cut == 9:
					var before: Vector3 = paint.get_shader_parameter("tip_displacement")
					data.hair_color = "#827aad"
					rig.build(data)
					assert(part.strands.mesh == mesh)
					assert(paint.get_shader_parameter("tip_displacement") == before)
					assert(paint.get_shader_parameter("tint") == Color(data.hair_color))
				await process_frame
			assert(seen.size() == 37)
		_check_fit(rig, data)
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
				for surface in source.node.mesh.get_surface_count():
					assert(source.node.get_surface_override_material(surface) == null)
	rig.free()
	print("HAIRSTYLES_OK: 2 genders x 40 styles x 4 outfits, peak added triangles ", peak_triangles)
	quit()

func _check_motion(rig: Rig, paint: ShaderMaterial) -> void:
	const STEP := 1.0 / 30.0
	for i in 12: rig.animate(STEP, 6.0)
	var running: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(running.z > 0.04)
	var lead: Vector3 = paint.get_shader_parameter("strand_lead")
	assert(lead.length() > .0001 and lead.length() <= .01201)
	for i in 10: rig.animate(STEP, 0.0, false, 5.0, 5.0)
	var rising: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(rising.y < -0.01 and rising.x < -0.02)
	for i in 10: rig.animate(STEP, 0.0, false, -7.0, -5.0)
	var falling: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(falling.y > 0.015 and falling.x > 0.02)
	for i in 5: rig.animate(STEP)
	var landed: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(landed.y < 0.0)
	for i in 12: rig.animate_swim(STEP, 1.0, 1.4)
	var floating: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(floating.y > 0.03 and floating.z > running.z)
	rig.animate(STEP)
	var settling: Vector3 = paint.get_shader_parameter("tip_displacement")
	assert(settling.z > 0.0 and settling.z < floating.z)
	for i in 45: rig.animate(STEP)
	assert(paint.get_shader_parameter("tip_displacement") == Vector3.ZERO)
	assert(paint.get_shader_parameter("strand_lead") == Vector3.ZERO)

func _check_fit(rig: Rig, data: Dictionary) -> void:
	data.merge(Profile.hair_choice(data.gender, 3), true)
	data.wardrobe = {}
	rig.build(data)
	var part := rig.hair_accessory
	var plain := part.strands.mesh
	data.wardrobe = {"backpack":"herb_lilac"}
	rig.build(data)
	assert(part.strands.mesh == plain) # Hip pouches have no effect on the hair.
	data.wardrobe = {"backpack":"forest_pack"}
	rig.build(data)
	var forest := part.strands.mesh
	assert(forest.get_aabb().end.z > plain.get_aabb().end.z + 0.06)
	data.wardrobe = {"backpack":"sand_pack"}
	rig.build(data)
	assert(part.strands.mesh != forest)
	data.wardrobe = {"hat":"field_hat"}
	rig.build(data)
	var brim := part.strands.mesh.get_aabb()
	data.wardrobe = {"hat":"berry_beanie"}
	rig.build(data)
	assert(brim.end.y > part.strands.mesh.get_aabb().end.y)
