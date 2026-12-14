extends RefCounted
## Hand spheres collide with skinned garment triangles in the current pelvis frame.
## A sleeve follows its own arm; only the other hand collides with that sleeve.

class SkinPoint:
	var joints := PackedInt32Array()
	var offsets := PackedVector3Array()
	var weights := PackedFloat32Array()

class Touch:
	var face := -1
	var position := Vector3.ZERO

# Keep a conservative set for each hand. The native query
# still filters against the current probes, in the original face order.
class ProbeWindow:
	var epoch := -1
	var low: Vector3
	var high: Vector3
	var faces: PackedInt32Array

class Patch:
	var owner: int
	var faces := PackedInt32Array()
	var bind_bounds := {}
	var joints := PackedInt32Array()
	var boxes: Array[AABB] = []
	var bounds: AABB

var vertices: Array[SkinPoint] = []
var posed := PackedVector3Array()
var triangles := PackedInt32Array()
var owners := PackedInt32Array()
var cuff_faces: Dictionary[int, PackedInt32Array] = {}
var used_joints := PackedInt32Array()
var transforms: Array[Transform3D] = []
var bounds_min := PackedVector3Array()
var bounds_max := PackedVector3Array()
var patches: Array[Patch] = []
var vertex_frame := PackedInt64Array()
var face_frame := PackedInt64Array()
var frame := 0

const Zig := preload("res://engine/native/zig_kernel.gd")
const KERNEL := Zig.KERNEL
var native_enabled := Zig.cloth_available()
var influence_starts := PackedInt32Array()
var influence_joints := PackedInt32Array()
var influence_offsets := PackedVector4Array()
var joint_palette := PackedVector3Array()
var face_order := PackedInt32Array()
var _pose_valid := false
var _pending_skin := false
var native_mesh := PackedVector3Array():
	get:
		# Even a direct reader after a cuff adjustment sees the final pose.
		if _pending_skin:
			_pending_skin = false
			native_mesh = _skin_mesh()
		return native_mesh
var native_binding := false
var use_native_binding := native_enabled and Zig.supports(&"cloth_groups") and Zig.supports(&"bind_cloth")
var _has_native_contact_query := native_enabled and Zig.supports(&"contact_nearby")
var binding_sources: Array[Dictionary] = []
var _windows: Array[ProbeWindow] = []

# The same model may be worn with different inverse bind poses and clothes.
# Bound the number of recent fits per model when editing the body sliders.
const MAX_FITS_PER_MODEL := 5
static var _native_bindings: Dictionary[String, Dictionary] = {}
var _model_key := ""
var _fit_key := []

func fit(rig: Skeleton3D, sources: Array[Dictionary], bind_key := "",
		wardrobe: Dictionary = {}, shape := Vector3.INF) -> void:
	_model_key = bind_key
	_fit_key = []
	if shape.is_finite():
		sync_clothing(rig, sources, wardrobe, shape)
	else:
		_bind(rig, sources)

## Called after the body Skin and all fitted garments have been updated.
## Keep the original dress section when Victoria replaces only one half.
func sync_clothing(rig: Skeleton3D, sources: Array[Dictionary], wardrobe: Dictionary, shape: Vector3) -> void:
	var selected := sources.duplicate()
	var key := [shape]
	for slot: String in ["top", "pants", "shoes", "original"]:
		var piece := wardrobe.get(slot) as MeshInstance3D
		if not is_instance_valid(piece) or not piece.visible or not piece.mesh:
			continue
		key.append(slot)
		key.append(piece.get_meta("item_id", piece.mesh.get_instance_id()))
		selected.append({"node": piece})
	if key == _fit_key:
		# Recoloring a split dress can remount it with identical geometry.
		if native_binding: binding_sources = selected
		return
	_fit_key = key
	_bind(rig, selected)

func _bind(rig: Skeleton3D, sources: Array[Dictionary]) -> void:
	_pose_valid = false
	_pending_skin = false
	native_mesh = PackedVector3Array()
	native_binding = native_enabled and use_native_binding
	if native_binding:
		binding_sources = sources
	else:
		binding_sources = []
	# A previous fit may still be referenced by the shared binding cache.
	influence_starts = PackedInt32Array()
	influence_joints = PackedInt32Array()
	influence_offsets = PackedVector4Array()
	face_order = PackedInt32Array()
	vertices.clear()
	triangles = PackedInt32Array()
	owners = PackedInt32Array()
	patches.clear()
	cuff_faces.clear()
	var variants: Dictionary = _native_bindings.get(_model_key, {})
	if native_binding and variants.has(_fit_key):
		var saved: Dictionary = variants[_fit_key]
		influence_starts = saved.starts
		influence_joints = saved.joints
		influence_offsets = saved.offsets
		triangles = saved.triangles
		owners = saved.owners
		face_order = saved.order
		used_joints = saved.used
		cuff_faces = saved.cuffs.duplicate()
		_resize_pose_buffers(rig.get_bone_count())
		return
	var groups := {}
	var face_cells := PackedInt32Array()
	var active := {}
	var left := rig.find_bone("J_Bip_L_UpperArm")
	var right := rig.find_bone("J_Bip_R_UpperArm")
	for source in sources:
		var skin: Skin = source.node.skin
		var garments := PackedInt32Array()
		if source.has("roles"):
			for i in source.roles.size():
				if not String(source.roles[i]).contains("CLOTH"): continue
				if source.has("materials") and source.materials[i].get_shader_parameter("wardrobe_hidden"):
					continue
				garments.append(i)
		else:
			# Mounted pieces use their own topology with the wearer's Skin.
			for i in source.node.mesh.get_surface_count():
				garments.append(i)
		if not skin or garments.is_empty():
			continue
		var joints := PackedInt32Array()
		var sleeves := PackedInt32Array()
		var cuff_binds := PackedByteArray()
		for bind in skin.get_bind_count():
			var bone := skin.get_bind_bone(bind)
			if bone < 0:
				bone = rig.find_bone(skin.get_bind_name(bind))
			joints.append(bone)
			cuff_binds.append(int(bone >= 0 and String(rig.get_bone_name(bone)).ends_with("_TipSleeve")))
			var parent := bone
			while parent >= 0 and parent != left and parent != right:
				parent = rig.get_bone_parent(parent)
			sleeves.append(-1 if parent == left else (1 if parent == right else 0))
		var metadata := PackedInt32Array()
		var palette := PackedVector3Array()
		if native_binding:
			for i in joints.size():
				metadata.append_array(PackedInt32Array([joints[i], sleeves[i], cuff_binds[i]]))
				var pose := skin.get_bind_pose(i)
				palette.append_array(PackedVector3Array([pose.basis.x, pose.basis.y, pose.basis.z, pose.origin]))
		for surface in garments:
			var arrays: Array = source.arrays[surface] if source.has("arrays") else source.node.mesh.surface_get_arrays(surface)
			if native_binding:
				if not _bind_surface(arrays, metadata, palette, active, face_cells):
					native_enabled = false
					_bind(rig, sources)
					return
			else:
				_add_surface(arrays, skin, joints, sleeves, cuff_binds, active, groups)
	if native_binding:
		var result: Array = ClassDB.class_call_static(KERNEL, &"cloth_groups", face_cells)
		if result.size() != 4:
			native_enabled = false
			_bind(rig, sources)
			return
		owners = result[0]
		face_order = result[1]
		for side: int in [-1, 1]:
			var faces: PackedInt32Array = result[2 if side < 0 else 3]
			if not faces.is_empty():
				cuff_faces[side] = faces
	for patch: Patch in groups.values():
		for joint: int in patch.bind_bounds:
			patch.joints.append(joint)
			patch.boxes.append(patch.bind_bounds[joint])
		patch.bind_bounds.clear()
		patches.append(patch)
	used_joints = PackedInt32Array(active.keys())
	if native_binding:
		influence_starts.append(influence_joints.size())
		if not _model_key.is_empty():
			if variants.size() >= MAX_FITS_PER_MODEL:
				variants.erase(variants.keys()[0])
			variants[_fit_key] = {"starts": influence_starts, "joints": influence_joints,
				"offsets": influence_offsets, "triangles": triangles, "owners": owners,
				"order": face_order, "used": used_joints, "cuffs": cuff_faces.duplicate()}
			_native_bindings[_model_key] = variants
	_resize_pose_buffers(rig.get_bone_count())
	if native_enabled and not native_binding:
		_pack_skin(rig.get_bone_count())

func _resize_pose_buffers(bone_count: int) -> void:
	transforms.resize(bone_count)
	if native_binding:
		joint_palette.resize(bone_count * 4)
	posed.resize(influence_starts.size() - 1 if native_binding else vertices.size())
	bounds_min.resize(owners.size())
	bounds_max.resize(owners.size())
	vertex_frame.resize(vertices.size())
	face_frame.resize(owners.size())
	_windows.clear()

func _bind_surface(arrays: Array, metadata: PackedInt32Array, palette: PackedVector3Array, active: Dictionary, face_cells: PackedInt32Array) -> bool:
	if not arrays[Mesh.ARRAY_VERTEX] or not arrays[Mesh.ARRAY_BONES]:
		return true
	var data: Array = ClassDB.class_call_static(KERNEL, &"bind_cloth", arrays[Mesh.ARRAY_VERTEX],
		arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(),
		arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], metadata, palette, influence_starts.size(), influence_joints.size())
	if data.size() != 6:
		return false
	influence_starts.append_array(data[0])
	influence_joints.append_array(data[1])
	influence_offsets.append_array(data[2])
	triangles.append_array(data[3])
	face_cells.append_array(data[4])
	for joint in data[5]:
		active[joint] = true
	return true

func _pack_skin(bone_count: int) -> void:
	influence_starts.clear()
	influence_joints.clear()
	influence_offsets.clear()
	face_order.clear()
	for vertex in vertices:
		influence_starts.append(influence_joints.size())
		influence_joints.append_array(vertex.joints)
		for i in vertex.weights.size():
			var p := vertex.offsets[i]
			influence_offsets.append(Vector4(p.x, p.y, p.z, vertex.weights[i]))
	influence_starts.append(influence_joints.size())
	joint_palette.resize(bone_count * 4)
	# Keep the original visit order when two triangles give the same contact depth.
	for patch in patches:
		face_order.append_array(patch.faces)

func _add_surface(arrays: Array, skin: Skin, joints: PackedInt32Array, sleeves: PackedInt32Array, cuff_binds: PackedByteArray, active: Dictionary, groups: Dictionary) -> void:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	if binds.is_empty() or positions.is_empty():
		return
	var influences := binds.size() / positions.size()
	var remap := PackedInt32Array()
	var owner_weight := PackedFloat32Array()
	var cuff_weight := PackedFloat32Array()
	remap.resize(positions.size())
	remap.fill(-1)
	owner_weight.resize(positions.size())
	cuff_weight.resize(positions.size())
	var corners := positions.size() if indices.is_empty() else indices.size()
	for start in range(0, corners, 3):
		var a := start if indices.is_empty() else indices[start]
		var b := start + 1 if indices.is_empty() else indices[start + 1]
		var c := start + 2 if indices.is_empty() else indices[start + 2]
		for vertex: int in [a, b, c]:
			if remap[vertex] < 0:
				var point := SkinPoint.new()
				for k in influences:
					var slot := vertex * influences + k
					var bind := binds[slot]
					var weight := weights[slot]
					if weight > 0.0 and joints[bind] >= 0:
						point.joints.append(joints[bind])
						point.offsets.append(skin.get_bind_pose(bind) * positions[vertex])
						point.weights.append(weight)
						owner_weight[vertex] += weight * sleeves[bind]
						cuff_weight[vertex] += weight * cuff_binds[bind]
						active[joints[bind]] = true
				remap[vertex] = vertices.size()
				vertices.append(point)
			triangles.append(remap[vertex])
		var sleeve := (owner_weight[a] + owner_weight[b] + owner_weight[c]) / 3.0
		var owner := int(signf(sleeve)) if absf(sleeve) > 0.35 else 0
		if owner != 0 and (cuff_weight[a] + cuff_weight[b] + cuff_weight[c]) > 0.55:
			if not cuff_faces.has(owner):
				cuff_faces[owner] = PackedInt32Array()
			cuff_faces[owner].append(owners.size())
		var cell := Vector3i(((positions[a] + positions[b] + positions[c]) / (3.0 * 0.14)).floor())
		var key := Vector4i(cell.x, cell.y, cell.z, owner)
		if not groups.has(key):
			groups[key] = Patch.new()
		var patch: Patch = groups[key]
		patch.owner = owner
		patch.faces.append(owners.size())
		owners.append(owner)
		for vertex: int in [remap[a], remap[b], remap[c]]:
			var point := vertices[vertex]
			for n in point.joints.size():
				var joint := point.joints[n]
				var v := point.offsets[n]
				var box: AABB = patch.bind_bounds.get(joint, AABB(v, Vector3.ZERO))
				patch.bind_bounds[joint] = box.expand(v)

func _skin_mesh() -> PackedVector3Array:
	return ClassDB.class_call_static(KERNEL, &"pose", influence_starts, influence_joints, influence_offsets, joint_palette, triangles)

func update(rig: Skeleton3D, hip_inverse: Transform3D, defer_skin := false) -> void:
	frame += 1
	var changed := not _pose_valid
	for joint in used_joints:
		var pose := hip_inverse * rig.get_bone_global_pose(joint)
		# IK and the cuff springs can leave every cloth joint unchanged.
		# Compare exactly, including small movements at the end of a spring.
		if _pose_valid and transforms[joint] == pose:
			continue
		changed = true
		transforms[joint] = pose
		if native_enabled:
			joint_palette[4 * joint] = pose.basis.x
			joint_palette[4 * joint + 1] = pose.basis.y
			joint_palette[4 * joint + 2] = pose.basis.z
			joint_palette[4 * joint + 3] = pose.origin
	if native_enabled:
		if not changed:
			return
		# Capture the matrices now, even if the skeleton changes before a read.
		# Validate each new binding eagerly before allowing deferred evaluation.
		_pending_skin = defer_skin and _pose_valid
		if _pending_skin:
			return
		native_mesh = _skin_mesh()
		var count := influence_starts.size() - 1
		if native_mesh.size() == count + 2 * owners.size():
			_pose_valid = true
			return
		_pose_valid = false
		native_enabled = false
		push_warning("Garment pose data could not be processed by Zig. Using the script solver.")
		if native_binding:
			_bind(rig, binding_sources)
			update(rig, hip_inverse)
			return
	# A skinned vertex lies inside the union's bounding box because its weights sum to one.
	for patch in patches:
		var box := transforms[patch.joints[0]] * patch.boxes[0]
		for n in range(1, patch.joints.size()):
			box = box.merge(transforms[patch.joints[n]] * patch.boxes[n])
		patch.bounds = box

func _pose_face(face: int) -> void:
	if native_enabled:
		var box := influence_starts.size() - 1 + 2 * face
		bounds_min[face] = native_mesh[box]
		bounds_max[face] = native_mesh[box + 1]
		return
	if face_frame[face] == frame:
		return
	face_frame[face] = frame
	for k in 3:
		var i := triangles[face * 3 + k]
		if vertex_frame[i] == frame:
			continue
		vertex_frame[i] = frame
		var p := vertices[i]
		var position := Vector3.ZERO
		for n in p.joints.size():
			position += (transforms[p.joints[n]] * p.offsets[n]) * p.weights[n]
		posed[i] = position
	var a := posed[triangles[3 * face]]
	var b := posed[triangles[3 * face + 1]]
	var c := posed[triangles[3 * face + 2]]
	bounds_min[face] = a.min(b).min(c)
	bounds_max[face] = a.max(b).max(c)

func _native_order(points: PackedVector3Array, side: float) -> PackedInt32Array:
	# Smaller probe sets (e.g. a single forearm sweep) rarely repeat.
	if points.size() <= 6 or absf(side) != 1. or native_mesh.is_empty():
		return face_order
	if _windows.is_empty():
		for i in 2: _windows.append(ProbeWindow.new())
	var low := points[0]
	var high := low
	for p in points:
		low = low.min(p)
		high = high.max(p)
	var area := _windows[int(side > 0.)]
	# X is unbounded towards the outside, including a hand inside cloth.
	var outside := low.x < area.low.x if side > 0. else high.x > area.high.x
	if area.epoch != frame or outside or low.y < area.low.y or high.y > area.high.y or low.z < area.low.z or high.z > area.high.z:
		var margin := Vector3(.025, .055, .025)
		area.low = low - margin
		area.high = high + margin
		area.epoch = frame
		var corners := PackedVector3Array([area.low, area.high])
		area.faces = ClassDB.class_call_static(KERNEL, &"nearby", native_mesh, owners, face_order, corners, int(side))
	return area.faces

func nearby(points: PackedVector3Array, side: float) -> PackedInt32Array:
	if native_enabled:
		return ClassDB.class_call_static(KERNEL, &"nearby", native_mesh, owners, _native_order(points, side), points, int(side))
	# Keep a little vertical room for the contact response and the relaxed wrist.
	var low := points[0]
	var high := low
	for p in points:
		low = low.min(p)
		high = high.max(p)
	low -= Vector3(0.05, 0.05, 0.06)
	high += Vector3(0.05, 0.12, 0.06)
	return _faces_in_bounds(low, high, side)

func _faces_in_bounds(low: Vector3, high: Vector3, side: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	for patch in patches:
		if patch.owner == side:
			continue
		var a := patch.bounds.position
		var b := patch.bounds.end
		if b.y < low.y or a.y > high.y or b.z < low.z or a.z > high.z:
			continue
		if (side > 0.0 and b.x < low.x) or (side < 0.0 and a.x > high.x):
			continue
		for face in patch.faces:
			if face_frame[face] != frame: _pose_face(face)
			a = bounds_min[face]
			b = bounds_max[face]
			if b.y >= low.y and a.y <= high.y and b.z >= low.z and a.z <= high.z:
				if (side > 0.0 and b.x >= low.x) or (side < 0.0 and a.x <= high.x):
					found.append(face)
	return found

## Find and resolve contacts in one pass when the caller needs no reusable face list.
func contact_nearby(points: PackedVector3Array, radii: PackedFloat32Array, side: float, gains := PackedFloat32Array(), touch: Touch = null) -> Vector2:
	if native_enabled and _has_native_contact_query:
		var result: PackedFloat64Array = ClassDB.class_call_static(KERNEL, &"contact_nearby", native_mesh, triangles, owners, points, radii, int(side), _native_order(points, side), gains)
		return _read_native_contact(result, touch)
	if not native_enabled and not points.is_empty():
		# Unlike nearby(), a one-shot contact need not keep room for a
		# subsequent lift. Intersect the usual margin with the probe radii.
		var low := points[0]
		var high := low
		for i in points.size():
			var pad := Vector3.ONE * (radii[i] + .00001)
			low = low.min(points[i] - pad.min(Vector3(.05, .05, .06)))
			high = high.max(points[i] + pad.min(Vector3(.05, .12, .06)))
		return contact(points, radii, side, _faces_in_bounds(low, high, side), gains, touch)
	return contact(points, radii, side, nearby(points, side), gains, touch)

## Returns the required lateral correction and the upward component of its contact normal.
## Optional per-probe gains convert local penetration into displacement at the driving joint.
func contact(points: PackedVector3Array, radii: PackedFloat32Array, side: float, faces: PackedInt32Array, gains := PackedFloat32Array(), touch: Touch = null) -> Vector2:
	if native_enabled:
		var result: PackedFloat64Array = ClassDB.class_call_static(KERNEL, &"contact", native_mesh, triangles, owners, points, radii, int(side), faces, gains)
		return _read_native_contact(result, touch)
	var hit := Vector2.ZERO
	if touch:
		touch.face = -1
	for face in faces:
		var lo := bounds_min[face]
		var hi := bounds_max[face]
		var a: Vector3
		var b: Vector3
		var c: Vector3
		var normal: Vector3
		var ready := false
		for i in points.size():
			var p := points[i]
			var r := radii[i]
			if p.y + r < lo.y or p.y - r > hi.y or p.z + r < lo.z or p.z - r > hi.z:
				continue
			if (side > 0. and p.x - r > hi.x) or (side < 0. and p.x + r < lo.x):
				continue
			if not ready:
				a = posed[triangles[3 * face]]
				b = posed[triangles[3 * face + 1]]
				c = posed[triangles[3 * face + 2]]
				normal = (b - a).cross(c - a)
				if normal.length_squared() < 0.000000000001:
					break
				normal = normal.normalized()
				if normal.x * side < 0.0: normal = -normal
				ready = true
			var depth := 0.0
			var surface_point := Vector3.ZERO
			# Recover a hand that starts inside the garment, including a model swap.
			if owners[face] == 0 and absf(normal.x) > 0.04:
				var cross_x := a.x - (normal.y * (p.y - a.y) + normal.z * (p.z - a.z)) / normal.x
				var inside := side * (cross_x - p.x)
				if inside > 0.0 and _in_triangle(Vector3(cross_x, p.y, p.z), a, b, c):
					depth = inside + r
					surface_point = Vector3(cross_x, p.y, p.z)
			if depth == 0.0:
				if p.x + r < lo.x or p.x - r > hi.x:
					continue
				var plane_dist := normal.dot(p - a)
				if absf(plane_dist) >= r:
					continue
				var closest := _closest_on_triangle(p, a, b, c, normal)
				var d := p - closest
				if d.length_squared() >= r * r:
					continue
				depth = sqrt(maxf(0.0, r * r - d.y * d.y - d.z * d.z)) - side * d.x
				surface_point = closest
			if not gains.is_empty():
				depth *= gains[i]
			if depth > hit.x:
				hit = Vector2(depth, clampf(normal.y, 0.0, 1.0))
				if touch:
					touch.face = face
					touch.position = surface_point
	return hit

func _read_native_contact(result: PackedFloat64Array, touch: Touch) -> Vector2:
	if touch:
		touch.face = int(result[2])
		if touch.face >= 0:
			touch.position = Vector3(result[3], result[4], result[5])
	return Vector2(result[0], result[1])

## Interpolate the actual skin weights at the point pressed by the hand.
func panel_weights(touch: Touch, panel_by_joint: Dictionary) -> Dictionary:
	var weights := {}
	var start := touch.face * 3
	var mesh := native_mesh if native_enabled else posed
	var a := mesh[triangles[start]]
	var b := mesh[triangles[start + 1]]
	var c := mesh[triangles[start + 2]]
	var bary := Geometry3D.get_triangle_barycentric_coords(touch.position, a, b, c)
	for k in 3:
		if native_binding:
			var id := triangles[start + k]
			for slot in range(influence_starts[id], influence_starts[id + 1]):
				var panel = panel_by_joint.get(influence_joints[slot])
				if panel != null:
					weights[panel] = weights.get(panel, 0.0) + influence_offsets[slot].w * clampf(bary[k], 0.0, 1.0)
			continue
		var vertex := vertices[triangles[start + k]]
		for n in vertex.joints.size():
			var panel = panel_by_joint.get(vertex.joints[n])
			if panel != null:
				weights[panel] = weights.get(panel, 0.0) + vertex.weights[n] * clampf(bary[k], 0.0, 1.0)
	return weights

## Fingers may brush their own free cuff edge from either side of the fabric.
## Probe zero is the wrist inside the sleeve opening; the knuckles and fingertips can press its rim.
func cuff_push(points: PackedVector3Array, radii: PackedFloat32Array, side: int) -> Vector3:
	if native_enabled:
		return ClassDB.class_call_static(KERNEL, &"cuff_push", native_mesh, triangles, cuff_faces.get(side, PackedInt32Array()), points, radii)
	var push := Vector3.ZERO
	var deepest := 0.0
	for face: int in cuff_faces.get(side, PackedInt32Array()):
		_pose_face(face)
		var a := posed[triangles[3 * face]]
		var b := posed[triangles[3 * face + 1]]
		var c := posed[triangles[3 * face + 2]]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 0.000000000001:
			continue
		normal = normal.normalized()
		for i in range(1, points.size()):
			var p := points[i]
			var r := radii[i]
			if (p - p.clamp(bounds_min[face], bounds_max[face])).length_squared() >= r * r:
				continue
			var away := _closest_on_triangle(p, a, b, c, normal) - p
			var distance := away.length()
			var depth := r - distance
			if depth > deepest:
				deepest = depth
				push = (away / distance if distance > 0.00001 else normal) * depth
	return push

static func _closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> Vector3:
	var closest := p - normal * normal.dot(p - a)
	if _in_triangle(closest, a, b, c):
		return closest
	closest = Geometry3D.get_closest_point_to_segment(p, a, b)
	var bc := Geometry3D.get_closest_point_to_segment(p, b, c)
	var ca := Geometry3D.get_closest_point_to_segment(p, c, a)
	if p.distance_squared_to(bc) < p.distance_squared_to(closest):
		closest = bc
	if p.distance_squared_to(ca) < p.distance_squared_to(closest):
		closest = ca
	return closest

static func _in_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var n := ab.cross(ac)
	var u := ap.cross(ac).dot(n)
	var v := ab.cross(ap).dot(n)
	return u >= 0.0 and v >= 0.0 and u + v <= n.length_squared()
