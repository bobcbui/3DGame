extends Skeleton3D
## Bind the continuous SDF garment to the same pivots that drive the hands.

const SPLAY := 0.24
const ELBOW := Vector3(0, -0.285, 0)
const CLOSED_WRIST := -0.55
static var _weighted: Dictionary = {}

var _shoulders: Array[Node3D]
var _elbows: Array[Node3D]

static func rest_shoulder(origin: Vector3, side: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, side * SPLAY), origin)

func attach(top: MeshInstance3D, shoulders: Array[Node3D], elbows: Array[Node3D]) -> void:
	_shoulders = shoulders
	_elbows = elbows
	add_bone("Body")
	var rests: Array[Transform3D] = []
	for i in 2:
		var rest := rest_shoulder(shoulders[i].position, -1.0 if i == 0 else 1.0)
		rests.append(rest)
		var arm := add_bone("Shoulder%d" % i)
		set_bone_parent(arm, 0)
		set_bone_rest(arm, rest)
		var elbow := add_bone("Elbow%d" % i)
		set_bone_parent(elbow, arm)
		set_bone_rest(elbow, Transform3D(Basis.IDENTITY, ELBOW))
	reset_bone_poses()
	var source := top.mesh
	if not _weighted.has(source):
		if _weighted.size() >= 24: _weighted.clear()
		_weighted[source] = _bind_mesh(source, rests)
	top.mesh = _weighted[source]
	top.skin = create_skin_from_rest_transforms()
	top.skeleton = top.get_path_to(self)
	top.extra_cull_margin = 0.35
	sync_pose()

func sync_pose() -> void:
	for i in 2:
		set_bone_pose_rotation(1 + i * 2, _shoulders[i].quaternion)
		set_bone_pose_rotation(2 + i * 2, _elbows[i].quaternion)

static func _bind_mesh(source: Mesh, rests: Array[Transform3D]) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var paint := PackedVector2Array()
	var bind_xy := PackedVector2Array()
	bones.resize(points.size() * 4)
	weights.resize(points.size() * 4)
	paint.resize(points.size())
	bind_xy.resize(points.size())
	var left := rests[0].affine_inverse()
	var right := rests[1].affine_inverse()
	for i in points.size():
		var point := points[i]
		var side := 0 if point.x < 0.0 else 1
		var arm_space := (left if side == 0 else right) * point
		var outward := arm_space.x * (-1.0 if side == 0 else 1.0)
		var shoulder_weight := smoothstep(-0.068, 0.034, outward)
		# Below the armpit, separate the lower torso from the now free sleeve.
		var sleeve_weight := smoothstep(-0.108, -0.066, outward)
		var arm_weight := lerpf(shoulder_weight, sleeve_weight, smoothstep(-0.07, -0.22, arm_space.y))
		var elbow_weight := smoothstep(-0.21, -0.35, arm_space.y)
		var slot := i * 4
		bones[slot + 1] = 1 + side * 2
		bones[slot + 2] = 2 + side * 2
		weights[slot] = 1.0 - arm_weight
		weights[slot + 1] = arm_weight * (1.0 - elbow_weight)
		weights[slot + 2] = arm_weight * elbow_weight
		paint[i] = Vector2(arm_weight, arm_space.y)
		bind_xy[i] = Vector2(point.x, point.y)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_TEX_UV] = paint
	arrays[Mesh.ARRAY_TEX_UV2] = bind_xy
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
