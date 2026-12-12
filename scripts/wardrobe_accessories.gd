extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const BONES := {"hat": "J_Bip_C_Head", "glasses": "J_Bip_C_Head", "backpack": "J_Bip_C_UpperChest"}
static var _library: MeshLibrary
static var _packs := {}
const PACK_CACHE_LIMIT := 24
# Shared surface layout of the three packs in accessories.res.
enum PackSurface { POCKET = 1, TRIM = 3, STRAPS, SLIDERS, CLASPS = 7, MAILBAG_STOPS = 9 }
# Upper-chest rest measurements (mm): back, shoulder, front and waist.
const PACK_FIT := [
	{"": Vector4(84, 112, 122, 88), "mint_jacket": Vector4(108, 131, 145, 108),
	"night_jacket": Vector4(100, 131, 145, 108), "cream_knit": Vector4(91, 123, 135, 96)},
	{"": Vector4(87, 120, 109, 90), "mint_jacket": Vector4(97, 119, 123, 115),
	"night_jacket": Vector4(99, 130, 127, 110), "cream_knit": Vector4(91, 123, 118, 95)}
]
const STRAP_SECTION := [Vector2(14, 3), Vector2(12, 5), Vector2(-12, 5), Vector2(-14, 3),
	Vector2(-14, -3), Vector2(-12, -5), Vector2(12, -5), Vector2(14, -3)]

static func mount(rig: Skeleton3D, slot: String, id: String, layer: int) -> Node3D:
	var entry := Wardrobe.item(slot, id)
	if entry.is_empty():
		return null
	var pouch := id in ["herb_lilac", "herb_mugwort"]
	var bone: int = rig.find_bone("J_Bip_C_Hips" if pouch else BONES[slot])
	if bone < 0:
		return null
	if _library == null:
		_library = load("res://assets/characters/equipment/accessories.res")
	var attachment := BoneAttachment3D.new()
	attachment.name = "Wear%s" % slot.capitalize()
	attachment.bone_idx = bone
	attachment.set_meta("item_id", id)
	rig.add_child(attachment)
	var surface := MeshInstance3D.new()
	surface.mesh = _library.get_item_mesh(_library.find_item_by_name(id))
	surface.layers = layer
	surface.basis = rig.get_bone_global_rest(bone).basis.inverse()
	attachment.add_child(surface)
	return attachment

# Use the same attachment and rest frame as the original pack. Keep the
# case, fittings and materials shared across colour and pose changes.
static func fit_pack(mount: BoneAttachment3D, shape: Vector3, style: int, masculine: bool, top: String) -> void:
	var id: String = mount.get_meta("item_id")
	if id not in ["forest_pack", "sand_pack", "violet_pack"]: return
	var rest := (mount.get_parent() as Skeleton3D).get_bone_global_rest(mount.bone_idx)
	var piece := mount.get_child(0) as MeshInstance3D
	var fit: Vector4 = PACK_FIT[style].get(top, PACK_FIT[style][""])
	if masculine and top.is_empty(): fit = Vector4(92, 109, 104, 97)
	var back := fit.x * (1.0 + 0.13 * shape.z)
	var sand := id == "sand_pack"
	var offset := Vector3(0, 32 if sand else 22, back - 158) * 0.001
	var frame := Transform3D(Basis(Vector3.RIGHT, -0.062), offset)
	piece.transform = Transform3D(rest.basis.inverse(), Vector3.ZERO) * frame
	var key := [id, style, masculine, top, shape.x, shape.z]
	if not _packs.has(key):
		var source := _library.get_item_mesh(_library.find_item_by_name(id))
		var span := (96.0 if sand else 90.0) * (1.0 + 0.09 * shape.z)
		var front := fit.z * (1.0 + 0.13 * shape.z) + shape.x * (10.0 if masculine else 19.0)
		if masculine: front += 9.0
		var ease := maxf(0.0, -shape.z) * (6.0 if top.is_empty() else 15.0)
		front += ease
		var waist := fit.w * (1.0 + 0.14 * shape.z) + ease + (5.0 if masculine else 0.0)
		var windbreaker := style == 1 and top == "mint_jacket"
		var side := 170.0 if windbreaker else 150.0
		side *= 1.0 + 0.13 * shape.z
		side += ease
		if masculine and not top.is_empty(): side += 7.0
		var path := _strap_path(span, back, fit.y - 4.0, front, waist, side, windbreaker)
		if _packs.size() >= PACK_CACHE_LIMIT: _packs.erase(_packs.keys()[0])
		_packs[key] = _tailor_pack(source, frame.affine_inverse(), path)
	piece.mesh = _packs[key]

static func _strap_path(x: float, back: float, shoulder: float, front: float, waist: float,
		side: float, windbreaker: bool) -> PackedVector3Array:
	# This jacket's raised collar continues across the shoulder seam.
	var collar := 1.0 if windbreaker else 0.0
	return PackedVector3Array([
		Vector3(x, 47, back + 29), Vector3(x, shoulder - 28, back - 7),
		Vector3(x, shoulder, 52), Vector3(x, shoulder + 5, 18),
		Vector3(x, shoulder - 5, -15), Vector3(x, shoulder - 29, -48 - 11 * collar),
		Vector3(x - 2, 40, -front * 0.76 - 14 * collar), Vector3(x - 4, 5, -front - 5 * collar),
		Vector3(x - 4, -40, -front - 6), Vector3(x - 2, -86, -front + 1 - 5 * collar),
		Vector3(x, -128, -lerpf(front, waist, 0.58) - 10),
		Vector3(x + 5, -166, -waist - 6), Vector3(lerpf(x, side, 0.57), -187, -waist + 9),
		Vector3(side - 3, -199, -49), Vector3(side, -200, 12),
		Vector3(side - 10, -196, 74), Vector3(x, -190, back + 40)
	])

static func _tailor_pack(source: Mesh, to_pack: Transform3D, path: PackedVector3Array) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	var pocket := 0.0
	for i in source.get_surface_count():
		var arrays := _straps(path, to_pack) if i == PackSurface.STRAPS else source.surface_get_arrays(i)
		if i == PackSurface.POCKET:
			for pt: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
				pocket = maxf(pocket, pt.z)
		elif i in [PackSurface.TRIM, PackSurface.SLIDERS, PackSurface.CLASPS, PackSurface.MAILBAG_STOPS]:
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var buckle_x := absf((vertices[0].x + vertices[1].x) * 0.5) if i == PackSurface.SLIDERS else 0.0
			for j in vertices.size():
				var point := vertices[j]
				if i == PackSurface.TRIM:
					# The carry loop sits on the same metal surface as the clasps.
					if point.y > 0.03 and point.z < 0.25: point.y -= 0.015
					elif point.y < -0.13:
						# Seat the zip, stops and pull on the outer pocket.
						point.z = pocket + (point.z - pocket - 0.011) * 0.38
				elif i == PackSurface.CLASPS:
					point.z -= 0.029 # Buckles below the flap sit on the case.
				elif i == PackSurface.MAILBAG_STOPS:
					point.z -= 0.022 # Mailbag's front-pocket hardware.
				else:
					var side := signf(point.x)
					var buckle := Vector3(side * path[11].x, path[11].y, path[11].z - 5)
					var centre := Vector3(side * buckle_x, -0.166, -0.116)
					point = to_pack * (buckle * 0.001 + point - centre)
				vertices[j] = point
			arrays[Mesh.ARRAY_VERTEX] = vertices
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		fitted.surface_set_material(i, source.surface_get_material(i))
	return fitted

# A continuous rounded leather strap replaces the gaps between rigid sections.
static func _straps(path: PackedVector3Array, to_pack: Transform3D) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var count := STRAP_SECTION.size()
	var guide_path := PackedVector3Array()
	for i in path.size() - 1:
		guide_path.append(path[i])
		guide_path.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)],
			path[mini(i + 2, path.size() - 1)], 0.5))
	guide_path.append(path[-1])
	for side: float in [-1.0, 1.0]:
		var curve := guide_path.duplicate()
		for i in curve.size():
			curve[i] = to_pack * (curve[i] * Vector3(side, 1, 1) * 0.001)
		for i in curve.size():
			var tangent := (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(i - 1, 0)]).normalized()
			var guide := Vector3.RIGHT.lerp(Vector3.UP * side, smoothstep(22.0, 28.0, i))
			var normal := tangent.cross(guide).normalized()
			var width := normal.cross(tangent)
			var start := vertices.size()
			for j in count:
				var p: Vector2 = STRAP_SECTION[j]
				vertices.append(curve[i] + (width * p.x + normal * p.y) * 0.001)
				var edge := 0.30 if absf(p.x) < 14.0 else 0.95
				normals.append((width * edge * signf(p.x) + normal * (1.25 - edge) * signf(p.y)).normalized())
				if i == 0: continue
				var a := start + j
				var b := start + (j + 1) % count
				indices.append(a - count)
				indices.append(a)
				indices.append(b)
				indices.append(a - count)
				indices.append(b)
				indices.append(b - count)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
