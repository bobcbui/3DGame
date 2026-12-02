extends RefCounted
## Realm-specific drops and the seeded boss chest roll.

const RELIC := "star_relic"
const WEAPON_TOKEN_COST := 3
const OUTFIT_TOKEN_COST := 2
const DUPLICATE_OUTFIT_STONES := 18
const WISH_CHANCE := 60
const RELIC_THRESHOLD := 80

const TOKEN_NAMES := {
	"frost": "霜牙印",
	"thunder": "赤鸾翎印",
	"grove": "鹿角印",
	"tide": "沧渊鳞印",
	"sand": "日晷砂印",
	"bell": "无声钟印",
	"mirror": "水镜印",
	"kiln": "陶火印",
	"loom": "星织印",
	"pine_camp": "黑松寨印",
}

const CHOICES := {
	"frost": ["wolf_fang", "frost_crown", "frost_mantle"],
	"thunder": ["storm_plume", "crane_plume"],
	"grove": ["jade_antler", "grove_robe"],
	"tide": ["abyss_moon", "tide_halo"],
	"sand": ["sand_needle", "fox_mask"],
	"bell": ["mute_chime", "star_bells"],
	"mirror": ["mirror_edge", "mirror_glass"],
	"kiln": ["wish_kiln_pike", "ember_robe"],
	"loom": ["loom_shuttle", "star_veil"],
	"pine_camp": ["pine_brand", "pine_robe"],
}

const WEAPONS := {
	"wolf_fang": {
		"name": "雪痕牙剑", "family": "flying", "quality": "rare",
		"damage": 22, "interval": 0.40, "reach": 3.55, "skill_scale": 1.10, "price": 150,
		"palette": [Color("c5e0e9"), Color("89e4ff")],
		"description": "取冰窟里脱落的狼牙磨成短剑，掠过石面时会留下一道细霜。",
	},
	"storm_plume": {
		"name": "驭雷羽枪", "family": "spear", "quality": "unique",
		"damage": 37, "interval": 0.69, "reach": 5.04, "skill_scale": 1.20, "price": 220,
		"palette": [Color("d8c5bd"), Color("ffd368")],
		"description": "枪尖保有鸣岚雷台烧出的细纹，抖开赤羽枪缨时能听见短促的雷声。",
	},
	"jade_antler": {
		"name": "青角盘根刀", "family": "saber", "quality": "unique",
		"damage": 51, "interval": 0.90, "reach": 3.85, "skill_scale": 1.20, "price": 230,
		"palette": [Color("879993"), Color("b1e77f")],
		"description": "用松籁藤庭的青铜铸成，刀脊的角纹像浅水下分开又合拢的老树根。",
	},
	"abyss_moon": {
		"name": "照汐灵锋", "family": "tide", "quality": "epic",
		"damage": 35, "interval": 0.57, "reach": 3.78, "skill_scale": 1.34, "price": 300,
		"palette": [Color("8ebccd"), Color("d5f1e1")],
		"description": "在月汐水庭退潮时取出的长剑，剑脊的鳞纹总从靠水的一侧亮起。",
	},
	"sand_needle": {
		"name": "回晷砂剑", "family": "flying", "quality": "unique",
		"damage": 25, "interval": 0.38, "reach": 3.86, "skill_scale": 1.15, "price": 185,
		"palette": [Color("ceb17c"), Color("ffc977")],
		"description": "以逆晷砂坛的旧铜针重铸，锋端朝下也有细砂逆着刃身攀上来。",
	},
	"mute_chime": {
		"name": "伏响铜刃", "family": "saber", "quality": "unique",
		"damage": 55, "interval": 0.93, "reach": 4.10, "skill_scale": 1.24, "price": 195,
		"palette": [Color("9c826e"), Color("f5c29a")],
		"description": "落钟回廊的裂铜回炉后沉得压手。刀背铸成凹面，出手时余声沿着刃口散去。",
	},
	"mirror_edge": {
		"name": "两照镜锋", "family": "tide", "quality": "unique",
		"damage": 34, "interval": 0.56, "reach": 4.10, "skill_scale": 1.31, "price": 205,
		"palette": [Color("bed5e1"), Color("a2cff7")],
		"description": "映霁镜渊的镜片分嵌在剑的两面，转过半圈便能让另一侧的水纹接住光。",
	},
	"wish_kiln_pike": {
		"name": "穿烟赤枪", "family": "spear", "quality": "unique",
		"damage": 46, "interval": 0.76, "reach": 5.76, "skill_scale": 1.25, "price": 255,
		"palette": [Color("ca9282"), Color("ffa16d")],
		"description": "赤壤烟窑的火门曾靠这段枪杆撑开，杆头的温度能把沾到枪尖的生水蒸成白气。",
	},
	"loom_shuttle": {
		"name": "牵星符梭", "family": "talisman", "quality": "epic",
		"damage": 41, "interval": 0.56, "reach": 4.10, "skill_scale": 1.42, "price": 315,
		"palette": [Color("d7c5eb"), Color("ffe4a3")],
		"description": "浮经星台留下的金梭后来被套上剑柄。握住它行术，游动的星光会在金丝之间停一息。",
	},
	"pine_brand": {
		"name": "烟松断刃", "family": "saber", "quality": "rare",
		"damage": 47, "interval": 0.93, "reach": 3.80, "skill_scale": 1.10, "price": 154,
		"palette": [Color("857f76"), Color("ef9d73")],
		"description": "松岫劫营里留下的旧刀，松脂顺着淬火纹凝在刃背，受热便透出一阵烟香。",
	},
	"star_relic": {
		"name": "游星飞剑", "family": "flying", "quality": "epic",
		"damage": 26, "interval": 0.40, "reach": 3.74, "skill_scale": 1.25, "price": 280,
		"palette": [Color("ced0f7"), Color("e2b7ff")],
		"description": "有时能在秘境宝匣里见到的细剑。剑随步伐摆动时，锋侧会有几点星光一同滑过。",
	},
}

static func choices(realm: String) -> Array[String]:
	var options: Array[String] = []
	options.assign(CHOICES.get(realm, []))
	return options

static func roll(realm: String, wish: String, chest_seed: int) -> String:
	var options := choices(realm)
	if options.is_empty() or chest_seed < 0:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = chest_seed
	var chance := rng.randi_range(0, 99)
	if chance >= RELIC_THRESHOLD:
		return RELIC
	if wish in options:
		if chance < WISH_CHANCE:
			return wish
		options.erase(wish)
	return options[rng.randi_range(0, options.size() - 1)]

static func cost(id: String) -> int:
	return WEAPON_TOKEN_COST if WEAPONS.has(id) else OUTFIT_TOKEN_COST

static func duplicate_stones(id: String) -> int:
	if WEAPONS.has(id):
		return floori(float(WEAPONS[id].price) * 0.5)
	return DUPLICATE_OUTFIT_STONES
