extends RefCounted
## Cultivation equipment and medicine definitions shared by inventory, shops, and combat.

const WishDrops := preload("res://games/cultivation/cultivation_wish_data.gd")
const Realms := preload("res://games/cultivation/cultivation_realms.gd")
const MAX_UPGRADE := 5
const UPGRADE_PERCENT := 8
const ORE := "spirit_ore"

const STARTER_WEAPON := "blade"
const STEP_METERS := preload("res://games/cultivation/cultivation_field_arts.gd").STEP_METERS

const FAMILY_NAMES := {
	"firearm": "火铳", "staff": "法杖",
	"talisman": "符剑",
	"flying": "飞剑",
	"saber": "玄刀",
	"spear": "龙枪",
	"tide": "潮剑",
}

const QUALITIES := {
	"common": {"name": "普通", "color": Color("e6e7df")},
	"fine": {"name": "精良", "color": Color("93caff")},
	"rare": {"name": "稀有", "color": Color("d1a1ff")},
	"unique": {"name": "神器", "color": Color("ffacd6")},
	"epic": {"name": "史诗", "color": Color("ffbb79")},
}
const SIGNATURE_ARTS := {
	"firearm": ["ember_shot", "scatter_shot", "flare_burst"],
	"staff": ["wisp_orb", "staff_bloom", "astral_burst"],
	"talisman": ["conductive_sigil", "starfall", "storm_canon"],
	"flying": ["willow_flurry", "willow_retreat", "bamboo_gale"],
	"saber": ["mountain_cleave", "mountain_quake", "earth_verdict"],
	"spear": ["spear_thrust", "spear_hook", "sun_lance"],
	"tide": ["tide_blade", "tide_echo", "moon_confluence"],
}
const REWARD_SITES := {
	"frost_quill": "frost", "thunder_spike": "thunder", "deep_moon": "tide", "shifting_leaf": "grove",
	"sun_dial": "sand", "silent_bell": "bell", "mirror_tide": "mirror", "kiln_pike": "kiln", "north_star": "loom",
}

const UNARMED := {
	"name": "空手", "family": "", "damage": 18, "interval": 0.52,
	"reach": 3.0, "skill_scale": 1.0, "price": 0,
}

const LESSON_WEAPONS := {"firearm": "ember_pistol", "staff": "willow_staff"}
const BASE_WEAPONS := {
	"ember_pistol": {"name": "赤砂火铳", "design": "ember_finch", "family": "firearm", "damage": 24, "interval": 0.65, "reach": 12.0, "skill_scale": 1.10, "price": 24, "description": "「焰雀式」以青瓷作雀、铜羽拢火。托起灵雀，喙间的火种便化作带翼曳光。首次向炎知衡学习铳术时获赠。"},
	"willow_staff": {"name": "青篁星杖", "design": "firefly_lantern", "family": "staff", "damage": 30, "interval": 0.92, "reach": 10.0, "skill_scale": 1.22, "price": 26, "description": "「引萤式」以青篁枝环抱暖纸灯，提灯引出的灵珠有流萤相伴。首次向唐栖学习杖术时获赠。"},
	"blade": {
		"name": "青纹法剑", "design": "ginkgo_leaf", "family": "talisman", "damage": 18, "interval": 0.52,
		"reach": 3.0, "skill_scale": 1.25, "price": 0,
		"description": "「金杏式」取形于宗门古银杏。双叶护手与青玉剑脊相映，挥剑时金叶随剑气掠出，增幅攻击术法。",
	},
	"sigil_sword": {
		"name": "素纹符剑", "family": "talisman", "damage": 22, "interval": 0.62,
		"reach": 3.35, "skill_scale": 1.12, "price": 16,
		"description": "浅刻符线的练手铁剑，适合在普攻之间穿插术法。",
	},
	"bronze_oracle": {
		"name": "泉铭铜剑", "family": "talisman", "damage": 26, "interval": 0.61,
		"reach": 3.4, "skill_scale": 1.30, "price": 38, "quality": "fine", "source": "照脉秘境",
		"description": "铜刃上刻着泉水的流向，剑纹汇聚灵力。",
	},
	"north_star": {
		"name": "北辰符锋", "family": "talisman", "damage": 33, "interval": 0.64,
		"reach": 3.7, "skill_scale": 1.39, "price": 60, "quality": "rare",
		"description": "银粒钉成星纹，施放术法时一同亮起。",
	},
	"bamboo_flight": {
		"name": "折竹飞剑", "family": "flying", "damage": 16, "interval": 0.36,
		"reach": 3.35, "skill_scale": 1.04, "price": 18, "quality": "fine",
		"description": "薄如竹叶，出剑快，适合近身连击。",
	},
	"frost_quill": {
		"name": "寒羽飞剑", "family": "flying", "damage": 22, "interval": 0.37,
		"reach": 3.5, "skill_scale": 1.10, "price": 42, "quality": "fine",
		"description": "雪谷的寒晶结在剑背，轻快锋利。",
	},
	"shifting_leaf": {
		"name": "流叶梭剑", "family": "flying", "damage": 23, "interval": 0.35,
		"reach": 3.6, "skill_scale": 1.09, "price": 46, "quality": "fine",
		"description": "柳梭形的剑身容易收势，适合边走位边出剑。",
	},
	"sun_dial": {
		"name": "逐影飞梭", "family": "flying", "damage": 24, "interval": 0.33,
		"reach": 3.65, "skill_scale": 1.14, "price": 51, "quality": "rare",
		"description": "细窄剑尖从晷盘影里掠过，连招间隔很短。",
	},
	"ridge_saber": {
		"name": "断岭玄刀", "family": "saber", "damage": 40, "interval": 0.92,
		"reach": 3.6, "skill_scale": 1.06, "price": 22, "quality": "fine",
		"description": "厚脊长刀，出手较慢，单击力道足。",
	},
	"pine_ember": {
		"name": "松烬玄刃", "family": "saber", "damage": 48, "interval": 0.89,
		"reach": 3.68, "skill_scale": 1.12, "price": 55, "quality": "rare", "source": "首通五处秘境",
		"description": "浸过松烟的刀刃，重斩时泛起炭火般的微光。",
	},
	"silent_bell": {
		"name": "沉音阔刀", "family": "saber", "damage": 52, "interval": 1.0,
		"reach": 4.0, "skill_scale": 1.18, "price": 57, "quality": "rare",
		"description": "中空刀脊如古钟，挥动时发出低沉的回响。",
	},
	"cliff_guard": {
		"name": "千崖断石刃", "family": "saber", "damage": 54, "interval": 0.96,
		"reach": 3.9, "skill_scale": 1.16, "price": 62, "quality": "rare", "source": "任一秘境的第二次通关",
		"description": "深褐岩钢压成的阔刃，兵器里少有的沉重之选。",
	},
	"red_spear": {
		"name": "赤藤枪", "family": "spear", "damage": 27, "interval": 0.71,
		"reach": 4.8, "skill_scale": 1.05, "price": 24, "quality": "rare",
		"description": "赤藤缠缚的长枪，可在较远处刺中敌人。",
	},
	"thunder_spike": {
		"name": "雷脊长枪", "family": "spear", "damage": 34, "interval": 0.67,
		"reach": 5.05, "skill_scale": 1.17, "price": 48, "quality": "rare",
		"description": "刻有锯齿雷纹的枪尖，刺及较远敌人也能迅速撤回。",
	},
	"kiln_pike": {
		"name": "窑焰灼枪", "family": "spear", "damage": 39, "interval": 0.76,
		"reach": 5.45, "skill_scale": 1.20, "price": 56, "quality": "rare",
		"description": "枪尖烧得发赤，长杆可从远处攻向借地形蓄力的敌人。",
	},
	"falling_tide": {
		"name": "回澜剑", "family": "tide", "damage": 23, "interval": 0.58,
		"reach": 3.55, "skill_scale": 1.22, "price": 26, "quality": "rare",
		"description": "漩水形剑镗能稳住连续施术时的灵力。",
	},
	"mirror_tide": {
		"name": "镜潮双锋", "family": "tide", "damage": 31, "interval": 0.55,
		"reach": 3.85, "skill_scale": 1.28, "price": 52, "quality": "rare",
		"description": "水纹从一面剑脊翻到另一面，攻诀威力更强。",
	},
	"deep_moon": {
		"name": "沉月潮剑", "family": "tide", "damage": 27, "interval": 0.54,
		"reach": 3.7, "skill_scale": 1.32, "price": 50, "quality": "rare",
		"description": "照脉以外的水庭所藏，剑中的冷月能汇聚多道灵息。",
	},
	"ink_abacus": {
		"name": "铜筹符剑", "family": "talisman", "quality": "fine",
		"damage": 29, "interval": 0.64, "reach": 68.0 * STEP_METERS, "skill_scale": 1.12, "price": 118,
		"description": "剑绶系着十二枚铜筹，可借来引动连雷。",
	},
	"reed_rapier": {
		"name": "芦花雪刃", "family": "flying", "quality": "fine",
		"damage": 23, "interval": 0.37, "reach": 70.0 * STEP_METERS, "skill_scale": 1.09, "price": 170,
		"description": "苇铁削成窄刃，挥动时洒下似芦花的碎屑。",
	},
}

const MEDICINE_COOLDOWN := 8.0
const CONSUMABLES := {
	"pill": {"name": "小还丹", "heal": 45, "cooldown": MEDICINE_COOLDOWN, "price": 8, "description": "服用后立即回复 45 点气血。"},
	"herb": {"name": "凝露草", "heal": 20, "cooldown": MEDICINE_COOLDOWN, "price": 5, "description": "嚼碎后敷于伤处，立即回复 20 点气血。"},
	"salve": {"name": "玉脂伤膏", "heal": 40, "cooldown": MEDICINE_COOLDOWN, "price": 10, "description": "以温玉药脂敷伤，立即回复 40 点气血。"},
	"jade_draught": {"name": "九叶玉液", "heal": 80, "cooldown": MEDICINE_COOLDOWN, "price": 24, "description": "调息服下，立即回复 80 点气血。"},
	"pine_dew": {"name": "松露散", "heal": 56, "cooldown": MEDICINE_COOLDOWN, "price": 12, "description": "松岫镇用晨露与松芽制成的药散，立即回复 56 点气血。"},
	"ember_elixir": {"name": "燧心露", "heal": 96, "cooldown": MEDICINE_COOLDOWN, "price": 30, "description": "用松岫镇窖藏的赤芝缓慢回炼，立即回复 96 点气血。"},
	"pine_balm": {"name": "松脂回元散", "heal": 58, "cooldown": MEDICINE_COOLDOWN, "price": 18, "description": "以松脂和茯苓细研成散，服后回复 58 点气血。"},
}

const SHOP_WEAPONS: Array[String] = ["ember_pistol", "willow_staff", "sigil_sword", "bamboo_flight", "ridge_saber", "red_spear", "falling_tide", "ink_abacus", "reed_rapier"]
const REWARD_WEAPONS: Array[String] = [
	"bronze_oracle", "frost_quill", "thunder_spike", "deep_moon", "shifting_leaf",
	"sun_dial", "silent_bell", "mirror_tide", "kiln_pike", "north_star", "pine_ember", "cliff_guard",
]

static var WEAPONS := BASE_WEAPONS.merged(WishDrops.WEAPONS)
static var ITEM_ROWS := _item_rows()

static func upgrade_cost(level: int) -> int:
	return 2 * (level + 1) if level >= 0 and level < MAX_UPGRADE else 0

static func upgrade_multiplier(level: int) -> float:
	return 1.0 + (UPGRADE_PERCENT / 100.0) * clampi(level, 0, MAX_UPGRADE)

static func valid_upgrades(raw: Variant) -> Dictionary[String, int]:
	var result: Dictionary[String, int] = {}
	if not raw is Dictionary or raw.size() > WEAPONS.size():
		return result
	for id: Variant in raw:
		var value: Variant = raw[id]
		if WEAPONS.has(id) and (value is int or value is float) and is_finite(float(value)) and value == floorf(value) and value >= 1 and value <= MAX_UPGRADE:
			result[id] = int(value)
	return result

static func _item_rows() -> Dictionary:
	var rows := {}
	for id: String in WEAPONS:
		var item: Dictionary = WEAPONS[id]
		rows[id] = [item.name, "法器", item.description]
	for id: String in CONSUMABLES:
		var item: Dictionary = CONSUMABLES[id]
		rows[id] = [item.name, "丹药", item.description]
	return rows

static func ranged_shot(weapon_data: Dictionary, origin: Vector3, target: Vector3, facing: float) -> Dictionary:
	var gun: bool = weapon_data.family == "firearm"
	var axis := Vector3(sin(facing), 0, cos(facing))
	var start := origin + Vector3.UP * 1.10 + axis * 0.32
	var finish := target + Vector3.UP * 1.02 if target.is_finite() else start + axis * float(weapon_data.reach)
	return {"start": start, "finish": finish, "style": "tracer" if gun else "orb",
		"tint": Color("ffb462") if gun else Color("8fe9ef"), "width": 0.10 if gun else 0.18, "cue": "ember_shot" if gun else "staff_orb"}

static func weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, UNARMED)

static func quality(id: String) -> Dictionary:
	return QUALITIES[weapon(id).get("quality", "common")]

static func weapon_source(id: String) -> String:
	if id == STARTER_WEAPON:
		return "萝莉宗"
	if id in SHOP_WEAPONS:
		return "赤砂坊炼器坊"
	if id == WishDrops.RELIC:
		return "首领秘境稀有掉落"
	if REWARD_SITES.has(id):
		return Realms.SITES[REWARD_SITES[id]].title
	for realm: String in WishDrops.CHOICES:
		if id in WishDrops.CHOICES[realm]:
			return Realms.SITES[realm].title
	return str(weapon(id).get("source", ""))

static func signature_arts(family: String) -> Array:
	return SIGNATURE_ARTS.get(family, [])

static func sell_price(id: String) -> int:
	return floori(float(weapon(id).price) * 0.5)

static func accepts_tide_rune(id: String) -> bool:
	return weapon(id).family == "tide"

static func medicine(id: String) -> Dictionary:
	return CONSUMABLES.get(id, {})

static func price(id: String) -> int:
	if WEAPONS.has(id):
		return int(WEAPONS[id].price)
	return int(medicine(id).get("price", 0))
