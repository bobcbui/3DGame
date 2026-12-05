extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const StarterView := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const WishView := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const Fit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const Effects := preload("res://games/cultivation/cultivation_wardrobe_effect_view.gd")

var views: Dictionary[String, Node3D] = {}
var effect_views: Dictionary[String, Node3D] = {}
var _avatar: MorphAvatar
var _profile: Dictionary
var _outfit: Dictionary = {}

func bind(avatar: MorphAvatar, profile: Dictionary) -> void:
	if is_instance_valid(_avatar) and not _outfit.is_empty():
		_avatar.set_wardrobe_overlays([])
	for attachment in views.values():
		_remove(attachment)
	for effect in effect_views.values():
		_remove(effect)
	views.clear()
	effect_views.clear()
	_outfit.clear()
	_avatar = avatar
	_profile = profile.duplicate(true)

func present(outfit: Dictionary, muted: Array[String]) -> void:
	var hair: String = outfit.get("hair", "")
	if hair != _outfit.get("hair", ""):
		_avatar.build(_profile.merged(StarterView.HAIR_PROFILES.get(hair, {}), true))
	for slot: String in Data.Wardrobe.SLOTS:
		var id: String = outfit.get(slot, "")
		var changed: bool = id != _outfit.get(slot, "")
		if changed:
			_remove(views.get(slot))
			views.erase(slot)
			var view := _mount(id)
			if view != null:
				views[slot] = view
		var has_effect := Data.Wardrobe.EFFECTS.has(id) and id not in muted
		if changed or not has_effect:
			_remove(effect_views.get(slot))
			effect_views.erase(slot)
		if has_effect and not effect_views.has(slot):
			var effect := Effects.mount(_avatar.skeleton, id, _avatar.render_layer)
			if effect != null:
				effect_views[slot] = effect
	var covered: Array[String] = []
	if outfit.has("head") and not str(outfit.head).is_empty():
		covered.append("hat")
	if views.has("face"):
		covered.append("glasses")
	if views.has("back") and _profile.get("wardrobe",{}).get("backpack","") not in ["herb_lilac","herb_mugwort"]:
		covered.append("backpack")
	var hat: MeshInstance3D = views.head.get_node_or_null("Costume") if views.has("head") else null
	var extension: MeshInstance3D = views.hair.get_node_or_null("Costume") if views.has("hair") else null
	_avatar.set_wardrobe_overlays(covered, outfit.get("head", ""), hat, extension)
	_outfit = outfit.duplicate()

func _mount(id: String) -> Node3D:
	if id in Fit.Fabric:
		return Fit.mount(_avatar, id)
	var holder: BoneAttachment3D
	if Data.WishCosmetics.ITEMS.has(id):
		holder = WishView.mount(_avatar.skeleton, id)
	elif StarterView.SLOTS.has(id):
		holder = StarterView.mount(_avatar.skeleton, id)
	if holder:
		for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			piece.layers = _avatar.render_layer
		Fit.fit_accessory(_avatar, holder, Data.Wardrobe.ITEMS[id].slot)
	return holder

func _remove(node: Node3D) -> void:
	if is_instance_valid(node):
		node.hide()
		node.queue_free()
