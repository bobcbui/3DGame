extends RefCounted

const STEP_METERS := preload("res://games/cultivation/cultivation_field_arts.gd").STEP_METERS

const SKILLS := {
	"storm_canon": {
		"name": "九霄雷坛", "type": "攻诀", "effect": "storm_canon", "family": "talisman",
		"awakening": true, "aimed": true,
		"description": "在镜头前方立起雷坛。起手立即降雷，之后在同一落点每隔 0.42 秒再降一击，共三击。坛内敌人每击承受 43 点基础伤害。",
		"aliases": "符剑 觉醒 降雷 雷塔 雷场 固定落点 三连",
		"cost": 34, "cooldown": 24.0, "color": Color("d0bcfe"),
		"reach": 370.0 * STEP_METERS, "radius": 92.0 * STEP_METERS,
		"damage": 43, "interval": 0.42, "waves": 3,
	},
	"bamboo_gale": {
		"name": "万竹穿林", "type": "遁诀", "effect": "bamboo_gale", "family": "flying",
		"awakening": true, "aimed": true, "requires_ground": true,
		"description": "落地时朝镜头方向突进最多 5.95 米，遇地形提前停下。实际穿过的路径两侧各 1.12 米内，敌人承受 105 点基础伤害。",
		"aliases": "飞剑 觉醒 拔剑 穿行 前冲 突进 位移 地形",
		"cost": 30, "cooldown": 20.0, "color": Color("9de9a7"),
		"reach": 170.0 * STEP_METERS, "half_width": 32.0 * STEP_METERS, "damage": 105,
	},
	"earth_verdict": {
		"name": "三叩山门", "type": "控诀", "effect": "earth_verdict", "family": "saber",
		"awakening": true, "interrupt": true,
		"description": "以起手位置为中心，从内到外依次震出三圈。相邻两圈间隔 0.4 秒，最远 6.72 米。所在一圈命中时承受 105 点基础伤害并打断蓄力。",
		"aliases": "玄刀 觉醒 震环 三环 由内到外 震圈 打断",
		"cost": 34, "cooldown": 23.0, "color": Color("ecc26f"),
		"radius": 192.0 * STEP_METERS, "damage": 105, "interval": 0.4, "waves": 3,
	},
	"sun_lance": {
		"name": "天门贯日", "type": "攻诀", "effect": "sun_lance", "family": "spear",
		"awakening": true, "aimed": true,
		"description": "向镜头前方挥出 15.4 米长的枪焰，贯穿直线内的敌人，基础伤害为 87。枪尖最后 40% 距离内命中时，伤害增加 50%。",
		"aliases": "龙枪 觉醒 枪尖 末段 火枪 贯穿 长枪",
		"cost": 36, "cooldown": 21.0, "color": Color("ff9d72"),
		"reach": 440.0 * STEP_METERS, "half_width": 27.0 * STEP_METERS,
		"critical_from": 0.6, "critical_multiplier": 1.5, "damage": 87,
	},
	"moon_confluence": {
		"name": "两海同月", "type": "攻诀", "effect": "moon_confluence", "family": "tide",
		"awakening": true, "aimed": true,
		"description": "在镜头前方选定落点，左右并起两轮月潮，重叠处只结算一次。0.65 秒后在原处合潮，半径扩大至约 4.03 米。前后两轮各造成 64 点基础伤害。",
		"aliases": "潮剑 觉醒 双潮 月潮 合潮 合击 重叠 左右",
		"cost": 35, "cooldown": 25.0, "color": Color("9ce2e7"),
		"reach": 345.0 * STEP_METERS, "radius": 76.0 * STEP_METERS,
		"spacing": 72.0 * STEP_METERS, "final_radius": 115.0 * STEP_METERS,
		"damage": 64, "interval": 0.65, "waves": 2,
	},
}
