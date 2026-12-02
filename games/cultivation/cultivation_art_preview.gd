extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const FIXED := "（固定）"
const DAMAGE_LABELS := {
	"counter": "反震伤害", "reactive_counter": "反震伤害", "earth_verdict": "每环伤害", "sandseal": "每印伤害",
	"starfall": "每轮伤害", "tide_pool": "每轮伤害", "waves": "每轮伤害",
	"willow_flurry": "每轮伤害", "storm_canon": "每轮伤害", "moon_confluence": "每轮伤害",
}
const DURATION_LABELS := {"frost": "定身时长", "root": "定身时长", "tide_pool": "水阵保留"}

static func rows(id: String, level: int, context: Dictionary = {}) -> Array[Dictionary]:
	var art: Dictionary = Data.SKILLS.get(id, {})
	var result: Array[Dictionary] = []
	if art.is_empty():
		return result
	level = clampi(level, 1, Data.MAX_SKILL_LEVEL)
	var weapon := Data.Equipment.weapon(str(context.get("weapon", "")))
	var effect: String = art.effect
	if effect == "passive":
		_passive_rows(result, art, level, weapon.family)
		return result

	var scale := Data.art_effect_scale(art, level, weapon.family)
	var damage_scale: float = context.get("damage_scale", weapon.skill_scale)
	var damage := float(art.get("damage", 0.0)) * scale * damage_scale
	var radius := float(art.get("radius", 0.0))
	var interval := float(art.get("interval", 0.0))
	var duration := float(art.get("duration", 0.0))
	var variant := ""
	if effect == "starfall":
		var form: Dictionary = Data.FieldArts.FORMS[Data.FieldArts.normalized_form(context.get("star_form"))]
		radius = float(form.radius)
		damage *= float(form.multiplier)
		variant = form.title
	elif effect == "tide_pool":
		var rune: Dictionary = Data.FieldArts.TIDE_RUNES[Data.FieldArts.normalized_tide_rune(context.get("tide_rune"))]
		radius *= float(rune.radius_scale)
		interval = float(rune.interval)
		duration = float(rune.duration)
		variant = rune.title

	if art.has("damage"):
		_damage_rows(result, art, damage)
	if art.has("heal"):
		_value(result, "每轮治疗" if art.has("waves") else "治疗", _points(roundi(float(art.heal) * scale)))
	if art.has("shield"):
		_value(result, "吸收上限", _points(roundi(float(art.shield) * scale)))
	if art.has("leech"):
		_fixed(result, "每个命中目标回复", _points(int(art.leech)))
		_fixed(result, "最高回复", "%s，至多 %d 个目标" % [_points(int(art.leech) * int(art.limit)), int(art.limit)])
	if not variant.is_empty():
		_fixed(result, "阵形" if effect == "starfall" else "水阵铭文", variant)
	_geometry_rows(result, art, scale, radius)
	_timing_rows(result, art, interval, duration)
	_fixed(result, "灵力消耗", _points(int(art.cost)))
	_fixed(result, "冷却", _measure(float(art.cooldown), "秒"))
	return result

static func _passive_rows(result: Array[Dictionary], art: Dictionary, level: int, held_family: String) -> void:
	var bonus := float(art.bonus) * Data.skill_level_scale(level)
	if art.stat == "health":
		_value(result, "气血上限", "+" + _points(roundi(bonus)))
		_fixed(result, "生效方式", "常驻叠加")
		return
	var family: String = art.family
	_value(result, "精通加成", "+%s%%" % _decimal(bonus, 3))
	if held_family != family:
		result[-1]["display_label"] = "匹配时精通加成"
	var family_name: String = Data.Equipment.FAMILY_NAMES[family]
	var condition := "当前已生效" if held_family == family else "当前法器不匹配"
	_fixed(result, "生效法器", "%s · %s" % [family_name, condition])

static func _damage_rows(result: Array[Dictionary], art: Dictionary, damage: float) -> void:
	var effect: String = art.effect
	if effect in ["chain", "fold"]:
		var hops := PackedStringArray()
		var strike := damage
		for index in int(art.jumps) + 1:
			hops.append(str(roundi(strike)))
			strike *= float(art.falloff)
		_value(result, "各跳伤害", " / ".join(hops) + " 点")
		if art.get("discharge_pool", false):
			_value(result, "引爆水阵伤害", _points(roundi(damage)) + " / 敌")
		return
	_value(result, DAMAGE_LABELS.get(effect, "伤害"), _points(roundi(damage)))
	if effect == "sun_lance":
		_value(result, "枪尖伤害", _points(roundi(damage * float(art.critical_multiplier))))

static func _geometry_rows(result: Array[Dictionary], art: Dictionary, scale: float, radius: float) -> void:
	var effect: String = art.effect
	var reach := float(art.get("reach", 0.0))
	var width := float(art.get("width", float(art.get("half_width", 0.0)) * 2.0))
	match effect:
		"dash":
			_value(result, "最大位移", _measure(float(art.speed) * scale * float(art.duration), "米"))
		"shadowstep":
			_value(result, "最大位移", _measure(reach * scale, "米"))
		"bamboo_gale":
			_fixed(result, "最大位移", _measure(reach, "米"))
		_:
			if reach > 0.0:
				_fixed(result, "施放距离", _measure(reach, "米"))
	if effect == "earth_verdict":
		var outer_edges := PackedStringArray()
		for step in range(1, int(art.waves) + 1):
			outer_edges.append(_decimal(radius / float(art.waves) * step))
		_fixed(result, "各环外缘", " / ".join(outer_edges) + " 米")
	elif radius > 0.0:
		var label := "首轮半径" if effect == "moon_confluence" else "作用半径"
		_fixed(result, label, _measure(radius, "米"))
	if width > 0.0:
		_fixed(result, "命中宽度", _measure(width, "米"))
	if art.has("half_angle"):
		_fixed(result, "扇面角度", "约 %s°" % _decimal(rad_to_deg(float(art.half_angle) * 2.0), 1))
	if art.has("jump_radius"):
		_fixed(result, "最多命中", "%d 名" % (int(art.jumps) + 1))
		_fixed(result, "跳跃距离", _measure(float(art.jump_radius), "米"))
	if art.has("lock_radius"):
		_fixed(result, "锁敌半径", _measure(float(art.lock_radius), "米"))
	if art.has("spacing"):
		_fixed(result, "双潮偏移" if effect == "moon_confluence" else "砂印间距", _measure(float(art.spacing), "米"))
	if art.has("final_radius"):
		_fixed(result, "合潮半径", _measure(float(art.final_radius), "米"))
	if art.has("half_length"):
		_fixed(result, "每道镜刃长度", _measure(float(art.half_length) * 2.0, "米"))
	if art.has("spread"):
		_fixed(result, "相邻刃线夹角", "约 %s°" % _decimal(rad_to_deg(float(art.spread)), 1))
	if art.has("inner"):
		_fixed(result, "内圈空区半径", _measure(float(art.inner), "米"))
	if art.has("critical_from"):
		_fixed(result, "枪尖生效起点", _measure(reach * float(art.critical_from), "米"))
	if art.has("pull"):
		_fixed(result, "最大牵引", _measure(float(art.pull), "米"))
	if art.has("push"):
		_fixed(result, "最大击退", _measure(float(art.push), "米"))
	if art.has("retreat") and effect != "dash":
		_fixed(result, "后撤上限", _measure(float(art.retreat), "米"))

static func _timing_rows(result: Array[Dictionary], art: Dictionary, interval: float, duration: float) -> void:
	var effect: String = art.effect
	var waves := int(art.get("waves", 1))
	if waves > 1:
		_fixed(result, "生效轮数", "%d 轮" % waves)
		_fixed(result, "间隔", _measure(interval, "秒"))
	elif effect == "sandseal":
		_fixed(result, "砂印数量", "3 枚")
	var delay := float(art.get("delay", 0.0))
	if effect in ["springwell", "healing_field"]:
		duration = interval * waves
		delay = interval
	if delay > 0.0:
		_fixed(result, "首次生效延迟", _measure(delay, "秒"))
	if duration > 0.0:
		_fixed(result, DURATION_LABELS.get(effect, "持续时间"), _measure(duration, "秒"))
	if effect == "guard":
		_fixed(result, "伤害减免", "%s%%" % _decimal((1.0 - float(art.damage_scale)) * 100.0, 3))
	if art.get("interrupt", false):
		_fixed(result, "控制", "打断蓄势")
	if art.get("cast_when_full", false):
		_fixed(result, "施放条件", "满气血仍可施放")
	match art.get("trigger", ""):
		"hurt":
			_fixed(result, "触发条件", "存活受击，含护盾吸收" if effect == "reactive_counter" else "受击时")
		"hurt_below_half":
			_fixed(result, "触发条件", "受击后气血低于一半")
		"low_health":
			_fixed(result, "触发条件", "气血低于一半且未倒下时自动触发")

static func _points(amount: int) -> String:
	return "%d 点" % amount

static func _measure(amount: float, unit: String) -> String:
	return "%s %s" % [_decimal(amount), unit]

static func _decimal(amount: float, places: int = 6) -> String:
	return String.num(amount, places).trim_suffix(".0")

static func _fixed(result: Array[Dictionary], label: String, value: String) -> void:
	_value(result, label, value + FIXED)

static func _value(result: Array[Dictionary], label: String, value: String) -> void:
	result.append({"label": label, "value": value})
