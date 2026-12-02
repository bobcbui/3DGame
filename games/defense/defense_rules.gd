extends RefCounted

const START_GOLD := 315
const DRAW_PRICE := 95
const ENERGY_LIMIT := 18
const RELAY_HEALTH := 13
const TRAPS := {
	"bolt": {"title": "连弩塔", "note": "快速攻击最靠前的敌人", "cost": 105, "reach": 8.35, "damage": 20, "delay": 0.42, "color": Color("#eab773")},
	"frost": {"title": "霜雾阵", "note": "减速范围内的敌人", "cost": 105, "reach": 7.10, "damage": 12, "delay": 0.74, "color": Color("#79bfef")},
	"blast": {"title": "震荡台", "note": "重击靠在一起的敌人", "cost": 122, "reach": 7.80, "damage": 34, "delay": 1.04, "color": Color("#ee8e76")},
	"arc": {"title": "星雷塔", "note": "电弧连击最多三个目标", "cost": 129, "reach": 8.25, "damage": 31, "delay": 0.81, "color": Color("#bca9ff")},
}
const ENEMIES := {
	"scout": {"title": "侦巡机", "hp": 51, "speed": 3.95, "armor": 1.0, "breach": 2, "reward": 14, "color": Color("#f29269"), "scale": 1.0},
	"runner": {"title": "疾行机", "hp": 42, "speed": 5.65, "armor": 1.0, "breach": 2, "reward": 17, "color": Color("#ffd286"), "scale": 0.84},
	"guard": {"title": "重甲机", "hp": 153, "speed": 3.0, "armor": 0.72, "breach": 4, "reward": 32, "color": Color("#e897a3"), "scale": 1.26},
	"boss": {"title": "晶甲统领", "hp": 690, "speed": 2.78, "armor": 0.77, "breach": 9, "reward": 82, "color": Color("#f08aba"), "scale": 1.69},
}
const WAVES := [
	["scout", "scout", "scout", "runner", "scout", "runner"],
	["runner", "scout", "guard", "runner", "scout", "runner", "guard", "scout"],
	["guard", "runner", "runner", "scout", "guard", "runner", "runner", "guard", "scout", "guard"],
	["runner", "guard", "guard", "runner", "runner", "guard", "runner", "guard", "scout", "runner", "guard", "runner"],
	["scout", "runner", "guard", "runner", "boss", "guard", "runner", "guard", "guard", "runner", "guard", "runner", "guard"],
]
