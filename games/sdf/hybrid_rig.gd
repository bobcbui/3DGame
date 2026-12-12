extends "res://scripts/rigged_avatar.gd"
## Same animation, morph kernel and wardrobe as the lobby. Swap only the
## skin of the face, before fitting the live morph and expression vertices.

const PORTRAITS := preload("res://games/sdf/portrait_sculpt.res")
static var _portrait_surfaces: Dictionary[Mesh, Array] = {}
var sculpted := false

func _read_surfaces(imported: ArrayMesh) -> Array:
	var original := super._read_surfaces(imported)
	if imported.get_blend_shape_count() != 4: return original
	if _portrait_surfaces.has(imported):
		sculpted = true
		return _portrait_surfaces[imported]
	sculpted = false
	var template := "Rosewatch_Adventurer" if masculine else "Sendagaya_Shino" if current_style == 1 else "Victoria_Rubin"
	var skin := PORTRAITS.get_item_mesh(PORTRAITS.find_item_by_name(template)) as ArrayMesh
	for i in original.size():
		var role: String = original[i].role
		if not ("Face" in role and role.ends_with("_SKIN")): continue
		if hash(original[i].arrays[Mesh.ARRAY_VERTEX]) != skin.get_meta("bind_hash"):
			push_warning("Portrait data needs rebaking for " + template)
			return original
		var arrays := skin.surface_get_arrays(0)
		arrays.make_read_only()
		var poses := skin.surface_get_blend_shape_arrays(0)
		for pose in poses:
			if pose[Mesh.ARRAY_VERTEX] == arrays[Mesh.ARRAY_VERTEX]:
				pose[Mesh.ARRAY_VERTEX] = null
		# The baseline and hybrid may be visible simultaneously. Never
		# replace entries in MorphAvatar's shared source cache.
		var output := original.duplicate()
		output[i] = original[i].merged({"arrays":arrays, "poses":poses, "lods":skin.get_meta("lods")}, true)
		_portrait_surfaces[imported] = output
		sculpted = true
		return output
	return original
