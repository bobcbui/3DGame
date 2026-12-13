extends SceneTree
## Newer saves belong to their writer. A second game opening the bag must
## never replace a future, corrupt, or unrelated journal with a new world.

const Profile := preload("res://scripts/character_profile.gd")
const World := preload("res://games/cultivation/cultivation_progress.gd")
const Journal := preload("res://games/princess/princess_progress.gd")
const Bag := preload("res://games/cultivation/lobby.gd")


func _initialize() -> void:
	var base := "user://save_headers_%d" % OS.get_process_id()
	var path := base + ".json"
	var old_path := World.path_for_profile(path)
	var journal_path := base + ".estate.json"
	var world := World.new(old_path)
	var journal := Journal.new(path)
	assert(world.save() == OK and journal.save() == OK)
	for file in [old_path, journal_path]:
		var valid := Profile.read_record(file)
		var legacy := valid.duplicate()
		legacy.erase("version")
		assert(Profile.write_record(legacy, file) == OK)
		var loaded = World.new(file) if file == old_path else Journal.new(path)
		assert(loaded.storage_error == OK)
		assert(loaded.save() == OK)
		for invalid in [{"version":999,"extra":{"quest":"keep"}}, {"format":"other-game"},
				{"version":false}, {"version":1.5}, {"format":[]},
				{"items":[], "tracks":{"forest":"wrong"}}]:
			var damaged := valid.merged(invalid, true)
			assert(Profile.write_record(damaged, file) == OK)
			var snapshot := FileAccess.get_file_as_bytes(file)
			loaded = World.new(file) if file == old_path else Journal.new(path)
			assert(loaded.storage_error != OK)
			assert(loaded.save() != OK)
			# Even a game opened before the file was replaced must refuse.
			if file == old_path:
				assert(world.save() != OK and Bag.new().recover_rewards(path).is_empty())
			else:
				assert(journal.save() != OK)
			assert(snapshot == FileAccess.get_file_as_bytes(file))
		DirAccess.remove_absolute(file)
	print("GAME_SAVE_GUARD_OK games=2 incompatible=12 legacy=2")
	quit()
