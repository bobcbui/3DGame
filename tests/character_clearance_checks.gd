extends SceneTree
## Compare the hand solver with the actual worn meshes and current inverse bind
## transforms. This checks pre-shader skinning, not the fabric's visual relief.
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Outfit := preload("res://scripts/outfit_clearance.gd")
const Profile := preload("res://scripts/character_profile.gd")
const FULL := {"top":"mint_jacket", "pants":"cargo", "shoes":"cream_shoes"}
const STEP := 1. / 60.
var stage := Node3D.new()
var samples := 0
var max_error := 0.
var max_hand := 0.
var max_forearm := 0.

func _initialize() -> void:
	create_timer(12.).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	root.add_child(stage)
	var native := Outfit.new().use_native_binding
	for base: String in ["Victoria", "Shino", "Rosewatch"]:
		_check(base, native)
		await process_frame
	if native: _check("Victoria", false)
	await process_frame
	assert(samples > 100)
	assert(max_error < .0005, "contact mesh differs from visible skin")
	assert(max_hand < .012, "hand clearance at rest or in stride")
	assert(max_forearm < .003, "forearm clearance after wrist adjustment")
	print("CHARACTER_CLEARANCE_OK vertices=%d max_skin_mm=%.3f max_hand_mm=%.3f max_forearm_mm=%.3f" %
		[samples, max_error * 1000., max_hand * 1000., max_forearm * 1000.])
	quit()

func _check(base: String, native: bool) -> void:
	var profile := Profile.defaults("male" if base == "Rosewatch" else "female")
	profile.outfit_base = int(base != "Victoria")
	profile.body_build = 100.
	profile.hip_size = 100.
	profile.wardrobe = FULL
	var actor := Hybrid.new()
	actor.motion.outfit.native_enabled = native
	MorphAvatar.spawn_in_world(stage, profile, .27, 1, actor)
	var cloth: Outfit = actor.motion.outfit
	assert(cloth.native_binding == native)
	_check_mesh(actor)
	_check_hands(actor)
	_probe_window(actor)
	for change: Dictionary in [
			{"body_build":0., "hip_size":0.},
			{"wardrobe":{"top":"cream_knit"}},
			{"wardrobe":{"pants":"cargo"}},
			{"wardrobe":{}},
			{"wardrobe":{"top":"night_jacket", "pants":"jogger"}},
			{"wardrobe":FULL},
			{"body_build":100., "hip_size":100.},
			{"wardrobe":{"pants":"cargo"}}]:
		profile.merge(change, true)
		actor.build(Profile.validate(profile))
		actor.animate(STEP)
		_check_mesh(actor)
		if native:
			for speed in [0., 5.6]:
				for i in 36:
					actor.animate(STEP, speed)
					if i >= 12: _check_hands(actor)
		else:
			actor.animate(STEP, 5.6)
			_check_hands(actor)
	if native:
		var variants: Dictionary = Outfit._native_bindings[actor.model.scene_file_path]
		assert(variants.size() <= Outfit.MAX_FITS_PER_MODEL)
	actor.free()

func _probe_window(actor: MorphAvatar) -> void:
	# Repeat each side within a tick, crossing the cached box on all axes.
	# The cached subset must produce the same contacts in the original order.
	var rig := actor.skeleton
	var cloth: Outfit = actor.motion.outfit
	for frame in 2:
		actor.animate(STEP, 4.)
		var hip := rig.get_bone_global_pose(actor.motion.pelvis).affine_inverse()
		cloth.update(rig, hip)
		for limb in actor.motion.limbs:
			var hand: PackedVector3Array = actor.motion._hand_points(limb, hip)
			var side: float = -limb.side
			for shift: Vector3 in [Vector3.ZERO, Vector3(.006, .01, .012),
					Vector3(-.102 * side, .02, .04), Vector3(0., .15, -.09), Vector3.ZERO]:
				var points := hand.duplicate()
				for k in points.size(): points[k] += shift
				var faces := cloth.nearby(points, side)
				if cloth.native_enabled:
					var full: PackedInt32Array = ClassDB.class_call_static(Outfit.KERNEL,
							&"nearby", cloth.native_mesh, cloth.owners, cloth.face_order, points, int(side))
					assert(faces == full)
				var direct := Outfit.Touch.new()
				var reference := Outfit.Touch.new()
				var value := cloth.contact_nearby(points, limb.probe_radii, side, PackedFloat32Array(), direct)
				var slow := cloth.contact(points, limb.probe_radii, side, faces, PackedFloat32Array(), reference)
				assert(value == slow and direct.face == reference.face and direct.position == reference.position)

func _check_hands(actor: MorphAvatar) -> void:
	var motion = actor.motion
	var rig := actor.skeleton
	var hip := rig.get_bone_global_pose(motion.pelvis).affine_inverse()
	motion.outfit.update(rig, hip)
	for limb in motion.limbs:
		var points: PackedVector3Array = motion._hand_points(limb, hip)
		var hit: Vector2 = motion.outfit.contact_nearby(points, limb.probe_radii, -limb.side)
		assert(hit.is_finite())
		max_hand = maxf(max_hand, hit.x * rig.global_basis.y.length())
		# Sample the final joint locations, after hand and sleeve corrections.
		var elbow := hip * rig.get_bone_global_pose(limb.elbow).origin
		var forearm := PackedVector3Array()
		for t: float in motion.FOREARM_SAMPLES:
			forearm.append(elbow.lerp(points[0], t))
		var arm_hit: Vector2 = motion.outfit.contact_nearby(forearm, motion.forearm_radii, -limb.side)
		assert(arm_hit.is_finite())
		max_forearm = maxf(max_forearm, arm_hit.x * rig.global_basis.y.length())

func _check_mesh(actor: MorphAvatar) -> void:
	var rig := actor.skeleton
	var hip := rig.get_bone_global_pose(actor.motion.pelvis).affine_inverse()
	var cloth: Outfit = actor.motion.outfit
	cloth.update(rig, hip)
	var cursor := 0
	for source in actor.sources:
		var body := source.node as MeshInstance3D
		for i in source.roles.size():
			if "CLOTH" not in source.roles[i]: continue
			var material := body.get_active_material(i) as ShaderMaterial
			if material.get_shader_parameter("wardrobe_hidden"): continue
			cursor = _surface(cloth, rig, hip, body, i, cursor)
	for slot in ["top", "pants", "shoes", "original"]:
		var piece := actor.wardrobe_nodes.get(slot) as MeshInstance3D
		if not piece or not piece.visible: continue
		for i in piece.mesh.get_surface_count():
			cursor = _surface(cloth, rig, hip, piece, i, cursor)
	assert(cursor > 0 and cursor == cloth.triangles.size(), "missing or hidden clothing in solver")

func _surface(cloth: Outfit, rig: Skeleton3D, hip: Transform3D,
		piece: MeshInstance3D, index: int, cursor: int) -> int:
	var arrays := piece.mesh.surface_get_arrays(index)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := points.size() if indices.is_empty() else indices.size()
	var per_vertex := binds.size() / points.size()
	assert(cursor + count <= cloth.triangles.size())
	for i in range(0, count, maxi(1, count / 11)):
		var v := i if indices.is_empty() else indices[i]
		var expected := Vector3.ZERO
		for j in per_vertex:
			var k := v * per_vertex + j
			if weights[k] == 0.: continue
			var bind := binds[k]
			var joint := piece.skin.get_bind_bone(bind)
			if joint < 0: joint = rig.find_bone(piece.skin.get_bind_name(bind))
			var offset := piece.skin.get_bind_pose(bind) * points[v]
			expected += (hip * rig.get_bone_global_pose(joint) * offset) * weights[k]
		var id := cloth.triangles[cursor + i]
		if not cloth.native_enabled: cloth._pose_face((cursor + i) / 3)
		var point := cloth.native_mesh[id] if cloth.native_enabled else cloth.posed[id]
		max_error = maxf(max_error, point.distance_to(expected) * rig.global_basis.y.length())
		samples += 1
	return cursor + count
