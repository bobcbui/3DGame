extends SceneTree
## Run with --headless --path . --script res://tests/sdf_avatar_checks.gd.

const Avatar := preload("res://games/sdf/sdf_avatar.gd")
const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	var loft := {"op":"loft", "sections":[Vector4(0, 0.1, 0.1, 0), Vector4(0.5, 0.2, 0.15, 0), Vector4(1, 0.1, 0.1, 0)]}
	_check(Mesher.distance(loft, Vector3(0, 0.5, 0)) < 0.0, "Loft centre must be inside")
	_check(Mesher.distance(loft, Vector3(0.3, 0.5, 0)) > 0.0, "Loft outside radius must be positive")
	_check(Mesher.distance(loft, Vector3(0, 1.1, 0)) > 0.0, "Loft end cap must close")
	_check(absf(Mesher.distance(loft, Vector3(0.1, 0.4999, 0)) - Mesher.distance(loft, Vector3(0.1, 0.5001, 0))) < 0.001, "Loft sections must join continuously")
	for gender: String in Profile.GENDERS:
		var data := Profile.defaults(gender)
		data.merge(Profile.hair_choice(gender, 1), true)
		data.wardrobe = {"hat":"field_hat", "glasses":"round_gold", "backpack":"forest_pack", "top":"mint_jacket", "pants":"cargo", "shoes":"cream_shoes"}
		var avatar := Avatar.new()
		root.add_child(avatar)
		var started := Time.get_ticks_msec()
		avatar.build(data)
		_check(avatar.settings.gender == gender, "Gender must survive profile validation")
		_check(avatar._arms.size() == 2 and avatar._knees.size() == 2, "Both sides need articulated limbs")
		var meshes := avatar.find_children("*", "MeshInstance3D", true, false)
		_check(meshes.size() > 30, "Expected face, garment and accessory surfaces")
		for item: MeshInstance3D in meshes:
			_check(item.mesh != null and item.mesh.get_surface_count() > 0, "Empty generated surface: " + str(item.get_path()))
			if item.mesh == null or item.mesh.get_surface_count() == 0: continue
			_check(item.mesh.resource_path.is_empty(), "Avatar must use generated mesh data")
			var vertices: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			_check(vertices.size() > 0 and vertices.size() % 3 == 0, "Invalid triangle list")
			for vertex: Vector3 in vertices:
				_check(vertex.is_finite(), "Nonfinite generated vertex")
		avatar.animate(0.1, 6.0, true, 0.0)
		_check(avatar._stride > 0.0, "Running must engage stride")
		_check(avatar._knees[1].rotation.x > 0.0, "Swing leg knee must bend")
		for frame in 90: avatar.animate(1.0 / 60.0, 0.0, true, 0.0)
		_check(avatar._stride < 0.001, "Idle transition must settle")
		var original_mesh: Mesh = meshes[0].mesh
		var clone := Avatar.new()
		root.add_child(clone)
		clone.build(data)
		_check(clone.find_children("*", "MeshInstance3D", true, false)[0].mesh == original_mesh, "Identical appearances must reuse mesh resources")
		var root_count := avatar.get_child_count()
		avatar.build(data)
		_check(avatar.get_child_count() == root_count, "Rebuilding must replace the old hierarchy")
		print("SDF avatar ", gender, ": ", meshes.size(), " nonempty generated parts; build/check ms=", Time.get_ticks_msec() - started)
		avatar.queue_free()
		clone.queue_free()
		await process_frame
	print("SDF avatar checks: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
