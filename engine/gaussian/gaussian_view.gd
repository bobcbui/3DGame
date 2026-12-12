extends MultiMeshInstance3D
## Visual layer only. Walkable surfaces and hits belong to SDF or mesh proxies.

const Cloud := preload("res://engine/gaussian/gaussian_cloud.gd")
const SPLAT := preload("res://engine/gaussian/gaussian.gdshader")
var _cloud: Cloud
var _axis := Vector3.ZERO


func configure(cloud: Cloud) -> void:
	_cloud = cloud
	_axis = Vector3.ZERO
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = quad
	batch.instance_count = cloud.centers.size()
	batch.buffer = cloud.records
	batch.custom_aabb = cloud.bounds
	multimesh = batch
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = SPLAT
	material_override = paint


func _process(_delta: float) -> void:
	if _cloud == null or not is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	# Translation shifts all depths equally. Only a change in the local
	# camera axis requires reordering, including scaled coordinate systems.
	var axis := (global_basis.transposed() * camera.global_basis.z).normalized()
	if axis.is_equal_approx(_axis): return
	_axis = axis
	multimesh.buffer = _cloud.sorted_buffer(axis)
