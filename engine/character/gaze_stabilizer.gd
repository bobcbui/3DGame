extends RefCounted
## Counter small head movements on the two iris bones only. The eyelids,
## brows and whites belong to the parent sets and retain the face morphs.

const YAW := 1.4 * PI / 180.
const PITCH := .75 * PI / 180.

var _head := -1
var _eyes: Array[int] = []
var _neutral: Array[Quaternion] = []
var _offset := Vector2.ZERO
var _rig_id := 0

func bind(rig: Skeleton3D) -> void:
	if _rig_id == rig.get_instance_id(): return
	_rig_id = rig.get_instance_id()
	_offset = Vector2.ZERO
	_head = rig.find_bone("J_Bip_C_Head")
	_eyes.clear()
	_neutral.clear()
	if _head < 0: return
	for name in ["J_Adj_L_FaceEye", "J_Adj_R_FaceEye"]:
		var eye := rig.find_bone(name)
		if eye < 0: return
		_eyes.append(eye)
		_neutral.append(rig.get_bone_rest(eye).basis.get_rotation_quaternion())

func advance(rig: Skeleton3D, delta: float, blink: float) -> void:
	if _eyes.size() != 2: return
	var head := rig.get_bone_global_pose(_head).basis.orthonormalized()
	var forward := head.inverse() * Vector3.FORWARD
	var yaw := atan2(-forward.x, -forward.z)
	var pitch := asin(clampf(forward.y, -1., 1.))
	var desired := Vector2(clampf(.70 * yaw, -YAW, YAW), clampf(.70 * pitch, -PITCH, PITCH))
	_offset = _offset.lerp(desired, 1. - exp(-12. * delta))
	# Drop residual offset as the head sweeps back across the target.
	var limit := desired.dot(_offset) / maxf(1e-10, _offset.length_squared())
	_offset *= clampf(limit, 0., 1.)
	var active := _offset * (1. - smoothstep(.25, .92, blink))
	var gaze := Quaternion(Vector3.UP, active.x) * Quaternion(Vector3.RIGHT, active.y)
	for i in 2:
		rig.set_bone_pose_rotation(_eyes[i], _neutral[i] * gaze)
