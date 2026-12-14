extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/estate_cloth_checks.gd
## Compare the same live rig with and without reuse. Only animate() is timed.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Outfit := preload("res://scripts/outfit_clearance.gd")
const STEP := 1. / 60.

class CountedOutfit extends Outfit:
	var eager := false
	var skins := 0
	var searches := 0

	func update(rig: Skeleton3D, hip_inverse: Transform3D, defer_skin := false) -> void:
		if eager: _pose_valid = false
		super.update(rig, hip_inverse, defer_skin and not eager)

	func _skin_mesh() -> PackedVector3Array:
		skins += 1
		return super._skin_mesh()

	func nearby(points: PackedVector3Array, side: float) -> PackedInt32Array:
		searches += 1
		return super.nearby(points, side)

class RecheckMotion extends Motion:
	# Force a second search even if the panels did not require correction.
	func _press_skirt(hip_inverse: Transform3D, delta: float) -> bool:
		super._press_skirt(hip_inverse, delta)
		return true

class Trial:
	var body := CharacterBody3D.new()
	var cloth := CountedOutfit.new()
	var motion: Motion
	var actor: Avatar
	var rig: Skeleton3D
	var grip := BoneAttachment3D.new()
	var times := PackedInt64Array()
	var work := Vector2i.ZERO

	func _init(parent: Node, profile: Dictionary, eager: bool, native: bool) -> void:
		parent.add_child(body)
		cloth.eager = eager
		cloth.native_enabled = native
		motion = RecheckMotion.new() if eager else Motion.new()
		motion.outfit = cloth
		var hybrid := Hybrid.new()
		hybrid.motion = motion
		actor = Avatar.spawn_in_world(body, profile, .37, 1, hybrid)
		# Eye compensation fades during a blink. Compare identical inputs on both rigs.
		actor._blink_random.seed = 3021
		actor._next_blink = 1.25
		rig = actor.skeleton
		grip.bone_name = "J_Bip_R_Hand"
		rig.add_child(grip)
		assert(cloth.native_enabled == native)

	func tick(i: int) -> void:
		var speed := 0. if i < 24 or i >= 152 else (1.65 if i < 86 else 6.2)
		if i == 66 or i == 128:
			motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff" if i == 66 else "bow")
		if i in [72, 90, 132]:
			actor.play_combat_pose("bow_release" if i == 132 else "cast")
			if i == 72: motion.raise_stars()
		if i == 109: actor.play_dodge_pose(rig.global_basis.x.normalized(), .27)
		body.position -= rig.global_basis.z.normalized() * speed * STEP
		var before := Vector2i(cloth.skins, cloth.searches)
		var start := Time.get_ticks_usec()
		actor.animate(STEP, speed)
		if i >= 0:
			times.append(Time.get_ticks_usec() - start)
			work += Vector2i(cloth.skins, cloth.searches) - before

	func stats() -> String:
		times.sort()
		var total := 0
		for n in times: total += n
		return "mean=%.1f p50=%d p95=%d us skins=%d searches=%d" % [
			float(total) / times.size(), times[times.size() / 2], times[ceili(.95 * times.size()) - 1], work.x, work.y]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var solver := Outfit.new()
	if solver.use_native_binding: check_order()
	var profile := Avatar.Profile.defaults("female")
	if solver.native_enabled:
		var saved := compare(profile, true, 192)
		saved += compare(Avatar.Profile.defaults("male"), true, 192)
		assert(saved.x >= 0 and saved.y > 0)
	# Also exercise the script-only skin and collision path.
	compare(profile, false, 36)
	print("ESTATE_CLOTH_OK")
	quit()

func check_order() -> void:
	var signatures := {}
	for order in [["male", "female"], ["female", "male"]]:
		Outfit._native_bindings.clear()
		for gender: String in order:
			var profile := Avatar.Profile.defaults(gender)
			profile.outfit_base = 1
			if gender == "female": profile.bangs = 1
			var trial := Trial.new(root, profile, false, true)
			var cloth := trial.cloth
			assert(cloth.native_binding)
			var signature := [cloth.triangles, cloth.owners, cloth.cuff_faces, cloth.face_order,
				cloth.influence_starts, cloth.influence_joints, cloth.influence_offsets]
			if signatures.has(gender): assert(signatures[gender] == signature)
			signatures[gender] = signature
			trial.body.free()
		assert(Outfit._native_bindings.size() == 2)
	assert(signatures.male[0] != signatures.female[0])

func compare(profile: Dictionary, native: bool, frames: int) -> Vector2i:
	var full := Trial.new(root, profile, true, native)
	var live := Trial.new(root, profile, false, native)
	for i in range(-12, frames):
		# Alternate the order so neither rig always receives a warm cache.
		if i % 2 == 0:
			full.tick(i)
			live.tick(i)
		else:
			live.tick(i)
			full.tick(i)
		for bone in full.rig.get_bone_count():
			assert(full.rig.get_bone_pose(bone) == live.rig.get_bone_pose(bone))
		if i % 8 == 0: check_contacts(full, live)
	if native: check_snapshot(full, live)
	print("CLOTH ", profile.gender, " native=", native, " n=", frames, " full ", full.stats(), " reuse ", live.stats())
	full.body.free()
	live.body.free()
	return full.work - live.work

func check_contacts(full: Trial, live: Trial) -> void:
	var inverse := live.rig.get_bone_global_pose(live.motion.pelvis).affine_inverse()
	for limb in live.motion.limbs:
		var side := -limb.side
		var points := live.motion._hand_points(limb, inverse)
		for depth: float in [0., .105]:
			for k in points.size(): points[k].x -= side * depth
			var faces := full.cloth.nearby(points, side)
			assert(faces == live.cloth.nearby(points, side))
			var hit := full.cloth.contact(points, limb.probe_radii, side, faces)
			assert(hit == live.cloth.contact(points, limb.probe_radii, side, faces))
			var push := full.cloth.cuff_push(points, limb.probe_radii, int(side))
			assert(push == live.cloth.cuff_push(points, limb.probe_radii, int(side)))
	if live.cloth.native_enabled: assert(full.cloth.native_mesh == live.cloth.native_mesh)

func check_snapshot(full: Trial, live: Trial) -> void:
	var inverse := live.rig.get_bone_global_pose(live.motion.pelvis).affine_inverse()
	var joint := live.cloth.used_joints[0]
	var before := live.rig.get_bone_pose_position(joint)
	for raw: bool in [true, false]:
		var skins := live.cloth.skins
		for trial: Trial in [full, live]:
			# A later skeleton edit must not change a captured pose.
			trial.rig.set_bone_pose_position(joint, before + Vector3.RIGHT * (.000002 if raw else .002))
			trial.cloth.update(trial.rig, inverse, true)
			trial.rig.set_bone_pose_position(joint, before)
		assert(live.cloth.skins == skins)
		if not raw: check_contacts(full, live)
		assert(full.cloth.native_mesh == live.cloth.native_mesh)
		assert(live.cloth.skins == skins + 1)
	live.cloth.update(live.rig, inverse)
	var count := live.cloth.skins
	live.cloth.update(live.rig, inverse)
	assert(live.cloth.skins == count)
