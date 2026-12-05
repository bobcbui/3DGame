extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const BONES := {"hat": "J_Bip_C_Head", "glasses": "J_Bip_C_Head", "backpack": "J_Bip_C_UpperChest"}
static var _library: MeshLibrary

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
