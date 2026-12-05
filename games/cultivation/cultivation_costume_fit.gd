class_name IslandFittedCostume
extends MeshInstance3D

const Fabric := ["huawu_robe", "cloud_robe", "night_robe", "grove_robe", "ember_robe", "pine_robe", "frost_mantle",
	"snowstride_mantle", "sealed_mantle", "lantern_mantle", "star_veil"]
static var flower_dyes: Dictionary[ShaderMaterial, ShaderMaterial] = {}
static var libraries: Dictionary[bool, MeshLibrary] = {}

static func mount(avatar: MorphAvatar, id: String) -> MeshInstance3D:
	var piece := IslandFittedCostume.new()
	piece.name = id.to_pascal_case()
	piece.set_meta("cosmetic_id", id)
	for source in avatar.sources:
		if String(source.node.name).begins_with("Body"):
			piece.skin = source.node.skin
			break
	piece.skeleton = NodePath("..")
	piece.layers = avatar.render_layer
	piece.extra_cull_margin = 0.45
	avatar.skeleton.add_child(piece)
	piece._refit(avatar, id)
	avatar.clothing_fit_changed.connect(piece._refit.bind(avatar, id))
	return piece

func _refit(avatar: MorphAvatar, id: String) -> void:
	if is_queued_for_deletion() or get_parent() != avatar.skeleton:
		return
	var shino := avatar.current_style == 1
	if not libraries.has(shino):
		var rig_name := "shino" if shino else "victoria"
		libraries[shino] = load("res://games/cultivation/assets/models/wardrobe_%s.res" % rig_name)
	var library := libraries[shino]
	var outfit: Dictionary = avatar.settings.get("wardrobe", {})
	var pattern := "cloud_robe" if id == "huawu_robe" else id
	var variant := pattern + ("_trousers" if outfit.has("pants") else "_skirt")
	mesh = library.get_item_mesh(library.find_item_by_name(variant))
	if id == "huawu_robe":
		for surface in mesh.get_surface_count():
			var fabric := mesh.surface_get_material(surface) as ShaderMaterial
			if fabric == null:
				continue
			if not flower_dyes.has(fabric):
				var dyed := fabric.duplicate() as ShaderMaterial
				dyed.set_shader_parameter("dye",Color("e9969a"))
				dyed.set_shader_parameter("thread",Color("f1d391"))
				dyed.set_shader_parameter("painted_panels",false)
				flower_dyes[fabric]=dyed
			set_surface_override_material(surface,flower_dyes[fabric])
	var coat_room: float = {"cream_knit": 0.25, "night_jacket": 0.72, "mint_jacket": 1.0}.get(outfit.get("top", ""), 0.0)
	var hem_room: float = {"denim": 0.35, "jogger": 0.60, "cargo": 1.0}.get(outfit.get("pants", ""), 0.0)
	set_blend_shape_value(0, coat_room)
	set_blend_shape_value(1, hem_room)

static func fit_accessory(avatar: MorphAvatar, holder: BoneAttachment3D, slot: String) -> void:
	if not holder or slot not in ["waist", "back"]:
		return
	var update := func(): _place_accessory(avatar, holder, slot)
	update.call()
	avatar.clothing_fit_changed.connect(update)
	holder.tree_exiting.connect(avatar.clothing_fit_changed.disconnect.bind(update), CONNECT_ONE_SHOT)

static func _place_accessory(avatar: MorphAvatar, holder: BoneAttachment3D, slot: String) -> void:
	var shape := avatar.body_shape.last_shape
	for child in holder.get_children():
		var piece := child as MeshInstance3D
		if not piece:
			continue
		# Shift the attachment point; keep the clasp, pouch and scroll rigid.
		var center := piece.basis * piece.mesh.get_aabb().get_center()
		if slot == "waist":
			piece.position = Vector3(center.x * (-0.10 + 0.14 * shape.y + 0.11 * shape.z), 0.0,
				center.z * (-0.19 + 0.11 * shape.y + 0.12 * shape.z))
		else:
			piece.position = Vector3(center.x * 0.10 * shape.z, 0.0, center.z * (-0.07 + 0.13 * shape.z))
