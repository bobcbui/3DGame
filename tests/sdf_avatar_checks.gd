extends SceneTree
## Run with --headless --path . --script res://tests/sdf_avatar_checks.gd.

const Avatar := preload("res://engine/character/sdf_avatar.gd")
const Mesher := preload("res://engine/geometry/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
const FaceRecipe := preload("res://engine/character/sdf_face_recipe.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	var eye := FaceRecipe.eye_lens(0.027)
	_check(Mesher.distance(eye,Vector3(0,0.005,0))<0,"Eye opening must enclose the visible lens centre")
	_check(Mesher.distance(eye,Vector3(0,-0.024,0))>0,"Lower lid must close below the almond opening")
	_check(Mesher.distance(eye,Vector3(0.045,0,0))>0,"Eye corners must end inside the authored width")
	_check(Mesher.distance(eye,Vector3(0,0,0.02))>0,"The lens must remain a bounded volume")
	var loft := {"op":"loft", "sections":[Vector4(0, 0.1, 0.1, 0), Vector4(0.5, 0.2, 0.15, 0), Vector4(1, 0.1, 0.1, 0)]}
	_check(Mesher.distance(loft, Vector3(0, 0.5, 0)) < 0.0, "Loft centre must be inside")
	_check(Mesher.distance(loft, Vector3(0.3, 0.5, 0)) > 0.0, "Loft outside radius must be positive")
	_check(Mesher.distance(loft, Vector3(0, 1.1, 0)) > 0.0, "Loft end cap must close")
	_check(absf(Mesher.distance(loft, Vector3(0.1, 0.4999, 0)) - Mesher.distance(loft, Vector3(0.1, 0.5001, 0))) < 0.001, "Loft sections must join continuously")
	for sample in 101:
		var section := Mesher._loft_section(loft.sections, float(sample) / 100.0)
		_check(section.y >= 0.0999 and section.y <= 0.2001, "Smooth sections must not overshoot authored widths")
	for gender: String in Profile.GENDERS:
		var data := Profile.defaults(gender)
		data.merge(Profile.hair_choice(gender, 1), true)
		data.wardrobe = {"hat":"field_hat", "glasses":"round_gold", "backpack":"forest_pack", "top":"mint_jacket", "pants":"cargo", "shoes":"cream_shoes"}
		var avatar := Avatar.new()
		root.add_child(avatar)
		var started := Time.get_ticks_msec()
		avatar.build(data)
		print("SDF avatar ", gender, " build ms=", Time.get_ticks_msec() - started)
		_check(avatar.settings.gender == gender, "Gender must survive profile validation")
		_check(avatar._arms.size() == 2 and avatar._knees.size() == 2, "Both sides need articulated limbs")
		var meshes := avatar.find_children("*", "MeshInstance3D", true, false)
		_check(meshes.size() > 30, "Expected face, garment and accessory surfaces")
		for item: MeshInstance3D in meshes:
			_check(item.mesh != null and item.mesh.get_surface_count() > 0, "Empty generated surface: " + str(item.get_path()))
			if item.mesh == null or item.mesh.get_surface_count() == 0: continue
			_check(item.mesh.resource_path.is_empty(), "Avatar must use generated mesh data")
			_check(item.material_override is ShaderMaterial and item.material_override.shader == Avatar.TOON, "All avatar surfaces must use the anime cel shader")
			var vertices: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			_check(vertices.size() > 0 and vertices.size() % 3 == 0, "Invalid triangle list")
			for vertex: Vector3 in vertices:
				_check(vertex.is_finite(), "Nonfinite generated vertex")
				if item.name == "LayeredHairLocks":
					_check(vertex.y <= 0.2911, "Worn hat must trim every hair lock under the brim")
		avatar.animate(0.1, 6.0, true, 0.0)
		_check(avatar._stride > 0.0, "Running must engage stride")
		_check(avatar._knees[1].rotation.x < 0.0, "Swing knee must flex behind the -Z-facing character")
		_check(avatar._elbows[0].rotation.x > 0.0, "Elbows must flex toward the -Z-facing character's front")
		var garment := avatar.get_node("Torso/TailoredTop") as MeshInstance3D
		var rig := garment.get_node(garment.skeleton) as Skeleton3D
		_check(garment.skin.get_bind_count() == 5, "Continuous garment must bind both shoulders and elbows")
		for i in 2:
			var elbow_pose := rig.get_bone_global_pose(2 + i * 2)
			var elbow_pivot := avatar._arms[i].transform * avatar._elbows[i].transform
			_check(elbow_pose.origin.distance_to(elbow_pivot.origin) < 0.0001 and elbow_pose.basis.is_equal_approx(elbow_pivot.basis),
				"Garment elbow and the hand pivot must share the same pose")
		var pants := avatar.get_node("Hips/TailoredTrousers") as MeshInstance3D
		var legs := pants.get_node(pants.skeleton) as Skeleton3D
		_check(pants.skin.get_bind_count() == 5, "The waist, both thighs and both knees must be bound")
		var arrays := pants.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var knee_blends := [0,0]
		for i in range(0, weights.size(), 4):
			var sum := weights[i] + weights[i+1] + weights[i+2] + weights[i+3]
			_check(absf(sum - 1.0) < 0.0001, "Trouser skin weights must be normalized")
			if weights[i+3] > 0.05 and weights[i+3] < 0.95:
				knee_blends[0 if weights[i+1] > 0.0 else 1] += 1
		for i in 2:
			var knee := legs.get_bone_global_pose(2 + i * 2)
			var pivot := avatar._legs[i].transform * avatar._knees[i].transform
			_check(knee_blends[i] > 0 and knee.is_equal_approx(pivot), "Each trouser leg must blend through its moving knee")
		for frame in 90: avatar.animate(1.0 / 60.0, 0.0, true, 0.0)
		_check(avatar._stride < 0.001, "Idle transition must settle")
		var original_mesh: Mesh = meshes[0].mesh
		var clone := Avatar.new()
		root.add_child(clone)
		clone.build(data)
		_check(clone.find_children("*", "MeshInstance3D", true, false)[0].mesh == original_mesh, "Identical appearances must reuse mesh resources")
		var old_face := avatar._head.get_node("FaceAndEars") as MeshInstance3D
		_check(avatar._portrait != clone._portrait, "Expression state must be private to each avatar")
		avatar.animate(avatar._blink_interval - 0.425 - avatar._breath)
		_check(avatar._portrait.get_shader_parameter("blink") > 0.99, "Both eyelids must close fully")
		_check(clone._closure == 0.0, "Blinking must not propagate into another face")
		avatar.animate(0.16)
		_check(avatar._portrait.get_shader_parameter("blink") == 0.0, "The iris must be visible again after a blink")
		var original_hair: MeshInstance3D = avatar.find_child("LayeredHairLocks", true, false)
		var tips := 0
		var hair_uvs: PackedVector2Array = original_hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for uv: Vector2 in hair_uvs:
			if uv.y > 0.996: tips += 1
			_check(uv.is_finite() and absf(uv.x) <= 1.001 and uv.y >= 0.0 and uv.y <= 1.001,
				"The strand gradient must follow the swept surface")
		_check(tips > 0, "Hat cropping must preserve the thin ends of the hair")
		var recoloured := data.duplicate(true)
		recoloured.hair_color = "#785e9a"
		recoloured.eye_color = "#485a86"
		recoloured.skin_color = "#f2ccaa"
		recoloured.freckles = 72.0
		var recolour_start := Time.get_ticks_msec()
		clone.build(recoloured)
		var new_face := clone._head.get_node("FaceAndEars") as MeshInstance3D
		_check(old_face.mesh == new_face.mesh, "Changing complexion and iris colour must reuse the head geometry")
		_check(clone._portrait.get_shader_parameter("iris_tint") == Color(recoloured.eye_color), "The iris must use the new colour")
		_check(clone._portrait.get_shader_parameter("tint") == Color(recoloured.skin_color), "The face must use the new skin colour")
		var updated_hair: MeshInstance3D = clone.find_child("LayeredHairLocks", true, false)
		_check(updated_hair.mesh == original_hair.mesh, "Hair colour changes must not remesh the hairstyle")
		_check(updated_hair.material_override != original_hair.material_override, "Hair colour changes need a matching material")
		print("Hair and face recolour ms=", Time.get_ticks_msec() - recolour_start)
		var root_count := avatar.get_child_count()
		avatar.build(data)
		_check(avatar.get_child_count() == root_count, "Rebuilding must replace the old hierarchy")
		print("SDF avatar ", gender, ": ", meshes.size(), " nonempty generated parts; build/check ms=", Time.get_ticks_msec() - started)
		avatar.queue_free()
		clone.queue_free()
		await process_frame
	print("SDF avatar checks: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
