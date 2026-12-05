extends RefCounted
## The nine principal settlements and their separate travel and practice entrances.

const Regions := preload("res://games/cultivation/cultivation_regions.gd")
const Waypoints := preload("res://games/cultivation/cultivation_waypoints.gd")
const PRACTICE_REACH := 82.0 * 0.018
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const _HOME_PRACTICE_POINT := Sect.COURT + Vector2(-7.5, -3.3)
# Leave a separate approach from the city gate, town fixtures and patrol camp.
const _PRACTICE_OFFSETS := {
	"snow": Vector2(1.6, 6.3),
	"steppe": Vector2(1.1, 6.4),
	"pine_town": Vector2(5.0, 4.2),
	"way_gorge": Vector2(-6.2, 0.60),
	"way_east": Vector2(6.5, 0.0),
	"forge": Vector2(5.5, 0.40),
	"way_bamboo": Vector2(-1.1, 6.4),
	"way_south": Vector2(-5.9, 2.6),
}

const SITES := {
	"home": {
		"offset": Vector2(7.1, 3.8), "region": "云岭", "tint": Color("cbe1b0"),
		"summary": "萝莉宗坐落在云岭主峰。东侧的传法堂和织衣阁依坡而建，西侧营建坪临着映泉潭，隔水可望见雪峰。",
		"features": ["找桃枝熟悉宗门，向许照请教术法，去织衣阁找绮罗试衣", "沿北脊去摘星峰，南脊通往松涛峰。山门外的盘山路可下至栖云台"],
	},
	"snow": {
		"offset": Vector2(-6.5, 3.7), "region": "霜岭", "tint": Color("c2e3ed"),
		"summary": "关前双石柱立在冷风里，离开关口的灯牌便能认出几条北地驿路。",
		"features": ["找霍雪声接取或结算剿敌悬赏", "霜烽台可问路，玄砾关可拓印题记"],
	},
	"steppe": {
		"offset": Vector2(-6.6, 5.6), "region": "雁原", "tint": Color("dad1ef"),
		"summary": "长旗立在平缓的草坡上。朝场边靶架走，很容易找到练功场的巡路人。",
		"features": ["找贺从野进入风纛练功场", "三座木靶可练习普攻、术法和法器切换"],
	},
	"pine_town": {
		"offset": Vector2(-6.0, 4.2), "region": "松海", "tint": Color("cbd6a9"),
		"summary": "松荫下面是一排药匣，店前的石板通往试法台，西面驿路沿缓坡下行。",
		"features": ["向骆松庭买常备丹药，或演练狼王火印", "松岫劫营结算可送回顾燧，或为药铺补入新货"],
	},
	"way_gorge": {
		"offset": Vector2(1.7, 7.2), "region": "青峡", "tint": Color("c6d7a1"),
		"summary": "进城先见宽巷和石凳，负重的行旅可以歇脚，再循路标进峡。",
		"features": ["找陶步崖休息，恢复气血、灵力和体力", "驿路可去盘云栈和镜汀渡"],
	},
	"way_east": {
		"offset": Vector2(5.8, 4.6), "region": "潮浦", "tint": Color("b5dce3"),
		"summary": "潮气从城口入巷，缆桩旁的铺檐能看清通向驿站和圩市的岔路。",
		"features": ["找武横槎在铺檐下休息", "驿路可去芦灯驿交付驿信，也可往晚梅坞采药"],
	},
	"forge": {
		"offset": Vector2(6.8, 4.8), "region": "赤岩", "tint": Color("efbc92"),
		"summary": "坊里的炉门震响，赤釉砖在石路旁泛光。带一份纸墨，可沿驿路去旧窑看题记。",
		"features": ["向炎知衡查看炼器坊法器货单", "赤釉旧窑可拓印，返照关可问路"],
	},
	"way_bamboo": {
		"offset": Vector2(3.5, 7.0), "region": "竹潇", "tint": Color("b7db9c"),
		"summary": "竹棚的阴影横过街口，一侧驿路通向院落，另一侧走到疏竹篱边。",
		"features": ["找简筠在竹棚歇脚", "到汀月院拓印题记，或到针竹坞采集篁叶"],
	},
	"way_south": {
		"offset": Vector2(6.4, 3.9), "region": "烟茶", "tint": Color("c4dfb8"),
		"summary": "疏林给圩市遮阴，南去的驿路逐渐开阔，过坡便能望见听潮楼。",
		"features": ["找黎潮生在圩市歇脚", "驿路连着听雨坪和可拓印的听潮楼"],
	},
}

static func practice_point(id: String) -> Vector2:
	if not SITES.has(id):
		return Vector2.INF
	if id == "home":
		return _HOME_PRACTICE_POINT
	var site: Dictionary = Regions.SITES.get(id, {})
	if site.is_empty():
		site = Waypoints.SITES[id]
	return Vector2(site.point) + Vector2(_PRACTICE_OFFSETS[id])

static func practice_city_at(point: Vector2, radius := PRACTICE_REACH) -> String:
	var best := radius * radius
	var closest := ""
	for id: String in SITES:
		var distance := point.distance_squared_to(practice_point(id))
		if distance <= best:
			closest = id
			best = distance
	return closest
