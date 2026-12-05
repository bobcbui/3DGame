extends RefCounted
## Survey of the ridge west of Xingdu. Both approaches join at the felling camp.
const FORK := Vector2(930,-101)
const MILL := Vector2(840,-99)
const FALL := Vector2(850,-80)
const BRIDGE_A := Vector2(894,-76)
const BRIDGE_B := Vector2(870,-76)
const LOOKOUT := Vector2(882,-76)
const WALL := Vector2(865,-109)
const OUTCROP := Vector2(883,-89)
const DEN := Vector2(872,-100)
const LADDER := Vector2(919,-86)
const CART := Vector2(846,-95)
const LOW := [FORK,Vector2(906,-96),Vector2(892,-90),DEN,Vector2(858,-90),MILL]
const HIGH := [FORK,Vector2(918,-91),Vector2(904,-78),BRIDGE_A,BRIDGE_B,Vector2(860,-72),Vector2(848,-85),MILL]
const SHORT := [MILL,Vector2(853,-109),WALL,Vector2(884,-110),Vector2(911,-108),FORK]
const MARKS := {"fork":[FORK,"断松岭双峰"],"mill":[MILL,"守林伐木场"],"falls":[FALL,"松涛瀑"],"bridge":[LOOKOUT,"山腰锁链桥"],"wall":[WALL,"风化矿壁"],"ladder":[LADDER,"旧巡林台"]}
const FLAGS := ["fork","mill","falls","bridge","wall","ladder","crossed","breached","mined","outcrop","cart_saved","lowered","hat","terrace","walkway"]
const LOCAL := Rect2(804,-161,144,111)
const HAT := "pine_bamboo_hat"

static func distance_to_path(p: Vector2, route: Array) -> float:
	var best := INF
	for i in range(1,route.size()):
		best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,route[i-1],route[i])))
	return sqrt(best)

static func terrain(p: Vector2, base: float) -> float:
	if not LOCAL.has_point(p): return base
	var valley := 8.1+.4*sin(p.x*.09)
	var h := valley
	for peak: Vector2 in [Vector2(849,-136),Vector2(825,-128)]:
		var d:=p-peak
		var r:=(d/Vector2(23,22)).length()
		var flank:=1-smoothstep(.18,1.20,r)
		var ledge:=1-smoothstep(.43,.64,r+.06*sin(d.y*.29))
		var crown:=1-smoothstep(.14,.42,r+.06*cos(d.x*.32))
		h+=flank*(22+4*sin(d.y*.32)+2.8*cos(d.x*.24)) + ledge*12 + crown*(12 if peak.x>840 else 6)
	# Two traversable shoulders flank a cut directly beneath the chain span.
	var slope := (1.0-smoothstep(893,931,p.x))*smoothstep(838,865,p.x)
	var shoulder := (1-smoothstep(2,15,absf(p.y+76)))*slope
	h += 8.2*shoulder*smoothstep(0,11,absf(p.x-882))
	h += 4.5*(1-smoothstep(1,4,absf(p.y+104)))*(1-smoothstep(10,21,absf(p.x-865)))
	var edge := minf(minf(p.x-LOCAL.position.x,LOCAL.end.x-p.x),minf(p.y-LOCAL.position.y,LOCAL.end.y-p.y))
	return lerpf(base,h,smoothstep(0,11,edge))

static func trail(p: Vector2) -> float:
	if not LOCAL.has_point(p): return INF
	return minf(distance_to_path(p,LOW),minf(distance_to_path(p,HIGH),distance_to_path(p,SHORT)))

static func bridge_top(x: float, east: float, west: float) -> float:
	var t := clampf((BRIDGE_A.x-x)/(BRIDGE_A.x-BRIDGE_B.x),0,1)
	return lerpf(east,west,t)-.83*sin(PI*t)

static func report(flags: Dictionary, learned: bool) -> String:
	if not learned: return "从星渡西门望向双峰，沿斧痕找守林人。谷底近，山腰桥能避开岩兽。"
	if not flags.has("cart_saved"): return "在伐木场追上滑动的木车，靠近后施放引藤诀。"
	if not flags.has("crossed"): return "从一端走过整座山腰锁链桥，再回守林人处领取松枝纹斗笠。"
	if not flags.has("lowered"): return "回星渡西门外的旧道，用引藤诀拉下巡林台悬梯。"
	if not flags.has("terrace") or not flags.has("walkway"): return "修好花溪桥，等木车回城后找星渡木行分配木料。"
	return "花坞两处木作都已落成。"
