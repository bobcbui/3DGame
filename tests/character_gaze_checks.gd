extends SceneTree
## Measure gaze relative to the character's forward axis. The iris anchors
## rotate together, while the upper eye sets carrying lids stay at rest.
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Profile := preload("res://scripts/character_profile.gd")
var failures := 0
var actor: MorphAvatar
var samples := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for implementation in [Hybrid, MorphAvatar]:
		actor = implementation.new()
		root.add_child(actor)
		for style in [0, 1, 2, 0]:
			var data := Profile.defaults("male" if style == 2 else "female")
			data.outfit_base = mini(style, 1)
			actor.build(data)
			await process_frame
			for hz in [10, 12, 30, 60, 120]:
				_check_rig(hz, style)
		actor.free()
	await process_frame
	print("samples=", samples, " failures=", failures)
	if not failures: print("CHARACTER_GAZE_OK")
	quit(int(failures > 0))

func _check_rig(hz: int, style: int) -> void:
	var rig := actor.skeleton
	var head := rig.find_bone("J_Bip_C_Head")
	var left := rig.find_bone("J_Adj_L_FaceEye")
	var right := rig.find_bone("J_Adj_R_FaceEye")
	var dt := 1. / hz
	actor._blink_clock = 0.
	actor._next_blink = 500.
	for mode in ["idle", "walk", "run", "turn", "swim"]:
		var original := 0.
		var actual := 0.
		var worst := 0.
		for frame in hz * 2:
			match mode:
				"idle": actor.animate(dt)
				"walk": actor.animate(dt, 1.8)
				"run": actor.animate(dt, 5.8)
				"turn": actor.animate(dt, 3.2, true, 0., -2.5 if frame < hz else 2.5)
				"swim": actor.animate_swim(dt, 2., 1.4)
			var base := (-rig.get_bone_global_pose(head).basis.z).angle_to(Vector3.FORWARD)
			var a := -rig.get_bone_global_pose(left).basis.z
			var b := -rig.get_bone_global_pose(right).basis.z
			assert(a.angle_to(b) < .00001)
			for eye in [left, right]:
				var parent := rig.get_bone_parent(eye)
				assert(rig.get_bone_pose(parent).basis.is_equal_approx(rig.get_bone_rest(parent).basis))
				var angles := rig.get_bone_pose_rotation(eye).get_euler()
				assert(absf(angles.y) <= deg_to_rad(1.41))
				assert(absf(angles.x) <= deg_to_rad(.76))
			var final := a.angle_to(Vector3.FORWARD)
			original += base
			actual += final
			worst = maxf(worst, final - base)
			samples += 1
		if hz == 60:
			print("rig=", style, " mode=", mode, " head=%.3f gaze=%.3f worst=%.5f" % [
					rad_to_deg(original / (2 * hz)), rad_to_deg(actual / (2 * hz)), rad_to_deg(worst)])
		if worst > deg_to_rad(.1) or actual >= original: failures += 1
	actor._next_blink = actor._blink_clock
	actor.animate(.09)
	assert(actor._blink_amount == 1.)
	for eye in [left, right]:
		assert(rig.get_bone_pose(eye).basis.is_equal_approx(rig.get_bone_rest(eye).basis))
	actor.animate(.3)
