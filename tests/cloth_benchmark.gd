extends SceneTree
## CPU timing for one character's animation update, excluding rendering and model loading.
const Avatar = preload("res://scripts/rigged_avatar.gd")
const Outfit = preload("res://scripts/outfit_clearance.gd")
const WARMUP := 72
const SAMPLES := 384
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var available := Outfit.new().native_enabled
	if not available:
		printerr("This comparison requires the Windows x86-64 Zig extension.")
		quit(1)
		return
	for style in [0, 1]:
		for native in [false, true]:
			var avatar := Avatar.new()
			avatar.motion.outfit.native_enabled = native
			root.add_child(avatar)
			avatar.scale = Vector3.ONE * 0.55
			var data := Avatar.defaults()
			data.outfit_base = style
			data.bangs = style
			avatar.build(data)
			var times := PackedInt64Array()
			for i in WARMUP + SAMPLES:
				avatar.position.z += 1.65 / 60.0
				var start := Time.get_ticks_usec()
				avatar.animate(1.0 / 60.0, 1.65)
				if i >= WARMUP:
					times.append(Time.get_ticks_usec() - start)
			times.sort()
			print("style=%d backend=%s samples=%d median_us=%d p95_us=%d" % [
				style, "zig" if native else "gdscript", SAMPLES, times[SAMPLES / 2], times[ceili(SAMPLES * 0.95) - 1]])
			if native:
				if not avatar.motion.outfit.native_enabled:
					failed = true
				_compare_contacts(avatar)
			avatar.free()
	quit(1 if failed else 0)

func _compare_contacts(avatar: Node3D) -> void:
	var motion = avatar.motion
	var native: Outfit = motion.outfit
	var reference := Outfit.new()
	reference.native_enabled = false
	reference.fit(motion.rig, avatar.sources)
	var pressed_samples := 0
	var clear_samples := 0
	var max_error := 0.0
	for i in 96:
		avatar.animate(1.0 / 60.0, 1.65)
		var inverse: Transform3D = motion.rig.get_bone_global_pose(motion.pelvis).affine_inverse()
		if i % 4 != 0:
			continue
		reference.update(motion.rig, inverse)
		native.update(motion.rig, inverse)
		for limb in motion.limbs:
			var side: float = -limb.side
			var hand: PackedVector3Array = motion._hand_points(limb, inverse)
			var gains := PackedFloat32Array()
			if i % 8 == 0:
				for k in hand.size():
					gains.append(1.0 + k * 0.1)
			# Include separated hands and hands pressed back into the fabric after IK.
			for offset: float in [0.0, -0.045, 0.14]:
				var points := hand.duplicate()
				for k in points.size():
					points[k].x += side * offset
				var ref_faces := reference.nearby(points, side)
				var zig_faces := native.nearby(points, side)
				var a := Outfit.Touch.new()
				var b := Outfit.Touch.new()
				var fused_touch := Outfit.Touch.new()
				var expected := reference.contact(points, limb.probe_radii, side, ref_faces, gains, a)
				var actual := native.contact(points, limb.probe_radii, side, zig_faces, gains, b)
				var fused := native.contact_nearby(points, limb.probe_radii, side, gains, fused_touch)
				if fused != actual or fused_touch.face != b.face or fused_touch.position != b.position:
					push_error("Single-pass Zig contact differs from the reusable candidate query.")
					failed = true
				max_error = maxf(max_error, actual.distance_to(expected))
				if a.face >= 0:
					pressed_samples += 1
					max_error = maxf(max_error, a.position.distance_to(b.position))
				else:
					clear_samples += 1
				if ref_faces != zig_faces or a.face != b.face:
					push_error("Candidate faces or the contacted triangle differ at frame %d." % i)
					failed = true
			var expected_cuff := reference.cuff_push(hand, limb.probe_radii, int(side))
			var actual_cuff := native.cuff_push(hand, limb.probe_radii, int(side))
			max_error = maxf(max_error, expected_cuff.distance_to(actual_cuff))
	if not native.cuff_faces.is_empty():
		var limb = motion.limbs[0]
		var rig: Skeleton3D = motion.rig
		var inverse := rig.get_bone_global_pose(motion.pelvis).affine_inverse()
		var wrist := rig.get_bone_pose_rotation(limb.hand)
		rig.set_bone_pose_rotation(limb.hand, wrist * Quaternion.from_euler(Vector3(0, 0.48, 1.1)))
		reference.update(rig, inverse)
		native.update(rig, inverse)
		var points: PackedVector3Array = motion._hand_points(limb, inverse)
		var expected := reference.cuff_push(points, limb.probe_radii, int(-limb.side))
		var actual := native.cuff_push(points, limb.probe_radii, int(-limb.side))
		max_error = maxf(max_error, actual.distance_to(expected))
		if expected.length() < 0.001:
			push_error("Bent-wrist comparison did not touch the cuff.")
			failed = true
		rig.set_bone_pose_rotation(limb.hand, wrist)
	if pressed_samples == 0 or clear_samples == 0 or max_error > 0.0001:
		push_error("Garment contact regression")
		failed = true
	print("contact samples: pressed=%d clear=%d max_difference=%.8f" % [pressed_samples, clear_samples, max_error])
