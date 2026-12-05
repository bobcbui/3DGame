extends RefCounted
## The player's own skinned hands and sleeves, posed for the first-person camera.

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const ARM_WEIGHT := 0.65
const RIG_SCALE := 1.19
const HAND_BONES := ["Hand", "Thumb", "Index", "Middle", "Ring", "Little"]
const RIGHT_SHOULDER := Vector3(0.22, -0.19, 0.52)
const LEFT_SHOULDER := Vector3(-0.28, -0.33, 0.15)
const SUPPORT_WRIST := Vector3(-0.054, -0.048, 0.057)
const SUPPORT_FINGERS := Vector3(0.72, 0.30, -0.62)
const SUPPORT_PALM := Vector3(0.16, -0.97, -0.16)
const MAGAZINE_WRIST := Vector3(-0.072, -0.045, 0.041)
const MAGAZINE_FINGERS := Vector3(0.81, 0.26, -0.51)
const MAGAZINE_PALM := Vector3(0.19, -0.56, -0.81)
const TRIGGER_FINGER_OPEN := 0.24
const TRIGGER_FINGER_PRESSED := 0.48
const FINGER_JOINT_WEIGHTS := [0.80, 1.12, 0.63]

static func build(profile: Dictionary, trigger := Vector3.ZERO, support := Vector3(-0.028, -0.018, -0.29)) -> Node3D:
	var arms := Node3D.new()
	arms.name = "FirstPersonArms"
	arms.ready.connect(_mount.bind(arms, Profile.validate(profile), trigger, support), CONNECT_ONE_SHOT)
	return arms

static func set_support_pose(arms: Node3D, grip: Vector3, magazine_blend: float, magazine_basis := Basis.IDENTITY) -> void:
	if not is_instance_valid(arms) or not arms.has_meta("arm_rig") or not grip.is_finite() \
			or not is_finite(magazine_blend) or not magazine_basis.is_finite():
		return
	var blend := clampf(magazine_blend, 0.0, 1.0)
	var pose := Vector4(grip.x, grip.y, grip.z, blend)
	var frame := magazine_basis if blend > 0.0 else Basis.IDENTITY
	if arms.get_meta("support_pose", Vector4.INF) == pose and arms.get_meta("support_basis", Basis.IDENTITY) == frame:
		return
	arms.set_meta("support_pose", pose)
	arms.set_meta("support_basis", frame)
	var rig: Skeleton3D = arms.get_meta("arm_rig")
	var rig_space: Transform3D = arms.get_meta("arm_space")
	var hold_basis := _grip_basis(SUPPORT_FINGERS, SUPPORT_PALM, -1.0)
	var carry_basis := _grip_basis(frame * MAGAZINE_FINGERS, frame * MAGAZINE_PALM, -1.0)
	_pose_arm(rig, rig_space, "L", grip, LEFT_SHOULDER,
		SUPPORT_WRIST.lerp(frame * MAGAZINE_WRIST, blend), hold_basis.slerp(carry_basis, blend), blend)

static func set_trigger_pressure(arms: Node3D, pressure: float) -> void:
	if not is_instance_valid(arms) or not arms.has_meta("arm_rig") or not is_finite(pressure):
		return
	var pressed := clampf(pressure, 0.0, 1.0)
	if is_equal_approx(float(arms.get_meta("trigger_pressure", 0.0)), pressed):
		return
	arms.set_meta("trigger_pressure", pressed)
	var rig: Skeleton3D = arms.get_meta("arm_rig")
	_curl_finger(rig, "J_Bip_R_Index", lerpf(TRIGGER_FINGER_OPEN, TRIGGER_FINGER_PRESSED, pressed), -1.0)

static func _mount(arms: Node3D, profile: Dictionary, trigger: Vector3, support: Vector3) -> void:
	var avatar := Avatar.new()
	avatar.direct_light_gain = 0.56
	arms.add_child(avatar)
	avatar.build(profile)
	var rig := avatar.skeleton
	for part: Dictionary in avatar.sources:
		_keep_arms(part.node, rig)
	for slot: String in avatar.wardrobe_nodes:
		var piece := avatar.wardrobe_nodes[slot]
		if slot in ["top", "original"] and piece is MeshInstance3D:
			_keep_arms(piece, rig)
		else:
			piece.get_parent().remove_child(piece)
			piece.queue_free()
	var model := avatar.model
	model.reparent(arms, false)
	model.name = "AvatarArmsRig"
	model.rotation = Vector3.ZERO
	model.scale = Vector3.ONE * RIG_SCALE
	model.position = Vector3(0.0, -1.65, 0.0)
	avatar.queue_free()
	rig.reset_bone_poses()
	var rig_space := rig.global_transform.affine_inverse() * arms.global_transform
	arms.set_meta("arm_rig", rig)
	arms.set_meta("arm_space", rig_space)
	_pose_arm(rig, rig_space, "R", trigger, RIGHT_SHOULDER,
		Vector3(0.046, -0.057, 0.074), _grip_basis(Vector3(-0.31, 0.02, -1.0), Vector3.RIGHT, 1.0))
	set_support_pose(arms, support, 0.0)

static func _keep_arms(view: MeshInstance3D, rig: Skeleton3D) -> void:
	var sleeve_mesh := _extract_arms(view, rig)
	if sleeve_mesh.get_surface_count() == 0:
		view.get_parent().remove_child(view)
		view.queue_free()
		return
	view.name = "SkinnedArms"
	view.mesh = sleeve_mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 0.8

static func _extract_arms(view: MeshInstance3D, rig: Skeleton3D) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var source := view.mesh as ArrayMesh
	if view.skin == null or source == null:
		return mesh
	var arm_binds := skin_arm_binds(view.skin, rig)
	for index in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(index)
		var flags := source.surface_get_format(index) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var indices := _arm_triangles(arrays, arm_binds)
		if indices.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, view.get_active_material(index))
	return mesh

static func skin_arm_binds(skin: Skin, rig: Skeleton3D) -> PackedByteArray:
	var arm_binds := PackedByteArray()
	for index in skin.get_bind_count():
		var bone := skin.get_bind_name(index)
		if bone.is_empty() and skin.get_bind_bone(index) >= 0:
			bone = rig.get_bone_name(skin.get_bind_bone(index))
		arm_binds.append(int(_is_arm_bone(String(bone))))
	return arm_binds

static func _is_arm_bone(bone: String) -> bool:
	if bone.begins_with("J_Sec_") and bone.contains("Sleeve"):
		return true
	if not (bone.begins_with("J_Bip_R_") or bone.begins_with("J_Bip_L_")):
		return false
	var joint := bone.substr(8)
	if joint in ["UpperArm", "LowerArm"]:
		return true
	for finger: String in HAND_BONES:
		if joint.begins_with(finger):
			return true
	return false

static func _arm_triangles(arrays: Array, arm_binds: PackedByteArray) -> PackedInt32Array:
	var retained := PackedInt32Array()
	if arrays[Mesh.ARRAY_WEIGHTS] == null or arrays[Mesh.ARRAY_INDEX] == null:
		return retained
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if vertices.is_empty() or weights.is_empty():
		return retained
	var influences := roundi(float(weights.size()) / vertices.size())
	var in_arms := PackedByteArray()
	in_arms.resize(vertices.size())
	for vertex in vertices.size():
		var amount := 0.0
		for offset in influences:
			var index := vertex * influences + offset
			amount += weights[index] * arm_binds[bones[index]]
		in_arms[vertex] = int(amount >= ARM_WEIGHT)
		if in_arms[vertex] and amount < 0.9999:
			# Torso influences would pull the extracted sleeve back
			# toward the unposed body.
			for offset in influences:
				var index := vertex * influences + offset
				weights[index] = weights[index] / amount if arm_binds[bones[index]] else 0.0
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	for index in range(0, indices.size(), 3):
		var a := indices[index]
		var b := indices[index + 1]
		var c := indices[index + 2]
		if in_arms[a] and in_arms[b] and in_arms[c]:
			retained.append(a)
			retained.append(b)
			retained.append(c)
	return retained

static func _grip_basis(fingers: Vector3, back_of_hand: Vector3, outward: float) -> Basis:
	var finger_axis := fingers.normalized() * outward
	var dorsal := back_of_hand.slide(finger_axis).normalized()
	return Basis(finger_axis, dorsal, finger_axis.cross(dorsal))

static func _pose_arm(rig: Skeleton3D, rig_space: Transform3D, side: String, grip: Vector3,
		shoulder: Vector3, wrist_offset: Vector3, grip_basis: Basis, magazine_blend := 0.0) -> void:
	var prefix := "J_Bip_" + side + "_"
	var arm := rig.find_bone(prefix + "UpperArm")
	var forearm := rig.find_bone(prefix + "LowerArm")
	var hand := rig.find_bone(prefix + "Hand")
	var upper_bind := rig.get_bone_rest(forearm).origin
	var lower_bind := rig.get_bone_rest(hand).origin
	var shoulder_point := rig_space * shoulder
	var target := rig_space * (grip + wrist_offset) - shoulder_point
	var axis := target.normalized()
	var outward := 1.0 if side == "R" else -1.0
	var elbow_pole := (rig_space.basis * Vector3(outward * 0.65, -1.0, 0.10)).slide(axis).normalized()
	var upper_length := upper_bind.length()
	var lower_length := lower_bind.length()
	var reach := clampf(target.length(), absf(upper_length - lower_length) + 0.005, upper_length + lower_length - 0.005)
	var wrist := shoulder_point + axis * reach
	var inward := (upper_length * upper_length + reach * reach - lower_length * lower_length) / (2.0 * reach)
	var bend := sqrt(maxf(0.0, upper_length * upper_length - inward * inward))
	var elbow := shoulder_point + axis * inward + elbow_pole * bend
	var hand_basis := rig_space.basis.orthonormalized() * grip_basis
	# Carry the hand's roll through the arm so skin and cuffs share the same orientation at the wrist.
	var lower_basis := _align_bone(hand_basis, lower_bind, elbow.direction_to(wrist))
	var upper_basis := _align_bone(lower_basis, upper_bind, shoulder_point.direction_to(elbow))
	rig.set_bone_global_pose(arm, Transform3D(upper_basis, shoulder_point))
	rig.set_bone_global_pose(forearm, Transform3D(lower_basis, elbow))
	rig.set_bone_global_pose(hand, Transform3D(hand_basis, wrist))
	_close_fingers(rig, prefix, side == "R", magazine_blend)
	_attach_grip(rig, hand, rig_space * grip, "RightHandGrip" if side == "R" else "LeftHandGrip")

static func _align_bone(frame: Basis, bind: Vector3, direction: Vector3) -> Basis:
	return Basis(Quaternion((frame * bind).normalized(), direction)) * frame

static func _close_fingers(rig: Skeleton3D, prefix: String, firing: bool, magazine_blend: float) -> void:
	var curls := [TRIGGER_FINGER_OPEN, 0.70, 0.77, 0.82] if firing else [0.78, 0.83, 0.86, 0.83]
	var sign_value := -1.0 if firing else 1.0
	var fingers := ["Index", "Middle", "Ring", "Little"]
	for finger in fingers.size():
		var curl := lerpf(curls[finger], 0.79, magazine_blend)
		_curl_finger(rig, prefix + str(fingers[finger]), curl, sign_value)
	var thumb := rig.find_bone(prefix + "Thumb1")
	var thumb_base := Vector3(-0.18, -0.43, -0.30) if firing else Vector3(-0.06, 0.23, 0.34)
	thumb_base = thumb_base.lerp(Vector3(-0.15, 0.52, 0.53), magazine_blend)
	rig.set_bone_pose_rotation(thumb, Quaternion.from_euler(thumb_base))
	var thumb_curl := 0.31 if firing else lerpf(0.41, 0.30, magazine_blend)
	for joint in ["Thumb2", "Thumb3"]:
		rig.set_bone_pose_rotation(rig.find_bone(prefix + joint), Quaternion(Vector3.BACK, sign_value * thumb_curl))

static func _curl_finger(rig: Skeleton3D, prefix: String, curl: float, direction: float) -> void:
	for index in FINGER_JOINT_WEIGHTS.size():
		var bone := rig.find_bone(prefix + str(index + 1))
		rig.set_bone_pose_rotation(bone, Quaternion(Vector3.BACK, curl * FINGER_JOINT_WEIGHTS[index] * direction))

static func _attach_grip(rig: Skeleton3D, hand: int, center: Vector3, label: String) -> void:
	var mount_name := label + "Mount"
	var grip := rig.get_node_or_null(mount_name + "/" + label) as Marker3D
	if grip == null:
		var mount := BoneAttachment3D.new()
		mount.name = mount_name
		mount.bone_idx = hand
		rig.add_child(mount)
		grip = Marker3D.new()
		grip.name = label
		mount.add_child(grip)
	grip.position = rig.get_bone_global_pose(hand).affine_inverse() * center
