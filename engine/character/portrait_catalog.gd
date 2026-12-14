extends RefCounted
## Pure portrait recipes. Component edits affect only the channels owned by
## that group. The flattened result remains compatible with existing DNA.
const SHAPE_KEYS := ["face_width", "face_length", "jaw", "chin", "cheek_fullness"]
const EYE_KEYS := ["eye_size", "eye_width", "eye_space", "eye_tilt", "eye_height", "eyelid_open", "pupil_size", "iris_gloss"]
const BROW_KEYS := ["brow", "brow_arch", "brow_density"]
const NOSE_KEYS := ["nose_height", "nose_size", "nose_width"]
const MOUTH_KEYS := ["mouth_width", "lip_fullness", "smile"]
const PREVIOUS_SMILE := {"mouth_width":57.0, "lip_fullness":43.0, "smile":67.0}
const SOFT_SMILE := {"mouth_width":57.0, "lip_fullness":43.0, "smile":84.0}
const TINT_KEYS := ["blush", "lip_tint", "freckles"]
const FACE_STYLE_KEYS := SHAPE_KEYS + EYE_KEYS + BROW_KEYS + NOSE_KEYS + MOUTH_KEYS
const FEATURE_KEYS := EYE_KEYS + BROW_KEYS + NOSE_KEYS + MOUTH_KEYS + TINT_KEYS

# Each row owns a disjoint subset of the existing DNA. Fill from the selected
# gender first so mixing styles never carries over the previous row's edits.
const FEATURE_GROUPS := [
	["眼型", EYE_KEYS, [
		["自然", {}],
		["清澈", {"eye_size":68.0, "eye_space":55.0, "eyelid_open":63.0, "pupil_size":58.0, "iris_gloss":76.0}],
		["凤眼", {"eye_width":65.0, "eye_size":45.0, "eye_tilt":77.0, "eyelid_open":36.0}],
		["温柔", {"eye_tilt":30.0, "eye_space":56.0, "eyelid_open":44.0, "iris_gloss":65.0}],
		["星圆", {"eye_width":49.0, "eye_size":89.0, "eye_tilt":52.0, "eyelid_open":76.0, "pupil_size":73.0, "iris_gloss":82.0}],
		["月弧", {"eye_width":76.0, "eye_size":58.0, "eye_tilt":72.0, "eyelid_open":16.0, "pupil_size":52.0, "iris_gloss":73.0}],
		["剑锋", {"eye_width":91.0, "eye_size":79.0, "eye_tilt":84.0, "eyelid_open":23.0, "pupil_size":38.0, "iris_gloss":75.0}],
		["冰晶", {"eye_width":86.0, "eye_size":82.0, "eye_tilt":65.0, "eyelid_open":55.0, "pupil_size":58.0, "iris_gloss":88.0}],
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
	["眉形", BROW_KEYS, [
		["自然", {}],
		["弯月", {"brow":57., "brow_arch":72., "brow_density":44.}],
		["剑眉", {"brow":34., "brow_arch":65., "brow_density":89.}],
		["细平", {"brow":52., "brow_arch":30., "brow_density":35.}],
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
	["桃心", {"face_width":57.0, "face_length":37.0, "jaw":24.0, "chin":30.0, "cheek_fullness":69.0, "smile":62.0}, 4, 1],
	["月影", {"face_width":35.0, "face_length":67.0, "jaw":25.0, "chin":62.0, "cheek_fullness":31.0, "smile":51.0}, 5, 3],
	["梨花", {"face_width":59.0, "face_length":54.0, "jaw":38.0, "chin":40.0, "cheek_fullness":65.0, "smile":56.0}, 7, 1],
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
	["棱锋", {"face_width":57.0, "face_length":74.0, "jaw":72.0, "chin":65.0, "cheek_fullness":26.0, "smile":50.0}, 6, 2],
	["初雪", {"face_width":62.0, "face_length":54.0, "jaw":50.0, "chin":49.0, "cheek_fullness":55.0, "smile":59.0}, 7, 0],
	["长风", {"face_width":52.0, "face_length":65.0, "jaw":64.0, "chin":57.0, "cheek_fullness":36.0, "smile":54.0}, 5, 2],
]

const DESIGNS := {
	"female": [
		{"name":"桃星", "face":6, "hair":20, "hair_color":"#f39897", "eye_color":"#77be49", "skin_color":"#ffe1d4", "iris_pattern":50.},
		{"name":"深澜", "face":7, "hair":21, "hair_color":"#244465", "eye_color":"#9750d6", "skin_color":"#fae0da", "iris_pattern":100.},
	],
	"male": [
		{"name":"赤曜", "face":6, "hair":22, "hair_color":"#703b35", "eye_color":"#e59a24", "skin_color":"#d99b75", "iris_pattern":50.},
		{"name":"霜羽", "face":7, "hair":23, "hair_color":"#e5e6fb", "eye_color":"#54bdf6", "skin_color":"#ffe1d4", "iris_pattern":100.},
	],
}

static func face_styles(gender: String) -> Array:
	return MALE_FACE_STYLES if gender == "male" else FEMALE_FACE_STYLES

static func channels(base: Dictionary, keys: Array, edits: Dictionary) -> Dictionary:
	var result := {}
	for key: String in keys:
		result[key] = edits.get(key, base[key])
	return result

static func face(base: Dictionary, index: int) -> Dictionary:
	var recipe: Array = face_styles(base.gender)[index]
	var result := channels(base, FACE_STYLE_KEYS, recipe[1])
	if recipe.size() > 2:
		result.merge(feature(base, 0, recipe[2]), true)
		result.merge(feature(base, 4, recipe[3]), true)
	return result

static func feature(base: Dictionary, group: int, index: int) -> Dictionary:
	var row: Array = FEATURE_GROUPS[group]
	var option: Array = row[2][index]
	var edits: Dictionary = option[2] if base.gender == "male" and option.size() > 2 else option[1]
	return channels(base, row[1], edits)

static func assemble(base: Dictionary, slot: int, haircut: Callable) -> Dictionary:
	var design: Dictionary = DESIGNS[base.gender][slot]
	var result := face(base, design.face)
	result.merge(haircut.call(base.gender, design.hair))
	result.merge(channels(base, ["hair_color", "eye_color", "skin_color", "iris_pattern"], design))
	result.merge({"blush":14.0 if base.gender == "female" else 4.0, "lip_tint":12.0, "freckles":0.0})
	return result

# A single layout definition for both the renderer and the editor. Face
# contours, complete designs, then one portrait for each component.
static func feature_start(gender: String, group: int) -> int:
	var offset: int = face_styles(gender).size() + DESIGNS[gender].size()
	for i in group:
		offset += FEATURE_GROUPS[i][2].size()
	return offset
