extends RefCounted
## Hat meshes and their hair openings share one head-local fitting transform.

# Authored inner band (radii X/Z, height, centre Z), inner crown height,
# seating point between eyes and crown, and clearance around the temples.
const HATS := {
	"pine_water_hat": [Vector4(0.148, 0.145, 0.148, 0.0), 0.278, 0.44, 0.009],
	"pine_bamboo_hat": [Vector4(0.148, 0.145, 0.148, 0.0), 0.278, 0.44, 0.009],
	"field_hat": [Vector4(0.149, 0.142, 0.146, 0.006), 0.265, 0.42, 0.008],
	"navy_cap": [Vector4(0.145, 0.138, 0.156, 0.012), 0.263, 0.45, 0.006],
	"berry_beanie": [Vector4(0.143, 0.145, 0.135, 0.016), 0.276, 0.33, 0.005],
	"cloud_cap": [Vector4(0.133, 0.150, 0.183, 0.006), 0.285, 0.50, 0.008],
	"reed_hat": [Vector4(0.125, 0.125, 0.151, 0.0), 0.257, 0.46, 0.009],
	"mountain_hat": [Vector4(0.125, 0.125, 0.151, 0.0), 0.257, 0.49, 0.008],
}
const TIARA_BAND := Vector4(0.126, 0.168, 0.170, 0.017)

var rig: Skeleton3D
var _head := -1
var _head_origin := Vector3.ZERO
var _face := PackedVector3Array()
var _face_bounds := AABB()
var _scalp := PackedVector3Array()
var _cranium := AABB()
var _needs_measurement := true
var _rest_axes := Basis.IDENTITY
var _hair: Array[ShaderMaterial] = []
var _extra: MeshInstance3D
var _extra_rest := Transform3D.IDENTITY
var _extra_top := 0.0
var _opening := Vector4.ZERO
var _last_frame := Transform3D.IDENTITY

func hair_opening() -> Vector4:
	return _opening

func bind(skeleton: Skeleton3D, sources: Array[Dictionary]) -> void:
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_pose):
		rig.skeleton_updated.disconnect(_pose)
	_restore_extra()
	rig = skeleton
	_head = rig.find_bone("J_Bip_C_Head")
	var rest := rig.get_bone_global_rest(_head)
	_rest_axes = rest.basis
	_head_origin = rest.origin
	_face = PackedVector3Array()
	_face_bounds = AABB()
	_scalp = PackedVector3Array()
	_needs_measurement = true
	_opening = Vector4.ZERO
	_hair.clear()
	for source in sources:
		include_hair(source)

func include_hair(source: Dictionary) -> void:
	for i in source.roles.size():
		var paint: ShaderMaterial = source.materials[i]
		if "HAIR" in String(source.roles[i]) and paint not in _hair:
			_hair.append(paint)
			if _opening != Vector4.ZERO:
				paint.set_shader_parameter("hat_opening", _opening)
				paint.set_shader_parameter("head_from_mesh", _last_frame)

# These are the fitted CPU buffers already produced for rendering, including
# live vertex updates. Long hair cards, ears below the forehead and accessories
# are excluded. Measure only when a hat needs the changed geometry.
func observe_surface(role: String, vertices: PackedVector3Array) -> void:
	if "Face" in role and role.ends_with("_SKIN"):
		_face = vertices
		_face_bounds = AABB()
	elif "HairBack" in role and role.ends_with("_HAIR"):
		_scalp = vertices
	else:
		return
	_needs_measurement = true

# Rest-space envelope of the already morphed face. GPU streaming means
# reading the original resource bounds would miss live width and jaw edits.
func face_bounds() -> AABB:
	if not _face.is_empty() and not _face_bounds.has_volume():
		_face_bounds = AABB(_face[0], Vector3.ZERO)
		for vertex in _face:
			_face_bounds = _face_bounds.expand(vertex)
	return _face_bounds

func _measure(eye_y: float) -> void:
	var top := eye_y
	for surface: PackedVector3Array in [_face, _scalp]:
		for point in surface:
			top = maxf(top, point.y)
	var forehead := lerpf(eye_y, top, 0.27)
	var low := Vector3.INF
	var high := -Vector3.INF
	for surface: PackedVector3Array in [_face, _scalp]:
		for point in surface:
			if point.y >= forehead:
				low = low.min(point)
				high = high.max(point)
	_cranium = AABB(low - _head_origin, high - low) if high.y > forehead else AABB()
	_needs_measurement = false

func fit(id: String, mesh: MeshInstance3D, extra: MeshInstance3D, eye_y: float) -> void:
	var opening := Vector4.ZERO
	if is_instance_valid(mesh) and (HATS.has(id) or id == "frost_crown"):
		if _needs_measurement:
			_measure(eye_y)
		if _cranium.has_volume():
			if id == "frost_crown":
				_fit_band(mesh, TIARA_BAND, 0.284, 0.55, 0.010, eye_y)
			else:
				var hat: Array = HATS[id]
				opening = _fit_band(mesh, hat[0], hat[1], hat[2], hat[3], eye_y)
	if opening != _opening:
		_opening = opening
		for paint in _hair:
			paint.set_shader_parameter("hat_opening", opening)
		if opening == Vector4.ZERO:
			if rig.skeleton_updated.is_connected(_pose):
				rig.skeleton_updated.disconnect(_pose)
		else:
			if not rig.skeleton_updated.is_connected(_pose):
				rig.skeleton_updated.connect(_pose)
			_update_pose(true)
	_fit_extra(extra if opening != Vector4.ZERO else null)

func _fit_band(mesh: MeshInstance3D, band: Vector4, crown: float, seat: float, ease: float, eye_y: float) -> Vector4:
	var width := maxf(-_cranium.position.x, _cranium.end.x) + ease
	var depth := _cranium.size.z * 0.5 + ease
	var centre_z := _cranium.get_center().z
	var rim := lerpf(eye_y - _head_origin.y, _cranium.end.y, seat)
	var scale_xyz := Vector3(width / band.x, (_cranium.end.y - rim) / (crown - band.z), depth / band.y)
	var offset := Vector3(0.0, rim - band.z * scale_xyz.y, centre_z - band.w * scale_xyz.z)
	var head_axes := _rest_axes.inverse()
	mesh.transform = Transform3D(head_axes * Basis.from_scale(scale_xyz), head_axes * offset)
	return Vector4(width, depth, rim, centre_z)

func _pose() -> void:
	_update_pose(false)

func _update_pose(force: bool) -> void:
	# Imported body and hair surfaces are skinned in the same local space as the rig.
	var frame := Transform3D(_rest_axes, Vector3.ZERO) * rig.get_bone_global_pose(_head).affine_inverse()
	if force or not frame.is_equal_approx(_last_frame):
		for paint in _hair:
			paint.set_shader_parameter("head_from_mesh", frame)
		_last_frame = frame

func _fit_extra(extra: MeshInstance3D) -> void:
	if not is_instance_valid(_extra):
		_extra = null
	if _extra != extra:
		_restore_extra()
		_extra = extra
		if extra:
			_extra_rest = extra.transform
			var bounds := Transform3D(_rest_axes, Vector3.ZERO) * _extra_rest * extra.mesh.get_aabb()
			_extra_top = bounds.end.y
	if _extra:
		# A braid or tied extension moves as a unit, including its clasp.
		var drop := minf(0.0, _opening.z - 0.006 - _extra_top)
		_extra.position = _extra_rest.origin + _rest_axes.inverse() * Vector3.UP * drop

func _restore_extra() -> void:
	if is_instance_valid(_extra):
		_extra.transform = _extra_rest
	_extra = null
