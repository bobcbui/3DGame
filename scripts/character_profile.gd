extends RefCounted

const Header := preload("res://engine/storage/save_header.gd")
const SAVE_PATH := "user://character.json"
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Collection := preload("res://scripts/cosmetic_collection.gd")
const FORMAT := "morph-character"
const SAVE_VERSION := 2
const MAX_NAME_LENGTH := 24
const GENDERS := ["female", "male"]
const CHEST_CUPS := {"A": 0.0, "B": 25.0, "C": 50.0, "D": 75.0, "E": 100.0}
const BODY_FEATURES := ["body_height", "chest_size", "hip_size", "body_build"]
const PORTRAIT_FEATURES := ["eyelid_open", "brow_arch", "pupil_size", "lip_tint", "hair_sheen", "freckles", "brow_density", "iris_gloss", "iris_pattern"]
const FINE_FEATURES := ["cheek_fullness", "nose_width", "lip_fullness"]
const SHAPE_KEYS := ["face_width", "face_length", "jaw", "chin", "cheek_fullness"]
const EYE_KEYS := ["eye_size", "eye_space", "eye_tilt", "eye_height", "eyelid_open", "pupil_size", "iris_gloss", "brow", "brow_arch", "brow_density"]
const NOSE_KEYS := ["nose_height", "nose_size", "nose_width"]
const MOUTH_KEYS := ["mouth_width", "lip_fullness", "smile"]
const PREVIOUS_SMILE := {"mouth_width":57.0, "lip_fullness":43.0, "smile":67.0}
const SOFT_SMILE := {"mouth_width":57.0, "lip_fullness":43.0, "smile":84.0}
const TINT_KEYS := ["blush", "lip_tint", "freckles"]
const FACE_STYLE_KEYS := SHAPE_KEYS + EYE_KEYS + NOSE_KEYS + MOUTH_KEYS
const FEATURE_KEYS := EYE_KEYS + NOSE_KEYS + MOUTH_KEYS + TINT_KEYS

# Each row owns a disjoint subset of the existing DNA. Fill from the selected
# gender first so mixing styles never carries over the previous row's edits.
const FEATURE_GROUPS := [
	["眉眼", EYE_KEYS, [
		["自然", {}],
		["清澈", {"eye_size":68.0, "eye_space":55.0, "eyelid_open":63.0, "pupil_size":58.0, "iris_gloss":76.0, "brow_arch":57.0}],
		["凤眼", {"eye_size":45.0, "eye_tilt":77.0, "eyelid_open":36.0, "brow":58.0, "brow_arch":73.0, "brow_density":75.0}],
		["温柔", {"eye_tilt":30.0, "eye_space":56.0, "eyelid_open":44.0, "brow_arch":34.0, "iris_gloss":65.0}],
		["星圆", {"eye_size":78.0, "eye_tilt":52.0, "eyelid_open":76.0, "pupil_size":73.0, "iris_gloss":82.0, "brow_arch":60.0, "brow_density":50.0}],
		["月弧", {"eye_size":48.0, "eye_tilt":72.0, "eyelid_open":30.0, "pupil_size":52.0, "iris_gloss":73.0, "brow_arch":39.0, "brow_density":39.0}],
		["剑锋", {"eye_size":39.0, "eye_tilt":86.0, "eyelid_open":23.0, "pupil_size":38.0, "iris_gloss":75.0, "brow_arch":65.0, "brow_density":89.0}],
		["冰晶", {"eye_size":63.0, "eye_tilt":65.0, "eyelid_open":55.0, "pupil_size":58.0, "iris_gloss":88.0, "brow_arch":51.0, "brow_density":42.0}],
	]],
	["鼻形", NOSE_KEYS, [
		["自然", {}],
		["秀气", {"nose_width":30.0, "nose_height":42.0, "nose_size":31.0}],
		["高挺", {"nose_width":46.0, "nose_height":76.0, "nose_size":66.0}],
		["圆润", {"nose_width":69.0, "nose_height":39.0, "nose_size":54.0}],
	]],
	["唇形", MOUTH_KEYS, [
		["自然", {}],
		["浅笑", SOFT_SMILE],
		["柔润", {"mouth_width":43.0, "lip_fullness":76.0, "smile":56.0}],
		["清冷", {"mouth_width":48.0, "lip_fullness":26.0, "smile":50.0}],
	]],
	["妆感", TINT_KEYS, [
		["自然", {}],
		["素净", {"blush":9.0, "lip_tint":22.0}, {"blush":3.0, "lip_tint":6.0}],
		["桃粉", {"blush":66.0, "lip_tint":64.0}],
		["雀斑", {"blush":35.0, "lip_tint":38.0, "freckles":74.0}],
	]],
]
const HAIR_STYLE_KEYS := ["hair_style", "bangs", "hair_length", "hair_volume", "hair_sheen"]
const FEMALE_FACE_STYLES := [
	["清秀", {}],
	["柔圆", {"face_width": 65.0, "face_length": 32.0, "jaw": 47.0, "chin": 23.0, "cheek_fullness": 76.0,
		"eye_size": 66.0, "eye_space": 60.0, "eyelid_open": 61.0, "pupil_size": 69.0, "nose_size": 35.0, "smile": 62.0}],
	["明朗", {"face_width": 56.0, "face_length": 57.0, "jaw": 51.0, "chin": 48.0, "eye_size": 58.0,
		"eye_tilt": 75.0, "brow": 66.0, "iris_gloss": 75.0, "nose_height": 55.0, "mouth_width": 64.0, "smile": 68.0}],
	["英气", {"face_width": 38.0, "face_length": 68.0, "jaw": 54.0, "chin": 63.0, "cheek_fullness": 27.0,
		"eye_size": 41.0, "eyelid_open": 32.0, "eye_tilt": 83.0, "brow_density": 72.0, "pupil_size": 37.0, "smile": 54.0}],
	["温婉", {"face_width": 48.0, "face_length": 59.0, "jaw": 32.0, "chin": 49.0, "brow_density": 28.0,
		"eye_tilt": 24.0, "eye_size": 49.0, "eyelid_open": 41.0, "iris_gloss": 83.0, "brow_arch": 32.0, "lip_fullness": 62.0, "smile": 61.0}],
	["灵动", {"face_width": 41.0, "face_length": 40.0, "jaw": 25.0, "chin": 37.0, "eye_space": 54.0,
		"eye_size": 74.0, "eyelid_open": 68.0, "iris_gloss": 80.0, "brow_arch": 69.0, "nose_height": 36.0, "smile": 63.0}],
	["桃心", {"face_width":57.0, "face_length":37.0, "jaw":24.0, "chin":30.0, "cheek_fullness":69.0, "smile":62.0}],
	["月影", {"face_width":35.0, "face_length":67.0, "jaw":25.0, "chin":62.0, "cheek_fullness":31.0, "smile":51.0}],
	["梨花", {"face_width":59.0, "face_length":54.0, "jaw":38.0, "chin":40.0, "cheek_fullness":65.0, "smile":56.0}],
]
const MALE_FACE_STYLES := [
	["儒雅", {}],
	["硬朗", {"face_width": 65.0, "face_length": 55.0, "jaw": 81.0, "chin": 51.0, "cheek_fullness": 44.0,
		"eye_size": 37.0, "brow_density": 86.0, "brow": 36.0, "nose_width": 61.0, "mouth_width": 63.0, "smile": 54.0}],
	["清秀", {"face_width": 42.0, "face_length": 50.0, "jaw": 38.0, "chin": 38.0, "cheek_fullness": 53.0,
		"eye_size": 58.0, "eyelid_open": 56.0, "iris_gloss": 69.0, "brow_density": 49.0, "lip_fullness": 44.0}],
	["锐利", {"face_width": 44.0, "face_length": 72.0, "jaw": 50.0, "chin": 67.0, "cheek_fullness": 29.0,
		"eye_size": 39.0, "eyelid_open": 30.0, "eye_tilt": 87.0, "pupil_size": 32.0, "nose_height": 66.0, "smile": 53.0}],
	["明朗", {"face_width": 61.0, "face_length": 38.0, "jaw": 52.0, "chin": 32.0, "cheek_fullness": 69.0,
		"eye_size": 65.0, "eyelid_open": 64.0, "brow_arch": 69.0, "nose_size": 43.0, "pupil_size": 64.0, "smile": 68.0}],
	["沉静", {"face_width": 46.0, "face_length": 60.0, "jaw": 52.0, "chin": 55.0, "eye_tilt": 28.0,
		"eye_height": 44.0, "eye_size": 46.0, "brow_density": 41.0, "iris_gloss": 33.0, "nose_height": 59.0, "smile": 53.0}],
	["棱锋", {"face_width":57.0, "face_length":74.0, "jaw":72.0, "chin":65.0, "cheek_fullness":26.0, "smile":50.0}],
	["初雪", {"face_width":46.0, "face_length":45.0, "jaw":35.0, "chin":42.0, "cheek_fullness":55.0, "smile":59.0}],
	["长风", {"face_width":52.0, "face_length":65.0, "jaw":64.0, "chin":57.0, "cheek_fullness":36.0, "smile":54.0}],
]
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
# Stable save IDs. The first three are the original rig variants. Later cuts
# use one of those caps plus a head-attached sweep, independent of the outfit.
const EXTRA_HAIR_STYLES := [
	"高马尾", "低马尾", "双马尾", "低双尾", "侧马尾", "鱼骨辫", "双麻花",
	"侧编发", "云顶髻", "双丸子", "低盘发", "半束长发", "飞羽狼尾", "层叠披肩",
	"长波浪", "高束长辫", "半扎双髻",
	"桃羽侧辫", "潮汐长卷", "赤翎碎辫", "雪羽短发", "燕尾层剪",
	"拂柳低束", "流云双结", "斜月长辫", "卷叶短发", "晴空高束",
	"风铃双辫", "落霞半束", "垂樱侧尾", "绸缎直发", "飞星双尾",
	"晚香低髻", "墨羽狼尾", "蝶翼双髻", "海风披肩", "流星长束",
]
const MALE_HAIR_STYLES := ["侧梳层尾", "纹理短发", "轻卷碎发"] + EXTRA_HAIR_STYLES
const FEMALE_HAIR_STYLES := ["长卷发", "长直发", "短卷发"] + EXTRA_HAIR_STYLES
const BUILD_STYLES := ["标准", "纤细", "匀称", "健美", "丰润"]
const HEIGHT_STYLES := ["小巧", "适中", "高挑", "修长"]
const HEIGHT_VALUES := [30.0, 50.0, 70.0, 85.0]
const MALE_PRESETS := [
	["远舟", {"hair_color":"#392c2b", "eye_color":"#a87645", "skin_color":"#efd0ba",
		"face_width":50.0, "face_length":64.0, "jaw":61.0, "chin":53.0, "eye_size":44.0,
		"eye_tilt":64.0, "eyelid_open":39.0, "brow_arch":39.0, "brow_density":73.0,
		"nose_height":58.0, "nose_width":47.0, "mouth_width":49.0, "lip_fullness":34.0,
		"smile":58.0, "hair_length":59.0, "hair_volume":45.0, "hair_sheen":52.0, "bangs":0}],
	["赤岭", {"hair_color":"#795243", "eye_color":"#927450", "skin_color":"#e6bc9c",
		"face_width":56.0, "face_length":52.0, "jaw":65.0, "chin":45.0, "eye_space":51.0,
		"eye_tilt":56.0, "brow_density":79.0, "brow_arch":41.0, "nose_width":56.0,
		"cheek_fullness":48.0, "mouth_width":56.0, "smile":66.0, "hair_length":35.0, "hair_volume":53.0, "bangs":1}],
	["栗川", {"hair_color":"#664b3d", "eye_color":"#7f8d65", "skin_color":"#f1cdaf",
		"face_width":47.0, "face_length":51.0, "chin":44.0, "jaw":47.0, "eye_size":54.0,
		"eyelid_open":49.0, "brow_arch":49.0, "freckles":29.0, "cheek_fullness":57.0,
		"nose_width":55.0, "lip_fullness":44.0, "smile":70.0, "hair_length":58.0, "hair_volume":54.0, "bangs":2}],
	["霜原", {"hair_color":"#b4bbbe", "eye_color":"#6c8fa8", "skin_color":"#efdbd0",
		"face_width":44.0, "face_length":62.0, "jaw":50.0, "chin":55.0, "eye_size":47.0,
		"eye_tilt":69.0, "eyelid_open":40.0, "brow_arch":42.0, "nose_height":62.0,
		"nose_width":43.0, "lip_tint":8.0, "smile":60.0, "hair_length":51.0, "hair_volume":46.0, "bangs":0}],
	["夜航", {"hair_color":"#414a67", "eye_color":"#8a78a4", "skin_color":"#e9cbbd",
		"face_width":52.0, "face_length":58.0, "jaw":58.0, "chin":51.0, "eye_size":49.0,
		"eye_tilt":65.0, "eyelid_open":41.0, "brow_arch":38.0, "brow_density":76.0,
		"nose_height":58.0, "mouth_width":48.0, "smile":62.0, "hair_length":52.0, "hair_volume":52.0, "bangs":2}],
]

static func defaults(gender := "female") -> Dictionary:
	var data := {
		"gender": "female",
		"face_width": 50.0, "face_length": 50.0, "jaw": 42.0, "chin": 45.0,
		"eye_size": 55.0, "eye_space": 50.0, "eye_tilt": 55.0, "eye_height": 50.0,
		"nose_height": 45.0, "nose_size": 40.0, "mouth_width": 45.0, "smile": 60.0,
		"blush": 45.0, "brow": 50.0,
		"eyelid_open": 50.0, "brow_arch": 50.0, "pupil_size": 50.0, "brow_density": 50.0, "iris_gloss": 50.0, "iris_pattern": 0.0,
		"lip_color": "#bb747e", "lip_tint": 42.0, "freckles": 0.0,
		"skin_color": "#f9dacb", "hair_color": "#e7d3a7", "eye_color": "#729dce",
		"outfit_base": 0, "outfit_color": "#596b91", "name": "晴岚", "preset": 0, "wardrobe": {},
		"body_height": 50.0, "chest_size": CHEST_CUPS.C, "hip_size": 50.0, "body_build": 50.0,
		"cheek_fullness": 50.0, "nose_width": 50.0, "lip_fullness": 50.0
	}
	data.merge(hair_choice(gender, 0))
	if gender == "male":
		data.merge({
			"gender":"male", "name":MALE_PRESETS[0][0], "preset":0,
			"blush":8.0, "lip_tint":14.0, "lip_color":"#ad7b70", "iris_gloss":48.0, "pupil_size":46.0,
			"body_height":70.0, "chest_size":13.0, "hip_size":42.0,
			"body_build":55.0, "outfit_base":1, "outfit_color":"#414650", "male_outfit_version":1,
		}, true)
		data.merge(MALE_PRESETS[0][1], true)
	return data

# Hair id, dye, iris, skin and pupil motif. No wardrobe or body overrides.
const LOOKS := [
	["桃星", 20, "#f39897", "#77be49", "#ffe1d4", 50.0],
	["深澜", 21, "#244465", "#9750d6", "#fae0da", 100.0],
	["赤曜", 22, "#703b35", "#e59a24", "#d99b75", 50.0],
	["霜羽", 23, "#e5e6fb", "#54bdf6", "#ffe1d4", 100.0],
]

static func portrait_choice(gender: String, slot: int) -> Dictionary:
	var look: Array = LOOKS[slot + (2 if gender == "male" else 0)]
	var result := face_choice(gender, 6 + slot)
	result.merge(hair_choice(gender, look[1]))
	result.merge({"hair_color":look[2], "eye_color":look[3], "skin_color":look[4], "iris_pattern":look[5]})
	return result

static func face_styles(gender: String) -> Array:
	return MALE_FACE_STYLES if gender == "male" else FEMALE_FACE_STYLES

static func face_choice(gender: String, index: int) -> Dictionary:
	var base := defaults(gender)
	var edits: Dictionary = face_styles(gender)[index][1]
	var result := {}
	if index >= 6:
		var eyes := [2, 3, 1] if gender == "male" else [0, 1, 3]
		result = feature_choice(gender, 0, 4 + eyes[index - 6])
	for key: String in FACE_STYLE_KEYS:
		if result.has(key): continue
		result[key] = edits.get(key,base[key])
	return result

static func feature_choice(gender: String, group: int, index: int) -> Dictionary:
	var row: Array = FEATURE_GROUPS[group]
	var base := defaults(gender)
	var option: Array = row[2][index]
	var edits: Dictionary = option[2] if gender == "male" and option.size() > 2 else option[1]
	var result := {}
	for key: String in row[1]:
		result[key] = edits.get(key, base[key])
	return result

static func hair_styles(gender: String) -> Array:
	return MALE_HAIR_STYLES if gender == "male" else FEMALE_HAIR_STYLES

static func hair_choice(gender: String, index: int) -> Dictionary:
	var male := gender == "male"
	var cuts := [[59.0,45.0,52.0],[35.0,53.0,47.0],[55.0,58.0,50.0]] if male \
		else [[78.0,55.0,51.0],[86.0,45.0,57.0],[36.0,55.0,49.0]]
	var cap := index
	if index in [14, 19, 31, 33, 39]:
		cap = 0 if male else 1
	elif index in [17, 21, 38]:
		cap = 2 if male else 0
	elif index >= 3:
		cap = 1 if male else 2
	var cut: Array = cuts[cap]
	return {"hair_style":index, "bangs":cap, "hair_length":56.0 if index == 16 else cut[0],
		"hair_volume":cut[1], "hair_sheen":cut[2]}

static func build_choice(gender: String, index: int) -> Dictionary:
	# Height is a separate choice so changing proportions keeps the camera scale.
	var builds := [[13,42,55], [9,36,27], [20,48,47], [35,49,72], [28,61,79]] if gender == "male" \
		else [[50,50,50], [33,39,26], [45,54,41], [42,51,66], [59,66,71]]
	var shape: Array = builds[index]
	return {"chest_size":float(shape[0]), "hip_size":float(shape[1]), "body_build":float(shape[2])}

static func _is_male(character: Dictionary) -> bool:
	var gender: Variant = character.get("gender")
	return gender is String and gender == "male"

static func fit_style(character: Dictionary) -> int:
	# Old profiles tied the uniform to the straight fringe. Resolve that once
	# when loading, so later hair edits cannot replace the whole rig.
	if _is_male(character):
		return 1
	var value: Variant = character.get("outfit_base")
	if (value is int or value is float) and (value == 0 or value == 1):
		return int(value)
	var bangs: Variant = character.get("bangs")
	return 1 if (bangs is int or bangs is float) and bangs == 1 else 0

static func height_factor(character: Dictionary) -> float:
	var height: Variant = character.get("body_height")
	if not (height is float or height is int) or not is_finite(height):
		return 1.0
	return 1.0 + (clampf(height, 0.0, 100.0) - 50.0) * 0.003

static func chest_size(character: Dictionary) -> float:
	var value: Variant = character.get("chest_size")
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), CHEST_CUPS.A, CHEST_CUPS.E)
	return 13.0 if _is_male(character) else CHEST_CUPS.C

static func clean_name(value: String) -> String:
	return value.replace("\n", " ").replace("\r", "").replace("\t", " ").strip_edges().left(MAX_NAME_LENGTH)

static func validate(character: Dictionary) -> Dictionary:
	var profile := defaults("male" if _is_male(character) else "female")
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
		elif key == "hair_style" and numeric and value >= 3 and value < hair_styles(profile.gender).size() and floorf(value) == value:
			profile.hair_style = int(value)
		elif key == "preset" and numeric and is_finite(float(value)):
			profile.preset = int(clampf(float(value), -1, 4))
		elif key == "wardrobe":
			profile.wardrobe = Wardrobe.clean(value)
	if profile.hair_style < 3:
		# Older saves and NPC generators specify only the base cut.
		profile.hair_style = profile.bangs
	else:
		profile.bangs = hair_choice(profile.gender, profile.hair_style).bangs
	profile.outfit_base = fit_style({"gender":profile.gender, "bangs":profile.bangs, "outfit_base":character.get("outfit_base")})
	if profile.gender == "male" and not character.has("male_outfit_version"):
		if profile.wardrobe.get("top") == "cream_knit" and profile.wardrobe.get("pants") == "denim":
			profile.wardrobe.erase("top")
			profile.wardrobe.erase("pants")
	return profile

static func randomize_appearance(character: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var profile := validate(character)
	if profile.gender == "male":
		var base := defaults("male")
		base.merge(MALE_PRESETS[rng.randi_range(0,MALE_PRESETS.size()-1)][1],true)
		# Randomize around the authored looks so eye, brow and jaw choices stay in proportion.
		for key: String in ["face_width","face_length","jaw","chin","eye_size","eye_space","eye_tilt","nose_width","brow_density","eyelid_open","cheek_fullness","hair_volume","hair_length","smile"]:
			base[key] = clampf(float(base[key])+float(rng.randi_range(-7,7)),0.0,100.0)
		base.name = profile.name
		base.wardrobe = profile.wardrobe
		for key: String in BODY_FEATURES:
			base[key] = profile[key]
		base.hair_style = base.bangs
		base.preset = -1
		return base
	for key in profile:
		if profile[key] is float and key not in FINE_FEATURES and key not in BODY_FEATURES and key not in PORTRAIT_FEATURES:
			profile[key] = float(rng.randi_range(20, 85))
	profile.hair_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][2]
	profile.eye_color = PRESETS[rng.randi_range(0, PRESETS.size() - 1)][3]
	profile.bangs = rng.randi_range(0, 2)
	profile.hair_style = profile.bangs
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
	var npc := randomize_appearance(defaults(str(overrides.get("gender", "female"))), rng)
	npc.erase("outfit_base") # Preserve seeded actors' original clothing unless explicitly overridden.
	return validate(npc.merged(overrides, true))

static func _is_profile_record(record: Dictionary) -> bool:
	# Profiles saved before the format tag was added are still readable.
	var tag: Variant = record.get("format", FORMAT)
	return tag is String and tag == FORMAT

static func read(path: String = SAVE_PATH) -> Dictionary:
	var record := read_record(path)
	if _is_profile_record(record) and record.get("character") is Dictionary:
		return validate(record.character)
	return {}

static func read_record(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	return json.data if json.data is Dictionary else {}

static func appearances(path: String = SAVE_PATH) -> Dictionary:
	return _record_appearances(read_record(path))

static func _record_appearances(record: Dictionary) -> Dictionary:
	var result := {}
	if not _is_profile_record(record):
		return result
	var stored: Variant = record.get("appearances")
	if stored is Dictionary:
		for gender: String in GENDERS:
			var entry: Variant = stored.get(gender)
			if entry is Dictionary:
				result[gender] = validate(entry.merged({"gender":gender}, true))
	if record.get("character") is Dictionary:
		var active := validate(record.character)
		result[active.gender] = active
	return result

static func _saved_appearance_status(raw: Variant, slot := "") -> Error:
	if not raw is Dictionary or raw.is_empty():
		return ERR_FILE_CORRUPT
	var gender: Variant = raw.get("gender", "female" if slot.is_empty() else slot)
	if not gender is String or (not slot.is_empty() and gender != slot):
		return ERR_FILE_CORRUPT
	if gender not in GENDERS:
		return ERR_FILE_UNRECOGNIZED
	var schema := defaults(gender)
	var recognized := false
	for key in schema:
		if not raw.has(key):
			continue
		recognized = true
		var value: Variant = raw[key]
		if schema[key] is float or schema[key] is int:
			if not (value is int or value is float) or not is_finite(value):
				return ERR_FILE_CORRUPT
		elif typeof(value) != typeof(schema[key]):
			return ERR_FILE_CORRUPT
	if not recognized:
		return ERR_FILE_UNRECOGNIZED
	for item in raw.get("wardrobe", {}).values():
		if not item is String:
			return ERR_FILE_CORRUPT
	return OK

static func _overwrite_status(record: Dictionary) -> Error:
	# Existing profiles may predate both header fields. Reading is tolerant,
	# but replacing a file requires a known schema and intact character slots.
	var header := Header.check(record, FORMAT, SAVE_VERSION, true)
	if header != OK: return header
	var status := _saved_appearance_status(record.get("character"))
	if status != OK:
		return status
	var stored: Variant = record.get("appearances", {})
	if not stored is Dictionary:
		return ERR_FILE_CORRUPT
	for slot in stored:
		if slot not in GENDERS:
			return ERR_FILE_UNRECOGNIZED
		status = _saved_appearance_status(stored[slot], slot)
		if status != OK:
			return status
	return OK

static func write(character: Dictionary, path: String = SAVE_PATH, drafts := {}) -> Error:
	var record := {}
	if FileAccess.file_exists(path):
		record = read_record(path)
		var status := _overwrite_status(record)
		if status != OK:
			return status
	var previous := _record_appearances(record)
	var owned := Collection.owned(path, {})
	var inherited: Array[String] = []
	for saved: Dictionary in previous.values():
		for id: String in saved.wardrobe.values():
			if Collection.SOURCES.has(id) and not owned.has(id):
				owned[id] = true
				inherited.append(id)
	var current := validate(character)
	for gender: String in GENDERS:
		var draft: Variant = current if gender == current.gender else drafts.get(gender)
		if not draft is Dictionary:
			continue
		var appearance := validate(draft.merged({"gender":gender},true))
		for id: String in appearance.wardrobe.values():
			if not owned.has(id):
				return ERR_UNAUTHORIZED
		previous[gender] = appearance
	# Only migrate old worn cosmetics after every draft has passed validation.
	for id in inherited:
		var error := Collection.grant(path, id)
		if error != OK and error != ERR_ALREADY_EXISTS:
			return error
	record.merge({"format": FORMAT, "version": SAVE_VERSION, "character": current, "appearances": previous}, true)
	return write_record(record, path)

static func write_record(record: Dictionary, path: String) -> Error:
	var temp_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(record, "\t", true, record.has("format") and _is_profile_record(record)))
	file.flush()
	var result := file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temp_path, path)
	if result != OK:
		DirAccess.remove_absolute(temp_path)
	return result
