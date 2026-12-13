extends SceneTree
## Opening a fresh profile must not start a world. Stored records must still
## unlock shared rewards and expose the unlisted game's own bag actions.

const Bag := preload("res://scripts/lobby_inventory.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const PROGRESS_PATH := "res://games/cultivation/cultivation_progress.gd"


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var folder := "user://lobby_hooks_%d" % OS.get_process_id()
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var base := folder.path_join("hero")
	var path := base + ".json"
	Bag.restore_game_rewards(path)
	var bag := Bag.new()
	root.add_child(bag)
	bag.build(path, {}, func(_id): return null)
	assert(bag.find_child("WaterworksNotes", true, false) == null)
	assert(not ResourceLoader.has_cached(PROGRESS_PATH))
	bag.free()
	assert(DirAccess.get_files_at(folder).is_empty())

	for row in [["runner", "record", "score", 400], ["courier", "rider", "day", 2],
			["racing", "record", "seconds", 44.6]]:
		var record := ConfigFile.new()
		record.set_value(row[1],row[2],row[3])
		assert(record.save(base + "." + row[0] + ".cfg") == OK)

	var progress_class = load(PROGRESS_PATH)
	var progress = progress_class.new(progress_class.path_for_profile(path))
	progress.realm_clears["trial"] = 1
	progress.items["frost_crown"] = 1
	progress.water_stage = 1
	assert(progress.save() == OK)
	Bag.restore_game_rewards(path)
	Bag.restore_game_rewards(path)
	var owned := Bag.Collection.owned(path,{})
	for id in ["jogger","amber_shoes","weapon_skin_runner","sand_pack","ink_shoes",
			"mint_jacket","weapon_skin_rally","square_ink"]:
		assert(owned.has(id), id)
	assert(Inventory.new(path).count(Inventory.SPRINT) == 1)
	bag = Bag.new()
	root.add_child(bag)
	bag.build(path, {}, func(_id): return null)
	bag.find_child("WaterworksNotes", true, false).pressed.emit()
	bag.find_child("BagItem_frost_crown", true, false).pressed.emit()
	assert(not bag.action.disabled)
	bag.action.pressed.emit()
	assert(bag.action.disabled)
	assert(progress_class.new(progress.path).wardrobe_outfit().get("head") == "frost_crown")
	bag.free()
	for dir in [Bag.Collection.directory(path),folder]:
		for file in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	print("GAME_LOBBY_OK fresh=true providers=4 shared_rewards=8 legacy_wear=true")
	quit()
