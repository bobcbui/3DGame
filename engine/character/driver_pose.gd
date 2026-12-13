extends RefCounted
## Apply a seated pose after the normal animation tick. The vehicle faces -Z.
## Seat and steering wheel are in vehicle metres, hand offsets in rig units.
const Motion := preload("res://scripts/character_motion.gd")

static func apply(driver: MorphAvatar, vehicle: Transform3D, seat: Vector3,
		wheel: Transform3D, radius: float, steer: float) -> void:
	var motion: Motion = driver.motion
	var rig := driver.skeleton
	var vehicle_to_rig := rig.global_transform.affine_inverse() * vehicle
	# Slide along the seat rails instead of scaling the character or stretching the arms.
	var arm := motion.limbs[0]
	var reach := (arm.arm_length + arm.forearm_length) * rig.global_basis.x.length()
	seat.z += clampf((reach - .56) * .76, -.075, .075)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(motion.pelvis))
	rig.set_bone_pose_position(motion.pelvis, parent.affine_inverse() * (vehicle_to_rig * seat))
	rig.set_bone_pose_rotation(motion.pelvis, Quaternion(Vector3.RIGHT, .12))
	rig.set_bone_pose_rotation(motion.spine, Quaternion.from_euler(Vector3(-.36, 0., -.045 * steer)))
	rig.set_bone_pose_rotation(motion.chest, Quaternion.from_euler(Vector3(.01 * sin(motion.elapsed * 1.65), -.04 * steer, 0.)))
	rig.set_bone_pose_rotation(motion.head, Quaternion.from_euler(Vector3(.23, -.11 * steer, .03 * steer)))
	var rim := vehicle_to_rig * wheel
	var axes := rim.basis.orthonormalized()
	for limb in motion.limbs:
		var side := limb.side
		# Leave space for the steering column and keep the feet within the footwell.
		rig.set_bone_pose_rotation(limb.thigh, Quaternion(Vector3.UP, side * .12) * Quaternion(Vector3.RIGHT, 1.46))
		rig.set_bone_pose_rotation(limb.shin, Quaternion(Vector3.RIGHT, -.33))
		rig.set_bone_pose_rotation(limb.foot, Quaternion(Vector3.RIGHT, -.86))
		rig.set_bone_pose_rotation(limb.toe, Quaternion.IDENTITY)
		# Knuckles point into the wheel, thumbs along the rim. The contact sits
		# inside the palm so the fingers can wrap around the tube.
		var hand := Basis(axes.z * side, -axes.x * side, -axes.y)
		var pitch := clampf(.14 + .65 * (reach - .56) - side * steer * .14, 0., .34)
		hand *= Basis(Vector3.UP, side * pitch)
		var contact := rim * (Vector3.LEFT * side * radius)
		var wrist := contact - hand * Vector3(-side * .064, -.022, 0.)
		var shoulder := rig.get_bone_global_pose(limb.arm).origin
		motion.pose_grip_arm(limb, shoulder, wrist, hand)
		# Share steering twist with the forearm. The opposite elbow correction
		# preserves both the elbow point and the solved palm orientation.
		var upper := rig.get_bone_pose_rotation(limb.arm)
		var swing := Quaternion(limb.arm_rest, (upper * limb.arm_rest).normalized())
		var eased := upper.slerp(swing, .40)
		rig.set_bone_pose_rotation(limb.arm, eased)
		rig.set_bone_pose_rotation(limb.elbow, eased.inverse() * upper * rig.get_bone_pose_rotation(limb.elbow))
		_grip(rig, limb)
	_fold_skirt(motion)

static func _grip(rig: Skeleton3D, limb: Motion.Limb) -> void:
	var side := limb.side
	for digit in 4:
		var first := digit * 3
		rig.set_bone_pose_rotation(limb.finger_joints[first], Quaternion(Vector3.BACK, side * (.47 + .04 * digit)))
		rig.set_bone_pose_rotation(limb.finger_joints[first + 1], Quaternion(Vector3.BACK, side * 1.16))
		rig.set_bone_pose_rotation(limb.finger_joints[first + 2], Quaternion(Vector3.BACK, side * .84))
	rig.set_bone_pose_rotation(limb.thumb_joints[0], Quaternion.from_euler(Vector3(-.18, side * .64, side * .74)))
	rig.set_bone_pose_rotation(limb.thumb_joints[1], Quaternion.from_euler(Vector3(-.08, side * .11, side * .22)))
	rig.set_bone_pose_rotation(limb.thumb_joints[2], Quaternion(Vector3.BACK, side * .23))

static func _fold_skirt(motion: Motion) -> void:
	# Some panels inherit a thigh, others the pelvis. Fold the front across the lap
	# while keeping the rear against the seat, regardless of the original parent.
	var rig := motion.rig
	var hips := rig.get_bone_global_pose(motion.pelvis)
	for panel in motion.skirt_panels:
		var pivot := rig.get_bone_rest(panel.thigh).origin
		var angle := 1.20 if panel.section == "Front" else (.89 if panel.section == "Side" else -.12)
		var fold := Basis(Vector3.RIGHT, angle)
		var offset := pivot + fold * (panel.waist_offset - pivot)
		if panel.section == "Front":
			offset += Vector3(-panel.side * .036, .031, -.12)
		elif panel.section == "Side":
			offset += Vector3(-panel.side * .060, .029, -.045)
		var parent := rig.get_bone_global_pose(panel.parent)
		var pose := parent.affine_inverse() * hips * Transform3D(fold, offset)
		rig.set_bone_pose_position(panel.bone, pose.origin)
		rig.set_bone_pose_rotation(panel.bone, pose.basis.get_rotation_quaternion())
		if panel.hem >= 0: rig.set_bone_pose_rotation(panel.hem, Quaternion.IDENTITY)
