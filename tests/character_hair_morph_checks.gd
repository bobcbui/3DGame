extends SceneTree
## Editing a cut must preserve expressions and keep the scalp, fringe shadow
## and inactive variants in sync with a freshly constructed character.

const Profile := preload("res://scripts/character_profile.gd")
class Meter extends "res://engine/character/hybrid_rig.gd":
	var hair_vertices := 0
	var other_vertices := 0

	func _fit_vertices(vertices: PackedVector3Array, role: String, fit: PackedFloat64Array) -> PackedVector3Array:
		if "HAIR" in role: hair_vertices += vertices.size()
		else: other_vertices += vertices.size()
		return super._fit_vertices(vertices, role, fit)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for gender in ["female", "male"]:
		var avatar := Meter.new()
		root.add_child(avatar)
		var look := Profile.defaults(gender)
		avatar.build(look)
		for style in [0, 1, 2, 0]:
			var face := avatar.expression_face.mesh
			avatar.other_vertices = 0
			avatar.hair_vertices = 0
			look.merge(Profile.hair_choice(gender, style), true)
			look.hair_length = 31.0 + style * 14.0
			look.hair_volume = 69.0 - style * 4.0
			avatar.build(look)
			assert(avatar.other_vertices == 0 and avatar.hair_vertices > 0)
			assert(avatar.expression_face.mesh == face)
			assert(_fringe_matches(avatar))
			# A face edit must still invalidate the shared head parameters.
			look.face_width = 37.0 if look.face_width > 50.0 else 71.0
			avatar.build(look)
			assert(avatar.other_vertices > 0 and avatar.expression_face.mesh != face)
			avatar.other_vertices = 0
			look.hair_length += 9.0
			avatar.build(look)
			assert(avatar.other_vertices == 0 and _fringe_matches(avatar))
			if DisplayServer.get_name() == "headless":
				var fresh := Meter.new()
				root.add_child(fresh)
				fresh.build(look)
				assert(_visible_meshes(avatar) == _visible_meshes(fresh))
				fresh.free()
		avatar.free()
		await process_frame
	print("CHARACTER_HAIR_MORPH_OK genders=2 changes=16 non_hair_vertices=0")
	quit()


func _fringe_matches(rig: Meter) -> bool:
	for source in rig.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			if "Face" in role and role.ends_with("_SKIN"):
				var paint := source.materials[i] as ShaderMaterial
				var fit := rig.last_coefficients
				return paint.get_shader_parameter("fringe_scale") == Vector2(fit[0], fit[1])
	return false


func _visible_meshes(rig: Meter) -> Array:
	var result := []
	for source in rig.sources:
		if not source.node.visible: continue
		var mesh: ArrayMesh = source.node.mesh
		for i in mesh.get_surface_count():
			result.append(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	return result
