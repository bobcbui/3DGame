extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Collection := Profile.Collection
const Fixture := preload("res://tests/cosmetic_fixture.gd")
var path := "user://profile_guard_%d.json" % OS.get_process_id()

func _initialize() -> void:
	var look := Profile.defaults()
	look.wardrobe = {"hat":"navy_cap"}
	var record := {"format":Profile.FORMAT, "version":Profile.SAVE_VERSION, "character":look}
	var future := record.merged({"version":Profile.SAVE_VERSION + 1, "future":{"v":42}}, true)
	# Tolerant reading of an appearance is not permission to replace the file.
	assert(Profile.write_record(future, path) == OK)
	assert(Profile.read(path) == look and Profile.appearances(path).female == look)
	_check_blocked(ERR_FILE_UNRECOGNIZED)
	for unknown in [{"format":"another-game"}, {"version":0}, {"appearances":{"new_slot":look}},
			{"character":{"new_style":true}}, {"character":{"gender":"unknown"}}]:
		assert(Profile.write_record(record.merged(unknown, true), path) == OK)
		_check_blocked(ERR_FILE_UNRECOGNIZED)
	for broken in [{"format":false}, {"version":"2"}, {"version":1.5}, {"version":null},
			{"character":[]}, {"character":{}}, {"character":{"wardrobe":false}},
			{"character":{"wardrobe":{"hat":true}}}, {"appearances":null},
			{"appearances":{"male":{"gender":"female"}}}, {"appearances":{"male":{"jaw":[]}}}]:
		assert(Profile.write_record(record.merged(broken, true), path) == OK)
		_check_blocked(ERR_FILE_CORRUPT)
	for text in ["", "[]", "{}", '{"character":', '{"format":"morph-character","version":2}']:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		_check_blocked(ERR_FILE_CORRUPT)
	# Untagged pre-v1 profiles preserve their base cut and worn unlocks.
	var old := {"name":"青璃", "bangs":1, "wardrobe":{"hat":"navy_cap"}}
	assert(Profile.write_record({"character":old}, path) == OK)
	var guest := Profile.defaults("male")
	guest.wardrobe = {"pants":"cargo"}
	_check_blocked(ERR_UNAUTHORIZED, guest)
	var migrated := Profile.read(path)
	assert(migrated.hair_style == 1 and migrated.outfit_base == 1)
	assert(Profile.write(migrated, path) == OK)
	assert(Profile.read_record(path).version == Profile.SAVE_VERSION)
	assert(Profile.read(path) == migrated and Collection.owned(path, {}).has("navy_cap"))
	Fixture.clear(path)
	assert(Profile.write_record({"format":Profile.FORMAT, "version":1, "character":old}, path) == OK)
	assert(Profile.write(Profile.defaults("male"), path) == OK)
	assert(Profile.appearances(path).female == migrated and Collection.owned(path, {}).has("navy_cap"))
	assert(Profile.write(Profile.defaults(), path) == OK)
	assert(Profile.appearances(path).has_all(Profile.GENDERS))
	Fixture.clear(path)
	assert(DirAccess.remove_absolute(path) == OK)
	assert(Profile.write(Profile.defaults(), path) == OK)
	assert(DirAccess.remove_absolute(path) == OK)
	print("CHARACTER_SAVE_GUARD_OK")
	quit()

func _check_blocked(expected: Error, draft := {}) -> void:
	var before := FileAccess.get_file_as_bytes(path)
	var drafts := {} if draft.is_empty() else {"male":draft}
	assert(Profile.write(Profile.defaults(), path, drafts) == expected)
	assert(FileAccess.get_file_as_bytes(path) == before)
	assert(not DirAccess.dir_exists_absolute(Collection.directory(path)))
