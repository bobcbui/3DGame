extends RefCounted
## Ground destinations and the adapted route graph.

const KIND_NAMES := {
	"town": "城镇", "village": "村驿", "pass": "关隘", "ruin": "遗迹",
	"temple": "庙观", "grove": "林苑", "ferry": "渡口",
}

const ESTABLISHED := {
	"snow": {"kind": "town", "region": "霜岭"},
	"steppe": {"kind": "town", "region": "雁原"},
	"pine_town": {"kind": "town", "region": "松海"},
	"ferry": {"kind": "ferry", "region": "青峡"},
	"forest": {"kind": "village", "region": "青岚"},
	"archive": {"kind": "ruin", "region": "青岚"},
	"home": {"kind": "town", "region": "云岭"},
	"marsh": {"kind": "village", "region": "潮浦"},
	"forge": {"kind": "town", "region": "赤岩"},
	"tea": {"kind": "grove", "region": "烟茶"},
}

const SITES := {
	"way_beacon": {
		"title": "霜烽台", "point": Vector2(-65, -64), "kind": "pass", "region": "霜岭",
		"actor": "纪闻寒", "role": "瞭望人", "tint": Color("c5e2ec"), "activity": "route",
		"description": "雪线盖住了北边的路桩。看见台顶那盏蓝灯，再顺石脊折回霜阶关。",
		"appearance": {"name": "纪闻寒", "bangs": 1, "face_width": 63.0, "eye_tilt": 43.0, "hair_color": "#707e91", "eye_color": "#b3d7e0", "skin_color": "#eed1c6", "outfit_color": "#446276"},
	},
	"way_snow_inn": {
		"title": "寄霜驿", "point": Vector2(-10, -71), "kind": "village", "region": "霜岭",
		"actor": "乔玉炉", "role": "驿舍掌柜", "tint": Color("d8e3ef"), "activity": "rest",
		"description": "我特意把火炉搬到了门边，给背湿行囊的人烤一烤。炉上的姜汤也给你留着。",
		"appearance": {"name": "乔玉炉", "bangs": 0, "face_width": 66.0, "smile": 70.0, "hair_color": "#79566e", "eye_color": "#a77d62", "skin_color": "#e5bea8", "outfit_color": "#725d84"},
	},
	"way_stone_gate": {
		"title": "玄砾关", "point": Vector2(-56, -33), "kind": "ruin", "region": "霜岭",
		"actor": "孟开石", "role": "巡碑人", "tint": Color("a9c6db"), "activity": "rubbing",
		"description": "旧关墙倒了，关门的碑却还站着。落款刻得浅，拓的时候得先拂掉砾沙。",
		"appearance": {"name": "孟开石", "bangs": 2, "jaw": 67.0, "brow": 62.0, "hair_color": "#545162", "eye_color": "#a3a6bf", "skin_color": "#d8ae97", "outfit_color": "#56536e"},
	},
	"way_horse": {
		"title": "骁风牧场", "point": Vector2(16, -65), "kind": "village", "region": "雁原",
		"actor": "敖桐", "role": "牧场照料人", "tint": Color("e6cc97"), "activity": "rest",
		"description": "马匹午后才换到东边的草栏。眼下棚里空着，坐下来歇歇，听风过草梢。",
		"appearance": {"name": "敖桐", "bangs": 2, "face_length": 59.0, "brow": 65.0, "hair_color": "#825c44", "eye_color": "#8d9554", "skin_color": "#d7a786", "outfit_color": "#986c4a"},
	},
	"way_north_pass": {
		"title": "枕沙隘", "point": Vector2(39, -60), "kind": "pass", "region": "雁原",
		"actor": "连砾", "role": "引路人", "tint": Color("dfcb9e"), "activity": "route",
		"description": "风每晚都把隘口填上一层细沙。东边循青石往鹿栖林，西边看草旗回风纛原。",
		"appearance": {"name": "连砾", "bangs": 1, "chin": 49.0, "eye_space": 45.0, "hair_color": "#504a53", "eye_color": "#be8d58", "skin_color": "#d8aa93", "outfit_color": "#8b7457"},
	},
	"way_bell": {
		"title": "松灯寺", "point": Vector2(72, -66), "kind": "temple", "region": "松海",
		"actor": "僧明晷", "role": "照灯僧", "tint": Color("ece0a1"), "activity": "rubbing",
		"description": "檐灯每隔一刻转半圈，老住持借此定课时。灯座的铭纹记着那套旧法。",
		"appearance": {"name": "僧明晷", "bangs": 2, "face_length": 64.0, "eye_size": 43.0, "hair_color": "#565057", "eye_color": "#a88c52", "skin_color": "#f1caa2", "outfit_color": "#9b755b"},
	},
	"way_pine_grove": {
		"title": "鹿栖林", "point": Vector2(56, -29), "kind": "grove", "region": "松海",
		"actor": "贺兰枝", "role": "护林人", "tint": Color("a3d5a8"), "activity": "gather",
		"description": "沿木栏有几株可采的草药。挨着旧树根的嫩芽要留下，夜里鹿会来吃。",
		"appearance": {"name": "贺兰枝", "bangs": 0, "eye_tilt": 61.0, "hair_length": 69.0, "hair_color": "#625147", "eye_color": "#7ea673", "skin_color": "#eec6a7", "outfit_color": "#50785b"},
	},
	"way_gorge": {
		"title": "弦崖城", "point": Vector2(-57, -8), "kind": "town", "region": "青峡",
		"actor": "陶步崖", "role": "城门管事", "tint": Color("c3d7a1"), "activity": "rest",
		"description": "城中石路随峡谷收窄，运货队只在宽巷歇脚。城门下的长凳留给过路人。",
		"appearance": {"name": "陶步崖", "bangs": 1, "face_width": 54.0, "nose_height": 53.0, "hair_color": "#5d4b64", "eye_color": "#6e987f", "skin_color": "#d9b497", "outfit_color": "#6d7750"},
	},
	"way_plank": {
		"title": "盘云栈", "point": Vector2(-71, -23), "kind": "pass", "region": "青峡",
		"actor": "冉扣舟", "role": "栈道工", "tint": Color("d6bd97"), "activity": "route",
		"description": "木板响三声就踩在第三根梁上，瞧脚下比瞧雾里管用。两头的路都通。",
		"appearance": {"name": "冉扣舟", "bangs": 2, "jaw": 62.0, "hair_length": 47.0, "hair_color": "#685448", "eye_color": "#987758", "skin_color": "#e5b291", "outfit_color": "#7a6550"},
	},
	"way_sword": {
		"title": "藏刃池", "point": Vector2(-20, 7), "kind": "ruin", "region": "青峡",
		"actor": "商泓", "role": "池边铭匠", "tint": Color("b2d5cd"), "activity": "rubbing",
		"description": "当年磨刀的人把石沿刻成水纹，手一摸就认得自己的位置。可以把这排纹拓下来。",
		"appearance": {"name": "商泓", "bangs": 1, "face_length": 63.0, "eye_space": 38.0, "hair_color": "#424f60", "eye_color": "#76b0ad", "skin_color": "#dbbaa8", "outfit_color": "#4e7883"},
	},
	"way_start": {
		"title": "回钟渡", "point": Vector2(-8, -7), "kind": "ferry", "region": "青岚",
		"actor": "温澄", "role": "渡人", "tint": Color("a8e1d2"), "activity": "route",
		"description": "雾散前船头要挂铜铃。这里的水路和岸边小路都能认，去晚梅坞可从渡口接着走。",
		"appearance": {"name": "温澄", "bangs": 0, "face_width": 51.0, "eye_size": 57.0, "hair_color": "#5b566c", "eye_color": "#80ac94", "skin_color": "#e8beab", "outfit_color": "#497a74"},
	},
	"way_orchard": {
		"title": "晚梅坞", "point": Vector2(14, 29), "kind": "grove", "region": "青岚",
		"actor": "宋迟梅", "role": "管园人", "tint": Color("f1b5bd"), "activity": "gather",
		"description": "梅树过了霜才香，树下的小药草倒不挑节气。矮竹圈里那几株已经长成。",
		"appearance": {"name": "宋迟梅", "bangs": 0, "smile": 68.0, "hair_volume": 61.0, "hair_color": "#84536d", "eye_color": "#aa7d83", "skin_color": "#f0cbc5", "outfit_color": "#955b72"},
	},
	"way_east": {
		"title": "铜浪城", "point": Vector2(66, 5), "kind": "town", "region": "潮浦",
		"actor": "武横槎", "role": "缆桩管事", "tint": Color("b6dee2"), "activity": "rest",
		"description": "渡完潮水最要紧的是晒靴子。城口石阶晒得正暖，你在铺檐下休息也行。",
		"appearance": {"name": "武横槎", "bangs": 2, "face_width": 67.0, "brow": 57.0, "hair_color": "#55495d", "eye_color": "#8b9fc1", "skin_color": "#d7aa94", "outfit_color": "#507885"},
	},
	"way_marsh": {
		"title": "青鹭洲", "point": Vector2(69, -23), "kind": "grove", "region": "潮浦",
		"actor": "傅翎", "role": "洲边采药人", "tint": Color("9edbd0"), "activity": "gather",
		"description": "水鸟刚从芦根起飞。往硬地走便不会惊着它们，直茎的草药长在堤边。",
		"appearance": {"name": "傅翎", "bangs": 1, "eye_size": 60.0, "chin": 37.0, "hair_color": "#51556b", "eye_color": "#80adab", "skin_color": "#efc8b3", "outfit_color": "#598d8b"},
	},
	"way_kiln": {
		"title": "赤釉旧窑", "point": Vector2(-70, 47), "kind": "ruin", "region": "赤岩",
		"actor": "殷釉", "role": "窑址看护人", "tint": Color("edb697"), "activity": "rubbing",
		"description": "从窑火里挑落的旧砖带着红釉，砖背还有一行烧窑口诀。纸要从外沿慢慢铺。",
		"appearance": {"name": "殷釉", "bangs": 0, "face_length": 52.0, "nose_height": 39.0, "hair_color": "#6e4149", "eye_color": "#b4774d", "skin_color": "#dbab91", "outfit_color": "#9d5d52"},
	},
	"way_cliff": {
		"title": "返照关", "point": Vector2(-50, 64), "kind": "pass", "region": "赤岩",
		"actor": "韩望晖", "role": "守隘人", "tint": Color("f2bd84"), "activity": "route",
		"description": "傍晚石壁亮起来，官道反倒难辨。看路旁木桩上的双菱记号，沿它可去赤砂坊或竹烟镇。",
		"appearance": {"name": "韩望晖", "bangs": 1, "jaw": 65.0, "smile": 39.0, "hair_color": "#674636", "eye_color": "#c29660", "skin_color": "#d6a188", "outfit_color": "#995c43"},
	},
	"way_bamboo": {
		"title": "竹烟镇", "point": Vector2(-4, 68), "kind": "town", "region": "竹潇",
		"actor": "简筠", "role": "街坊领事", "tint": Color("b3db9e"), "activity": "rest",
		"description": "镇上要起烟火了，走累的人可在竹棚坐一会儿。等到暮色，竹叶的影子会铺满整条街。",
		"appearance": {"name": "简筠", "bangs": 2, "face_width": 48.0, "smile": 66.0, "hair_color": "#4b554e", "eye_color": "#97b680", "skin_color": "#dfbca1", "outfit_color": "#677749"},
	},
	"way_pond": {
		"title": "汀月院", "point": Vector2(-8, 54), "kind": "temple", "region": "竹潇",
		"actor": "师栖月", "role": "守院人", "tint": Color("c6cdec"), "activity": "rubbing",
		"description": "院里晨昏各敲一声磬，池面把声音送得很远。旧磬的木架留着第一任守院人的题字。",
		"appearance": {"name": "师栖月", "bangs": 1, "face_length": 67.0, "eye_tilt": 48.0, "hair_color": "#5d627e", "eye_color": "#a1accb", "skin_color": "#e6c3b9", "outfit_color": "#6c7099"},
	},
	"way_reed": {
		"title": "针竹坞", "point": Vector2(19, 68), "kind": "grove", "region": "竹潇",
		"actor": "谢筲", "role": "竹篱匠", "tint": Color("b7dc8a"), "activity": "gather",
		"description": "竹叶上的尖针是枯梢，不碍采药。可以摘篱笆朝阳那一侧的老叶，留下嫩叶继续发枝。",
		"appearance": {"name": "谢筲", "bangs": 0, "eye_size": 52.0, "hair_volume": 63.0, "hair_color": "#59604e", "eye_color": "#9a9e61", "skin_color": "#e8bd9c", "outfit_color": "#788a53"},
	},
	"way_south": {
		"title": "海桐圩", "point": Vector2(55, 51), "kind": "town", "region": "烟茶",
		"actor": "黎潮生", "role": "圩市掌事", "tint": Color("adccb4"), "activity": "rest",
		"description": "过午摆摊的人去林荫下避热，空出了一片歇脚处。坐几息再往南，坡路不急。",
		"appearance": {"name": "黎潮生", "bangs": 2, "face_width": 60.0, "eye_space": 59.0, "hair_color": "#5b4d4a", "eye_color": "#8d9b68", "skin_color": "#ce9b7d", "outfit_color": "#607a61"},
	},
	"way_watch": {
		"title": "听潮楼", "point": Vector2(73, 70), "kind": "temple", "region": "烟茶",
		"actor": "阮临声", "role": "守楼人", "tint": Color("c1d8df"), "activity": "rubbing",
		"description": "老楼的窗棂朝着水，雨来时声音再清不过。廊柱下刻有历年的潮刻，可以拓一份。",
		"appearance": {"name": "阮临声", "bangs": 0, "face_length": 58.0, "eye_tilt": 67.0, "hair_color": "#584c79", "eye_color": "#8bacbb", "skin_color": "#e1bca6", "outfit_color": "#547397"},
	},
}

const ALIASES := {
	"snow": "snow", "beacon": "way_beacon", "snow_inn": "way_snow_inn", "stone_gate": "way_stone_gate",
	"steppe": "steppe", "horse": "way_horse", "north_pass": "way_north_pass", "pine": "pine_town",
	"bell": "way_bell", "pine_grove": "way_pine_grove", "gorge": "way_gorge", "west_ferry": "ferry",
	"plank": "way_plank", "sword": "way_sword", "start": "way_start", "willow": "forest",
	"stele": "archive", "cloud": "herbs", "orchard": "way_orchard", "east": "way_east",
	"marsh": "way_marsh", "salt": "marsh", "red": "forge", "kiln": "way_kiln",
	"cliff": "way_cliff", "bamboo": "way_bamboo", "pond": "way_pond", "reed": "way_reed",
	"south": "way_south", "tea": "tea", "watch": "way_watch",
}

const SOURCE_ROUTES := [
	["snow", "beacon"], ["snow", "stone_gate"], ["snow", "snow_inn"], ["snow_inn", "steppe"],
	["steppe", "horse"], ["steppe", "north_pass"], ["north_pass", "pine_grove"], ["pine_grove", "pine"], ["pine", "bell"],
	["stone_gate", "plank"], ["plank", "gorge"], ["gorge", "west_ferry"], ["west_ferry", "sword"],
	["gorge", "cloud"], ["snow_inn", "gorge"], ["north_pass", "cloud"],
	["cloud", "willow"], ["willow", "start"], ["start", "stele"], ["start", "orchard"],
	["willow", "marsh"], ["marsh", "salt"], ["salt", "east"], ["orchard", "east"], ["pine", "salt"],
	["west_ferry", "kiln"], ["kiln", "red"], ["red", "cliff"], ["cliff", "bamboo"], ["sword", "pond"],
	["orchard", "pond"], ["pond", "bamboo"], ["bamboo", "reed"], ["reed", "tea"], ["tea", "south"],
	["south", "watch"], ["east", "south"],
]

static func routes() -> Array[Array]:
	var paths: Array[Array] = []
	for pair: Array in SOURCE_ROUTES:
		paths.append([ALIASES[pair[0]], ALIASES[pair[1]]])
	return paths
