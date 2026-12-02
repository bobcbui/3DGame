extends RefCounted

## Ground stations and two-enemy patrol camps. Camp numbers follow source order.

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")

const STATIONS: Array[String] = [
	"snow", "way_snow_inn", "steppe", "way_horse", "pine_town",
	"way_gorge", "ferry", "way_start", "forest", "home",
	"way_east", "marsh", "forge", "way_bamboo", "way_south",
]

const RUBBINGS: Array[String] = [
	"way_beacon", "way_stone_gate", "way_north_pass", "way_bell", "way_pine_grove",
	"way_plank", "way_sword", "archive", "way_orchard", "way_marsh",
	"way_kiln", "way_cliff", "way_pond", "way_reed", "tea",
	"way_watch",
]

const RUBBING_NOTES := {
	"way_beacon": "烽台内壁记着停烽那年。瞭望人拆去火盆，只留一盏蓝灯，好让大雪封山时迟归的人认出石脊。",
	"way_stone_gate": "守关人撤走前在门碑上补刻小字，嘱咐后人用倒墙留下的碎石先补山路，再砌新屋。",
	"way_north_pass": "隘口石背刻有一串深浅不齐的蹄印。牧人每过一次沙岭，便照领头马的旧蹄印再凿深一分。",
	"way_bell": "灯座下刻着历任值夜僧的名字。末尾一行小字嘱咐值夜人留半盏松油，等最后一位过岭人。",
	"way_pine_grove": "护林人在木栏内侧刻下初霜的日子，说到了这天只采旧叶。嫩芽留到雪后，好让青角鹿回来认路。",
	"way_plank": "第三根栈梁的侧面有一长两短三道凿痕。架梁人选中了这根梁，人站上去，伸手就够得到崖间的换木绳。",
	"way_sword": "池沿的水纹各有一道缺口。磨刀人临走前把当天的水位刻在缺口旁，渐渐记全了青峡一整年的涨落。",
	"archive": "最矮的石碑原先卧在回钟渡旧码头。搬上坡时，人们保留了碑侧那排系缆磨出来的浅沟，给后来的渡人辨认。",
	"way_orchard": "梅园的矮竹圈旁搁着一块旧树牌。背面写着，霜后第一篮梅分给修堤人，篮底垫一把晒干的药草。",
	"way_marsh": "洲边界桩画着一只单脚立水的鹭。桩底的刻痕记着步数，沿鹭足所指走到退潮露出的白石，脚下便是硬地。",
	"way_kiln": "一块赤釉窑砖背后记着最后一次开窑的时辰。烧窑人把每只裂碗的缘由也刻进砖里，好让学徒分清火候。",
	"way_cliff": "靠里的一根路桩还留着最初的双菱刻痕。下面是旧路工的小字，头一个菱尖朝日落，后一个朝进山的路。",
	"way_pond": "旧磬架上题着「晨声送早起」。面池的一侧另刻半句「暮声送未归」，船人过水时正望得见。",
	"way_reed": "篱匠把削竹年月刻在篱脚，又在老竹上留下记号。后来人拆下旧篱时，便知道下一轮该择哪一年的竹枝补上。",
	"tea": "茶棚的公用茶盘背面排着七个杯印。最浅的一个旁边留了小字，说这只杯专给进门时肩上还有雨的人。",
	"way_watch": "朝水的廊柱上刻着历年最高的潮线。最高那一道旁边有个小窗形记号，记的是那年守楼人从二层窗户接过渔船的缆绳。",
}

enum CampSpecies { HUMAN, WOLF, CRANE, STAG, SERPENT }
const CAMP_SPECIES := ["human", "wolf", "crane", "stag", "serpent"]

# Each row gives the ground center, nearby landmark, enemy name, species, and original region.
# Keep the order stable so saved bounty targets continue to identify the same camp.
const CAMP_LAYOUT := [
	[Vector2(-25, 0), "西桥南坡", "霜尾狼", CampSpecies.WOLF, 4],
	[Vector2(-13, -28), "回钟河北", "水路劫客", CampSpecies.HUMAN, 4],
	[Vector2(-19, -47), "霜阶关", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-60, -56), "霜烽台", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-9, -62), "寄霜驿", "霜岭劫匪", CampSpecies.HUMAN, 0],
	[Vector2(-66, -33), "玄砾关", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(35, 5), "风纛原", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(14, -56), "骁风牧场", "风原马贼", CampSpecies.HUMAN, 1],
	[Vector2(39, -51), "枕沙隘", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(-37, 36), "松岫镇", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(63, -64), "松灯寺", "松林刀客", CampSpecies.HUMAN, 2],
	[Vector2(48, -28), "鹿栖林", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(-49, -2), "弦崖城", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(17, -13), "镜汀渡", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-70, -14), "盘云栈", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-23, 16), "藏刃池", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-33, -17), "青篁村", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(4, -12), "青岚山门", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(24, 30), "晚梅坞", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(60, 12), "铜浪城", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(63, -30), "青鹭洲", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(31, -28), "芦灯驿", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(-40, 28), "赤砂坊", "赤岩盗匪", CampSpecies.HUMAN, 6],
	[Vector2(-61, 46), "赤釉旧窑", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-42, 70), "返照关", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(4, 73), "竹烟镇", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(-10, 63), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(22, 59), "针竹坞", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(58, 60), "海桐圩", "茶山盗匪", CampSpecies.HUMAN, 8],
	[Vector2(23, 50), "听雨坪", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(72, 62), "听潮楼", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(-41, -54), "霜阶关", "霜岭劫匪", CampSpecies.HUMAN, 0],
	[Vector2(-56, -63), "霜烽台", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-38, -42), "霜阶关", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-46, -34), "玄砾关", "霜岭劫匪", CampSpecies.HUMAN, 0],
	[Vector2(-25, -53), "霜阶关", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-17, -62), "寄霜驿", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-17, -70), "寄霜驿", "霜岭劫匪", CampSpecies.HUMAN, 0],
	[Vector2(0, -56), "寄霜驿", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(8, -43), "芦灯驿", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(16, -25), "芦灯驿", "风原马贼", CampSpecies.HUMAN, 1],
	[Vector2(24, -9), "镜汀渡", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(28, 9), "风纛原", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(30, -15), "镜汀渡", "风原马贼", CampSpecies.HUMAN, 1],
	[Vector2(23, -50), "芦灯驿", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(38, -7), "镜汀渡", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(36, -37), "芦灯驿", "风原马贼", CampSpecies.HUMAN, 1],
	[Vector2(47, -54), "枕沙隘", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(50, -46), "枕沙隘", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(54, -38), "鹿栖林", "松林刀客", CampSpecies.HUMAN, 2],
	[Vector2(23, -1), "镜汀渡", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(-8, 21), "叠碑坡", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(10, -6), "青岚山门", "松林刀客", CampSpecies.HUMAN, 2],
	[Vector2(42, -43), "芦灯驿", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(-62, -26), "玄砾关", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-63, -18), "盘云栈", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-54, -16), "弦崖城", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-4, -13), "回钟渡", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(8, 4), "青岚山门", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-27, 8), "藏刃池", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-48, -10), "弦崖城", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-42, -17), "青篁村", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-41, -2), "青篁村", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-33, -3), "青篁村", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(-14, -3), "回钟渡", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(-2, 2), "青岚山门", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(-25, -61), "寄霜驿", "雪岭玄狼", CampSpecies.WOLF, 0],
	[Vector2(-37, -34), "霜阶关", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-48, -23), "玄砾关", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(33, -45), "芦灯驿", "风原赤翎鹤", CampSpecies.CRANE, 1],
	[Vector2(24, -42), "芦灯驿", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(8, -27), "芦灯驿", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(8, -19), "青岚山门", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(-38, -10), "青篁村", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(7, 12), "青岚山门", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(-2, -21), "回钟渡", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(0, -29), "回钟渡", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(23, -20), "镜汀渡", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(44, -13), "镜汀渡", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(56, -22), "鹿栖林", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(63, -18), "青鹭洲", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(48, -20), "鹿栖林", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(40, -30), "芦灯驿", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(24, -32), "芦灯驿", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(40, -20), "镜汀渡", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(59, -7), "铜浪城", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(20, 23), "晚梅坞", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(28, 20), "风纛原", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(35, 13), "风纛原", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(43, 13), "风纛原", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(50, 9), "铜浪城", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(57, 4), "铜浪城", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(-40, 20), "赤砂坊", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(-31, 15), "赤砂坊", "松林青角鹿", CampSpecies.STAG, 2],
	[Vector2(-12, 5), "藏刃池", "松林刀客", CampSpecies.HUMAN, 2],
	[Vector2(7, -35), "芦灯驿", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(16, -33), "芦灯驿", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(16, 3), "青岚山门", "峡路劫匪", CampSpecies.HUMAN, 3],
	[Vector2(-8, 13), "藏刃池", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-28, 32), "赤砂坊", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-50, 44), "松岫镇", "赤岩盗匪", CampSpecies.HUMAN, 6],
	[Vector2(-58, 36), "松岫镇", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-48, 27), "松岫镇", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-36, 44), "松岫镇", "赤岩盗匪", CampSpecies.HUMAN, 6],
	[Vector2(-43, 54), "返照关", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-42, 62), "返照关", "丹崖鸣雷鹤", CampSpecies.CRANE, 6],
	[Vector2(-34, 63), "返照关", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(-26, 63), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(-18, 64), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(-11, 71), "竹烟镇", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(-15, 17), "藏刃池", "青峡石牙狼", CampSpecies.WOLF, 3],
	[Vector2(-13, 28), "叠碑坡", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(-7, 34), "叠碑坡", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(-14, 50), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(7, 32), "晚梅坞", "回湾青蛟", CampSpecies.SERPENT, 4],
	[Vector2(1, 38), "叠碑坡", "渡口流寇", CampSpecies.HUMAN, 4],
	[Vector2(-4, 45), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(-20, 56), "汀月院", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(-1, 54), "汀月院", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(1, 62), "竹烟镇", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(8, 66), "针竹坞", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(12, 73), "针竹坞", "竹径劫客", CampSpecies.HUMAN, 7],
	[Vector2(26, 66), "针竹坞", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(14, 59), "针竹坞", "竹潇灵角鹿", CampSpecies.STAG, 7],
	[Vector2(8, 53), "听雨坪", "茶山盗匪", CampSpecies.HUMAN, 8],
	[Vector2(8, 45), "听雨坪", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(30, 44), "听雨坪", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(45, 46), "海桐圩", "茶山盗匪", CampSpecies.HUMAN, 8],
	[Vector2(66, 56), "海桐圩", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(65, 66), "听潮楼", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(70, 17), "铜浪城", "潮滩劫客", CampSpecies.HUMAN, 5],
	[Vector2(59, 22), "铜浪城", "潮滩花脊蛟", CampSpecies.SERPENT, 5],
	[Vector2(63, 31), "海桐圩", "茶山铁背狼", CampSpecies.WOLF, 8],
	[Vector2(60, 39), "海桐圩", "茶山盗匪", CampSpecies.HUMAN, 8],
	[Vector2(61, 47), "海桐圩", "茶山铁背狼", CampSpecies.WOLF, 8],
]

const REGION_HUMAN_BEHAVIORS := ["frost", "sand", "bell", "mirror", "frost", "tide", "kiln", "grove", "loom"]
const REGION_OUTFIT_COLORS := ["#667f8a", "#8b7354", "#5b735f", "#607976", "#68796d", "#5b7e89", "#835b4b", "#657964", "#6d6079"]
const BEAST_BEHAVIORS := {"wolf": "road_wolf", "crane": "thunder", "stag": "grove", "serpent": "tide"}
const ENEMY_OFFSETS := [Vector3(-1, 0, -1), Vector3(1, 0, 1)]

static var CAMPS: Dictionary = _build_camps()

static func nearest_camp(point: Vector2) -> String:
	var nearest := ""
	var distance := INF
	for id: String in CAMPS:
		var candidate := point.distance_squared_to(CAMPS[id].point)
		if candidate < distance:
			nearest = id
			distance = candidate
	return nearest

static func rubbing_note(id: String) -> String:
	return RUBBING_NOTES.get(id, "")

static func _build_camps() -> Dictionary:
	var camps := {}
	for index in CAMP_LAYOUT.size():
		var row: Array = CAMP_LAYOUT[index]
		var id := "station_camp_%02d" % (index + 1)
		var species: String = CAMP_SPECIES[row[3]]
		var region: int = row[4]
		var human := species == "human"
		var behavior: String = REGION_HUMAN_BEHAVIORS[region] if human else BEAST_BEHAVIORS[species]
		var enemies: Array[Dictionary] = []
		for slot in ENEMY_OFFSETS.size():
			var display_name: String = row[2]
			var enemy := {
				"offset": ENEMY_OFFSETS[slot], "guardian": false, "display_name": display_name,
				"health": 50 + region * 2 + slot * 5, "behavior": behavior, "species": species,
			}
			if human:
				enemy["appearance"] = {"name": display_name, "outfit_color": REGION_OUTFIT_COLORS[region]}
			enemies.append(enemy)
		camps[id] = {
			"title": "%s · %s" % [row[1], row[2]], "point": _camp_ground(row[0]),
			"kind": species, "species": species, "enemies": enemies,
		}
	return camps

static func _camp_ground(point: Vector2) -> Vector2:
	var center := Journey.river_center(point.x)
	var side := Journey.river_side(point)
	var clearance := Journey.river_half_width(point.x) + 3.45
	for bridge: Dictionary in Journey.BRIDGES:
		if absf(point.x - float(bridge.x)) < 2.7:
			var approach := Journey.bridge_approach(bridge, side)
			clearance = maxf(clearance, absf(approach.y - center) + 2.4)
	var distance := absf(point.y - center)
	if distance < clearance:
		point.y = center + (clearance + distance * 0.28) * side
	return point
