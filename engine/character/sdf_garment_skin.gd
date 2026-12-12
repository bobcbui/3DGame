extends Skeleton3D
## Bind the continuous SDF garments to the same pivots that drive hands and feet.

const SPLAY := 0.24
const LEG_SPLAY := 0.095
const KNEE := Vector3(0, -0.39, -0.01)
const ELBOW := Vector3(0, -0.285, 0)
const CLOSED_WRIST := -0.55
static var _weighted: Dictionary = {}

var _proximal: Array[Node3D]
var _distal: Array[Node3D]

func attach(garment: MeshInstance3D, proximal: Array[Node3D], distal: Array[Node3D], legs := false) -> void:
	_proximal = proximal
	_distal = distal
	add_bone("Pelvis" if legs else "Body")
	var rests: Array[Transform3D] = []
	for i in 2:
		var angle := (LEG_SPLAY if legs else SPLAY) * (-1.0 if i == 0 else 1.0)
		var rest := Transform3D(Basis(Vector3.BACK, angle), proximal[i].position)
		rests.append(rest)
		var root := add_bone(("Hip%d" if legs else "Shoulder%d") % i)
		set_bone_parent(root, 0)
		set_bone_rest(root, rest)
		var joint := add_bone(("Knee%d" if legs else "Elbow%d") % i)
		set_bone_parent(joint, root)
		set_bone_rest(joint, Transform3D(Basis.IDENTITY, distal[i].position))
	reset_bone_poses()
	var source := garment.mesh
	if not _weighted.has(source):
		if _weighted.size() >= 24: _weighted.clear()
		_weighted[source] = _bind_mesh(source, rests, legs)
	garment.mesh = _weighted[source]
	garment.skin = create_skin_from_rest_transforms()
	garment.skeleton = garment.get_path_to(self)
	garment.extra_cull_margin = 0.55 if legs else 0.35
	sync_pose()

func sync_pose() -> void:
	for i in 2:
		set_bone_pose_rotation(1 + i * 2, _proximal[i].quaternion)
		set_bone_pose_rotation(2 + i * 2, _distal[i].quaternion)

static func _bind_mesh(source: Mesh, rests: Array[Transform3D], legs: bool) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var paint := PackedVector2Array()
	var bind_plane := PackedVector2Array()
	bones.resize(points.size() * 4)
	weights.resize(points.size() * 4)
	paint.resize(points.size())
	bind_plane.resize(points.size())
	var left := rests[0].affine_inverse()
	var right := rests[1].affine_inverse()
	for i in points.size():
		var point := points[i]
		var side := 0 if point.x < 0.0 else 1
		var local_point := (left if side == 0 else right) * point
		var slot := i * 4
		if legs:
			# The centre seam follows both thighs across the pelvis. Below the
			# fork each leg is independent, including the entire knee bend.
			var thigh := smoothstep(0.002, -0.157, point.y)
			var knee := smoothstep(KNEE.y + 0.077, KNEE.y - 0.073, local_point.y)
			var seam := lerpf(0.043, 0.0001, smoothstep(-0.063, -0.154, point.y))
			var right_weight := smoothstep(-seam, seam, point.x)
			bones[slot + 1] = 1
			bones[slot + 2] = 3
			bones[slot + 3] = 2 + side * 2
			weights[slot] = 1.0 - thigh
			weights[slot + 1] = thigh * (1.0 - knee) * (1.0 - right_weight)
			weights[slot + 2] = thigh * (1.0 - knee) * right_weight
			weights[slot + 3] = thigh * knee
			paint[i] = Vector2(local_point.x * (-1.0 if side == 0 else 1.0), local_point.y)
			bind_plane[i] = Vector2(point.x, point.z)
			continue
		var outward := local_point.x * (-1.0 if side == 0 else 1.0)
		var shoulder_weight := smoothstep(-0.068, 0.034, outward)
		# Below the armpit, separate the lower torso from the now free sleeve.
		var sleeve_weight := smoothstep(-0.108, -0.066, outward)
		var arm_weight := lerpf(shoulder_weight, sleeve_weight, smoothstep(-0.07, -0.22, local_point.y))
		var elbow_weight := smoothstep(-0.21, -0.35, local_point.y)
		bones[slot + 1] = 1 + side * 2
		bones[slot + 2] = 2 + side * 2
		weights[slot] = 1.0 - arm_weight
		weights[slot + 1] = arm_weight * (1.0 - elbow_weight)
		weights[slot + 2] = arm_weight * elbow_weight
		paint[i] = Vector2(arm_weight, local_point.y)
		bind_plane[i] = Vector2(point.x, point.y)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_TEX_UV] = paint
	arrays[Mesh.ARRAY_TEX_UV2] = bind_plane
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
