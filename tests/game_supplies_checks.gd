extends SceneTree
## Only a game's own provider may interpret or mutate its progress.

const Supplies := preload("res://scripts/game_supplies.gd")
const PROGRESS_PATH := "res://games/cultivation/cultivation_progress.gd"


func _initialize() -> void:
	var profile := "user://supplies-%d.json" % OS.get_process_id()
	assert(Supplies.medicines("").is_empty())
	assert(Supplies.medicines(profile).is_empty())
	assert(not ResourceLoader.has_cached(PROGRESS_PATH))
	var progress_class = load(PROGRESS_PATH)
	var path: String = progress_class.path_for_profile(profile)
	assert(not FileAccess.file_exists(path))
	var progress = progress_class.new(path)
	progress.items = {"pill": 1, "frost_crown": 1}
	assert(progress.save() == OK)
	var offers := Supplies.medicines(profile)
	assert(offers.keys() == ["pill"])
	var pill: Dictionary = offers.pill
	assert(pill.count == 1 and pill.heal == 45 and pill.title == "小还丹")
	var provider = pill.provider
	assert(provider.consume_medicine(profile, "frost_crown") == ERR_DOES_NOT_EXIST)
	assert(provider.consume_medicine(profile, "pill") == OK)
	# Keeping the old inventory open cannot grant another dose.
	assert(provider.consume_medicine(profile, "pill") == ERR_DOES_NOT_EXIST)
	assert(Supplies.medicines(profile).is_empty())
	assert(progress_class.new(path).count("frost_crown") == 1)
	for record in [
		{"format": "unrelated", "items": {"pill": 3}},
		{"format": progress_class.FORMAT, "version": progress_class.SAVE_VERSION + 1, "items": {"pill": 3}},
		{"format": progress_class.FORMAT, "items": "broken"},
	]:
		var raw := JSON.stringify(record)
		var stream := FileAccess.open(path, FileAccess.WRITE)
		stream.store_string(raw)
		stream.close()
		assert(Supplies.medicines(profile).is_empty())
		assert(provider.consume_medicine(profile, "pill") == ERR_DOES_NOT_EXIST)
		assert(FileAccess.get_file_as_string(path) == raw)
	assert(DirAccess.remove_absolute(path) == OK)
	print("GAME_SUPPLIES_OK fresh=true stock=1 stale=refused protected=3")
	quit()
