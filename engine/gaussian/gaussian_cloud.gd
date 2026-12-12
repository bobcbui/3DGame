extends RefCounted
## Static, unlit 3D Gaussian data in source coordinates. One file per tile.
## A basis column represents one rotated standard deviation, not a billboard.

const Zig := preload("res://engine/native/zig_kernel.gd")
const MAX_POINTS := 65536
const STRIDE := 16
const SH_0 := .28209479177387814
const PLY_COMPONENTS := ["x", "y", "z", "f_dc_0", "f_dc_1", "f_dc_2", "opacity",
	"scale_0", "scale_1", "scale_2", "rot_0", "rot_1", "rot_2", "rot_3"]

var centers := PackedVector3Array()
var records := PackedFloat32Array()
var bounds := AABB()


static func read(path: String) -> RefCounted:
	if not FileAccess.file_exists(path): return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return null
	var cloud := new()
	match path.get_extension().to_lower():
		"splat":
			var size := file.get_length()
			if size < 32 or size % 32 != 0 or size > 32 * MAX_POINTS: return null
			if not cloud.decode_splat(file.get_buffer(size)): return null
		"ply":
			if not cloud._read_ply(file): return null
		_: return null
	return cloud


func decode_splat(bytes: PackedByteArray) -> bool:
	if bytes.is_empty() or bytes.size() % 32 != 0 or bytes.size() > MAX_POINTS * 32: return false
	for i in range(0, bytes.size(), 32):
		var center := Vector3(bytes.decode_float(i), bytes.decode_float(i+4), bytes.decode_float(i+8))
		var sigma := Vector3(bytes.decode_float(i+12), bytes.decode_float(i+16), bytes.decode_float(i+20))
		var color := Color8(bytes[i+24], bytes[i+25], bytes[i+26], bytes[i+27])
		# The .splat layout stores the quaternion as unsigned w,x,y,z.
		var q := Quaternion(bytes[i+29]-128, bytes[i+30]-128, bytes[i+31]-128, bytes[i+28]-128)
		if not _append(center, sigma, q, color): return false
	return true


func _read_ply(file: FileAccess) -> bool:
	if file.get_line().strip_edges() != "ply": return false
	var count := 0
	var binary := false
	var offsets := {}
	var width := 0
	var ended := false
	# Only accept the training export's float vertex records, not polygon meshes.
	while file.get_position() < mini(65536, file.get_length()):
		var tokens := file.get_line().strip_edges().split(" ", false)
		if tokens.is_empty(): continue
		match tokens[0]:
			"format": binary = tokens.size() == 3 and tokens[1] == "binary_little_endian" and tokens[2] == "1.0"
			"element":
				if count != 0 or tokens.size() != 3 or tokens[1] != "vertex": return false
				count = tokens[2].to_int()
				if count <= 0 or count > MAX_POINTS: return false
			"property":
				if count == 0 or tokens.size() != 3 or tokens[1] not in ["float", "float32"]: return false
				if offsets.has(tokens[2]) or width >= 128: return false
				offsets[tokens[2]] = width
				width += 1
			"end_header":
				ended = true
				break
	if not ended or not binary or count == 0 or not offsets.has_all(PLY_COMPONENTS): return false
	var length := width * count * 4
	if file.get_length() - file.get_position() != length: return false
	var data := file.get_buffer(length).to_float32_array()
	if data.size() != count * width: return false
	for i in range(0, data.size(), width):
		var center := Vector3(data[i+offsets.x], data[i+offsets.y], data[i+offsets.z])
		var color := Color(.5 + SH_0 * data[i+offsets.f_dc_0], .5 + SH_0 * data[i+offsets.f_dc_1],
			.5 + SH_0 * data[i+offsets.f_dc_2], 1.0 / (1.0 + exp(-data[i+offsets.opacity])))
		var sigma := Vector3(exp(data[i+offsets.scale_0]), exp(data[i+offsets.scale_1]), exp(data[i+offsets.scale_2]))
		var q := Quaternion(data[i+offsets.rot_1], data[i+offsets.rot_2], data[i+offsets.rot_3], data[i+offsets.rot_0])
		if not _append(center, sigma, q, color): return false
	return true


func _append(center: Vector3, sigma: Vector3, rotation: Quaternion, color: Color) -> bool:
	if not center.is_finite() or not sigma.is_finite() or minf(sigma.x, minf(sigma.y, sigma.z)) <= 0: return false
	if not rotation.is_finite() or not is_finite(rotation.length_squared()) or rotation.length_squared() < 1e-12: return false
	if not Vector4(color.r, color.g, color.b, color.a).is_finite(): return false
	var basis := Basis(rotation.normalized()).scaled_local(sigma)
	var radius := 3.0 * (basis.x.abs() + basis.y.abs() + basis.z.abs())
	if not (center + radius).is_finite() or not (center - radius).is_finite(): return false
	var box := AABB(center - radius, radius * 2.0)
	bounds = box if centers.is_empty() else bounds.merge(box)
	centers.append(center)
	# MultiMesh 3x4 rows followed by four per-instance colour/opacity channels.
	records.append_array(PackedFloat32Array([
		basis.x.x, basis.y.x, basis.z.x, center.x,
		basis.x.y, basis.y.y, basis.z.y, center.y,
		basis.x.z, basis.y.z, basis.z.z, center.z,
		clampf(color.r, 0, 1), clampf(color.g, 0, 1), clampf(color.b, 0, 1), color.a]))
	return true


func sorted_buffer(depth_axis: Vector3, use_native := true) -> PackedFloat32Array:
	if use_native and Zig.supports(&"gaussian_sort"):
		var axis := PackedFloat32Array([depth_axis.x, depth_axis.y, depth_axis.z])
		var sorted: Array = ClassDB.class_call_static(Zig.KERNEL, &"gaussian_sort", records, axis)
		if sorted.size() == 1 and sorted[0].size() == records.size(): return sorted[0]
	# Camera space looks along -Z. Sort exact signed float depths back to
	# front, keeping the file index as a tie-breaker at equal depths.
	var depths := PackedFloat32Array()
	depths.resize(centers.size())
	for i in centers.size(): depths[i] = centers[i].dot(depth_axis)
	var bits := depths.to_byte_array().to_int32_array()
	var order := PackedInt64Array()
	order.resize(centers.size())
	for i in bits.size():
		var key := bits[i] if bits[i] >= 0 else -2147483649 - bits[i]
		order[i] = (key << 32) | i
	order.sort()
	var output := PackedFloat32Array()
	output.resize(records.size())
	for i in order.size():
		var offset := (order[i] & 0xffffffff) * STRIDE
		for k in STRIDE: output[i * STRIDE + k] = records[offset + k]
	return output
