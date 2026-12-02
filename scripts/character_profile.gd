extends RefCounted

const SAVE_PATH := "user://character.json"
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const FORMAT := "morph-character"
const MAX_NAME_LENGTH := 24
const PRESETS := [
	["晴岚", "DAYBREAK", "#e7d3a7", "#729dce", "#f9dacb"],
	["樱时", "SAKURA", "#d3a0ad", "#a76c8d", "#fce0d3"],
	["栗风", "CHESTNUT", "#8b685d", "#ad8954", "#f4cfb6"],
	["霜蓝", "FROST", "#94acbe", "#697fbe", "#f9ded4"],
	["墨夜", "MIDNIGHT", "#514e68", "#a285bf", "#efd0c3"],
]

static func defaults() -> Dictionary:
	return {
		"face_width": 50.0, "face_length": 50.0, "jaw": 42.0, "chin": 45.0,
		"eye_size": 55.0, "eye_space": 50.0, "eye_tilt": 55.0, "eye_height": 50.0,
		"nose_height": 45.0, "nose_size": 40.0, "mouth_width": 45.0, "smile": 60.0,
		"hair_length": 65.0, "hair_volume": 50.0, "bangs": 0,
		"blush": 45.0, "brow": 50.0,
		"skin_color": "#f9dacb", "hair_color": "#e7d3a7", "eye_color": "#729dce",
		"outfit_color": "#596b91", "name": "晴岚", "preset": 0, "wardrobe": {}
	}

static func clean_name(value: String) -> String:
	return value.replace("\n", " ").replace("\r", "").replace("\t", " ").strip_edges().left(MAX_NAME_LENGTH)

static func validate(character: Dictionary) -> Dictionary:
	var profile := defaults()
	for key in profile:
		var value: Variant = character.get(key)
		var numeric := value is float or value is int
		if profile[key] is float and numeric and is_finite(float(value)):
			profile[key] = clampf(float(value), 0, 100)
		elif key.ends_with("_color") and value is String and Color.html_is_valid(value):
			profile[key] = value
		elif key == "name" and value is String:
			var nickname := clean_name(value)
			if not nickname.is_empty():
				profile.name = nickname
		elif key == "bangs" and numeric and is_finite(float(value)):
			profile.bangs = int(clampf(float(value), 0, 2))
		elif key == "preset" and numeric and is_finite(float(value)):
			profile.preset = int(clampf(float(value), -1, 4))
		elif key == "wardrobe":
			profile.wardrobe = Wardrobe.clean(value)
	return profile

static func randomize_appearance(character: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var profile := validate(character)
	for key in profile:
		if profile[key] is float:
			profile[key] = float(rng.randi_range(20, 85))
	profile.hair_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][2]
	profile.eye_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][3]
	profile.bangs = rng.randi_range(0, 2)
	profile.preset = -1
	return profile

static func seeded_character(id: String, overrides: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# Stable actor IDs keep the generated features independent of scene load order.
	rng.seed = id.hash()
	return validate(randomize_appearance({}, rng).merged(overrides, true))

static func read(path: String = SAVE_PATH) -> Dictionary:
	var record := read_record(path)
	if record.get("format", FORMAT) == FORMAT and record.get("character") is Dictionary:
		return validate(record.character)
	return {}

static func read_record(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return json.data if json.data is Dictionary else {}

static func write(character: Dictionary, path: String = SAVE_PATH) -> Error:
	return write_record({"format": FORMAT, "version": 1, "character": validate(character)}, path)

static func write_record(record: Dictionary, path: String) -> Error:
	var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(record, "\t"))
	file.flush()
	var result := file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temp_path, path)
	if result != OK:
		DirAccess.remove_absolute(temp_path)
	return result
