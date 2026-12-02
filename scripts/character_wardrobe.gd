extends RefCounted

const SLOTS := ["backpack", "hat", "glasses", "top", "pants", "shoes"]
const LABELS := ["背包", "帽子", "眼镜", "上衣", "裤子", "鞋子"]
const ITEMS := {
	"backpack": [
		["forest_pack", "松绿旅行包", Color("#537e6a"), Color("#e0b58a")],
		["sand_pack", "沙色邮差包", Color("#b98963"), Color("#574848")],
		["violet_pack", "雾紫双肩包", Color("#85769d"), Color("#d7bbcf")],
	],
	"hat": [
		["field_hat", "远山宽檐帽", Color("#9b705b"), Color("#544659")],
		["navy_cap", "海蓝鸭舌帽", Color("#466684"), Color("#b8d0c1")],
		["berry_beanie", "莓红针织帽", Color("#975769"), Color("#dfad9b")],
	],
	"glasses": [
		["round_gold", "浅金圆框", Color("#c59f6d"), Color("#e8d4a4")],
		["square_ink", "墨色方框", Color("#434352"), Color("#9b8eae")],
		["oval_teal", "薄荷椭圆框", Color("#77aaa1"), Color("#d5eee5")],
	],
	"top": [
		["mint_jacket", "薄荷拼色夹克", Color("#6b9d87"), Color("#e1c7a4")],
		["cream_knit", "米白针织上衣", Color("#d4bcae"), Color("#8c655e")],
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

static func item(slot: String, id: String) -> Array:
	for definition: Array in ITEMS.get(slot, []):
		if definition[0] == id:
			return definition
	return []
