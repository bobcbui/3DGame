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
	assert(studio.view_mode == 1 and studio.reference_face == original)
	assert(original.cheek_fullness == 50.0 and original.nose_width == 50.0 and original.lip_fullness == 50.0)
	var slider := studio.parameters.find_child("cheek_fullness", true, false) as HSlider
	slider.drag_started.emit()
	slider.value = 67
	slider.value = 79
	slider.drag_ended.emit(true)
	assert(studio.undo_stack.size() == 1 and studio.data.cheek_fullness == 79.0)
	var number := studio.parameters.find_child("cheek_fullnessNumber", true, false) as SpinBox
	assert(number.value == 79 and studio.preview_pending)
	studio._process(0.016)
	assert(studio.avatar.settings == studio.data)
	studio.compare_button.button_down.emit()
	assert(studio.avatar.settings == original and studio.data.cheek_fullness == 79.0)
	studio.compare_button.button_up.emit()
	assert(studio.avatar.settings == studio.data and studio.undo_stack.size() == 1)
	var reset := studio.parameters.find_child("cheek_fullnessReset", true, false) as Button
	reset.pressed.emit()
	assert(reset.disabled and number.value == 50 and studio.data.face_width == 57.0)
	studio._undo()
	assert(studio.data.cheek_fullness == 79.0)
	studio._redo()
	assert(studio.data.cheek_fullness == 50.0)
	await process_frame
	var width := studio.parameters.find_child("face_width", true, false) as HSlider
	var history := studio.undo_stack.size()
	var rect := width.get_global_rect()
	var from := Vector2(rect.position.x + rect.size.x * 0.59, rect.get_center().y)
	var to := Vector2(rect.position.x + rect.size.x * 0.82, from.y)
	_mouse_button(from, true)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.relative = to - from
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	_mouse_button(to, false)
	assert(studio.data.face_width > 75 and studio.undo_stack.size() == history + 1)
	studio._undo()
	assert(studio.data.face_width == 57.0)
	studio._apply_preset(4)
	assert(studio.avatar.current_style == 1 and studio.data.preset == 4 and studio.data.name == original.name)
	assert(studio.data.wardrobe == original.wardrobe and studio.target_focus == studio._face_focus())
	studio._select_category(2)
	number = studio.parameters.find_child("nose_widthNumber", true, false) as SpinBox
	number.get_line_edit().grab_focus()
	number.get_line_edit().text = "84"
	var save_key := InputEventKey.new()
	save_key.keycode = KEY_S
	save_key.ctrl_pressed = true
	save_key.pressed = true
	root.push_input(save_key, true)
	assert(Profile.read(studio.save_path) == studio.data and studio.data.nose_width == 84)
	assert(studio.reference_face == studio.data)
	# Switch to a preset on the other rig before comparing with the saved portrait.
	studio._apply_preset(2)
	_mouse_button(studio.compare_button.get_global_rect().get_center(), true)
	assert(studio.avatar.current_style == 1)
	root.focus_exited.emit()
	assert(not studio.comparing and studio.avatar.current_style == 0)
	_mouse_button(studio.compare_button.get_global_rect().get_center(), false)
	for style in [0, 1]:
		var profile := Profile.defaults()
		profile.bangs = style
		_check_landmarks(studio.avatar, profile)
		_check_expressions(studio.avatar, profile)
	studio._select_category(1)
	for key in ["eyelid_open", "pupil_size", "brow_arch"]:
		var eye_control := studio.parameters.find_child(key + "Number", true, false) as SpinBox
		assert(eye_control != null)
		eye_control.value = 64
	studio._process(0.016)
	assert(studio.avatar.settings.pupil_size == 64.0)
	studio._reset_category()
	assert(studio.data.brow_arch == 50.0 and studio.data.pupil_size == 50.0)
	studio._undo()
	assert(studio.data.pupil_size == 64.0)
	studio._select_category(5)
	assert(studio.view_mode == 2)
	var chest := studio.parameters.find_child("chest_size", true, false) as HSlider
	assert(chest.max_value == Profile.CHEST_CUPS.E and chest.tick_count == 5)
	for cup: String in Profile.CHEST_CUPS:
		var choice := studio.parameters.find_child("Cup" + cup, true, false) as Button
		choice.pressed.emit()
		assert(choice.button_pressed and studio.data.chest_size == Profile.CHEST_CUPS[cup])
	assert(Profile.write(studio.data, studio.save_path) == OK)
	assert(Profile.read(studio.save_path).chest_size == 100.0)
	var chest_number := studio.parameters.find_child("chest_sizeNumber", true, false) as SpinBox
	chest_number.value = 101
	assert(chest.value == 100.0)
	chest_number.value = 83
	assert(chest.value == 83 and not studio.parameters.find_child("CupE", true, false).button_pressed)
	studio._undo()
	assert(studio.data.chest_size == 100 and studio.parameters.find_child("CupE", true, false).button_pressed)
	assert(Profile.validate({"chest_size": 101}).chest_size == 100)
	assert(Profile.validate({"chest_size": -7}).chest_size == 0)
	assert(Profile.validate({"chest_size": 37.5}).chest_size == 37.5)
	assert(Profile.validate({"chest_size": NAN}).chest_size == 50)
	for key in Profile.BODY_FEATURES:
		assert(original[key] == 50.0)
		var control := studio.parameters.find_child(key + "Number", true, false) as SpinBox
		control.value = 85
	studio._process(0.016)
	assert(is_equal_approx(studio.avatar.model.scale.y, 2.35 * 1.105))
	studio._apply_preset(4)
	assert(studio.data.hip_size == 85 and studio.data.body_height == 85)
	studio._reset_category()
	assert(studio.data.body_build == 50 and studio.data.chest_size == 50)
	studio._undo()
	assert(studio.data.body_build == 85 and studio.data.chest_size == 85)
	assert(Profile.write(studio.data, studio.save_path) == OK)
	assert(Profile.read(studio.save_path) == studio.data)
	for style in [0, 1]:
		_check_body(studio.avatar, style)
	preload("res://tests/cosmetic_fixture.gd").clear(studio.save_path)
	DirAccess.remove_absolute(studio.save_path)
	studio.free()
	print("MORPH_FACE_WORKSHOP_OK: typed values, undo, baseline comparison, legacy save, both facial rigs")
	quit()

func _mouse_button(position: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = pressed
	button.position = position
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(button, true)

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
	other.build(Profile.defaults().merged({"bangs": style, "wardrobe": data.wardrobe}, true))
	var independent: Skin = other.wardrobe_nodes.top.skin
	assert(independent != fitted)
	var hip: Array = neutral["J_Bip_C_Hips"]
	assert(independent.get_bind_pose(hip[0]).is_equal_approx(hip[1]))
	other.free()
