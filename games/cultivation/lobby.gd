extends "res://scripts/game_lobby.gd"
## Read existing saves even while the old cultivation game is not listed.
## Never create a world seed or load the simulation for a new lobby profile.

const SYMBOLS := {"head":"hat","hair":"spark","face":"face","robe":"top","waist":"hanger","back":"backpack"}


func _read(profile_path: String):
	if profile_path.is_empty(): return null
	var path := profile_path.get_basename() + ".cultivation.json"
	if not FileAccess.file_exists(path): return null
	var progress = load("res://games/cultivation/cultivation_progress.gd").new(path)
	return progress if progress.storage_error == OK else null


func recover_rewards(profile_path: String) -> Array[String]:
	var progress = _read(profile_path)
	var rewards: Array[String] = []
	if progress:
		rewards.append_array(progress.pouch_colors)
		for clears: int in progress.realm_clears.values():
			if clears > 0:
				rewards.append("square_ink")
				break
	return rewards


func populate_bag(profile_path: String, bag) -> void:
	var progress = _read(profile_path)
	if not progress: return
	var wardrobe = progress.Data.Wardrobe
	for id: String in wardrobe.ITEMS:
		if id in wardrobe.STARTER or progress.count(id) <= 0: continue
		var item: Dictionary = wardrobe.ITEMS[id]
		bag.add_game_item(id, item.title, SYMBOLS[item.slot], _show.bind(profile_path, bag, id))
	if progress.water_stage > 0:
		bag.add_record("WaterworksNotes", "花坞修渠手记", "山河志",
				progress.Waterworks.add_notes.bind(progress.water_stage, progress.path))


func _show(profile_path: String, bag, id: String) -> void:
	var progress = _read(profile_path)
	if not progress: return
	var item: Dictionary = progress.Data.Wardrobe.ITEMS[id]
	var title := "%s · %s" % [item.title, progress.Data.Wardrobe.SLOT_NAMES[item.slot]]
	var wearing: bool = progress.wardrobe_outfit().get(item.slot) == id
	bag.present_item(title, "萝莉修仙传 · " + str(item.description),
			"山门已穿戴" if wearing else "在萝莉修仙传穿戴", _wear.bind(profile_path,bag,id), wearing)


func _wear(profile_path: String, bag, id: String) -> void:
	var progress = _read(profile_path)
	if not progress: return
	var outfit: Dictionary = progress.wardrobe_outfit()
	outfit[progress.Data.Wardrobe.ITEMS[id].slot] = id
	if progress.wear_outfit(outfit) and progress.save() != OK:
		bag.description.text = "穿戴未能保存，请重试。"
		return
	_show(profile_path,bag,id)


func register_previews(browser) -> void:
	browser.add_preview(&"SettlementPreviewButton", "村镇预览", _settlement_preview)


static func _settlement_preview(profile: Dictionary) -> Control:
	var preview = load("res://games/cultivation/settlement_preview.gd").new()
	preview.profile = profile
	return preview


func medicines(profile_path: String) -> Dictionary:
	var progress = _read(profile_path)
	var result := {}
	if not progress: return result
	var catalog: Dictionary = progress.Data.Equipment.CONSUMABLES
	for id: String in catalog:
		var count: int = progress.count(id)
		if count > 0:
			result[id] = {"title": catalog[id].name, "count": count, "heal": catalog[id].heal}
	return result


func consume_medicine(profile_path: String, id: String) -> Error:
	var progress = _read(profile_path)
	if not progress or not progress.Data.Equipment.CONSUMABLES.has(id) or progress.count(id) <= 0:
		return ERR_DOES_NOT_EXIST
	progress.adjust(id, -1)
	return progress.save()
