extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Studio := preload("res://scripts/studio.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var studio := (load("res://tests/studio_preview.tscn") as PackedScene).instantiate() as Studio
	studio.managed = true
	studio.editing = true
	studio.save_path = "user://face_workshop_%d.json" % OS.get_process_id()
	studio.data = {"name": "临风", "face_width": 57.0, "wardrobe": {"glasses": "round_gold"}}
	assert(Profile.write_record({"format": Profile.FORMAT, "version": 1, "character": studio.data}, studio.save_path) == OK)
	root.add_child(studio)
	await process_frame
	var original := studio.data.duplicate(true)
	for gender: String in Profile.GENDERS:
		var start := Profile.defaults(gender)
		assert(start == start.merged(Profile.hair_choice(gender, 0), true))
	_check_hair_binds(studio.avatar)
	studio.avatar.build(original)
	assert(studio.view_mode == 1 and studio.reference_face == original)
	assert(original.cheek_fullness == 50.0 and original.nose_width == 50.0 and original.lip_fullness == 50.0)
	assert(not studio.parameters.find_child("face_width", true, false))
	var round_face := studio.parameters.find_child("FaceChoice1", true, false) as Button
	assert(round_face.text == "柔圆")
	round_face.pressed.emit()
	var shape := Profile.face_choice("female",1)
	assert(studio.data.cheek_fullness == shape.cheek_fullness and studio.data.bangs == original.bangs)
	assert(studio.data.wardrobe == original.wardrobe and studio.data.name == original.name)
	assert(studio.avatar.settings == studio.data and studio.undo_stack.size() == 1)
	studio.compare_button.button_down.emit()
	assert(studio.avatar.settings == original)
	studio.compare_button.button_up.emit()
	assert(studio.avatar.settings == studio.data)
	studio._select_category(Studio.Pane.HAIR)
	assert(not studio.parameters.find_child("hair_length", true, false))
	assert(studio.parameters.find_children("HairChoice*", "Button", true, false).size() == 40)
	assert(studio.parameters.find_child("HairChoice1", true, false).icon is AtlasTexture)
	var first_page := studio.data.duplicate(true)
	studio.hair_pages.get_child(1).pressed.emit()
	assert(studio.data == first_page and not studio.parameters.find_child("HairChoice1",true,false).visible)
	var last := studio.parameters.find_child("HairChoice19",true,false) as Button
	assert(last.visible and last.icon is AtlasTexture)
	var last_icon := last.icon
	_check_hair_color(studio)
	assert(studio.hair_page == 1 and last.visible and studio.data == first_page)
	last.pressed.emit()
	assert(studio.hair_page == 1 and studio.data.hair_style == 19)
	assert(last.get_theme_stylebox("normal").border_width_top == 2)
	assert(last.get_theme_color("icon_normal_color") == Color.WHITE)
	assert(studio.avatar.hair_accessory.strands.mesh.get_surface_count() == 1)
	studio._undo()
	assert(studio.hair_page == 0 and studio.data == first_page)
	assert(not last.visible and last.get_theme_stylebox("normal").border_width_top == 1)
	studio._redo()
	assert(studio.hair_page == 1 and studio.data.hair_style == 19)
	assert(studio.parameters.find_child("HairChoice19", true, false) == last and last.icon == last_icon)
	assert(last.visible and last.get_theme_stylebox("normal").border_width_top == 2)
	studio._reset_category()
	assert(studio.data.hair_style == 0 and studio.data.wardrobe == original.wardrobe)
	var hair := studio.parameters.find_child("HairChoice1", true, false) as Button
	var original_skeleton: Skeleton3D = studio.avatar.skeleton
	hair.pressed.emit()
	assert(studio.avatar.skeleton == original_skeleton and studio.avatar.current_style == original.outfit_base)
	assert(studio.data.bangs == 1 and studio.data.hair_length == Profile.hair_choice("female",1).hair_length)
	assert(studio.data.cheek_fullness == shape.cheek_fullness and studio.data.hair_color == original.hair_color)
	studio._undo()
	assert(studio.data.bangs == original.bangs and studio.data.cheek_fullness == shape.cheek_fullness)
	studio._redo()
	assert(studio.data.bangs == 1)
	studio._select_category(Studio.Pane.FEATURES)
	assert(studio.parameters.find_children("Feature*_*", "Button", true, false).size() == 24)
	var before_detail := studio.data.duplicate(true)
	for group in Profile.FEATURE_GROUPS.size():
		(studio.parameters.find_child("Feature%d_2" % group, true, false) as Button).pressed.emit()
		assert(studio._matches(Profile.feature_choice("female", group, 2)))
	assert(studio.data.nose_height == 76.0 and studio.data.eye_tilt == 77.0)
	assert(studio.data.face_width == shape.face_width and studio.data.hair_style == before_detail.hair_style)
	studio._undo()
	assert(studio.data.brow_density == before_detail.brow_density and studio.data.eye_tilt == 77.0)
	studio._undo()
	assert(studio.data.blush == before_detail.blush and studio.data.lip_fullness == 76.0)
	studio._redo()
	assert(studio.data.blush == 66.0)
	studio._redo()
	assert(studio.data.brow_density == 89.0)
	studio._select_category(Studio.Pane.COLORS)
	assert(studio.parameters.find_children("*", "ColorPickerButton", true, false).is_empty())
	var save_key := InputEventKey.new()
	save_key.keycode = KEY_S
	save_key.ctrl_pressed = true
	save_key.pressed = true
	root.push_input(save_key, true)
	assert(Profile.read(studio.save_path) == studio.data and studio.reference_face == studio.data)
	studio._set_gender("male")
	studio._select_category(Studio.Pane.FACE)
	assert((studio.parameters.find_child("FaceChoice1",true,false) as Button).text == "硬朗")
	(studio.parameters.find_child("FaceChoice1",true,false) as Button).pressed.emit()
	assert(studio.data.jaw == Profile.face_choice("male",1).jaw and studio.avatar.masculine)
	studio._select_category(Studio.Pane.HAIR)
	var male_hair := studio.parameters.find_child("HairChoice2",true,false) as Button
	assert(male_hair.icon.atlas == Studio.HAIR_PORTRAITS.male and male_hair.text == Profile.hair_styles("male")[2])
	male_hair.pressed.emit()
	assert(studio.data.bangs == 2 and studio.data.jaw == Profile.face_choice("male",1).jaw)
	studio._set_gender("female")
	assert(studio.data == studio.reference_face and not studio.avatar.masculine)
	var female_hair := studio.parameters.find_child("HairChoice2",true,false) as Button
	assert(female_hair.icon.atlas == Studio.HAIR_PORTRAITS.female and female_hair.text == Profile.hair_styles("female")[2])
	for style in [0, 1]:
		var profile := Profile.defaults()
		profile.outfit_base = style
		profile.bangs = style
		_check_landmarks(studio.avatar, profile)
		_check_expressions(studio.avatar, profile)
	studio._select_category(Studio.Pane.BODY)
	assert(studio.view_mode == 2)
	assert(studio.parameters.find_children("*", "HSlider", true, false).is_empty())
	assert(studio.parameters.find_children("*", "SpinBox", true, false).is_empty())
	for i in Profile.BUILD_STYLES.size():
		(studio.parameters.find_child("BuildChoice%d" % i, true, false) as Button).pressed.emit()
		assert(studio._matches(Profile.build_choice("female", i)))
		assert(studio.data.body_height == original.body_height)
	var chosen := studio.data.duplicate(true)
	(studio.parameters.find_child("HeightChoice3",true,false) as Button).pressed.emit()
	assert(studio.data.body_height == 85.0 and studio.data.hip_size == chosen.hip_size)
	studio._undo()
	assert(studio.data == chosen)
	studio._redo()
	assert(studio.data.body_height == 85.0)
	# Retain support for hand-edited and old continuous values on load.
	assert(Profile.validate({"chest_size": 101}).chest_size == 100)
	assert(Profile.validate({"chest_size": -7}).chest_size == 0)
	assert(Profile.validate({"chest_size": 37.5}).chest_size == 37.5)
	assert(Profile.validate({"chest_size": NAN}).chest_size == 50)
	studio._process(0.016)
	assert(is_equal_approx(studio.avatar.model.scale.y, 2.35 * 1.105))
	studio._apply_preset(4)
	assert(studio.data.hip_size == chosen.hip_size and studio.data.body_height == 85)
	studio._reset_category()
	assert(studio.data.body_build == 50 and studio.data.chest_size == 50)
	studio._undo()
	assert(studio.data.body_build == chosen.body_build and studio.data.chest_size == chosen.chest_size)
	assert(Profile.write(studio.data, studio.save_path) == OK)
	assert(Profile.read(studio.save_path) == studio.data)
	_check_unchanged_edits(studio)
	for style in [0, 1]:
		_check_body(studio.avatar, style)
	preload("res://tests/cosmetic_fixture.gd").clear(studio.save_path)
	DirAccess.remove_absolute(studio.save_path)
	studio.free()
	print("MORPH_FACE_WORKSHOP_OK: face and hair presets, gender drafts, undo, legacy save, facial rigs and body controls")
	quit()

func _check_hair_color(studio: Studio) -> void:
	var panel := studio.parameters
	var old := studio.hair_swatches.get_child(0) as Button
	var next := studio.hair_swatches.get_child(3) as Button
	assert(old.icon != null and next.icon == null)
	next.pressed.emit()
	assert(studio.data.hair_color == Studio.HAIR_COLORS[3] and studio.avatar.settings == studio.data)
	assert(old.icon == null and next.icon != null and next.get_theme_stylebox("normal").border_width_top == 2)
	studio._undo()
	assert(studio.parameters == panel and old.icon != null and next.icon == null)
	assert(next.get_theme_stylebox("normal").border_width_top == 1)

func _check_unchanged_edits(studio: Studio) -> void:
	# Undo just returned to preset 4 with a body change still available to redo.
	var saved := studio.data.duplicate(true)
	var depth := studio.undo_stack.size()
	var redo := studio.redo_stack.duplicate(true)
	var preview := studio.avatar.settings
	assert(saved.preset == 4 and not redo.is_empty())
	studio.preset_buttons[4].pressed.emit()
	assert(studio.undo_stack.size() == depth and studio.redo_stack == redo)
	assert(is_same(preview, studio.avatar.settings) and not studio.redo_button.disabled)
	studio._redo()
	assert(studio.data == redo.back())
	studio._undo()
	assert(studio.data == saved)

	studio._reset_wardrobe()
	studio._reset_all()
	var initial := studio.data.duplicate(true)
	assert(initial.preset == 0 and initial.wardrobe.is_empty())
	# Defaults and the first preset share an id but have different face data.
	studio._apply_preset(0)
	var first := studio.data.duplicate(true)
	assert(first != initial)
	studio._undo()
	depth = studio.undo_stack.size()
	preview = studio.avatar.settings
	studio._set_saved_status()
	var status := studio.save_button.tooltip_text
	studio._reset_wardrobe()
	studio._reset_category()
	studio._reset_all()
	studio.name_field.text_changed.emit(initial.name)
	assert(studio.data == initial and studio.save_button.tooltip_text == status)
	assert(is_same(preview, studio.avatar.settings) and studio.undo_stack.size() == depth)
	assert(not studio.redo_button.disabled)
	studio._redo()
	assert(studio.data == first)
	studio._select_category(Studio.Pane.HAIR)
	studio._set_bangs(5)
	studio._undo()
	depth = studio.undo_stack.size()
	studio._set_bangs(first.hair_style)
	assert(studio.data == first and studio.undo_stack.size() == depth)
	studio._redo()
	assert(studio.data.hair_style == 5)
	studio._undo()
	assert(studio.data == first)

func _check_landmarks(avatar: MorphAvatar, profile: Dictionary) -> void:
	avatar.build(profile)
	var mouth := avatar.mouth_y
	var eye := avatar.eye_y
	var probes := PackedVector3Array([
		Vector3(0.061, mouth + 0.019, -0.081), Vector3(0.015, lerpf(mouth, eye, 0.40), -0.093),
		Vector3(0.012, mouth + 0.007, -0.090), Vector3(0.0, eye + 0.091, -0.052)])
	for i in Profile.FINE_FEATURES.size():
		var key: String = Profile.FINE_FEATURES[i]
		profile[key] = 0.0
		avatar.build(profile)
		var low := avatar._deform(probes[i], "Face")
		profile[key] = 100.0
		avatar.build(profile)
		assert(low.distance_to(avatar._deform(probes[i], "Face")) > 0.005, key)
		if avatar.native_geometry:
			var result: Array = ClassDB.class_call_static(&"MorphClothKernel", &"morph_vertices", probes, avatar._morph_coefficients(), 4)
			assert(result.size() == 1)
			for j in probes.size():
				assert(avatar._deform(probes[j], "Face").distance_to(result[0][j]) < 0.00001)
		profile[key] = 50.0

func _check_expressions(avatar: MorphAvatar, profile: Dictionary) -> void:
	avatar.build(profile)
	var face := avatar.expression_face
	assert(is_instance_valid(face))
	var mesh := face.mesh as ArrayMesh
	assert(mesh.get_blend_shape_count() == 4)
	var displacements := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for i in mesh.get_surface_count():
		var neutral: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var targets := mesh.surface_get_blend_shape_arrays(i)
		for j in targets.size():
			var pose: PackedVector3Array = targets[j][Mesh.ARRAY_VERTEX]
			for k in pose.size():
				displacements[j] = maxf(displacements[j], neutral[k].distance_to(pose[k]))
	for amount in displacements:
		assert(amount > 0.001 and amount < 0.05, str(displacements))
	profile.eyelid_open = 0.0
	profile.brow_arch = 100.0
	profile.pupil_size = 84.0
	profile.hair_sheen = 75.0
	profile.lip_color = "#a76680"
	profile.lip_tint = 61.0
	profile.freckles = 57.0
	avatar.build(profile)
	assert(mesh == face.mesh and face.get_blend_shape_value(0) > 0.4 and face.get_blend_shape_value(2) > 0.5)
	for source in avatar.sources:
		for i in source.roles.size():
			var material: ShaderMaterial = source.materials[i]
			var role: String = source.roles[i]
			if role.contains("EyeIris"):
				assert(is_equal_approx(material.get_shader_parameter("pupil_size"), 0.84))
			if role.contains("HAIR"):
				assert(is_equal_approx(material.get_shader_parameter("hair_sheen"), 0.75))
			if role.contains("Face") and role.contains("SKIN"):
				assert(is_equal_approx(material.get_shader_parameter("freckles"), 0.57))
				assert(material.get_shader_parameter("lip_color") == Color("#a76680"))
				assert(is_equal_approx(material.get_shader_parameter("lip_tint"), 0.61))
	profile.eyelid_open = 100.0
	profile.brow_arch = 0.0
	avatar.build(profile)
	assert(face.get_blend_shape_value(1) > 0.5 and face.get_blend_shape_value(3) > 0.4)
	avatar._blink_clock = avatar._next_blink
	avatar.animate(0.09)
	assert(is_equal_approx(face.get_blend_shape_value(0), 1.0) and is_zero_approx(face.get_blend_shape_value(1)))
	avatar.animate_swim(0.2, 0, 1)
	assert(is_zero_approx(face.get_blend_shape_value(0)) and face.get_blend_shape_value(1) > 0.5 and mesh == face.mesh)

func _check_body(avatar: MorphAvatar, style: int) -> void:
	var data := Profile.defaults()
	data.outfit_base = style
	data.bangs = style
	data.wardrobe = {"top": "cream_knit", "pants": "cargo"}
	avatar.build(data)
	var fitted: Skin = avatar.wardrobe_nodes.top.skin
	assert(fitted != null and fitted == avatar.wardrobe_nodes.pants.skin)
	var neutral := {}
	for i in fitted.get_bind_count():
		var bone := String(fitted.get_bind_name(i))
		if bone.is_empty():
			bone = avatar.skeleton.get_bone_name(fitted.get_bind_bone(i))
		neutral[bone] = [i, fitted.get_bind_pose(i)]
	# Measure the bind-space displacement of the fitted garment on both rigs.
	var bust_index: int = neutral["J_Sec_L_Bust1"][0]
	var base: Transform3D = neutral["J_Sec_L_Bust1"][1]
	var sample := base.affine_inverse().origin + Vector3.FORWARD * 0.03
	var last_z := INF
	for cup: String in Profile.CHEST_CUPS:
		data.chest_size = Profile.CHEST_CUPS[cup]
		avatar.build(data)
		var delta_pose := base.affine_inverse() * fitted.get_bind_pose(bust_index)
		var z := (delta_pose * sample).z
		assert(z < last_z, cup)
		last_z = z
		assert(fitted.get_bind_pose(neutral.J_Bip_C_UpperChest[0]).is_equal_approx(neutral.J_Bip_C_UpperChest[1]))
	var maximum := fitted.get_bind_pose(bust_index)
	avatar.body_shape.apply({"chest_size": 500.0})
	assert(fitted.get_bind_pose(bust_index).is_equal_approx(maximum))
	for key in Profile.BODY_FEATURES:
		data[key] = 100.0
	avatar.build(data)
	for bone in ["J_Bip_C_Chest", "J_Bip_C_Hips", "J_Bip_L_UpperLeg", "J_Bip_R_UpperArm"]:
		assert(not fitted.get_bind_pose(neutral[bone][0]).is_equal_approx(neutral[bone][1]), bone)
	for bone in ["J_Bip_C_Head", "J_Bip_R_Hand"]:
		assert(fitted.get_bind_pose(neutral[bone][0]).is_equal_approx(neutral[bone][1]), bone)
	var other := MorphAvatar.new()
	root.add_child(other)
	other.build(Profile.defaults().merged({"outfit_base": style, "bangs": style, "wardrobe": data.wardrobe}, true))
	var independent: Skin = other.wardrobe_nodes.top.skin
	assert(independent != fitted)
	var hip: Array = neutral["J_Bip_C_Hips"]
	assert(independent.get_bind_pose(hip[0]).is_equal_approx(hip[1]))
	other.free()

# Compare the authored and transferred fringe in the same head-local frame.
func _check_hair_binds(avatar: MorphAvatar) -> void:
	var native := {}
	for foreign in [false, true]:
		for cut in [0, 1]:
			var data := Profile.defaults()
			data.outfit_base = 1 - cut if foreign else cut
			data.merge(Profile.hair_choice("female", cut), true)
			data.wardrobe = {"hat":"field_hat", "top":"cream_knit", "pants":"denim"}
			avatar.build(data)
			var rig := avatar.skeleton
			var head := rig.find_bone("J_Bip_C_Head")
			var space := rig.get_bone_global_rest(head).affine_inverse()
			var visible := 0
			for source in avatar.sources:
				if not source.has("hair_variant") or not source.node.visible:
					continue
				visible += 1
				assert(source.hair_variant == cut)
				var points: PackedVector3Array = space * source.arrays[0][Mesh.ARRAY_VERTEX]
				if foreign:
					assert(source.node.skin.get_bind_count() == 1)
					assert(source.node.skin.get_bind_bone(0) == head)
					assert(source.node.skin.get_bind_pose(0).is_equal_approx(space))
					assert(points.size() == native[cut].size())
					for k in range(0, points.size(), 19):
						assert(points[k].distance_to(native[cut][k]) < 0.00001)
				else:
					native[cut] = points
			assert(visible == 1)
			var top: Node3D = avatar.wardrobe_nodes.top
			for style in Profile.FEMALE_HAIR_STYLES.size():
				data.merge(Profile.hair_choice("female", style), true)
				avatar.build(data)
				assert(avatar.skeleton == rig and avatar.wardrobe_nodes.top == top)
				assert(avatar.current_style == data.outfit_base)
				avatar.animate(0.016, 4.5, true, 0.0, 0.5)
