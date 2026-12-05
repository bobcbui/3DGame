extends RefCounted

enum Quest { ARRIVAL, DEWDROPS, REPORT, TRIAL, RETURN, COMPLETE }

const Regions := preload("res://games/cultivation/cultivation_regions.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const Realms := preload("res://games/cultivation/cultivation_realms.gd")
const Arts := preload("res://games/cultivation/cultivation_arts.gd")
const FieldArts := preload("res://games/cultivation/cultivation_field_arts.gd")
const WeaponArts := preload("res://games/cultivation/cultivation_weapon_arts.gd")
const AwakeningArts := preload("res://games/cultivation/cultivation_awakening_arts.gd")
const Waypoints := preload("res://games/cultivation/cultivation_waypoints.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const Cities := preload("res://games/cultivation/cultivation_cities.gd")
const Chapters := preload("res://games/cultivation/cultivation_chapters.gd")
const Stations := preload("res://games/cultivation/cultivation_station_data.gd")
const Commissions := preload("res://games/cultivation/cultivation_commissions.gd")
const Wishes := preload("res://games/cultivation/cultivation_wish_data.gd")
const WishCosmetics := preload("res://games/cultivation/cultivation_wish_cosmetics.gd")
const Wardrobe := preload("res://games/cultivation/cultivation_wardrobe_data.gd")

const SKILL_KEYS := [KEY_Q, KEY_E, KEY_R, KEY_1, KEY_2, KEY_3, KEY_4]
const STARTER_ARTS: Array[String] = ["dash", "barrier", "gust", "spark", "restore", "seal", "fan"]
const TEACHERS := {"pine_ridge":"断松岭 · 守林人", "home": "萝莉宗 · 许照", "forge": "赤砂坊 · 炎知衡", "forest": "青篁村 · 唐栖", "steppe": "风纛原 · 贺从野"}
const MAX_SKILL_LEVEL := 5
const STARTING_SKILL_POINTS := 3
const SKILL_POINTS_PER_RANK := 4
const SKILL_LEVEL_BONUS := 0.12
const SKILL_FAMILY_BONUS := 0.12
const INTERACT_KEY := KEY_F
const WEAPON_KEYS := [KEY_Z, KEY_X, KEY_C]
const MEDICINE_KEYS := [KEY_5, KEY_6, KEY_7]
const PRACTICE_TIME := 60.0
const Yunling := preload("res://games/cultivation/cultivation_yunling.gd")
const MAP_LIMIT := 86.0
const CITY_GATE_RADIUS := 1.92
const PINE_CAMP := "pine_camp"
const PINE_PRACTICE := "pine_practice"
const FROST_TROPHY := "snowstride_mantle"
const PINE_RESCUED := 1
const PINE_CARGO := 2
const WEAPON_REWARD_REALMS := ["trial", "frost", "thunder", "tide", "grove", "sand", "bell", "mirror", "kiln", "loom"]
const REALM_REWARD_ORDER := WEAPON_REWARD_REALMS + [PINE_CAMP]
const OATHS := {
	"sealed": {
		"title": "封药", "description": "秘境中停用全部丹药，仍可使用治疗术法。击败敌人后按 F 开启试炼宝匣。",
		"reward": "sealed_mantle", "reward_description": "首次成功开启任一秘境的封药宝匣，获得琥珀披风。",
	},
	"lantern": {
		"title": "护灯", "description": "携带灵灯入场。命中你的首领术法会熄灭灵灯，护印也无法保灯。击败敌人后按 F 开匣，灯灭仍可领取普通奖励。",
		"reward": "lantern_mantle", "reward_description": "首次携完好的灵灯开启任一秘境的宝匣，获得月白披风。",
	},
}
const MANTLES := {
	"snowstride_mantle": ["踏雪无痕", "披风", "在霁雪冰窟全程避开首领扑击并开匣获得，可在背包穿戴。"],
	"sealed_mantle": ["琥珀披风", "披风", "完成封药挑战后获得的外观，可在背包穿戴。"],
	"lantern_mantle": ["月白披风", "披风", "完成护灯挑战后获得的外观，可在背包穿戴。"],
}

const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const GUIDE := Sect.COURT + Vector2(2.5, -3.8)
const GUIDE_APPEARANCE := {
	"name": "许照", "preset": -1, "bangs": 1,
	"face_width": 45.0, "face_length": 62.0, "jaw": 49.0, "chin": 55.0,
	"eye_size": 46.0, "eye_tilt": 49.0, "brow": 40.0, "smile": 48.0,
	"hair_length": 46.0, "hair_volume": 39.0, "blush": 24.0,
	"hair_color": "#414861", "eye_color": "#799a86",
	"skin_color": "#edc2ae", "outfit_color": "#365b50",
}
const HERBS := [Vector2(8, -10), Vector2(12, -14), Vector2(17, -18)]
const GATE := Vector2(-7, -22)
const TRIAL := Vector3.ZERO
const TRIAL_ENTRY := TRIAL + Vector3(0, 0.24, 4.4)
const TRIAL_EXIT := TRIAL + Vector3(0, 0, 7.05)
const OATH_CHEST := TRIAL + Vector3(2.85, 0.10, 4.40)
const REALM_CHEST_REACH := 1.85
const REALM_CHEST_HEIGHT_REACH := 1.4
const REALM_CHEST_EDGE_CLEARANCE := 0.33
const PINE_CAPTIVE := Vector3(-4.8, 0, -3.3)
const PINE_WAGON := Vector3(-3.9, 0, 3.0)
const PINE_ESCAPE := Vector3(7.15, 0, -3.35)
const PINE_BOSS := {
	"offset": Vector3(1.6, 0, -3.5), "guardian": true, "display_name": "焦纹狼王", "health": 260, "behavior": "pine_fire",
	"species": "wolf",
}
const PINE_COURIER := {
	"offset": Vector3(-3.5, 0, 1.55), "guardian": false, "display_name": "驮钥角鹿", "health": 75, "behavior": "pine_courier",
	"species": "stag",
}
const CORE_SITES := {
	"home": {"title": "萝莉宗", "point": GUIDE, "region": "云岭"},
	"herbs": {"title": "药雾坡", "point": HERBS[1]},
	"gate": {"title": "照脉门", "point": GATE},
	"trial": {"title": "照脉秘境", "point": Vector2(-4, -45)},
	"practice": {"title": "风纛练功场", "point": Vector2(43, 31)},
}
const WORLD_REGIONS := {
	"云岭": "悬泉叠翠",
	"霜岭": "雪烽古道", "雁原": "长旗草坡", "松海": "苍松掩寺",
	"青峡": "石栈回廊", "青岚": "烟水山门", "潮浦": "芦灯潮岸",
	"赤岩": "赤釉炉火", "竹潇": "竹影汀院", "烟茶": "疏林茶市",
}
const RANKS := [
	{"title": "炼气初期", "xp": 0, "health": 100, "damage": 0},
	{"title": "炼气中期", "xp": 60, "health": 120, "damage": 5},
	{"title": "炼气后期", "xp": 150, "health": 134, "damage": 10},
	{"title": "筑基初期", "xp": 290, "health": 154, "damage": 16},
	{"title": "筑基后期", "xp": 490, "health": 176, "damage": 23},
	{"title": "金丹初成", "xp": 800, "health": 200, "damage": 30},
]
const OBJECTIVES := [
	"到萝莉宗与守山人许照交谈",
	"前往药雾坡采集 %d / 3 株青露草",
	"把青露草交给山门的许照",
	"击败照脉秘境中的石灵，护住阵眼",
	"回萝莉宗向许照复命",
	"青岚地脉已平复，可自由探索",
]
const GUIDE_HERB_ART := "tide_echo"
const GUIDE_REALM_ART := "fold"
const GUIDE_HERB_ORE := 2
const GUIDE_REALM_ORE := 4
const CHAPTER_ORE := 4
const COMMISSION_ORE := 3
const STATION_ORE := 2

const CORE_ITEMS := {
	"bridge_nails": ["花溪桥钉", "任务", "松烟秘窟找回的一束铁钉。带到鹤栖花坞的东溪桥头修桥。"],
	"huawu_petal": ["绯蓼花瓣", "材料", "鹤栖花坞染坊用三束花瓣染一件绯霞交领袍。"],
	"mountain_ore": ["青纹铁", "材料", "在望舒山城矿脉开采，可交给炉师淬炼武器。"],
	"herb_dye": ["草木染液", "材料", "携两份篁叶到宗门织衣师处调制，用于采药腰囊的第二种滚边。"],
	"spirit_ore": ["淬灵矿", "材料", "强化法器的矿石。交付山门指引、章节、独立委托或驿站订单可获得。在背包中选中已拥有的法器即可强化。"],
	"dew": ["青露草", "材料", "生于湿雾里的灵草。许照需要三株，以灵露稳住山门的地脉。"],
	"pill": ["小还丹", "丹药", "服用后立即回复 45 点气血。"],
	"manual": ["《叠岚印》", "秘笈", "许照手录的山门口诀。参悟可获得 8 点修为，叠岚印可直接在术法页装配。"],
	"blade": ["青纹法剑", "法器", "地脉生出的青纹覆在剑身。装备后，伤害术法威力提高 25%。"],
	"stone": ["照脉灵砂", "材料", "石灵散去后留下的灵砂，也是试炼完成的凭证。"],
	"sage": ["篁叶", "药材", "青篁村可采集。两份篁叶和三枚灵石可请采药人炼成一枚小还丹。"],
	"letter": ["渡口驿信", "行旅", "叶孤舟托你送到芦灯驿。可通过舆图直达。"],
	"rubbing": ["叠碑拓本", "拓印", "叠碑坡留存的古道题记，首次拓印可获得修为。"],
	"route_rubbing": ["行路拓本", "拓印", "来自各地关碑与古寺。按 L 可查看已登记的地点。"],
}
const CORE_SKILLS := {
	"dash": {"name": "掠风诀", "type": "遁诀", "description": "朝镜头看向的方向快速闪身，沿途躲避伤害，遇河岸、墙体或场地边缘即停。",
		"aliases": "踏云遁 瞄准 定向冲刺 鼠标 位移 闪避 闪身 遁术 dash", "cost": 15, "cooldown": 2.8, "color": Color("a9e9df"),
		"effect": "dash", "aimed": true, "requires_ground": true, "directional_dash": true, "speed": 22.0,
		"duration": 0.18, "visual_radius": 0.72},
	"gust": {"name": "回风罡", "type": "遁诀", "description": "以自身为圆心卷起罡风，击退并打断近身敌人的蓄势。", "cost": 15, "cooldown": 9.0, "color": Color("c0e5b2"), "effect": "gust", "damage": 22, "radius": 2.07, "push": 1.8, "interrupt": true},
	"barrier": {"name": "青岚护印", "type": "心诀", "description": "获得持续 5 秒、可吸收 30 点伤害的护印。", "cost": 20, "cooldown": 8.0, "color": Color("81d6b5"), "effect": "ward", "shield": 30, "duration": 5.0, "visual_radius": 1.25},
	"spark": {"name": "引星诀", "type": "攻诀", "description": "锁定 8 米内最近的目标，造成 32 点基础伤害。", "cost": 12, "cooldown": 1.45, "color": Color("9de8ff"), "effect": "bolt", "reach": 8.0, "damage": 32, "visual_radius": 1.12},
	"restore": {"name": "回息诀", "type": "心诀", "description": "运转灵息，回复 38 点气血。", "cost": 18, "cooldown": 6.0, "color": Color("a3e5be"), "effect": "heal", "heal": 38, "visual_radius": 1.05},
	"seal": {"name": "叠岚印", "type": "攻诀", "description": "向 10 米内最近的目标落印，对其周围 3.6 米造成 48 点基础伤害。", "cost": 26, "cooldown": 4.0, "color": Color("f1cf84"), "effect": "burst", "reach": 10.0, "radius": 3.6, "damage": 48},
}

const RANGED_ARTS := {
	"firearm_mastery": {"name": "听火诀", "type": "心诀", "family": "firearm", "effect": "passive", "stat": "mastery", "bonus": 8,
		"description": "手持火铳时提高伤害，习得时显现金色灵光。", "color": Color("ffa762")},
	"staff_mastery": {"name": "引灵心法", "type": "心诀", "family": "staff", "effect": "passive", "stat": "mastery", "bonus": 8,
		"description": "手持法杖时提高伤害，习得时显现青色灵光。", "color": Color("8be3df")},
	"ember_shot": {"name": "燧星弹", "type": "攻诀", "family": "firearm", "effect": "ranged_volley", "style": "tracer",
		"description": "朝瞄准方向射出一道橙金曳光，贯穿直线上的敌人。", "aimed": true, "reach": 12.0, "half_width": 0.37, "damage": 35, "cost": 10, "cooldown": 2.4, "color": Color("ffb15c")},
	"scatter_shot": {"name": "流火散弹", "type": "攻诀", "family": "firearm", "effect": "ranged_volley", "style": "tracer",
		"description": "向前方打出三道扇形火线，同一目标只受一次伤害。", "aimed": true, "spread": 0.22, "reach": 8.0, "half_width": 0.44, "damage": 42, "cost": 17, "cooldown": 5.0, "color": Color("ff9368")},
	"flare_burst": {"name": "焰心爆弹", "type": "攻诀", "family": "firearm", "effect": "ranged_burst", "style": "arc",
		"description": "向瞄准处抛出焰弹，在落点引发爆焰。", "aimed": true, "reach": 12.0, "radius": 2.6, "damage": 60, "cost": 25, "cooldown": 9.0, "color": Color("ff844d")},
	"wisp_orb": {"name": "流萤灵珠", "type": "攻诀", "family": "staff", "effect": "ranged_volley", "style": "orb",
		"description": "沿瞄准方向放出一枚拖着星屑的灵珠。", "aimed": true, "reach": 10.0, "half_width": 0.62, "damage": 38, "cost": 12, "cooldown": 2.8, "color": Color("9bdbff")},
	"staff_bloom": {"name": "花雨回春", "type": "心诀", "family": "staff", "effect": "springwell",
		"description": "在瞄准处播下花雨灵阵，身处阵中每秒回复气血，共四次。", "aimed": true, "reach": 7.0, "radius": 2.1, "heal": 13, "waves": 4, "interval": 1.0, "duration": 4.0, "cost": 22, "cooldown": 12.0, "color": Color("93f4ad")},
	"astral_burst": {"name": "落月星华", "type": "攻诀", "family": "staff", "effect": "ranged_burst", "style": "orb",
		"description": "将月华凝成光球抛向瞄准处，在落点绽开星环。", "aimed": true, "reach": 11.0, "radius": 3.1, "damage": 56, "cost": 24, "cooldown": 8.5, "color": Color("c1abff")},
}

static var SKILLS := CORE_SKILLS.merged(Arts.SKILLS).merged(WeaponArts.SKILLS).merged(AwakeningArts.SKILLS).merged(RANGED_ARTS)
static var PASSIVE_IDS: Array[String] = _collect_passive_ids()
const FORGE_PRIMER := "manual_hearth_draw"
static var READING_MANUALS := Commissions.MANUALS.merged(Chapters.MANUALS).merged({
	FORGE_PRIMER: {"site":"forge","skill":"hearth_draw","description":"炎知衡在炉口画了三道火路。先从余烬引一缕热息，再把它送进冷炉的风眼。学徒在抄本末页留了试炉的邀约。"}
})
static var ITEMS := CORE_ITEMS.merged(Equipment.ITEM_ROWS, true).merged(MANTLES).merged(_wardrobe_item_rows()).merged(_reading_manual_rows())
static var GROUND_ACTORS := Regions.SITES.merged(Waypoints.SITES)
static var _world_region_anchors := _collect_world_region_anchors()

static func teacher_for(id: String) -> String:
	if id=="vine_pull": return "pine_ridge"
	var art: Dictionary = SKILLS[id]
	var family: String = art.get("family", "")
	if family == "firearm":
		return "forge"
	if family == "staff" or art.type in ["心诀", "医诀"]:
		return "forest"
	if family in ["spear", "saber", "flying"] or art.type == "遁诀":
		return "steppe"
	return "home"

static func fill_skill_bar(bar: Array[String]) -> void:
	for i in bar.size():
		if bar[i].is_empty():
			var preferred := STARTER_ARTS[i]
			if preferred in bar:
				for id in STARTER_ARTS:
					if id not in bar:
						preferred = id
						break
			bar[i] = preferred

static func rank_damage_scale(index: int) -> float:
	return 1.0 + float(RANKS[clampi(index, 0, RANKS.size() - 1)].damage) / 100.0

static func skill_level_scale(level: int) -> float:
	return 1.0 + (clampi(level, 1, MAX_SKILL_LEVEL) - 1) * SKILL_LEVEL_BONUS

static func remaining_skill_points(levels: Dictionary, rank: int) -> int:
	var points := STARTING_SKILL_POINTS + rank * SKILL_POINTS_PER_RANK
	for level: int in levels.values():
		points -= roundi((level - 1) * level * 0.5)
	return points

static func normal_skill_levels(raw: Variant, rank: int) -> Dictionary[String, int]:
	var levels: Dictionary[String, int] = {}
	if not raw is Dictionary:
		return levels
	var points := remaining_skill_points(levels, rank)
	for id: String in SKILLS:
		var value: Variant = raw.get(id)
		if not (value is int or value is float) or not is_finite(float(value)) or value < 1:
			continue
		var wanted := int(clampf(float(value), 1.0, MAX_SKILL_LEVEL))
		var level := 1
		while level < wanted and points >= level:
			points -= level
			level += 1
		if level > 1 or id not in STARTER_ARTS:
			levels[id] = level
	return levels

static func change_skill_proficiency(levels: Dictionary, rank: int, id: String, expected: int, invest: bool) -> bool:
	if not SKILLS.has(id) or (id not in STARTER_ARTS and not levels.has(id)) or expected != int(levels.get(id, 1)):
		return false
	if invest:
		if expected >= MAX_SKILL_LEVEL or remaining_skill_points(levels, rank) < expected:
			return false
		levels[id] = expected + 1
	elif expected > 2:
		levels[id] = expected - 1
	elif expected == 2:
		if id in STARTER_ARTS:
			levels.erase(id)
		else:
			levels[id] = 1
	else:
		return false
	return true

static func art_effect_scale(art: Dictionary, level: int, weapon_family: String) -> float:
	var level_scale := skill_level_scale(level)
	if not weapon_family.is_empty() and art.get("family", "") == weapon_family:
		return level_scale * (1.0 + SKILL_FAMILY_BONUS)
	return level_scale

static func combat_damage_scale(rank_index: int, mastery: float) -> float:
	return rank_damage_scale(rank_index) * (1.0 + mastery / 100.0)

static func _collect_passive_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in SKILLS:
		if SKILLS[id].effect == "passive":
			ids.append(id)
	return ids

static func passive_levels(levels: Dictionary) -> Dictionary:
	var active: Dictionary[String, int] = {}
	for id: String in PASSIVE_IDS:
		var level: Variant = levels.get(id, 0)
		if level is int and level >= 1:
			active[id] = mini(level, MAX_SKILL_LEVEL)
	return active

static func passive_bonus(stat: String, levels: Dictionary, weapon_id := "") -> float:
	var total := 0.0
	var held_family: String = Equipment.weapon(weapon_id).family
	for id: String in PASSIVE_IDS:
		var art: Dictionary = SKILLS[id]
		var family: String = art.get("family", "")
		if not levels.has(id) or art.stat != stat or (not family.is_empty() and family != held_family):
			continue
		var bonus := float(art.bonus) * skill_level_scale(int(levels.get(id, 1)))
		total += roundi(bonus) if stat == "health" else bonus
	return total

static func health_cap(rank_index: int, levels: Dictionary) -> int:
	return int(RANKS[clampi(rank_index, 0, RANKS.size() - 1)].health) + int(passive_bonus("health", levels))

static func _reading_manual_rows() -> Dictionary:
	var rows := {}
	for id: String in READING_MANUALS:
		var manual: Dictionary = READING_MANUALS[id]
		rows[id] = ["《%s》秘笈" % SKILLS[manual.skill].name, "秘笈", manual.description]
	return rows

static func atlas_sites() -> Dictionary:
	return CORE_SITES.merged(GROUND_ACTORS).merged(Realms.SITES).merged(Yunling.SITES)

static func realm_chest_landing(fall: Vector3, platform: Rect2) -> Vector3:
	var center := Vector2(TRIAL.x, TRIAL.z)
	var safe := platform.grow(-REALM_CHEST_EDGE_CLEARANCE)
	var foot := Vector2(fall.x, fall.z).clamp(center + safe.position, center + safe.end)
	return Vector3(foot.x, TRIAL.y, foot.y)

static func in_realm_chest_reach(point: Vector3, chest: Vector3) -> bool:
	if not point.is_finite() or not chest.is_finite():
		return false
	var offset := point - chest
	return absf(offset.y) <= REALM_CHEST_HEIGHT_REACH \
		and Vector2(offset.x, offset.z).length_squared() <= REALM_CHEST_REACH * REALM_CHEST_REACH

static func realm_rule_title(rule: String) -> String:
	return str(OATHS.get(rule, {}).get("title", "常规"))

const Frontier := preload("res://games/cultivation/cultivation_frontier.gd")

static func site(id: String) -> Dictionary:
	if id.begins_with(Frontier.PREFIX):
		return Frontier.by_id(id)
	if CORE_SITES.has(id):
		return CORE_SITES[id]
	if GROUND_ACTORS.has(id):
		return GROUND_ACTORS[id]
	return Realms.SITES.get(id, Yunling.SITES.get(id, {}))

static func _wardrobe_item_rows() -> Dictionary:
	var rows := {}
	for id: String in Wardrobe.ITEMS:
		var item: Dictionary = Wardrobe.ITEMS[id]
		rows[id] = [item.title, Wardrobe.SLOT_NAMES[item.slot], item.description]
	return rows

static func waypoint_links(site_id: String) -> Array[String]:
	var destinations: Array[String] = []
	for edge in Waypoints.routes() + Yunling.LINKS:
		if site_id == edge[0]:
			destinations.append(edge[1])
		elif site_id == edge[1]:
			destinations.append(edge[0])
	return destinations

static func city_gate_point(city_id: String) -> Vector2:
	var city: Dictionary = Cities.SITES[city_id]
	var site: Dictionary = CORE_SITES.home if city_id == "home" else GROUND_ACTORS[city_id]
	return site.point + city.offset

static func world_region_at(point: Vector2, previous := "", crossing_margin := 0.0) -> String:
	if not point.is_finite():
		return ""
	if point.y < -90.0 and Yunling.floor_at(point) > -6.75:
		return "云岭"
	var closest := ""
	var distance := INF
	var previous_distance := INF
	for region: String in _world_region_anchors:
		for anchor: Vector2 in _world_region_anchors[region]:
			var squared := point.distance_squared_to(anchor)
			if squared < distance:
				closest = region
				distance = squared
			if region == previous:
				previous_distance = minf(previous_distance, squared)
	if not closest.is_empty() and closest != previous and sqrt(previous_distance) <= sqrt(distance) + crossing_margin:
		return previous
	return closest

static func _collect_world_region_anchors() -> Dictionary[String, PackedVector2Array]:
	var anchors: Dictionary[String, PackedVector2Array] = {}
	for region: String in WORLD_REGIONS:
		anchors[region] = PackedVector2Array()
	for id: String in GROUND_ACTORS:
		var site: Dictionary = GROUND_ACTORS[id]
		var region: String = site.get("region", Waypoints.ESTABLISHED.get(id, {}).get("region", ""))
		if anchors.has(region):
			anchors[region].append(site.point)
	for id: String in Cities.SITES:
		anchors[Cities.SITES[id].region].append(city_gate_point(id))
	anchors["青岚"].append(CORE_SITES.herbs.point)
	return anchors

static func nearest_city(point: Vector2, radius := INF) -> String:
	var nearest := ""
	var closest := radius * radius
	for id: String in Cities.SITES:
		var distance := point.distance_squared_to(city_gate_point(id))
		if distance < closest:
			nearest = id
			closest = distance
	return nearest

static func city_surroundings(city_id: String) -> Array[String]:
	var sites := atlas_sites()
	var point: Vector2 = sites[city_id].point
	var linked := waypoint_links(city_id)
	var nearby: Array[String] = []
	for id: String in sites:
		if id != city_id and id not in linked and point.distance_squared_to(sites[id].point) <= 36.0 * 36.0:
			nearby.append(id)
	nearby.sort_custom(func(a: String, b: String) -> bool:
		return point.distance_squared_to(sites[a].point) < point.distance_squared_to(sites[b].point))
	nearby.resize(mini(nearby.size(), 3))
	return nearby

static func first_clear_weapon(realm_id: String) -> String:
	var index := WEAPON_REWARD_REALMS.find(realm_id)
	return "" if index < 0 else Equipment.REWARD_WEAPONS[index]

static func slot_label(index: int) -> String:
	return OS.get_keycode_string(SKILL_KEYS[index])
