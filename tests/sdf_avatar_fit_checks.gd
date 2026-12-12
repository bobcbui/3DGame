extends SceneTree

const Avatar := preload("res://games/sdf/sdf_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Mesher := preload("res://games/sdf/sdf_mesher.gd")
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	var pack := {"op":"rounded_box", "offset":Vector3(0, 1.21, 0.185), "size":Vector3(0.27, 0.35, 0.16), "rounding":0.048}
	var hats := ["navy_cap", "berry_beanie", "pine_bamboo_hat", "field_hat"]
	var index := 0
	for gender: String in Profile.GENDERS:
		for extreme in [0.0, 100.0]:
			var data := Profile.defaults(gender)
			data.merge({"body_build":extreme, "body_height":extreme, "hip_size":extreme, "face_width":extreme, "face_length":extreme, "eye_size":extreme, "eye_height":extreme, "eyelid_open":extreme, "hair_length":100.0, "hair_volume":100.0}, true)
			data.wardrobe = {"hat":hats[index], "backpack":"forest_pack", "glasses":"round_gold", "pants":"cargo" if index % 2 == 0 else "jogger", "shoes":"cream_shoes"}
			var avatar := Avatar.new()
			root.add_child(avatar)
			avatar.build(data)
			for part: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
				_check(part.mesh != null and part.mesh.get_surface_count() > 0, "%s %s: empty %s" % [gender, extreme, part.name])
			var hair: MeshInstance3D = avatar.find_child("LayeredHairLocks", true, false)
			var vertices: PackedVector3Array = hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var overlap := 0
			for vertex: Vector3 in vertices:
				var body_point: Vector3 = avatar._head.transform * vertex
				if Mesher.distance(pack, body_point) < -0.002: overlap += 1
			_check(overlap == 0, "%s %s: long hair crosses backpack at %d vertices" % [gender, extreme, overlap])
			var eye: Node3D = avatar._head.get_node("EyeLeft")
			_check(eye.has_node("GlassesRim"), "Glasses rim must follow the eye transform")
			var sclera: MeshInstance3D = eye.get_node("Sclera")
			var eye_bounds := sclera.mesh.get_aabb()
			_check(eye_bounds.position.y > -0.043 and eye_bounds.end.y < 0.043, "Eye opening extremes must stay inside their sampling bounds")
			_check(avatar.find_child("CapBill", true, false) != null if hats[index] == "navy_cap" else true, "Navy cap needs a forward bill")
			for frame in 180:
				avatar.animate(1.0 / 60.0, 7.0, true, 0.0)
				var contact: float = avatar._hips.position.y + avatar._lowest_sole()
				_check(contact >= -0.005 and contact <= 0.035, "%s %s: running loses supporting foot contact: %.4f" % [gender, extreme, contact])
			print("Fit checked: ", gender, " body=", extreme, " hat=", hats[index], " hair/pack overlap=", overlap)
			avatar.queue_free()
			await process_frame
			index += 1
	await _check_loose_hair()
	print("SDF fit checks: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)

func _check_loose_hair() -> void:
	var data := Profile.defaults("female")
	data.hair_length = 100.0
	var avatar := Avatar.new()
	root.add_child(avatar)
	avatar.build(data)
	var hair: MeshInstance3D = avatar.find_child("LayeredHairLocks", true, false)
	var vertices: PackedVector3Array = hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var overlap := 0
	for vertex: Vector3 in vertices:
		var point: Vector3 = avatar._head.transform * vertex
		if point.y > 1.34 and point.y < 1.49 and point.z < 0.133:
			overlap += 1
	_check(overlap == 0, "Loose long hair must clear the upper back")
	print("Loose long hair upper-back overlap=", overlap)
	avatar.queue_free()
	await process_frame
