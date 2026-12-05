extends RefCounted
## The northwest sheet keeps the original coordinate system and all existing saves.
const Landform := preload("res://games/cultivation/cultivation_landform.gd")
const Waterworks := preload("res://games/cultivation/cultivation_waterworks.gd")
const Ridge := preload("res://games/cultivation/cultivation_pine_ridge.gd")
const Huawu := preload("res://games/cultivation/cultivation_huawu.gd")
const CELL := Vector2(324, 428)
const BOUNDS := Rect2(Vector2(-162, -320), CELL * 10)
const CHUNK := CELL / 4.0
const STEPS := 16
const GRID := CHUNK / STEPS
const PREFIX := "frontier_"
const PROVINCES := ["青岚", "杏雨", "镜湖", "丹枫", "石泉", "云岫", "赤霞", "霜华", "幽篁", "苍冥"]
const ROOTS := ["望舒", "鹤栖", "松烟", "星渡", "栖霞", "临渊", "回风", "听雪", "落照", "照夜"]
const KINDS := ["村落", "城镇", "秘境", "魔域"]
const SUFFIXES := [["溪村", "花坞", "竹寨"], ["古城", "水镇", "山城"], ["洞天", "地宫", "秘窟"], ["魔渊", "幽狱", "煞谷"]]
const PALETTE := [Color("98bc65"), Color("90af70"), Color("7eaa95"), Color("91849d")]
const CREATURES := ["山狼", "灵鹿", "雾鹤", "岩蛇"]
const SPECIES := ["wolf", "stag", "crane", "serpent"]
const TIER_ART := ["", "", "grove", "tide", "thunder", "loom", "kiln"]
const REALM_THEMES := [["grove","sand"], ["grove","tide"], ["sand","tide","thunder"],
	["thunder","mirror","tide"], ["mirror","loom","thunder"], ["kiln","loom","mirror"]]
const ART_NAMES := ["", "扑击", "藤环", "分潮", "落雷", "织阵", "炉火"]
static var _sites := {}

static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(((p - BOUNDS.position) / CELL).floor()).clamp(Vector2i.ZERO, Vector2i(9, 9))

static func exterior(p: Vector2) -> bool:
	return p.is_finite() and BOUNDS.has_point(p) and cell_at(p) != Vector2i.ZERO

static func limit(p: Vector2, inset: float) -> Vector2:
	return p.clamp(BOUNDS.position + Vector2.ONE * inset, BOUNDS.end - Vector2.ONE * maxf(0.05, inset))

static func id_for(c: Vector2i) -> String:
	return PREFIX + str(c.y * 10 + c.x)

static func by_id(id: String) -> Dictionary:
	if not id.begins_with(PREFIX):
		return {}
	var number := id.trim_prefix(PREFIX)
	if not number.is_valid_int() or str(number.to_int()) != number or number.to_int() not in range(1, 100):
		return {}
	var n := number.to_int()
	return site(Vector2i(n % 10, floori(n / 10.0)))

static func site(c: Vector2i) -> Dictionary:
	if _sites.has(c):
		return _sites[c]
	var kind: int = [0, 0, 2, 1, 3, 2, 1][posmod(c.x + 3 * c.y, 7)]
	var level := clampi(1 + floori((c.x + c.y) / 3.0), 1, 6)
	var point := BOUNDS.position + (Vector2(c) + Vector2(0.5, 0.5)) * CELL
	var title := str(ROOTS[c.x]) + str(SUFFIXES[kind][posmod(c.x + c.y, 3)])
	var id := id_for(c)
	if c == Vector2i.ZERO:
		title = "萝莉宗"
		id = "home"
	var themes: Array = REALM_THEMES[level-1]
	var theme: String = themes[posmod(c.x+2*c.y+kind,themes.size())]
	var record := {"id": id, "title": title, "province": PROVINCES[c.y], "kind": kind, "level": level,
		"point": point, "camp": point + Vector2(44, 19), "camps": [point + Vector2(44,19), point + Vector2(-73,68), point + Vector2(67,-96)], "color": PALETTE[kind],
		"skin": theme}
	_sites[c] = record
	return record

static func raw_height(p: Vector2) -> float:
	var location := site(cell_at(p))
	var h := 8.0 + 3.6 * sin(p.x * 0.012 + p.y * 0.008) + 2.6 * cos(p.y * 0.022)
	var hills := pow(0.5 + 0.5 * sin(p.x * 0.023 + sin(p.y * 0.018)), 2.0)
	var center: Vector2 = location.point
	var roads := minf(absf(p.x - center.x), absf(p.y - center.y))
	var relief := smoothstep(8, 55, roads) * smoothstep(23, 75, center.distance_to(p))
	h += relief * (16.0 + 16.0 * sin(p.y * 0.016 + p.x * 0.008)) * hills
	# Town lots, task roads and authored waterways keep their walkable approaches.
	var wild := smoothstep(58, 89, center.distance_to(p))
	if wild > 0.0:
		wild *= smoothstep(7, 32, road_distance(p, location))
		h += wild * Landform.relief(p.x, p.y)
	# Flatten the plaza and combat ground locally while keeping ridges between roads.
	h = lerpf(8.0, h, smoothstep(25, 58, center.distance_to(p)))
	var camp: Vector2 = location.camp
	h = lerpf(8.0, h, smoothstep(13, 28, camp.distance_to(p)))
	var lake := pond_shape(location)
	var shore := ((p - Vector2(lake.x,lake.y)) / Vector2(lake.z,lake.w)).length()
	h = lerpf(-4.7, h, smoothstep(0.54,1.22,shore))
	if absf(p.x-Huawu.CROSSING.x)<46 and absf(p.y-Huawu.CROSSING.y)<88:
		h = Huawu.channel(p,h)
	h = Ridge.terrain(p,h)
	if p.distance_squared_to(Waterworks.POND)<115: h=Waterworks.seep(p,h)
	var coast := Vector2(maxf(0, p.x - 162.0), maxf(0, p.y - 108.0)).length()
	return lerpf(-2.8, h, smoothstep(0, 32, coast))

static func height(p: Vector2) -> float:
	var grid := (p - BOUNDS.position) / GRID
	var i := grid.floor()
	var t := grid - i
	var a := BOUNDS.position + i * GRID
	var b := raw_height(a + Vector2(GRID.x, 0))
	var c := raw_height(a + Vector2(0, GRID.y))
	if t.x + t.y <= 1.0:
		var h := raw_height(a)
		return h + (b - h) * t.x + (c - h) * t.y
	var d := raw_height(a + GRID)
	return d + (b - d) * (1.0 - t.y) + (c - d) * (1.0 - t.x)

static func pond_shape(region: Dictionary) -> Vector4:
	var center: Vector2 = region.point
	var size_factor := 1.45 if int(region.kind) == 1 else 1.0
	return Vector4(center.x - 47, center.y - 33, 29 * size_factor, 15 * size_factor)

static func road_curve(distance: float, span: float) -> float:
	var phase := TAU * distance / span
	return 13.0 * sin(phase) * (1.0 - cos(phase))

static func road_distance(p: Vector2, location: Dictionary) -> float:
	var center: Vector2 = location.point
	var offset := p - center
	var crossing := minf(absf(offset.x - road_curve(offset.y, CELL.y)), absf(offset.y - road_curve(offset.x, CELL.x)))
	return minf(Ridge.trail(p),minf(crossing, p.distance_to(Geometry2D.get_closest_point_to_segment(p, center, location.camp))))

static func floor_level(realm: String) -> int:
	var region := by_id(realm)
	return int(region.level) if not region.is_empty() else 1

static func hit_damage(base: int, enemy_level: int, hero_level: int) -> int:
	var gap := maxi(0, enemy_level - hero_level)
	return roundi(base * (1.0 + 0.12 * (enemy_level - 1)) * pow(1.0 + 0.55 * gap, 1.45))
