extends RefCounted

const SLOTS := ["backpack", "hat", "glasses", "top", "pants", "shoes"]
const LABELS := ["背包", "帽子", "眼镜", "上衣", "裤子", "鞋子"]
const MALE_DEFAULT_LABELS := {"top": "墨岩长衣", "pants": "墨灰长裤", "shoes": "深棕短靴"}
const SHINO_JACKET := ["mint_jacket", "薄荷奶油运动夹克", Color("#45a987"), Color("#f1e3c6")]
# A look only edits clothing. Bags, hats and eyewear remain independent.
const LOOKS := {
	"暖杏日常": {"top":"cream_knit", "pants":"denim", "shoes":"cream_shoes"},
	"薄荷轻旅": {"top":"mint_jacket", "pants":"jogger", "shoes":"amber_shoes"},
	"夜蓝工装": {"top":"night_jacket", "pants":"cargo", "shoes":"ink_shoes"},
}
const ITEMS := {
	"backpack": [
		["forest_pack", "松绿旅行包", Color("#537e6a"), Color("#e0b58a")],
		["sand_pack", "沙色邮差包", Color("#b98963"), Color("#574848")],
		["violet_pack", "雾紫双肩包", Color("#85769d"), Color("#d7bbcf")],
		["herb_lilac", "雪青采药腰囊", Color("#dacba5"), Color("#997bb0")],
		["herb_mugwort", "艾绿采药腰囊", Color("#dacba5"), Color("#648c71")],
	],
	"hat": [
		["field_hat", "远山宽檐帽", Color("#9b705b"), Color("#544659")],
		["navy_cap", "海蓝鸭舌帽", Color("#466684"), Color("#b8d0c1")],
		["berry_beanie", "莓红针织帽", Color("#975769"), Color("#dfad9b")],
		["pine_water_hat", "水纹松枝斗笠", Color("#669ca4"), Color("#426e74")],
		["pine_bamboo_hat", "松枝纹斗笠", Color("#bc995e"), Color("#476b5a")],
	],
	"glasses": [
		["round_gold", "浅金圆框", Color("#c59f6d"), Color("#e8d4a4")],
		["square_ink", "墨色方框", Color("#434352"), Color("#9b8eae")],
		["oval_teal", "薄荷椭圆框", Color("#77aaa1"), Color("#d5eee5")],
	],
	"top": [
		["mint_jacket", "薄荷拼色夹克", Color("#83b8a0"), Color("#e1c7a4")],
		["cream_knit", "米白针织上衣", Color("#e8d8c8"), Color("#8c655e")],
		["night_jacket", "夜蓝机能上衣", Color("#516784"), Color("#d7ac78")],
	],
	"pants": [
		["denim", "深蓝直筒裤", Color("#415571"), Color("#9ca6ba")],
		["cargo", "苔绿工装裤", Color("#62745b"), Color("#aeba92")],
		["jogger", "浅灰束脚裤", Color("#8e909e"), Color("#c8baac")],
	],
	"shoes": [
		["cream_shoes", "奶油浅口鞋", Color("#dfcdb4"), Color("#8e776f")],
		["amber_shoes", "棕糖休闲鞋", Color("#975e47"), Color("#e4bb90")],
		["ink_shoes", "墨灰休闲鞋", Color("#4b4e61"), Color("#a6c0b6")],
	],
}

static func clean(raw: Variant) -> Dictionary:
	var outfit := {}
	if raw is Dictionary:
		for slot: String in SLOTS:
			var id: Variant = raw.get(slot)
			if id is String and not item(slot, id).is_empty():
				outfit[slot] = id
	return outfit

static func for_style(definition: Array, style: int) -> Array:
	return SHINO_JACKET if style == 1 and definition[0] == SHINO_JACKET[0] else definition

static func thumbnail_path(id: String, style: int) -> String:
	var image := id + "_shino" if style == 1 and id == SHINO_JACKET[0] else id
	return "res://assets/terrace/wardrobe/%s.webp" % image

static func item(slot: String, id: String, style := 0) -> Array:
	for definition: Array in ITEMS.get(slot, []):
		if definition[0] == id:
			return for_style(definition, style)
	return []
