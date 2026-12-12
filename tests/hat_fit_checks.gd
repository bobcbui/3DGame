extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Dresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const NPC := preload("res://games/cultivation/cultivation_npc_appearance.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var rig_cap_scales: Array[Vector3] = []
	for style in [0, 1, 2]:
		var profile := Profile.defaults().merged({"outfit_base": int(style == 1), "bangs": style, "hair_volume": 100.0, "hair_length": 100.0}, true)
		var avatar := MorphAvatar.new()
		var neighbor := MorphAvatar.new()
		root.add_child(avatar)
		root.add_child(neighbor)
		avatar.build(profile)
		neighbor.build(profile)
		assert(avatar.headwear._hair.size() > 1)
		var original_hair: Mesh = avatar.sources.back().node.mesh
		for item: String in ["field_hat", "navy_cap", "berry_beanie"]:
			profile.wardrobe = {"hat": item}
			avatar.build(profile)
			var opening := _opening(avatar)
			assert(opening.x > 0.0 and opening.y > 0.0)
			assert(_opening(neighbor) == Vector4.ZERO)
			assert(avatar.sources.back().node.mesh == original_hair)
			profile.wardrobe = {}
			avatar.build(profile)
			assert(_opening(avatar) == Vector4.ZERO)
		profile.wardrobe = {"hat": "navy_cap"}
		avatar.build(profile)
		var cap: MeshInstance3D = avatar.wardrobe_nodes.hat.get_child(0)
		rig_cap_scales.append(cap.scale)
		var full_hair := cap.transform
		profile.hair_volume = 0.0
		avatar.build(profile)
		assert(cap.scale.x < full_hair.basis.get_scale().x * 0.95)
		profile.hair_volume = 100.0
		avatar.build(profile)
		assert(cap.transform.is_equal_approx(full_hair))
		var world_width := cap.global_basis.get_scale().x
		profile.body_height = 100.0
		avatar.build(profile)
		assert(cap.transform.is_equal_approx(full_hair))
		assert(is_equal_approx(cap.global_basis.get_scale().x / world_width, Profile.height_factor(profile)))
		profile.body_height = 50.0
		profile.face_width = 0.0
		profile.face_length = 0.0
		avatar.build(profile)
		var narrow := _opening(avatar)
		profile.face_width = 100.0
		profile.face_length = 100.0
		avatar.build(profile)
		assert(_opening(avatar).x > narrow.x and _opening(avatar).z > narrow.z)
		var bone := avatar.skeleton.find_bone("J_Bip_C_Head")
		avatar.skeleton.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, 0.32))
		await process_frame
		await process_frame
		var frame: Transform3D = avatar.headwear._hair[0].get_shader_parameter("head_from_mesh")
		assert((frame * avatar.skeleton.get_bone_global_pose(bone).origin).length() < 0.0001)
		_check_island(avatar, profile)
		for role in ["guide", "ferry"]:
			var villager := MorphAvatar.new()
			root.add_child(villager)
			villager.build(profile)
			NPC.dress(villager, role)
			assert(_opening(villager).x > 0.0 and not villager.wardrobe_nodes.hat.visible)
			assert(villager._overlay_hat.get_parent().bone_name == "J_Bip_C_Head")
			villager.free()
		# Introduce the second cap on the same frame as removing a hat.
		profile.wardrobe = {}
		profile.merge(Profile.hair_choice("female", 1 - profile.outfit_base), true)
		avatar.build(profile)
		assert(_opening(avatar) == Vector4.ZERO)
		avatar.free()
		neighbor.free()
	# Identical slider values on differing head meshes must yield different dimensions.
	for axis in 3:
		assert(not is_equal_approx(rig_cap_scales[0][axis], rig_cap_scales[1][axis]))
	print("MORPH_HAT_FIT_OK: measured head width, depth and crown height on both rigs, live fitting and world scale")
	quit()

func _opening(avatar: MorphAvatar) -> Vector4:
	var value := avatar.headwear._opening
	for paint in avatar.headwear._hair:
		var uniform: Variant = paint.get_shader_parameter("hat_opening")
		assert(uniform == value or (uniform == null and value == Vector4.ZERO))
	return value

func _check_island(avatar: MorphAvatar, profile: Dictionary) -> void:
	var dresser := Dresser.new()
	dresser.bind(avatar, profile)
	var shared := _opening(avatar)
	for style: String in ["ink_ponytail", "silver_flow", "auburn_braid"]:
		dresser.present({"head": "no_hat", "hair": style}, [])
		var extension: MeshInstance3D = dresser.views.hair.get_node("Costume")
		var original := extension.transform
		dresser.present({"head": "cloud_cap", "hair": style}, [])
		assert(not avatar.wardrobe_nodes.hat.visible)
		var opening := _opening(avatar)
		assert(opening.x > 0.0)
		var top := (extension.transform * extension.mesh.get_aabb()).end.y
		assert(top < opening.z)
		for head: String in ["no_hat", "frost_crown", "jade_pin"]:
			dresser.present({"head": head, "hair": style}, [])
			assert(_opening(avatar) == Vector4.ZERO and extension.transform.is_equal_approx(original))
			assert(not avatar.wardrobe_nodes.hat.visible)
		dresser.present({"hair": style}, [])
		assert(avatar.wardrobe_nodes.hat.visible and _opening(avatar).is_equal_approx(shared))
	dresser.present({}, [])
	assert(avatar.settings.hair_color == profile.hair_color and avatar.settings.hair_length == profile.hair_length)

