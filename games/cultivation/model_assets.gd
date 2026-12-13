extends RefCounted
## Add authored names and wearable meshes that the island constructs at runtime.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Starter := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Wishes := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const Fit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const Weapons := preload("res://games/cultivation/cultivation_weapon_view.gd")
const MODEL_PATH := "res://games/cultivation/assets/models/"

static func include_models(entries: Dictionary, group: String) -> void:
	var houses: Dictionary = preload("res://games/cultivation/assets/house_patterns.json").data
	for style: String in houses:
		for variant in 2:
			var key := "res://games/cultivation/assets/houses/house_%s_%d.glb" % [style, variant]
			if entries.has(key):
				entries[key].title = houses[style].title + (" · 大开间" if variant else "")
	var field_names := {"MountainPine":"山松", "Broadleaf":"阔叶树", "LakesideWillow":"湖畔垂柳", "StoneCluster":"野外石簇",
		"FieldGrass":"草丛", "Wildflowers":"野花", "SupplyCrate":"补给木箱"}
	for stem: String in field_names:
		for i in 3:
			var key := MODEL_PATH + "landscape.res#%s_%d" % [stem, i]
			if entries.has(key):
				var variant := str(i + 1)
				if stem == "StoneCluster":
					variant = ["苔面花岗岩", "层理板岩", "溪滩卵石"][i]
				entries[key].title = "%s · %s" % [field_names[stem], variant]
	for prop: String in ["lantern", "trial_chest", "reed_hat", "mountain_hat", "forge_hammer"]:
		var key := MODEL_PATH + "props.res#%s_0" % prop
		if entries.has(key):
			entries[key].title = {"lantern":"手提灯", "trial_chest":"试炼宝箱", "reed_hat":"苇编斗笠", "mountain_hat":"山行斗笠", "forge_hammer":"锻造锤"}[prop]
	for weapon: Dictionary in Data.Equipment.WEAPONS.values():
		if weapon.has("design") and Weapons.RELICS.has(weapon.design):
			var path: String = Weapons.RELICS[weapon.design].resource_path
			if entries.has(path):
				entries[path].title = weapon.name
		elif weapon.get("palette", []).size() == 2:
			var id := MODEL_PATH + "weapons.res#" + Weapons.palette_key(weapon.family, weapon.palette)
			if entries.has(id):
				entries[id].title = weapon.name
	for id: String in Data.Wardrobe.ITEMS:
		var title: String = Data.Wardrobe.ITEMS[id].title
		if id in Fit.Fabric:
			for rig: String in ["shino", "victoria"]:
				for cut: String in ["skirt", "trousers"]:
					var key := MODEL_PATH + "wardrobe_%s.res#%s_%s" % [rig, id, cut]
					if entries.has(key):
						entries[key].title = "%s · %s · %s" % [title, "裙装" if cut == "skirt" else "裤装", "筱" if rig == "shino" else "维多利亚"]
		elif Starter.SLOTS.has(id) or Wishes.Cosmetics.ITEMS.has(id):
			entries.erase(MODEL_PATH + "ornaments.res#" + id)
			var key := "model://cultivation/wardrobe/" + id
			entries[key] = {"id": key, "title": title, "group": group, "kind": "装扮部件", "build": _accessory.bind(id)}
	for id: String in Data.ITEMS:
		for i in 3:
			var key := MODEL_PATH + "props.res#%s_%d" % [id, i]
			if entries.has(key):
				entries[key].title = str(Data.ITEMS[id][0]) + (" · %d" % (i + 1) if entries.has(MODEL_PATH + "props.res#%s_1" % id) else "")

static func _accessory(id: String) -> Node3D:
	var part := MeshInstance3D.new()
	part.mesh = Starter.model(id) if Starter.SLOTS.has(id) else Wishes.model(id)
	part.rotation.y = PI
	return part

