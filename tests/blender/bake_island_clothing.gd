extends SceneTree
## Tailor island costume panels against each rig in bind space, before export.
const Lod := preload("res://tools/avatar_lod.gd")
const Fit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const Starter := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Wish := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const Oath := preload("res://games/cultivation/cultivation_oath_view.gd")

const BROCADE := preload("res://games/cultivation/assets/robe_brocade.gdshader")
const SECTION_STEP := 0.025
var body_sections := PackedVector2Array()
var skirt_sections := PackedVector2Array()
var section_start: float
var skin_arrays: Array
var torso_binds := PackedByteArray()
var body_shell: TriangleMesh
var dress_shell: TriangleMesh
var hip_y: float
var spine_y: float
var chest_y: float
var neck_y: float
var left_bust_x: float
var binds: Dictionary[StringName, int] = {}

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	for style in 2:
		var avatar := MorphAvatar.new()
		root.add_child(avatar)
		avatar.build(avatar.defaults().merged({"outfit_base": int(style == 1), "bangs":style}, true))
		_prepare(avatar)
		var library := MeshLibrary.new()
		for id: String in Fit.Fabric:
			if id == "huawu_robe": continue # Recolours cloud_robe at runtime.
			var holder: BoneAttachment3D
			if Starter.SLOTS.has(id):
				holder = Starter.mount(avatar.skeleton, id)
			elif Oath.MANTLE_COLORS.has(id):
				holder = Oath.mount_mantle(avatar.skeleton, id)
			else:
				holder = Wish.mount(avatar.skeleton, id)
			assert(holder != null, id)
			for skirt in [false, true]:
				var item := library.get_last_unused_item_id()
				library.create_item(item)
				library.set_item_name(item, id + ("_skirt" if skirt else "_trousers"))
				library.set_item_mesh(item, _garment(avatar.skeleton, holder, skirt, id))
			holder.free()
		var path := "res://games/cultivation/assets/models/wardrobe_%s.res" % ("shino" if style else "victoria")
		assert(ResourceSaver.save(library, path, ResourceSaver.FLAG_COMPRESS) == OK)
		avatar.free()
	print("MORPH_ISLAND_CLOTH_BAKED")
	quit()

func _prepare(avatar: MorphAvatar) -> void:
	var rig := avatar.skeleton
	hip_y = _height(rig, "J_Bip_C_Hips")
	spine_y = _height(rig, "J_Bip_C_Spine")
	chest_y = _height(rig, "J_Bip_C_UpperChest")
	neck_y = _height(rig, "J_Bip_C_Neck")
	left_bust_x = rig.get_bone_global_rest(rig.find_bone("J_Sec_L_Bust1")).origin.x
	for source: Dictionary in avatar.sources:
		if not String(source.node.name).begins_with("Body"):
			continue
		var skin: Skin = source.node.skin
		binds.clear()
		torso_binds.resize(skin.get_bind_count())
		torso_binds.fill(0)
		for i in skin.get_bind_count():
			var joint := skin.get_bind_name(i)
			if joint == &"":
				joint = rig.get_bone_name(skin.get_bind_bone(i))
			binds[joint] = i
			if "Bust" in String(joint) or joint in [&"J_Bip_C_Hips", &"J_Bip_C_Spine", &"J_Bip_C_Chest", &"J_Bip_C_UpperChest"]:
				torso_binds[i] = 1
		for i in source.roles.size():
			var role: String = source.roles[i]
			var is_skin := role.contains("_Tops_")
			var is_skirt := role.contains("_Bottoms_")
			if is_skin or is_skirt:
				var mesh := ArrayMesh.new()
				# The source also carries custom shader data; ray queries need only shape and topology.
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = source.arrays[i][Mesh.ARRAY_VERTEX]
				arrays[Mesh.ARRAY_INDEX] = source.arrays[i][Mesh.ARRAY_INDEX]
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var shell := TriangleMesh.new()
				shell.create_from_faces(mesh.get_faces())
				if is_skin:
					body_shell = shell
					skin_arrays = source.arrays[i]
				else:
					dress_shell = shell
	assert(body_shell != null and dress_shell != null)
	section_start = hip_y - 0.30
	body_sections = _sections(body_shell)
	skirt_sections = _sections(dress_shell)

# Take the outer envelope across the torso. A ray directly under an arm or
# between skin triangles can hit the opposite side of a partially open mesh.
func _sections(shell: TriangleMesh) -> PackedVector2Array:
	var rows := PackedVector2Array()
	for row in ceili((neck_y - section_start) / SECTION_STEP) + 1:
		var y := section_start + row * SECTION_STEP
		var depths := Vector2.ZERO
		for x: float in [0.0, 0.034, 0.060, 0.085, 0.105]:
			for side: float in [-1.0, 1.0]:
				var z := side * _depth(shell, x, y, side)
				if is_finite(z):
					var axis := 0 if side < 0.0 else 1
					depths[axis] = maxf(depths[axis], z)
		rows.append(depths)
	return rows

func _section(rows: PackedVector2Array, y: float, side: float) -> float:
	var h := clampf((y - section_start) / SECTION_STEP, 0.0, rows.size() - 1.001)
	var i := floori(h)
	var axis := 0 if side < 0.0 else 1
	var a := (rows[maxi(0, i - 1)][axis] + 2.0 * rows[i][axis] + rows[i + 1][axis]) * 0.25
	var b := (rows[i][axis] + 2.0 * rows[i + 1][axis] + rows[mini(rows.size() - 1, i + 2)][axis]) * 0.25
	return lerpf(a, b, h - i)

func _height(rig: Skeleton3D, bone: String) -> float:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin.y

func _garment(rig: Skeleton3D, holder: BoneAttachment3D, skirt: bool, id: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var rest := rig.get_bone_global_rest(rig.find_bone(holder.bone_name))
	for part: MeshInstance3D in holder.get_children():
		for surface in part.mesh.get_surface_count():
			var arrays := _subdivide(part.mesh.surface_get_arrays(surface))
			var points: PackedVector3Array = rest * part.transform * arrays[Mesh.ARRAY_VERTEX]
			var indices := PackedInt32Array()
			var weights := PackedFloat32Array()
			for i in points.size():
				var p := _wrap(points[i], skirt, id.ends_with("robe"))
				points[i] = p
				if _transfer(p, indices, weights):
					continue
				var upper := smoothstep(spine_y, chest_y, p.y)
				var hips := 1.0 - smoothstep(hip_y, spine_y, p.y)
				var front := (1.0 - smoothstep(-0.10, -0.035, p.z)) * (1.0 - smoothstep(chest_y, neck_y, p.y))
				var bust := upper * front * 0.85
				indices.append_array(PackedInt32Array([binds.J_Bip_C_Hips, binds.J_Bip_C_Spine, binds.J_Bip_C_UpperChest,
					binds.J_Sec_L_Bust1 if p.x * left_bust_x > 0.0 else binds.J_Sec_R_Bust1]))
				weights.append_array(PackedFloat32Array([hips, 1.0 - hips - upper, upper - bust, bust]))
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_BONES] = indices
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			arrays[Mesh.ARRAY_TANGENT] = null
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
			tool.generate_normals()
			tool.set_material(part.get_active_material(surface))
			tool.commit(mesh)
	return _layer_shapes(mesh, id)

# The same overgarment can go over thin knit, padded jackets, jeans or cargo pockets.
func _layer_shapes(base_mesh: ArrayMesh, id: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("CoatEase")
	mesh.add_blend_shape("HemEase")
	for i in base_mesh.get_surface_count():
		var arrays := base_mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var textile := PackedVector2Array()
		var coat := vertices.duplicate()
		var hem := vertices.duplicate()
		for j in vertices.size():
			var p := vertices[j]
			textile.append(Vector2(p.x, p.y))
			var side := signf(p.z)
			var body := smoothstep(hip_y - 0.07, hip_y + 0.08, p.y) * (1.0 - smoothstep(chest_y + 0.048, neck_y, p.y))
			coat[j].z += side * body * 0.025
			coat[j].x += p.x * body * 0.070
			var lower := 1.0 - smoothstep(hip_y, hip_y + 0.09, p.y)
			hem[j].z += side * lower * 0.027
			hem[j].x += p.x * lower * 0.055
		arrays[Mesh.ARRAY_TEX_UV2] = textile
		var shapes: Array[Array] = []
		for positions: PackedVector3Array in [coat, hem]:
			var pose := []
			pose.resize(Mesh.ARRAY_MAX)
			pose[Mesh.ARRAY_VERTEX] = positions
			pose[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			pose[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			shapes.append(pose)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, Lod.levels(arrays,.018))
		var source := base_mesh.surface_get_material(i) as StandardMaterial3D
		if source and source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			var silk := ShaderMaterial.new()
			silk.shader = BROCADE
			silk.set_shader_parameter("dye", source.albedo_color)
			silk.set_shader_parameter("painted_panels", source.vertex_color_use_as_albedo)
			silk.set_shader_parameter("thread", Color("c5dfee") if "frost" in id or "snow" in id else Color("e8bf82"))
			silk.set_shader_parameter("pattern", Fit.Fabric.find(id)*0.71)
			silk.set_shader_parameter("hem_y", base_mesh.get_aabb().position.y)
			mesh.surface_set_material(i, silk)
		else:
			mesh.surface_set_material(i,source)
	return mesh

# Match the underlying body wherever the panel touches it. Preserving the
# barycentric skin weights prevents an inner shirt crossing the robe as a slider moves.
func _transfer(p: Vector3, indices: PackedInt32Array, weights: PackedFloat32Array) -> bool:
	if p.y < hip_y - 0.08:
		return false
	var side := signf(p.z)
	var x := clampf(p.x, -0.125, 0.125)
	var start := Vector3(x, p.y, side * 0.7)
	var end := Vector3(x, p.y, -start.z)
	var hit := body_shell.intersect_segment(start, end)
	if hit.is_empty() or side * hit.position.z < 0.0:
		return false
	var faces: PackedInt32Array = skin_arrays[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = skin_arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = skin_arrays[Mesh.ARRAY_BONES]
	var influence: PackedFloat32Array = skin_arrays[Mesh.ARRAY_WEIGHTS]
	var stride := int(bones.size() / points.size())
	var i := int(hit.face_index) * 3
	var triangle := [faces[i], faces[i + 1], faces[i + 2]]
	var bary := Geometry3D.get_triangle_barycentric_coords(hit.position, points[triangle[0]], points[triangle[1]], points[triangle[2]])
	var mixed := {}
	for corner in 3:
		for j in stride:
			var column: int = triangle[corner] * stride + j
			var bind := bones[column]
			var w := maxf(bary[corner], 0.0) * influence[column]
			if torso_binds[bind] and w > 0.0001:
				mixed[bind] = float(mixed.get(bind, 0.0)) + w
	var joints := mixed.keys()
	if joints.is_empty():
		return false
	joints.sort_custom(func(a: int, b: int): return mixed[a] > mixed[b])
	var total := 0.0
	for j in mini(4, joints.size()):
		total += float(mixed[joints[j]])
	for j in 4:
		indices.append(joints[j] if j < joints.size() else 0)
		weights.append(float(mixed[joints[j]]) / total if j < joints.size() else 0.0)
	return true

# Tailor wide panels between their authored rows as well. Long flat triangles
# would otherwise cut across the convex fitted surface at the bust and waist.
func _subdivide(input: Array) -> Array:
	var arrays := input.duplicate()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var work: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
	var result := PackedInt32Array()
	var midpoints: Dictionary[Vector2i, int] = {}
	while not work.is_empty():
		var end := work.size()
		var a := work[end - 3]
		var b := work[end - 2]
		var c := work[end - 1]
		work.resize(end - 3)
		var ab := vertices[a].distance_squared_to(vertices[b])
		var bc := vertices[b].distance_squared_to(vertices[c])
		var ca := vertices[c].distance_squared_to(vertices[a])
		if maxf(ab, maxf(bc, ca)) <= 0.035 * 0.035:
			result.append_array(PackedInt32Array([a, b, c]))
			continue
		if bc > ab and bc >= ca:
			var first := a
			a = b
			b = c
			c = first
		elif ca > ab:
			var first := a
			a = c
			c = b
			b = first
		var key := Vector2i(mini(a, b), maxi(a, b))
		if not midpoints.has(key):
			midpoints[key] = vertices.size()
			vertices.append((vertices[a] + vertices[b]) * 0.5)
			if not colors.is_empty():
				colors.append(colors[a].lerp(colors[b], 0.5))
		var m := midpoints[key]
		work.append_array(PackedInt32Array([a, m, c, m, b, c]))
	# These hand-painted overlays use solid materials or vertex colours.
	var tailored := []
	tailored.resize(Mesh.ARRAY_MAX)
	tailored[Mesh.ARRAY_VERTEX] = vertices
	tailored[Mesh.ARRAY_INDEX] = result
	if not colors.is_empty():
		tailored[Mesh.ARRAY_COLOR] = colors
	return tailored

func _wrap(point: Vector3, skirt: bool, robe: bool) -> Vector3:
	var p := point
	var below_waist := 1.0 - smoothstep(hip_y - 0.16, hip_y + 0.055, p.y)
	p.x *= lerpf(0.82, 0.93 if skirt else 0.87, below_waist)
	var side := -1.0 if p.z < 0.0 else 1.0
	var y := clampf(p.y, hip_y - 0.08, neck_y - 0.022)
	var curve := 1.0 - 0.20 * smoothstep(0.038, 0.14, absf(p.x))
	var surface := _section(body_sections, y, side) * curve
	var coverage := smoothstep(0.025, 0.11, absf(p.z))
	var authored := absf(p.z) - lerpf(0.12, 0.28, clampf((chest_y + 0.08 - p.y) / 0.56, 0.0, 1.0))
	var room := 0.056 + below_waist * 0.015 + authored * 0.48
	room += 0.005 * cos(64.0 * p.x + 3.0 * p.y) * below_waist
	var depth := surface + room
	if skirt and below_waist > 0.0:
		var hem := _section(skirt_sections, maxf(hip_y - 0.25, p.y), side) * curve
		depth = maxf(depth, hem + 0.020 + 0.35 * room)
	if not robe:
		# The collar follows the back; free-hanging ribbons and the train keep their loft.
		coverage *= lerpf(0.07, 0.62, smoothstep(hip_y - 0.07, chest_y, p.y))
	p.z = lerpf(p.z, side * depth, coverage)
	var fall := 1.0 - smoothstep(hip_y - 0.29, hip_y + 0.01, p.y)
	p.z += side * fall * (0.006 + 0.006*cos(p.x*71.0 + 3.5*p.y))
	return p

func _depth(shell: TriangleMesh, x: float, y: float, side: float) -> float:
	var hit := shell.intersect_segment(Vector3(x, y, side * 0.70), Vector3(x, y, -side * 0.70))
	return NAN if hit.is_empty() else float(hit.position.z)
