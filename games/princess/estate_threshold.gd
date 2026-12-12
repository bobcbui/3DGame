extends Marker3D
## Door sills in the original local coordinates of the atlas buildings.
## Parent scaling, including the terraced rows, is applied exactly once.
const GROUP := &"estate_threshold"
enum Use { HOME, SHOP, INN, STUDY, WORK }
# Some service walls have no baked leaf. Fit a visible wooden door to those.
const NEW_LEAVES := ["rooftop_terrace_house","reading_court_wing","market_bell_tower","workshop_watermill","workshop_forge","workshop_lumber"]
const LOTS := {
	"country_farmhouse":["田园农舍",Use.HOME,0,3.12,.22,1.52],
	"country_tall_cottage":["果园阁楼",Use.HOME,0,3.32,.22,1.52],
	"highland_pasture_hut":["牧野木屋",Use.HOME,0,3.28,.30,2.16],
	"winter_watchhouse":["雪原哨所",Use.STUDY,0,3.04,.22,1.50],
	"winter_cottage":["雪乡小屋",Use.HOME,0,2.66,.22,1.50],
	"coast_lighthouse":["灯塔值班室",Use.STUDY,0,3.14,.36,1.33],
	"canal_house":["运河民居",Use.HOME,.04,4.16,.04,1.60],
	"lantern_inn":["灯火旅店",Use.INN,.04,4.82,.04,1.60],
	"scribes_house":["抄书人之家",Use.STUDY,.04,3.92,.04,1.60],
	"harbormaster":["港务所",Use.STUDY,-1.43,3.83,.08,1.55],
	"garden_limestone_house":["花园石屋",Use.HOME,1.63,3.38,.05,1.22],
	"garden_sage_shop":["花园商店",Use.SHOP,-2.23,3.52,.04,1.35],
	"inn_courtyard_house":["庭院客栈",Use.INN,-.43,4.10,.58,2.0],
	"lantern_lane_ochre_house":["灯巷茶馆",Use.SHOP,2.72,3.58,.08,1.24],
	"lantern_lane_sage_house":["灯巷花店",Use.SHOP,-2.68,3.58,.08,1.24],
	"moonbridge_bank_house":["月桥河居",Use.HOME,1.94,3.39,.08,1.24],
	"moonbridge_west_eaves":["西檐小院",Use.HOME,-2.85,3.40,.07,1.37],
	"moonbridge_stair_cottage":["阶畔小屋",Use.HOME,-1.24,2.72,.05,1.25],
	"moonbridge_arcade_inn":["拱廊旅舍",Use.INN,-4.34,3.97,.09,1.39],
	"moonbridge_linen_house":["亚麻布庄",Use.SHOP,-.71,3.05,.07,1.20],
	"rooftop_blue_house":["蓝瓦人家",Use.HOME,0,3.03,0,1.13],
	"rooftop_lower_houses":["台地民居",Use.HOME,0,3.17,.06,1.46],
	"rooftop_terrace_house":["露台旅舍",Use.INN,0,3.32,3.55,1.43],
	"reading_court_wing":["阅览室",Use.STUDY,0,-.54,.06,1.6],
	"market_bell_tower":["钟楼",Use.STUDY,0,3.28,.03,1.58],
	"riverside_mill":["河畔磨坊",Use.WORK,0,-3.37,.08,2.04],
	"woodland_windmill":["林间风车屋",Use.WORK,0,2.47,.03,1.31],
	"workshop_watermill":["水车工坊",Use.WORK,0,3.16,.05,1.45],
	"workshop_forge":["铁匠工房",Use.WORK,.32,-2.13,.04,1.42],
	"workshop_lumber":["木工小屋",Use.WORK,0,.81,.04,1.42],
	"market_stone_gallery":["石廊商铺",Use.SHOP,0,-1.78,.19,1.58],
	"warehouse_waterside_arcade":["码头仓库",Use.WORK,0,-2.62,.05,2.28],
}

var title: String
var purpose: Use
var width: float

static func mark(parent: Node3D, asset_key: String, frame:=Transform3D.IDENTITY) -> void:
	var key:=asset_key.trim_prefix("atlas_")
	if not LOTS.has(key): return
	var lot: Array=LOTS[key]
	var xs := [lot[2]]
	if key=="market_stone_gallery": xs=[-9.35,-4.23,4.25,9.37]
	if key=="warehouse_waterside_arcade": xs=[-14.5,-8.7,-2.9,2.9,8.7,14.5]
	for slot in xs.size():
		var sill := new()
		sill.title=lot[0]+(" %d"%(slot+1) if xs.size()>1 else "")
		sill.purpose=lot[1]
		sill.width=lot[5]
		var angle:=PI if key=="riverside_mill" else 0.0
		sill.transform=frame*Transform3D(Basis(Vector3.UP,angle),Vector3(xs[slot],lot[4],lot[3]))
		sill.name="Threshold%d"%slot
		sill.add_to_group(GROUP)
		parent.add_child(sill,true)
		if key in NEW_LEAVES:
			var door:=preload("res://games/princess/assets/royal_room_door.glb").instantiate() as Node3D
			door.scale=Vector3(sill.width/2.08,.84,1)
			door.position.x=-sill.width*.5
			sill.add_child(door)

func address() -> String:
	return "%s/%d/%d"%[title,roundi(global_position.x*10),roundi(global_position.z*10)]
