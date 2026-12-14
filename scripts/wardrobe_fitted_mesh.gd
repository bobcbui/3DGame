extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const REST_POSITION_FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
# Clearance at the lower shirt seam where it overlaps a trouser waistband.
const WAISTBANDS := {"denim": 0.008, "cargo": 0.018, "jogger": 0.012}
static var _libraries: Dictionary[bool, MeshLibrary] = {}

static func fitted(rig: Skeleton3D, data: Dictionary, style: int, slot: String, id: String, layer: int) -> MeshInstance3D:
	var entry := Wardrobe.item(slot, id)
	if entry.is_empty():
		return null
	var shino := style == 1
	if not _libraries.has(shino):
		_libraries[shino] = load("res://assets/characters/equipment/%s.res" % ("shino" if shino else "victoria"))
	var library := _libraries[shino]
	var piece := _mount(rig, data.node.skin, library.get_item_mesh(library.find_item_by_name(id)), slot, id, layer)
	if piece:
		# Each baked item has a single fabric across its surfaces. Only the fit
		# parameters belong to the wearer; the skinned mesh remains shared.
		var cloth := piece.mesh.surface_get_material(0).duplicate() as ShaderMaterial
		if cloth.next_pass:
			cloth.next_pass = cloth.next_pass.duplicate()
		piece.material_override = cloth
	return piece

static func original_cut(role: String, style: int) -> int:
	if role.contains("_Tops_"):
		return 7 if style == 1 else 6
	if role.contains("_Bottoms_"):
		return 8
	if role.contains("_Shoes_"):
		return 10
	if role.contains("_AccessoryNeck_"):
		return 9
	return -1

static func landmarks(rig: Skeleton3D) -> Vector3:
	return Vector3(_rest(rig, "J_Bip_C_Hips"), _rest(rig, "J_Bip_C_Neck"), _rest(rig, "J_Bip_L_Foot"))

static func apply_fit(paint: ShaderMaterial, shape: Vector3, waistband: float) -> void:
	paint.set_shader_parameter("fit_shape", shape)
	paint.set_shader_parameter("waistband_room", waistband)
	if paint.next_pass:
		var outline := paint.next_pass as ShaderMaterial
		outline.set_shader_parameter("fit_shape", shape)
		outline.set_shader_parameter("waistband_room", waistband)

static func _mount(rig: Skeleton3D, skin: Skin, mesh: ArrayMesh, slot: String, id: String, layer: int) -> MeshInstance3D:
	if mesh.get_surface_count() == 0:
		return null
	var piece := MeshInstance3D.new()
	piece.name = "Wear%s" % slot.capitalize()
	piece.mesh = mesh
	piece.skin = skin
	piece.skeleton = NodePath("..")
	piece.layers = layer
	piece.extra_cull_margin = 0.45
	piece.set_meta("item_id", id)
	rig.add_child(piece)
	return piece

static func _rest(rig: Skeleton3D, bone: String) -> float:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin.y
