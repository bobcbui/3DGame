extends RefCounted
## Permanent species indices are shared by saves, map pins and LAN packets.
enum Tier { COMMON, ELITE, BOSS }
enum Move { JUMP, DASH, DIVE, SLAM, SPORE, RING, ROOT, TIDE, SUN, STORM, MOON, LAVA }
const TITLES := ["普通","精英","首领"]
const AMBER_FOX:=11
const PARASOL:=15
const POND_TURTLE:=20
const STAR_MOTH:=21
const MOON_OWL:=22
const ELDER := 42
const TORTOISE := 43
const PHOENIX := 44
const DRAGON := 45
const NINE_TAILS := 46
const WYRM := 47
const DEW_SLIME := 48
const TIDE_SLIME := 49
const EMBER_SLIME := 50
const MAPLE_PANDA := 51
const ORCHID_MANTIS := 52
const CORAL_NEWT := 53
const RIVER_KINGFISHER := 54
const DUSK_SAIL := 55
const SOLAR_SCARAB := 56
const FROST_IBEX := 57
const STAR_PEAFOWL := 58
const LEGACY_COUNT := 10
const PORTRAIT_COLUMNS := 6
const PORTRAIT_SIZE := Vector2i(192,132)
# Name, scene, base HP, uniform scale, movement speed, new attack style.
const SPECIES := [
	["角鹿",preload("res://games/princess/assets/outing_stag.glb"),48,.95,3.8],
	["林狼",preload("res://games/cultivation/assets/models/wolf.scn"),55,.91,4.1],
	["溪蛇",preload("res://games/cultivation/assets/models/serpent.scn"),64,1.0,3.4],
	["幼岩兽",preload("res://games/princess/assets/fauna/young_golem.glb"),84,.63,2.3],
	["披甲角兽",preload("res://games/cultivation/assets/models/stag.scn"),145,1.15,4.2],
	["晶脊狼",preload("res://games/cultivation/assets/models/wolf.scn"),170,1.25,4.7],
	["古岩巨像",preload("res://games/princess/assets/fauna/ancient_golem.glb"),480,2.0,2.7],
	["白石崖白虎",preload("res://games/princess/assets/white_crag_tiger.glb"),455,1.46,5.4],
	["碧冠蝰",preload("res://games/cultivation/assets/models/serpent.scn"),114,1.19,3.5],
	["霜羽鹤",preload("res://games/princess/assets/fauna/frost_crane.glb"),98,1.06,5.1],
	["露铃兔",preload("res://games/princess/assets/fauna/bud_hare.glb"),36,.81,4.7,Move.JUMP],
	["花尾狐",preload("res://games/princess/assets/fauna/amber_fox.glb"),54,.91,4.6,Move.DASH],
	["翠壳甲虫",preload("res://games/princess/assets/fauna/leaf_beetle.glb"),67,.98,2.6,Move.SLAM],
	["蜜绒蜂",preload("res://games/princess/assets/fauna/honeybee.glb"),41,.83,4.5,Move.DIVE],
	["松果刺猬",preload("res://games/princess/assets/fauna/pine_hedgehog.glb"),58,.95,2.7,Move.SLAM],
	["蕈伞灵",preload("res://games/princess/assets/fauna/parasol.glb"),49,.88,3.0,Move.SPORE],
	["风爪狸",preload("res://games/princess/assets/fauna/tabby.glb"),57,.91,4.2,Move.JUMP],
	["溪湾水獭",preload("res://games/princess/assets/fauna/river_otter.glb"),71,1.0,4.2,Move.DASH],
	["荷灯蛙",preload("res://games/princess/assets/fauna/lotus_frog.glb"),68,1.07,3.8,Move.JUMP],
	["蓝螯蟹",preload("res://games/princess/assets/fauna/azure_crab.glb"),88,1.16,2.9,Move.SLAM],
	["水纹龟",preload("res://games/princess/assets/fauna/pond_turtle.glb"),105,1.2,2.4,Move.RING],
	["星斑蛾",preload("res://games/princess/assets/fauna/star_moth.glb"),66,.96,3.6,Move.SPORE],
	["望月鸮",preload("res://games/princess/assets/fauna/moon_owl.glb"),82,.96,4.8,Move.DIVE],
	["苇丛野猪",preload("res://games/princess/assets/fauna/reed_boar.glb"),96,1.03,4.0,Move.DASH],
	["赤甲蝎",preload("res://games/princess/assets/fauna/red_scorpion.glb"),92,1.19,3.3,Move.SPORE],
	["岩棘蜥",preload("res://games/princess/assets/fauna/thorn_lizard.glb"),83,1.18,4.1,Move.DASH],
	["磁砂穿山甲",preload("res://games/princess/assets/fauna/sand_pangolin.glb"),103,1.29,3.2,Move.SLAM],
	["炭火蜗牛",preload("res://games/princess/assets/fauna/cinder_snail.glb"),104,1.15,2.3,Move.RING],
	["熔角羊",preload("res://games/princess/assets/fauna/ember_ram.glb"),109,1.05,4.3,Move.DASH],
	["熔喙隼",preload("res://games/princess/assets/fauna/sun_hawk.glb"),93,1.04,5.2,Move.DIVE],
	["雪爪熊",preload("res://games/princess/assets/fauna/snow_bear.glb"),139,1.38,3.6,Move.SLAM],
	["寒翎蝠",preload("res://games/princess/assets/fauna/cave_bat.glb"),96,1.05,4.9,Move.DIVE],
	["雪绒貂",preload("res://games/princess/assets/fauna/ermine.glb"),98,1.07,5.4,Move.JUMP],
	["星角猞猁",preload("res://games/princess/assets/fauna/star_lynx.glb"),121,1.18,4.7,Move.DASH],
	["风翼魟",preload("res://games/princess/assets/fauna/cloud_ray.glb"),116,1.17,4.3,Move.RING],
	["晶簇蛛",preload("res://games/princess/assets/fauna/quartz_spider.glb"),118,1.22,3.4,Move.SPORE],
	["花冠蜂后",preload("res://games/princess/assets/fauna/crown_queen.glb"),110,1.23,4.8,Move.DIVE],
	["苔鬃獠兽",preload("res://games/princess/assets/fauna/moss_tusk.glb"),142,1.29,4.5,Move.DASH],
	["珊瑚钳将",preload("res://games/princess/assets/fauna/coral_lord.glb"),154,1.47,3.4,Move.RING],
	["曜石蝎卫",preload("res://games/princess/assets/fauna/obsidian_warden.glb"),161,1.52,3.9,Move.SPORE],
	["冰铠棘熊",preload("res://games/princess/assets/fauna/glacier_bear.glb"),195,1.69,4.1,Move.SLAM],
	["雷翎狮鹫",preload("res://games/princess/assets/fauna/thunder_griffin.glb"),184,1.44,5.2,Move.DIVE],
	["古树守望者",preload("res://games/princess/assets/fauna/elder.glb"),405,1.65,2.8,Move.ROOT],
	["沧澜玄武",preload("res://games/princess/assets/fauna/black_tortoise.glb"),415,1.83,2.55,Move.TIDE],
	["焚天朱雀",preload("res://games/princess/assets/fauna/vermillion.glb"),449,1.91,4.8,Move.SUN],
	["云海青龙",preload("res://games/princess/assets/fauna/azure_dragon.glb"),568,2.06,4.6,Move.STORM],
	["霜月九尾",preload("res://games/princess/assets/fauna/nine_tails.glb"),487,1.96,4.9,Move.MOON],
	["熔山巨龙",preload("res://games/princess/assets/fauna/caldera.glb"),610,1.97,3.6,Move.LAVA],
	["露芽史莱姆",preload("res://games/princess/assets/fauna/dew_slime.glb"),44,.90,3.2,Move.JUMP],
	["潮珠史莱姆",preload("res://games/princess/assets/fauna/tide_slime.glb"),80,1.05,3.1,Move.RING],
	["熔心史莱姆",preload("res://games/princess/assets/fauna/ember_slime.glb"),148,1.23,3.0,Move.SLAM],
	["枫尾小熊猫",preload("res://games/princess/assets/fauna/maple_panda.glb"),58,0.97,4.2,Move.JUMP],
	["兰翅螳螂",preload("res://games/princess/assets/fauna/orchid_mantis.glb"),66,1.07,4.6,Move.DASH],
	["珊瑚鳃螈",preload("res://games/princess/assets/fauna/coral_newt.glb"),86,1.16,3.2,Move.RING],
	["碧羽翠鸟",preload("res://games/princess/assets/fauna/river_kingfisher.glb"),78,0.92,5.2,Move.DIVE],
	["赤帆龙蜥",preload("res://games/princess/assets/fauna/dusk_sail.glb"),118,1.21,4.2,Move.DASH],
	["曜轮圣甲虫",preload("res://games/princess/assets/fauna/solar_scarab.glb"),174,1.5,3.2,Move.SLAM],
	["霜脊岩羚",preload("res://games/princess/assets/fauna/frost_ibex.glb"),135,1.14,4.5,Move.JUMP],
	["星屏孔雀",preload("res://games/princess/assets/fauna/star_peafowl.glb"),203,1.39,4.2,Move.STORM],
]

static func portrait_rect(kind: int) -> Rect2i:
	var cell := Vector2i(kind%PORTRAIT_COLUMNS, kind/PORTRAIT_COLUMNS)
	return Rect2i(cell*PORTRAIT_SIZE,PORTRAIT_SIZE)

static func atlas_size() -> Vector2i:
	var rows := ceili(float(SPECIES.size())/PORTRAIT_COLUMNS)
	return Vector2i(PORTRAIT_COLUMNS,rows)*PORTRAIT_SIZE

static func is_slime(kind: int) -> bool:
	return kind>=DEW_SLIME and kind<=EMBER_SLIME

static func boss_name(kind: int) -> String:
	return SPECIES[kind][0] if kind>=0 and kind<SPECIES.size() and tier(kind)==Tier.BOSS else SPECIES[6][0]

static func tier(kind: int) -> Tier:
	if kind in [6,7] or (kind>=ELDER and kind<=WYRM): return Tier.BOSS
	if kind in [4,5,8,9,EMBER_SLIME,SOLAR_SCARAB,STAR_PEAFOWL] or (kind>=36 and kind<ELDER): return Tier.ELITE
	return Tier.COMMON

static func aim_height(kind: int) -> float:
	var factor := .55
	if kind==9: factor=.96 # The crane's legs account for half its height.
	if kind in [13,21,22,29,31,34,36,44,45,RIVER_KINGFISHER,STAR_PEAFOWL]: factor=1.02
	if kind in [11,16,23,28,30,33,37,40,41,42,46,47,ORCHID_MANTIS,FROST_IBEX]: factor=.78
	if kind in [12,19,24,35,38,39,CORAL_NEWT]: factor=.37
	if is_slime(kind): factor=.46
	return factor*float(SPECIES[kind][3])
