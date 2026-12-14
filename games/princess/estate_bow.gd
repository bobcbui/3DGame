extends MeshInstance3D
## The upper limb is +Y, the string is on +Z. Hand bones use a different
## rest plane, so a held bow needs a quarter turn that a stowed bow doesn't.
const Motion := preload("res://scripts/character_motion.gd")
const HELD := -PI * .5
const REST := Vector3(0., .105, .159)
static var thread: CylinderMesh
var motion: Motion
var arrow: MeshInstance3D
var _drawing := false
var strings: Array[MeshInstance3D] = []

func bind(avatar: MorphAvatar, shaft: MeshInstance3D) -> void:
	rotation.y = HELD
	if thread == null:
		thread = CylinderMesh.new()
		thread.top_radius = .0026
		thread.bottom_radius = .0026
		thread.height = 1.
		thread.radial_segments = 6
		thread.rings = 0
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("fff1c6")
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		thread.material = paint
	for i in 2:
		var line := MeshInstance3D.new()
		line.mesh = thread
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
		strings.append(line)
	arrow = shaft
	add_child(arrow)
	arrow.rotation.x = -PI * .5
	_set_string(REST, false)
	hold(avatar)

func hold(avatar: MorphAvatar) -> void:
	if not motion and avatar and avatar.skeleton:
		motion = avatar.motion
		avatar.skeleton.skeleton_updated.connect(sync_pose)

func stow() -> void:
	rotation.y = HELD
	_drawing = false
	_set_string(REST, false)
	if motion:
		motion.rig.skeleton_updated.disconnect(sync_pose)
		motion = null

func sync_pose() -> void:
	var action := motion.combat
	if action.kind != "bow_release" or not is_visible_in_tree():
		if _drawing:
			rotation.y = HELD
			_drawing = false
			_set_string(REST, false)
		return
	# Use the final pose after clothing correction, in unscaled rig space.
	var grip := motion.rig.get_bone_global_pose(motion.limbs[1].hand) * Motion.RIGHT_WEAPON_GRIP
	var back := grip.basis.inverse() * Vector3.BACK.rotated(Vector3.UP, action.heading * .82)
	rotation.y = lerp_angle(HELD, atan2(back.x, back.z), action.weight)
	var hand := motion.rig.get_bone_global_pose(motion.limbs[0].finger_joints[1])
	var finger := (grip * transform).affine_inverse() * hand.origin
	var phase := action.progress()
	_drawing = true
	var draw := smoothstep(.23, .46, phase) * (1. - smoothstep(Motion.Combat.CONTACT, .61, phase))
	var pinch := Vector3(clampf(finger.x, -.045, .045), clampf(finger.y, .07, .14), clampf(finger.z, REST.z, .59))
	_set_string(REST.lerp(pinch, draw), phase > .24 and phase < Motion.Combat.CONTACT)

func _set_string(point: Vector3, loaded: bool) -> void:
	for i in 2:
		var tip := Vector3(0., -.61 if i == 0 else .61, REST.z)
		var axis := point - tip
		strings[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(
			Vector3(1., axis.length(), 1.)), (tip + point) * .5)
	arrow.position = point + Vector3.FORWARD * .222
	arrow.visible = loaded
