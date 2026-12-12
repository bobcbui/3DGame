extends RefCounted
## Route locations are in overworld coordinates. Keeping the stream independent of quest state
## lets an old save on either bank load the same terrain before the bridge is rebuilt.
enum Stage { OFFER, CART, LEDGER, NAILS, REPAIR, OPEN }
const VILLAGE := "frontier_1"
const CAVE := "frontier_2"
const CITY := "frontier_3"
const WATER_TOWN := "frontier_10"
const MOUNTAIN_CITY := "frontier_20"
const NOTICE := Vector2(330,-100)
const CROSSING := Vector2(395,-106)
const WEST := CROSSING + Vector2(-21,0)
const EAST := CROSSING + Vector2(21,0)
const FORD := CROSSING + Vector2(0,46)
const CART := Vector2(427,-60)
const LEDGER := Vector2(977,-101)
const FLOWERS := [Vector2(309,-100),Vector2(311,-94),Vector2(316,-91)]
const DYE := Vector2(306,-106)
const ORE := Vector2(15,742)
const ANVIL := Vector2(5,756)
const DOCK_A := Vector2(-47,312)
const DOCK_B := Vector2(-47,266)
const LAKE := Vector2(-47,289)
const PETAL := "huawu_petal"
const ROBE := "huawu_robe"
const METAL := "mountain_ore"
const DIRECTIONS := ["鹤栖花坞东口的木匠正在等运木车。", "沿白布路桩向东，到断桥后向南走青石浅滩，查看对岸翻倒的木车。",
	"从星渡西门沿石板街往东走，进悬着木料样板和双灯的木行核对货签。", "从木行往西回松烟秘窟，击败守窟兽取回桥钉。",
	"回鹤栖花坞东溪，两岸任一座桥头六角庭灯都能装回桥钉。", "花溪桥已通，车夫重新往返两岸。"]
const TARGETS := [NOTICE,CART,LEDGER,Vector2(648,-106),EAST,Vector2.INF]

static func channel(p: Vector2, original: float) -> float:
	var d := p - CROSSING
	if absf(d.x) > 46 or absf(d.y) > 88:
		return original
	var fade := 1.0 - smoothstep(64,88,absf(d.y))
	var drift := sin(d.y*.055)*4.5*smoothstep(4,23,absf(d.y))
	var axis := absf(d.x-drift)
	var bed := lerpf(-4.3, 7.85, smoothstep(5,18,axis))
	bed = lerpf(bed,7.75,1.0-smoothstep(3,11,absf(d.y-46)))
	var carved:=lerpf(original,bed,fade*(1.0-smoothstep(21,32,axis)))
	# A wide graded shoulder lets a player approach the bridge diagonally along the bank.
	var shoulder := smoothstep(13,20,absf(d.x))*(1.0-smoothstep(32,46,absf(d.x)))*(1.0-smoothstep(5,16,absf(d.y)))
	return lerpf(carved,8.04,shoulder)

static func deck_height(p: Vector2, ground: float, reference_y: float, open: bool) -> float:
	var d := (p-CROSSING).abs()
	if d.x>34 or d.y>2 or (not open and d.x<11.5):
		return -INF
	var h := lerpf(8.10,ground,smoothstep(22.5,34.0,d.x))
	return h if reference_y>=h-1.3 else -INF

static func extra_rite(skin: String) -> String:
	return "grove" if skin == "thunder" else "thunder"
