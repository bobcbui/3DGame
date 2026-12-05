extends RefCounted

const SAVE_PATH := "user://character.json"
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Collection := preload("res://scripts/cosmetic_collection.gd")
const FORMAT := "morph-character"
const MAX_NAME_LENGTH := 24
const CHEST_CUPS := {"A": 0.0, "B": 25.0, "C": 50.0, "D": 75.0, "E": 100.0}
const BODY_FEATURES := ["body_height", "chest_size", "hip_size", "body_build"]
const PORTRAIT_FEATURES := ["eyelid_open", "brow_arch", "pupil_size", "lip_tint", "hair_sheen", "freckles", "brow_density", "iris_gloss"]
const FINE_FEATURES := ["cheek_fullness", "nose_width", "lip_fullness"]
const PRESETS := [
	["晴岚", "DAYBREAK", "#edce9a", "#549dca", "#f9dacb"],
	["樱时", "SAKURA", "#d3a0ad", "#a76c8d", "#fce0d3"],
	["栗风", "CHESTNUT", "#8b685d", "#ad8954", "#f4cfb6"],
	["霜蓝", "FROST", "#94acbe", "#697fbe", "#f9ded4"],
	["墨夜", "MIDNIGHT", "#514e68", "#a285bf", "#efd0c3"],
]

# Each portrait starts with its own proportions on the shared facial rig.
const PRESET_FEATURES := [
	{"face_width": 47.0, "jaw": 39.0, "hair_sheen": 64.0, "iris_gloss": 67.0, "smile": 53.0},
	{"face_width": 54.0, "jaw": 36.0, "cheek_fullness": 67.0, "eye_size": 62.0, "lip_fullness": 57.0, "eyelid_open": 64.0, "pupil_size": 68.0, "lip_color": "#ce829a"},
	{"face_length": 44.0, "chin": 37.0, "cheek_fullness": 61.0, "eye_space": 54.0, "nose_width": 57.0, "brow_arch": 38.0, "freckles": 53.0, "lip_color": "#b47265"},
	{"face_width": 43.0, "chin": 58.0, "cheek_fullness": 38.0, "nose_height": 59.0, "mouth_width": 41.0, "eyelid_open": 36.0, "hair_sheen": 61.0},
	{"face_length": 59.0, "jaw": 48.0, "cheek_fullness": 43.0, "brow": 58.0, "lip_fullness": 62.0, "eyelid_open": 40.0, "brow_arch": 61.0, "lip_color": "#a76680"},
]

static func defaults() -> Dictionary:
	return {
		"face_width": 50.0, "face_length": 50.0, "jaw": 42.0, "chin": 45.0,
		"eye_size": 55.0, "eye_space": 50.0, "eye_tilt": 55.0, "eye_height": 50.0,
		"nose_height": 45.0, "nose_size": 40.0, "mouth_width": 45.0, "smile": 60.0,
		"hair_length": 65.0, "hair_volume": 50.0, "bangs": 0,
		"blush": 45.0, "brow": 50.0,
		"eyelid_open": 50.0, "brow_arch": 50.0, "pupil_size": 50.0, "brow_density": 50.0, "iris_gloss": 50.0,
		"lip_color": "#bb747e", "lip_tint": 42.0, "hair_sheen": 48.0, "freckles": 0.0,
		"skin_color": "#f9dacb", "hair_color": "#e7d3a7", "eye_color": "#729dce",
		"outfit_color": "#596b91", "name": "晴岚", "preset": 0, "wardrobe": {},
		"body_height": 50.0, "chest_size": CHEST_CUPS.C, "hip_size": 50.0, "body_build": 50.0,
		"cheek_fullness": 50.0, "nose_width": 50.0, "lip_fullness": 50.0
	}

static func height_factor(character: Dictionary) -> float:
	return 1.0 + (float(character.get("body_height", 50.0)) - 50.0) * 0.003

static func chest_size(character: Dictionary) -> float:
	var value: Variant = character.get("chest_size")
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), CHEST_CUPS.A, CHEST_CUPS.E)
	return CHEST_CUPS.C

static func clean_name(value: String) -> String:
	return value.replace("\n", " ").replace("\r", "").replace("\t", " ").strip_edges().left(MAX_NAME_LENGTH)

static func validate(character: Dictionary) -> Dictionary:
	var profile := defaults()
	for key in profile:
		var value: Variant = character.get(key)
		var numeric := value is float or value is int
		if key == "chest_size":
			profile[key] = chest_size(character)
		elif profile[key] is float and numeric and is_finite(float(value)):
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
		if profile[key] is float and key not in FINE_FEATURES and key not in BODY_FEATURES and key not in PORTRAIT_FEATURES:
			profile[key] = float(rng.randi_range(20, 85))
	profile.hair_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][2]
	profile.eye_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][3]
	profile.bangs = rng.randi_range(0, 2)
	# Sample new features last so existing NPC seeds keep their original choices.
	for key in FINE_FEATURES:
		profile[key] = float(rng.randi_range(28, 72))
	for key in BODY_FEATURES:
		profile[key] = float(rng.randi_range(27, 73))
	for key in PORTRAIT_FEATURES:
		profile[key] = maxf(0.0, rng.randf_range(-90.0, 74.0)) if key == "freckles" else float(rng.randi_range(25, 76))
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
	var previous := read(path)
	var outfit: Dictionary = previous.get("wardrobe", {})
	for id: String in outfit.values():
		if Collection.SOURCES.has(id):
			var error := Collection.grant(path, id)
			if error != OK and error != ERR_ALREADY_EXISTS:
				return error
	var appearance := validate(character)
	var owned := Collection.owned(path, outfit)
	for id: String in appearance.wardrobe.values():
		if not owned.has(id):
			return ERR_UNAUTHORIZED
	return write_record({"format": FORMAT, "version": 1, "character": appearance}, path)

static func write_record(record: Dictionary, path: String) -> Error:
	var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(record, "\t", true, record.get("format") == FORMAT))
	file.flush()
	var result := file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temp_path, path)
	if result != OK:
		DirAccess.remove_absolute(temp_path)
	return result
