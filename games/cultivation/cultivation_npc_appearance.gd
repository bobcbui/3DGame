extends RefCounted
## Role-specific accessories mount on the same skeleton used by the player.

const Weapons := preload("res://games/cultivation/cultivation_weapon_view.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const TEACHING_RELICS := {"guide": "blade", "forest": "willow_staff", "forge": "ember_pistol"}
const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const Fit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const Costume := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const ROLE_ACCESSORIES := {
	"sect_host": ["cloud_robe", "jade_pin"], "sect_tailor": ["night_robe", "jade_charm"],
	"guide": ["night_robe", "bamboo_scroll"],
	"sect_pharmacist": ["herbal_gourd","cloud_robe"],
	"opening_he": ["herbal_gourd", "jade_pin"], "opening_qiao": ["ink_pouch"],
	"opening_su": ["bamboo_scroll", "jade_charm"],
	"revival_yu": ["bamboo_scroll", "ink_pouch"], "revival_lan": ["night_robe", "jade_charm"],
	"revival_ning": ["cloud_cap", "ink_pouch"],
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
	var hat_id := ""
	var hat: MeshInstance3D
	if id == "ferry" or site.get("kind") == "ferry":
		hat_id = "reed_hat"
	elif id in ["guide", "snow", "steppe", "pine_scout"] or site.get("kind") == "pass":
		hat_id = "mountain_hat"
	for accessory: String in ROLE_ACCESSORIES.get(id, WAYPOINT_ACCESSORIES.get(site.get("activity", ""), [])):
		if not hat_id.is_empty() and Costume.SLOTS.get(accessory) == "head":
			continue
		if accessory in Fit.Fabric:
			Fit.mount(avatar, accessory)
		else:
			var holder := Costume.mount(avatar.skeleton, accessory)
			Fit.fit_accessory(avatar, holder, Costume.SLOTS[accessory])
			if Costume.SLOTS[accessory] == "head":
				hat_id = accessory
				hat = holder.get_node("Costume")
	if hat_id in ["mountain_hat", "reed_hat"]:
		hat = _attach(avatar, hat_id, "J_Bip_C_Head", Vector3.ZERO, 1.0)
	if hat:
		avatar.set_wardrobe_overlays(["hat"], hat_id, hat)
	elif id == "forge":
		_attach(avatar, "forge_hammer", "J_Bip_C_Hips", Vector3(0.144, -0.041, 0.080), 0.82, -0.34)
	if id in ["sect_pharmacist","kiln_apprentice"]:
		preload("res://games/cultivation/cultivation_trade_costumes.gd").mount(avatar,id)
	if TEACHING_RELICS.has(id):
		Weapons.equip(avatar, Equipment.weapon(TEACHING_RELICS[id]))

static func _attach(avatar: MorphAvatar, id: String, bone: String, offset: Vector3, size: float, tilt := 0.0) -> MeshInstance3D:
	var rig := avatar.skeleton
	var index := rig.find_bone(bone)
	if index < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.name = id.to_pascal_case()
	holder.bone_name = bone
	rig.add_child(holder)
	var reference := rig.get_bone_global_rest(index).basis.inverse()
	var model := Props.place(holder, id)
	model.layers = avatar.render_layer
	model.transform = Transform3D(reference * Basis(Vector3.BACK, tilt).scaled(Vector3.ONE * size),
		reference * offset)
	return model
