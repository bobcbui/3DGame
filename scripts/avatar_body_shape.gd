extends RefCounted
## Private inverse bind poses let the same body and garment weights follow the sliders.

const Profile := preload("res://scripts/character_profile.gd")

var skins: Array[Dictionary] = []
var last_shape := Vector3(INF, INF, INF)

func bind(rig: Skeleton3D, sources: Array[Dictionary]) -> void:
	skins.clear()
	last_shape = Vector3(INF, INF, INF)
	var instances := {}
	for source in sources:
		var mesh: MeshInstance3D = source.node
		var original := mesh.skin
		if original == null:
			continue
		if not instances.has(original):
			var fitted := original.duplicate() as Skin
			var regions := {}
			for i in original.get_bind_count():
				var bone := String(original.get_bind_name(i))
				if bone.is_empty():
					var index := original.get_bind_bone(i)
					if index >= 0 and index < rig.get_bone_count():
						bone = String(rig.get_bone_name(index))
				var region := _region(bone)
				if not region.is_empty():
					regions[i] = region
			skins.append({"original": original, "fitted": fitted, "regions": regions})
			instances[original] = fitted
		mesh.skin = instances[original]

func apply(data: Dictionary) -> void:
	var shape := (Vector3(Profile.chest_size(data), data.get("hip_size", 50.0), data.get("body_build", 50.0)) - Vector3.ONE * 50.0) / 50.0
	if shape == last_shape:
		return
	last_shape = shape
	for entry in skins:
		var original: Skin = entry.original
		var fitted: Skin = entry.fitted
		for i: int in entry.regions:
			var base := original.get_bind_pose(i)
			var region: String = entry.regions[i]
			var factors := _scale_for(region, shape)
			var pivot := base.affine_inverse().origin
			if region in ["chest", "bust", "hip", "waist"]:
				pivot.x = 0.0
			var deformation := Basis.from_scale(factors)
			var offset := pivot - deformation * pivot
			if region == "bust":
				# Both rigs face -Z in bind space. Shape the weighted front of the top
				# independently of the rib cage, shoulders and the body-build slider.
				offset.z -= 0.030 * shape.x
			fitted.set_bind_pose(i, base * Transform3D(deformation, offset))

func _region(bone: String) -> String:
	if "Bust" in bone:
		return "bust"
	if bone.ends_with("Chest"):
		return "chest"
	if "Skirt" in bone or bone.ends_with("Hips"):
		return "hip"
	if bone.ends_with("Spine"):
		return "waist"
	if bone.ends_with("LowerLeg"):
		return "shin"
	if bone.ends_with("UpperLeg"):
		return "leg"
	if bone.ends_with("LowerArm"):
		return "forearm"
	if bone.ends_with("UpperArm"):
		return "arm"
	return ""

func _scale_for(region: String, shape: Vector3) -> Vector3:
	var build := shape.z
	match region:
		"chest":
			return Vector3(1.0 + 0.10 * build, 1.0, 1.0 + 0.13 * build)
		"bust":
			return Vector3(1.0 + 0.07 * shape.x + 0.10 * build, 1.0, 1.0 + 0.10 * shape.x + 0.13 * build)
		"hip":
			return Vector3(1.0 + 0.14 * shape.y + 0.11 * build, 1.0, 1.0 + 0.11 * shape.y + 0.12 * build)
		"waist":
			return Vector3(1.0 + 0.15 * build, 1.0, 1.0 + 0.16 * build)
		"leg":
			return Vector3(1.0 + 0.05 * shape.y + 0.10 * build, 1.0, 1.0 + 0.12 * build)
		"shin":
			return Vector3(0.985 + 0.045 * shape.y + 0.088 * build, 1.0, 0.995 + 0.10 * build)
		"forearm":
			return Vector3(1.0, 0.982 + 0.095 * build, 0.986 + 0.095 * build)
		"arm":
			return Vector3(1.0, 1.0 + 0.12 * build, 1.0 + 0.12 * build)
	return Vector3.ONE
