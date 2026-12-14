extends SceneTree
## Drive the actual fitted skeleton. Wrist displacement excludes root motion,
## shoulder and elbow speeds use local joint rotations, in radians per second.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const Motion := preload("res://scripts/character_motion.gd")
const G := Motion.Gesture
# Every directed transition between the three gestures and rest, once.
const ORDER := [G.RAISE_HAND, G.TURN_HERBS, G.RAKE_COALS, G.RAISE_HAND,
	G.RAKE_COALS, G.TURN_HERBS, G.RAISE_HAND, G.REST, G.TURN_HERBS,
	G.REST, G.RAKE_COALS, G.REST]

class Sample:
	var wrist := [Vector3.ZERO, Vector3.ZERO]
	var rotations: Dictionary[int, Quaternion] = {}
	var max_step := 0.
	var on_change := 0.
	var shoulder := 0.
	var elbow := 0.
	var hand := 0.
	var chest := 0.

	func angular(rig: Skeleton3D, bone: int, dt: float) -> float:
		var current := rig.get_bone_pose_rotation(bone)
		var angle := current.angle_to(rotations[bone]) if rotations.has(bone) else 0.
		rotations[bone] = current
		return angle / dt

	func record(motion: Motion, dt: float, changed := false) -> void:
		var rig := motion.rig
		var first := rotations.is_empty()
		chest = maxf(chest, angular(rig, motion.chest, dt))
		for i in 2:
			var limb := motion.limbs[i]
			var position := rig.global_basis * rig.get_bone_global_pose(limb.hand).origin
			assert(position.is_finite())
			if not first:
				var step := position.distance_to(wrist[i])
				max_step = maxf(max_step, step)
				if changed: on_change = maxf(on_change, step)
			wrist[i] = position
			shoulder = maxf(shoulder, angular(rig, limb.arm, dt))
			elbow = maxf(elbow, angular(rig, limb.elbow, dt))
			hand = maxf(hand, angular(rig, limb.hand, dt))

var passed := true
var actor: Avatar
var motion: Motion
var label: String
var dt: float
var max_error := 0.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for model in ["Victoria", "Shino", "Rosewatch"]:
		var profile := Avatar.Profile.defaults("male" if model == "Rosewatch" else "female")
		if model == "Shino":
			profile.outfit_base = 1
			profile.bangs = 1
		actor = Avatar.spawn_in_world(stage, profile, .6, 1, Hybrid.new())
		motion = actor.motion
		var holder := BoneAttachment3D.new()
		holder.bone_name = "J_Bip_R_Hand"
		actor.skeleton.add_child(holder)
		for hz in [30, 60, 120]:
			dt = 1. / hz
			label = "%s %d" % [model, hz]
			motion.elapsed = 0.
			motion.phase = 0.
			for frame in hz: actor.animate(dt)
			trade(holder)
			interrupt()
			walk()
			retarget()
		layers(holder)
		actor.free()
	stage.free()
	if passed: print("CHARACTER_GESTURE_OK")
	quit(0 if passed else 1)

func reach(i: int) -> Vector3:
	var limb := motion.limbs[i]
	var hand := motion.rig.get_bone_global_pose(limb.hand)
	var shoulder := motion.rig.get_bone_global_pose(limb.arm)
	return (hand.origin - shoulder.origin) / (limb.arm_length + limb.forearm_length)

func check_target() -> void:
	# Guard the authored motion envelope, so muting a gesture cannot pass.
	var wave := .5 - .5 * cos(motion.elapsed * 1.75)
	var right := reach(1)
	match motion.gesture:
		G.RAISE_HAND:
			max_error = maxf(max_error, right.distance_to(Vector3(.49, .32 + .33 * wave, -.48)))
		G.TURN_HERBS:
			max_error = maxf(max_error, right.distance_to(Vector3(.12 + .21 * wave, -.27 + .32 * wave, -.74)))
			if reach(0).z > -.40: passed = false
		G.RAKE_COALS:
			max_error = maxf(max_error, right.distance_to(Vector3(.17, -.39, -.46 - .30 * wave)))
			var target := Quaternion.from_euler(Vector3(-.11 * wave, .11 * wave, 0.))
			if motion.rig.get_bone_pose_rotation(motion.chest).angle_to(target) > .005: passed = false
		G.REST:
			if right.y > -.8 or reach(0).y > -.8: passed = false

func trade(holder: BoneAttachment3D) -> void:
	# The herbalist and kiln apprentice hold a tool without a combat profile.
	motion.set_right_weapon(holder)
	# Keep changing the grip separate from changing the requested gesture.
	for frame in roundi(.4 / dt): actor.animate(dt)
	var samples := Sample.new()
	samples.record(motion, dt)
	max_error = 0.
	for pose in ORDER:
		motion.gesture = pose
		for frame in roundi(.6 / dt):
			actor.animate(dt)
			samples.record(motion, dt, frame == 0)
			if (frame + 1) * dt >= .48: check_target()
	report("trade", samples)
	motion.set_right_weapon(null)
	for frame in roundi(.4 / dt): actor.animate(dt)

func interrupt() -> void:
	var samples := Sample.new()
	samples.record(motion, dt)
	max_error = 0.
	for span: float in [.133333, .066667, .233333, .133333, .60, .60]:
		motion.gesture = G.RAISE_HAND if motion.gesture == G.REST else G.REST
		for frame in roundi(span / dt):
			actor.animate(dt)
			samples.record(motion, dt, frame == 0)
		if span > .5: check_target()
	report("interrupt", samples)

func retarget() -> void:
	# Interrupt a two-arm gesture with a chest rotation, then a single-arm
	# gesture, before either of the earlier transitions can settle.
	for frame in roundi(.8 / dt): actor.animate(dt)
	var samples := Sample.new()
	samples.record(motion, dt)
	max_error = 0.
	for pose in [G.TURN_HERBS, G.RAKE_COALS, G.RAISE_HAND, G.REST]:
		motion.gesture = pose
		for frame in roundi((.6 if pose == G.REST else .2) / dt):
			actor.animate(dt)
			samples.record(motion, dt, frame == 0)
	check_target()
	report("retarget", samples)

func walk() -> void:
	max_error = 0.
	var control := Sample.new()
	var release := Sample.new()
	var track := PackedVector3Array()
	var deviation := 0.
	# Replay the same motion clock twice on the same fitted skeleton. Walking
	# itself accelerates the elbow as the sleeve brushes the hip.
	for samples in [control, release]:
		motion.elapsed = 0.
		for frame in roundi(.8 / dt): actor.animate(dt)
		motion.phase = 0.
		motion.gesture = G.RAISE_HAND if samples == release else G.REST
		for frame in roundi(.6 / dt): actor.animate(dt)
		check_target()
		samples.record(motion, dt)
		motion.gesture = G.REST
		for frame in roundi(1.2 / dt):
			actor.animate(dt, minf(3.65, (frame + 1) * dt * 19.))
			samples.record(motion, dt, frame == 0)
			if samples == control:
				track.append(control.wrist[1])
			elif (frame + 1) * dt >= .6:
				deviation = maxf(deviation, track[frame].distance_to(release.wrist[1]))
	print("WALK_CONTROL %s shoulder=%.3f elbow=%.3f hand=%.3f recovery_mm=%.2f" %
		[label, control.shoulder, control.elbow, control.hand, deviation * 1000.])
	if deviation > .015: passed = false
	report("walk", release, control)

func layers(holder: BoneAttachment3D) -> void:
	dt = 1. / 60.
	var reference: Array[Quaternion] = []
	var error := 0.
	for pose in [G.REST, G.RAKE_COALS]:
		motion.elapsed = 0.
		motion.gesture = G.REST
		for i in 60: actor.animate(dt)
		motion.phase = 0.
		motion.swim_phase = 0.
		motion.gesture = pose
		for i in 36: actor.animate(dt)
		# A standing order to tend the coals must yield to carried items,
		# casting, dodging and swimming, including both arms and chest.
		motion.set_right_weapon(holder, Vector3.UP, Vector3.ZERO, Vector3.ZERO, "staff")
		var index := 0
		for frame in 190:
			if frame == 45: actor.play_combat_pose("cast")
			if frame == 85:
				motion.set_right_weapon(null)
				# Give the sleeves the same starting contacts on both passes.
				motion.gesture = G.RAKE_COALS
			if frame == 120:
				motion.gesture = pose
				actor.play_dodge_pose(Vector3.RIGHT, .32)
			if frame < 153: actor.animate(dt)
			else: actor.animate_swim(dt, 1.5, 1.65)
			if frame < 36 or (frame >= 85 and frame < 136) or (frame >= 153 and frame < 170):
				continue
			for bone in [motion.chest, motion.limbs[0].arm, motion.limbs[0].elbow, motion.limbs[1].arm,
					motion.limbs[1].elbow, motion.limbs[1].hand]:
				var current := motion.rig.get_bone_pose_rotation(bone)
				if pose == G.REST: reference.append(current)
				else: error = maxf(error, current.angle_to(reference[index]))
				index += 1
	print("GESTURE_LAYERS error=%.4f" % error)
	if error > .01: passed = false

func report(mode: String, samples: Sample, control: Sample = null) -> void:
	print("GESTURE %s %s first_mm=%.2f step_mm=%.2f speed=%.3f shoulder=%.3f elbow=%.3f hand=%.3f chest=%.3f error=%.3f" %
		[label, mode, samples.on_change * 1000., samples.max_step * 1000., samples.max_step / dt,
		samples.shoulder, samples.elbow, samples.hand, samples.chest, max_error])
	var joint_limit := Vector3(9., 14., 8.)
	if control:
		var baseline := Vector3(control.shoulder, control.elbow, control.hand)
		joint_limit = joint_limit.max(baseline + Vector3(2., 2., 2.))
	if samples.on_change > (2. if control else .9) * dt or samples.max_step > (7. if control else 5.) * dt or max_error > .18:
		passed = false
	if samples.shoulder > joint_limit.x or samples.elbow > joint_limit.y or samples.hand > joint_limit.z or samples.chest > (6. if control else 1.):
		passed = false
