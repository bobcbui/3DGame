extends RefCounted

const HUNTER_NAME := "桑砚秋"
const HUNTER_APPEARANCE := {
	"name": HUNTER_NAME, "bangs": 2, "face_width": 59.0, "brow": 58.0,
	"hair_color": "#574a42", "eye_color": "#7c8864", "skin_color": "#d6aa8c", "outfit_color": "#6f7860",
}
const HUNTER_POINT := Vector2(15, -3)
const MEDICINE_POINT := Vector2(18.3, -6.65)
const WHEEL_POINT := Vector2(-11, -7)
const PRINTS_POINT := Vector2(-20, -3)
const DEN_POINT := Vector2(-23, -13.2)

const MANUALS := {
	"manual_frost": {"skill": "dew_mending", "job": "first_bandit",
		"description": "守桥人把取暖时的吐纳记在纸上，页脚缝着半片晒干的凝露叶。先稳住呼吸，再引灵息沿受伤处回转。"},
	"manual_thunder": {"skill": "wave", "job": "summit_challenge",
		"description": "引雷绳换好后，值守把石环边散开的水纹描进册页。诀文从定落点起笔，最后一笔教人收拢水印。"},
	"manual_grove": {"skill": "bell_gust", "job": "temple",
		"description": "石渠通水后，挂在松根边的旧铃重新响了。册页描了三圈铃纹，记下外力触身时灵息怎样折返。"},
}

const JOBS := {
	"wolf_trail": {
		"title": "寒辙寻车",
		"category": "追踪",
		"description": "回钟渡东边的猎户桑砚秋在等一车给渡工换季用的药材。赶车人已回到渡口，车却空了。河岸只有一截折断的辕绳和几道白痕。",
		"stones": 36,
		"xp": 24,
		"targets": [
			{"event": "wolf_trail", "id": "hunter", "site": "way_start", "point": HUNTER_POINT, "goal": 1,
				"label": "去回钟渡东边找桑砚秋", "prompt": "问桑砚秋药车的去向",
				"reveal": "桑砚秋说赶车人跑散时，车轮还在回钟渡南岸转。她用一根红绳补过其中一根轮辐，见着它就找对了车。"},
			{"event": "wolf_trail", "id": "wheel", "site": "way_start", "point": WHEEL_POINT, "goal": 1,
				"label": "到回钟渡南岸查看缠着红绳的车轮", "prompt": "翻看缠红绳的车轮",
				"reveal": "轮辐下有湿透的包药纸，几枚狼印穿过了车辙。车厢还被什么沿着干地往西拖了一段。"},
			{"event": "wolf_trail", "id": "prints", "site": "way_start", "point": PRINTS_POINT, "goal": 1,
				"label": "往西辨认桥南石边的爪印", "prompt": "查看石边结霜的爪印",
				"reveal": "爪印到了坡底便乱了，像是进退了好几次。远些的石头上留着一块药箱压出的方印，朝河心的冰窟一路延伸。"},
			{"event": "wolf_trail", "id": "howl", "site": "frost", "point": DEN_POINT, "goal": 1,
				"label": "循狼嚎靠近霁雪冰窟入口", "prompt": "循声探看冰窟口",
				"reveal": "一声狼嚎顺着岩隙传出来，随后有爪子在冰上打滑。狼退向深处，药箱的一角仍露在寒气里。"},
			{"event": "clear", "id": "frost", "site": "frost", "goal": 1,
				"label": "击败寒魄守灵并开启霁雪冰窟的宝匣",
				"reveal": "守灵的寒气散了，冻住药箱的冰也松开。箱口浸了水，内层油布还护着干燥的药材。"},
		],
		"ending": "桑砚秋把能用的药材摊在东坡晒干。渡工从两岸带来木料，一起接上断辕，还给车厢垫了一张防水的油布。",
	},
	"first_bandit": {
		"title": "冰窟巡夜",
		"category": "秘境",
		"description": "早班船工每过西桥都要敲掉一层新冰。桥下冒寒气时连栏绳也冻硬了，渡头请人去霁雪冰窟看看。",
		"stones": 30,
		"xp": 24,
		"targets": [
			{"event": "clear", "id": "frost", "site": "frost", "goal": 1,
				"label": "通关霁雪冰窟并开启首领宝匣"},
		],
		"ending": "桥板隔日才干透。守桥人收起刮冰的木铲，拿它把前夜滑倒的地方重新撒了一层细砂。",
	},
	"courier": {
		"title": "顺路一封信",
		"category": "行旅",
		"description": "驿站替要赶路的人暂存家书。找任一驿站接信，送到信纸外写明的收信驿站。",
		"stones": 18,
		"xp": 24,
		"targets": [
			{"event": "delivery", "site": "way_start", "goal": 1, "label": "在收信驿站交付一封驿信"},
		],
		"ending": "收信人请值守再念一遍落款，才把薄薄的信纸折回原样。寄来的人一路平安。",
	},
	"outfit": {
		"title": "折竹试锋",
		"category": "法器",
		"description": "赤砂坊新出的折竹飞剑刃薄，拿惯重剑的人容易挥得过头。炎知衡想知道实战里哪段握柄最顺手。",
		"stones": 24,
		"xp": 24,
		"targets": [
			{"event": "buy", "id": "bamboo_flight", "site": "forge", "goal": 1,
				"label": "在赤砂坊购得折竹飞剑"},
			{"event": "defeat", "site": "way_start", "goal": 2, "label": "参与击败两名对手"},
		],
		"ending": "炎知衡照着磨痕把柄下的布绳收紧一圈。后来来试剑的人，握柄时很快就摸到最稳的地方。",
	},
	"summit_challenge": {
		"title": "雷台换索",
		"category": "秘境",
		"description": "鸣岚雷台上垂下的引雷绳已经焦了两根，抬着新索登台的人一连退了几回。修习名册中可查裁云纸刃，整备后上台查明雷落的次序。",
		"stones": 45,
		"xp": 24,
		"targets": [
			{"event": "learn", "id": "long_sigil", "goal": 1, "label": "掌握裁云纸刃"},
			{"event": "clear", "id": "thunder", "site": "thunder", "goal": 1,
				"label": "通关鸣岚雷台并开启首领宝匣"},
		],
		"ending": "紫宵雷仪平息后，值守把新索系到台侧较低的石环上。再遇暴雷，抬索的人还能沿旧石阶从背风处退下。",
	},
	"ink_trail": {
		"title": "补记旧驿路",
		"category": "行旅",
		"description": "碑官替新驿使画图时发现旧路缺了几处指引。拓下沿途一处尚未收录的题记，再替驿站清理一处挡路的营地。",
		"stones": 32,
		"xp": 24,
		"targets": [
			{"event": "rubbing", "site": "archive", "goal": 1, "label": "首次拓印一处沿途题记"},
			{"event": "bounty", "site": "steppe", "goal": 1, "label": "完成营地巡猎并回接榜的驿站结算"},
		],
		"ending": "新拓本指明哪段旧路下雨会滑。碑官在驿站门口挂起新版行程图，新驿使沿着其中一条干路走完了首趟。",
	},
	"temple": {
		"title": "松根下的水声",
		"category": "秘境",
		"description": "松籁藤庭的石渠前几天还有清水流出，渠尾今天只剩泥。熟悉厚息经的人下到庭里查看，便能知道是哪里挡了泉。",
		"stones": 48,
		"xp": 24,
		"targets": [
			{"event": "learn", "id": "rooted_breath", "goal": 1, "label": "掌握厚息经"},
			{"event": "clear", "id": "grove", "site": "grove", "goal": 1,
				"label": "通关松籁藤庭并开启首领宝匣"},
		],
		"ending": "听松古根舒展开，泉水从石栏两侧漫过。末端的人家用石片垫起渠底，让清水重新流到菜畦。",
	},
	"night_tide": {
		"title": "给晚船留灯",
		"category": "秘境",
		"description": "铜浪城的晚船近来靠不到灯下，回潮会把扁舟横推出航道。武横槎托你驱散路上的威胁，再去月汐水庭平息潮阵。",
		"stones": 70,
		"xp": 24,
		"targets": [
			{"event": "defeat", "site": "way_start", "goal": 3, "label": "参与击败三名对手"},
			{"event": "clear", "id": "tide", "site": "tide", "goal": 1,
				"label": "通关月汐水庭并开启首领宝匣"},
		],
		"ending": "水势平稳后，武横槎把灯往内港挪了一段，又在第一根缆桩上换了厚绳。最晚的一艘船靠岸时，灯正好照到湿滑的石阶。",
	},
}

static func manual_for_job(id: String) -> String:
	for manual: String in MANUALS:
		if MANUALS[manual].job == id:
			return manual
	return ""
