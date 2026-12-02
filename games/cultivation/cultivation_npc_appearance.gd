extends RefCounted
## Role-specific accessories mount on the same skeleton used by the player.

const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const Costume := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const ROLE_ACCESSORIES := {
	"guide": ["night_robe", "bamboo_scroll"],
	"forest": ["jade_pin", "herbal_gourd"],
	"snow": ["night_robe", "jade_charm"],
	"ferry": ["ink_pouch"],
	"marsh": ["cloud_cap", "herbal_gourd"],
	"forge": ["ink_pouch"],
	"archive": ["cloud_cap", "cloud_robe", "bamboo_scroll"],
	"tea": ["jade_pin", "jade_charm"],
	"steppe": ["bamboo_scroll"],
	"pine_town": ["herbal_gourd", "jade_charm"],
	"pine_captive": ["cloud_robe", "jade_charm"],
	"pine_scout": ["bamboo_scroll", "ink_pouch"],
	"wolf_hunter": ["herbal_gourd", "ink_pouch"],
}
const WAYPOINT_ACCESSORIES := {
	"gather": ["herbal_gourd"],
	"rest": ["jade_charm"],
	"route": ["bamboo_scroll"],
	"rubbing": ["ink_pouch", "bamboo_scroll"],
}

static func dress(avatar: MorphAvatar, id: String, site: Dictionary = {}) -> void:
	for accessory: String in ROLE_ACCESSORIES.get(id, WAYPOINT_ACCESSORIES.get(site.get("activity", ""), [])):
		Costume.mount(avatar.skeleton, accessory)
	if id == "ferry" or site.get("kind") == "ferry":
		_attach(avatar, "reed_hat", "J_Bip_C_Head", Vector3(0, -0.020, 0), 1.08)
	elif id in ["guide", "snow", "steppe", "pine_scout"] or site.get("kind") == "pass":
		_attach(avatar, "mountain_hat", "J_Bip_C_Head", Vector3.ZERO, 1.08)
	elif id == "forge":
		_attach(avatar, "forge_hammer", "J_Bip_C_Hips", Vector3(0.144, -0.041, 0.080), 0.82, -0.34)

static func _attach(avatar: MorphAvatar, id: String, bone: String, offset: Vector3, size: float, tilt := 0.0) -> void:
	var rig := avatar.skeleton
	var index := rig.find_bone(bone)
	if index < 0:
		return
	var holder := BoneAttachment3D.new()
	holder.name = id.to_pascal_case()
	holder.bone_name = bone
	rig.add_child(holder)
	var reference := rig.get_bone_global_rest(index).basis.inverse()
	var model := Props.place(holder, id)
	model.layers = avatar.render_layer
	model.transform = Transform3D(reference * Basis(Vector3.BACK, tilt).scaled(Vector3.ONE * size),
		reference * offset)
