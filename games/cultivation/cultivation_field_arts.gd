extends RefCounted

const STEP_METERS := 0.035
const FORMS := {
	"": {"title": "原式", "radius": 115.0 * STEP_METERS, "multiplier": 1.0, "tint": Color("ffdb8a")},
	"focus": {"title": "聚星", "radius": 60.0 * STEP_METERS, "multiplier": 1.45, "tint": Color("ffc18f")},
	"shower": {"title": "星雨", "radius": 180.0 * STEP_METERS, "multiplier": 0.86, "tint": Color("c2b7ff")},
}
const STARFALL := {
	"name": "星陨法阵", "type": "攻诀", "aliases": "坠星阵 星阵 聚星 星雨 变式",
	"description": "在镜头前方布阵。预告 0.55 秒后降下三轮星陨，每轮基础伤害 34，间隔 0.52 秒。可在术法页切换原式、聚星和星雨。",
	"cost": 29, "cooldown": 12.0, "color": Color("ffdb8a"), "effect": "starfall", "reach": 450.0 * STEP_METERS,
	"radius": 115.0 * STEP_METERS, "damage": 34, "delay": 0.55, "interval": 0.52, "waves": 3,
}
const TIDE_ECHO := {
	"name": "双潮归墟", "type": "攻诀", "aliases": "水阵 潮水阵 潮阵 引爆",
	"description": "在镜头前方唤起两轮潮水，每轮基础伤害 30，间隔 0.55 秒。水阵保留 5 秒，可用走雷符引爆。持潮剑可获得法器加成。",
	"cost": 26, "cooldown": 11.0, "color": Color("70dcc9"), "effect": "tide_pool", "family": "tide",
	"reach": 340.0 * STEP_METERS, "radius": 96.0 * STEP_METERS, "damage": 30, "interval": 0.55, "duration": 5.0,
	"waves": 2,
}
const PRACTICE_TIDE_WEAPON := "falling_tide"
const TIDE_RUNES := {
	"": {"title": "原式", "radius_scale": 1.0, "interval": 0.55, "duration": 5.0,
		"description": "水阵保留 5 秒，第二轮潮水在 0.55 秒后落下。"},
	"returning": {"title": "回潮", "radius_scale": 1.0, "interval": 0.55, "duration": 7.0,
		"description": "水阵保留 7 秒，第二轮潮水仍在 0.55 秒后落下。"},
	"stacked": {"title": "叠浪", "radius_scale": 0.75, "interval": 0.26, "duration": 5.0,
		"description": "水阵半径缩为原式的 75%，第二轮潮水提前至 0.26 秒，水阵保留 5 秒。"},
}

static func normalized_form(raw: Variant) -> String:
	return raw if raw is String and FORMS.has(raw) else ""

static func normalized_tide_rune(raw: Variant) -> String:
	return raw if raw is String and TIDE_RUNES.has(raw) else ""

static func aimed_point(origin: Vector3, facing: float, requested: Vector3, reach: float) -> Vector2:
	var from := Vector2(origin.x, origin.z)
	var forward := Vector2(sin(facing), cos(facing))
	var offset := forward * minf(4.0, reach)
	if requested.is_finite():
		offset = Vector2(clampf(requested.x, -1000.0, 1000.0), clampf(requested.z, -1000.0, 1000.0)) - from
	return from + offset.limit_length(reach)

static func deck_surface(point: Vector2, origin: Vector3, bounds: Rect2) -> Vector3:
	var corner := Vector2(origin.x, origin.z)
	var safe := bounds.grow(-0.18)
	var flat := point.clamp(corner + safe.position, corner + safe.end)
	return Vector3(flat.x, origin.y, flat.y)
