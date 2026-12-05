extends SceneTree
var failed := false

func _initialize() -> void:
	call_deferred("_check")

func check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error("RUNTIME_CHECK_FAILED: " + description)

func snapshot(avatar: Node3D) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for source in avatar.sources:
		for i in source.node.mesh.get_surface_count():
			result.append(source.node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return result

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func jump_height(game, hold_frames: int) -> float:
	var start_y: float = game.player.position.y
	var peak := 0.0
	var airborne_frames := 0
	var took_off := false
	for i in 90:
		if i == 0:
			key(KEY_SPACE, true)
		if i == hold_frames:
			key(KEY_SPACE, false)
		await physics_frame
		peak = maxf(peak, game.player.position.y - start_y)
		if not game.player.is_on_floor():
			took_off = true
			airborne_frames += 1
		elif took_off:
			break
	key(KEY_SPACE, false)
	check(took_off and airborne_frames > 5 and game.player.is_on_floor(), "jump takes off and returns to ground")
	for i in 20:
		await physics_frame
	return peak

func check_walk_contact(game) -> void:
	key(KEY_D, true)
	for i in 38:
		await physics_frame
	var bones: Skeleton3D = game.character.skeleton
	var foot := bones.find_bone("J_Bip_L_Foot")
	var hips := bones.find_bone("J_Bip_C_Hips")
	var skirt := bones.find_bone("J_Sec_L_SkirtFront0")
	if skirt < 0:
		skirt = bones.find_bone("J_Sec_L_SkirtFront")
	var skirt_min := INF
	var skirt_max := -INF
	var samples := 0
	var max_slide := 0.0
	var first := Vector3.ZERO
	var tracking := false
	var max_hand_penetration := 0.0
	var saw_response := false
	var peak_fabric_bend := 0.0
	var thumb := bones.find_bone("J_Bip_L_Thumb3_end")
	var index_tip := bones.find_bone("J_Bip_L_Index3_end")
	var bind_span := bones.get_bone_global_rest(thumb).origin.distance_to(bones.get_bone_global_rest(index_tip).origin)
	var narrowest := INF
	var widest := 0.0
	for i in 100:
		await physics_frame
		var span := bones.get_bone_global_pose(thumb).origin.distance_to(bones.get_bone_global_pose(index_tip).origin)
		narrowest = minf(narrowest, span)
		widest = maxf(widest, span)
		if i % 8 == 0:
			var motion = game.character.motion
			for panel in motion.skirt_panels:
				peak_fabric_bend = maxf(peak_fabric_bend, panel.pressure.offset.length())
			var hip_inverse := bones.get_bone_global_pose(hips).affine_inverse()
			for limb in motion.limbs:
				var points: PackedVector3Array = motion._hand_points(limb, hip_inverse)
				var faces: PackedInt32Array = motion.outfit.nearby(points, -limb.side)
				var hit: Vector2 = motion.outfit.contact(points, limb.probe_radii, -limb.side, faces)
				max_hand_penetration = maxf(max_hand_penetration, hit.x)
				saw_response = saw_response or limb.outward_shift > 0.005
		var phase: float = game.character.motion.phase
		var drape := bones.get_bone_global_pose(hips).basis.inverse() * bones.get_bone_global_pose(skirt).basis
		skirt_min = minf(skirt_min, drape.get_euler().x)
		skirt_max = maxf(skirt_max, drape.get_euler().x)
		if phase > 0.13 and phase < 0.37:
			var ankle := bones.to_global(bones.get_bone_global_pose(foot).origin)
			if not tracking:
				first = ankle
			tracking = true
			max_slide = maxf(max_slide, Vector2(ankle.x - first.x, ankle.z - first.z).length())
			samples += 1
		else:
			tracking = false
	key(KEY_D, false)
	check(samples >= 12 and max_slide < 0.04, "support foot remains planted during walking")
	check(saw_response and max_hand_penetration < 0.008, "hand contact with the worn garment is resolved")
	check(peak_fabric_bend > 0.025, "walking hands displace a weighted skirt panel")
	check(widest < bind_span * 0.8 and widest - narrowest > 0.003, "walking fingers stay gathered and flex through the stride")
	check(skirt_max < 0.53 and skirt_min > -0.30 and skirt_max - skirt_min > 0.05, "skirt follows the stride within its drape limits")
	for i in 30:
		await physics_frame
	check_clear_arm(game.character)
	check_fabric_release(game.character)

func check_fabric_release(avatar) -> void:
	var motion = avatar.motion
	var rig: Skeleton3D = avatar.skeleton
	var hip_inverse := rig.get_bone_global_pose(motion.pelvis).affine_inverse()
	var left = motion.limbs[0]
	if left.cuff >= 0:
		var wrist := rig.get_bone_pose_rotation(left.hand)
		rig.set_bone_pose_rotation(left.hand, wrist * Quaternion.from_euler(Vector3(0, 0.48, 1.1)))
		for step in 16:
			motion._pose_cuffs(hip_inverse, 1.0 / 60.0)
		var moved := rig.get_bone_pose_position(left.cuff) - rig.get_bone_rest(left.cuff).origin
		check(moved.length() > 0.003, "a bent wrist pushes the skinned cuff with its knuckles")
		rig.set_bone_pose_rotation(left.hand, wrist)
		for step in 48:
			motion._pose_cuffs(hip_inverse, 1.0 / 60.0)
		check(left.cuff_spring.offset.length() < 0.0002, "cuff settles after the hand releases it")
	# Hold both arms clear while the skirt returns to its underlying gait pose.
	for limb in motion.limbs:
		rig.set_bone_pose_rotation(limb.arm, Quaternion.IDENTITY)
		rig.set_bone_pose_rotation(limb.elbow, Quaternion.IDENTITY)
	for step in 48:
		for panel in motion.skirt_panels:
			motion._pose_skirt(panel, 0.0, 0.0)
		motion.outfit.update(rig, hip_inverse)
		motion._press_skirt(hip_inverse, 1.0 / 60.0)
	for panel in motion.skirt_panels:
		check(panel.pressure.offset.length() < 0.0002, "released skirt settles without a persistent hand imprint")
	avatar.animate(1.0 / 60.0)

func check_clear_arm(avatar) -> void:
	var motion = avatar.motion
	var bones: Skeleton3D = avatar.skeleton
	var limb = motion.limbs[0]
	var arm := bones.get_bone_pose_rotation(limb.arm)
	var elbow := bones.get_bone_pose_rotation(limb.elbow)
	var wrist := bones.get_bone_pose_rotation(limb.hand)
	var previous_shift: float = limb.outward_shift
	var previous_lift: float = limb.contact_lift
	var previous_elbow_shift: float = limb.elbow_shift
	bones.set_bone_pose_rotation(limb.arm, Quaternion.IDENTITY)
	bones.set_bone_pose_rotation(limb.elbow, Quaternion.IDENTITY)
	limb.outward_shift = 0.0
	limb.contact_lift = 0.0
	limb.elbow_shift = 0.0
	var hips := bones.get_bone_global_pose(motion.pelvis)
	motion.outfit.update(bones, hips.affine_inverse())
	motion._clear_outfit(limb, hips, hips.affine_inverse(), 1.0 / 60.0)
	motion._clear_forearm(limb, hips, hips.affine_inverse(), 1.0 / 60.0)
	check(bones.get_bone_pose_rotation(limb.arm).is_equal_approx(Quaternion.IDENTITY)
		and bones.get_bone_pose_rotation(limb.elbow).is_equal_approx(Quaternion.IDENTITY)
		and bones.get_bone_pose_rotation(limb.hand).is_equal_approx(wrist), "no hand pose correction without contact")
	bones.set_bone_pose_rotation(limb.arm, arm)
	bones.set_bone_pose_rotation(limb.elbow, elbow)
	bones.set_bone_pose_rotation(limb.hand, wrist)
	limb.outward_shift = previous_shift
	limb.contact_lift = previous_lift
	limb.elbow_shift = previous_elbow_shift

func check_ledge_jump(game, delay_frames: int, expected: bool) -> void:
	var platform := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 0.4, 3)
	collider.shape = box
	platform.add_child(collider)
	game.player.get_parent().add_child(platform)
	platform.global_position = Vector3(0, 8, 0)
	game.player.global_position = Vector3(0, 8.4, 0)
	game.player.velocity = Vector3.ZERO
	for i in 28:
		await physics_frame
	check(game.player.is_on_floor(), "player reaches the test ledge")
	platform.queue_free()
	for i in 8:
		await physics_frame
		if not game.player.is_on_floor():
			break
	for i in delay_frames:
		await physics_frame
	key(KEY_SPACE, true)
	for i in 6:
		await physics_frame
	check((game.player.velocity.y > 0.0) == expected, "ledge grace at frame %d" % delay_frames)
	key(KEY_SPACE, false)

func _check() -> void:
	var studio = load("res://tests/studio_preview.tscn").instantiate()
	root.add_child(studio)
	await process_frame
	check(studio.avatar.skeleton.get_bone_count() > 50, "rig loaded")
	var before := snapshot(studio.avatar)
	for parameter in ["face_width", "face_length", "jaw", "chin", "cheek_fullness", "eye_size", "eye_space", "eye_tilt", "eye_height", "brow", "nose_height", "nose_size", "nose_width", "mouth_width", "lip_fullness", "smile", "hair_length", "hair_volume"]:
		var original: float = studio.data[parameter]
		studio.data[parameter] = 90.0
		studio.avatar.build(studio.data)
		var after := snapshot(studio.avatar)
		var changed := false
		for i in before.size():
			for j in before[i].size():
				if before[i][j].distance_squared_to(after[i][j]) > 0.0000000001:
					changed = true
					break
			if changed:
				break
		check(changed, parameter + " deforms geometry")
		studio.data[parameter] = original
	studio.avatar.build(studio.data)
	studio._enter_world()
	await process_frame
	var game = studio.get_child(studio.get_child_count() - 1)
	for i in 45:
		await physics_frame
	check(game.player.is_on_floor(), "ground collision")
	var initial: Vector3 = game.player.position
	var bones: Skeleton3D = game.character.skeleton
	var knee := bones.find_bone("J_Bip_L_LowerLeg")
	var rest_knee := bones.get_bone_pose_rotation(knee)
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var largest_knee_bend := 0.0
	for i in 20:
		await physics_frame
		largest_knee_bend = maxf(largest_knee_bend, rest_knee.angle_to(bones.get_bone_pose_rotation(knee)))
	check(largest_knee_bend > 0.20, "knee flexes during stride")
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	check(game.player.position.distance_to(initial) > 0.5, "WASD movement")
	check(game.stamina < 99, "sprint drains stamina")
	for i in 10:
		await physics_frame
	await check_walk_contact(game)
	var stopped_knee := bones.get_bone_pose_rotation(knee)
	var low := await jump_height(game, 1)
	var high := await jump_height(game, 85)
	check(low > 0.35 and high > low + 0.35, "tap and hold produce distinct jump heights")
	key(KEY_SPACE, true)
	for i in 8:
		await physics_frame
	check(game.player.velocity.y > 0, "jump after brief anticipation")
	for i in 95:
		await physics_frame
	check(game.player.is_on_floor(), "holding jump lands without automatically taking off again")
	check(bones.get_bone_pose_rotation(knee).angle_to(stopped_knee) < 0.04, "landing settles into the pre-jump stance")
	key(KEY_SPACE, false)
	game._exit()
	await process_frame
	check(studio.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "return restores creator")
	studio.data.bangs = 0 if int(studio.data.bangs) == 1 else 1
	studio._enter_world()
	await process_frame
	game = studio.get_child(-1)
	for i in 45:
		await physics_frame
	await check_walk_contact(game)
	var floor_y: float = game.player.position.y
	var queued := false
	var landed := false
	var jumped_again := false
	key(KEY_SPACE, true)
	for i in 100:
		await physics_frame
		if i == 13:
			key(KEY_SPACE, false)
		if not queued and game.player.velocity.y < -2.0 and game.player.position.y < floor_y + 0.35:
			key(KEY_SPACE, true)
			queued = true
		elif queued:
			key(KEY_SPACE, false)
			landed = landed or game.player.is_on_floor()
			if landed and game.player.velocity.y > 2.0:
				jumped_again = true
				break
	check(jumped_again, "press shortly before contact launches a new jump after landing")
	await check_ledge_jump(game, 1, true)
	await check_ledge_jump(game, 9, false)
	game._exit()
	await process_frame
	print("MORPH_RUNTIME_CHECKS_", "FAILED" if failed else "OK", ": walk contacts, sprint, jump tap=", low, " hold=", high, ", landing, creator")
	quit(1 if failed else 0)
