extends RefCounted

const TITLE := "萝莉宗"
const GROUNDS := Rect2(-106, -242, 64, 48)
const COURT := Vector2(-63, -216)
const BUILDING_GROUND := Rect2(-103, -238, 21, 18)
const OLD_GROUNDS := Rect2(-12, -10, 28, 28)
const RECEPTION := COURT + Vector2(2.2, 4.2)
const START := COURT + Vector2(0.35, 1.0)
const TAILOR := COURT + Vector2(-5.4, 6.6)
const PHARMACIST := Vector2(-65.7,-220.4)
const SPRING := preload("res://games/cultivation/assets/sect_spring.json")
static var SPRING_HERB := Vector2(SPRING.data.herb_bank[0], SPRING.data.herb_bank[1])
const POUCHES := ["herb_lilac", "herb_mugwort"]

static func herb_directions(point: Vector2) -> String:
	if point.distance_to(SPRING_HERB) < 11.0:
		return "瀑口东岸，找湿岩前的三枝银白花穗"
	if Rect2(-106,-192,86,84).has_point(point):
		return "从雪脊沿融雪溪下行，前往瀑口"
	if point.distance_to(COURT) < 15.0:
		return "从庭院往荷池走，沿东岸上坡去瀑口"
	return "沿映泉潭东岸上坡，循水声去瀑口" if point.distance_to(COURT)<36.0 else "先到萝莉宗西侧的映泉潭，再沿东岸去瀑口"

const HERB_ORE_REWARD := 3
enum Herb { OFFER, SEARCH, GATHERED, COMPLETE }
const HERB_HINTS := ["到萝莉宗庭院找药师青蘅。","沿融雪溪下行，在瀑布顶端的东岸寻找银白花穗，靠近按 F 采摘。","把凝露穗带回宗门，交给药师青蘅。","凝露穗已入药，淬炼材料已领取。"]
const SASH := "sect_blossom"
enum Welcome { ARRIVAL, VISITING, RETURNED }
enum Tailoring { OFFER, ACCEPTED, FITTED, REWARDED }

static func contains(point: Vector3) -> bool:
	return GROUNDS.has_point(Vector2(point.x, point.z))

