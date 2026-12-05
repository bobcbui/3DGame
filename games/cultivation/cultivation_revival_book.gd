extends RefCounted

const BOARD := Vector2(-80.4, -229)
const CORE := Vector2(-89, -239)
const BOUNDARY := Vector2(-90, -243)
const BUILDINGS := {
	"hall": {"title":"同门舍", "point":Vector2(-97,-234), "style":"cottage", "need":"", "part":"拆下的旧梁", "ruin":"倒梁下还有一根完好的榫柱。", "use":"弟子们可以在这里落脚。"},
	"shop": {"title":"百工坊", "point":Vector2(-86,-232), "style":"forge", "need":"yu", "part":"凤榆的铜榫", "ruin":"炉墙塌了，台钳旁留下半截断榫。", "use":"工坊可以制作飞星灯。"},
	"tower": {"title":"观阵楼", "point":Vector2(-98,-224), "style":"tower", "need":"lan", "part":"闻岚的星盘", "ruin":"塔心留着一圈凹槽，旧星盘已碎。", "use":"从楼背后可直达护山阵眼。"},
}
const DISCIPLES := {
	"yu":{"title":"凤榆", "role":"木作", "site":"寄霜驿东侧", "point":Vector2(-4,-70), "home":Vector2(-90,-226), "requires":"hall", "color":"#648882", "words":"我娘教我辨木听声。若有一间让同门安心睡觉的屋子，我就带这匣铜榫上山，把百工坊的炉架立起来。"},
	"lan":{"title":"闻岚", "role":"阵师", "site":"栖云台东侧", "point":Vector2(-10,-258), "home":Vector2(-84,-239), "requires":"shop", "color":"#8772af", "words":"山风正从阵图缺掉的那一角漏走。等百工坊能校准我的星盘，我愿拜入山门，教大家布霜铃。"},
	"ning":{"title":"宁霁", "role":"巡山", "site":"松涛峰山径", "point":Vector2(-64,-150), "home":Vector2(-94,-238.7), "requires":"hall", "color":"#bb8465", "words":"我在松涛峰守了三年夜路。山上若有宿处，我愿带鸣雷盏入宗，替晚归的人看住北界。"},
}
const PADS := {"west":Vector2(-96,-241), "middle":Vector2(-90,-241.25), "east":Vector2(-84,-241)}
const PAD_NAMES := {"west":"西阵位","middle":"中阵位","east":"东阵位"}
const DEVICES := {
	"star":{"title":"飞星灯","effect":"向单个目标连发星芒","color":Color("ffd989"),"radius":15.5,"period":.95,"damage":3.0},
	"frost":{"title":"凝霜铃","effect":"以寒音伤敌并减缓移动","color":Color("89e9ee"),"radius":13.5,"period":1.35,"damage":1.6},
	"thunder":{"title":"鸣雷盏","effect":"落雷波及附近兽影","color":Color("c5a3ff"),"radius":13.0,"period":1.9,"damage":4.0},
}
const MODES := {"shelter":"守元阵","surge":"聚灵阵"}
const WAVES := ["探山","夜巡","守峰"]
var sworn := false
var tracked := false
var cleared: Array[String] = []
var repaired: Array[String] = []
var disciples: Array[String] = []
var mode := ""
var devices: Dictionary[String,String] = {}
var victories := 0
var on_watch := false
var last_alarm := 0
var repelled := 0

func record() -> Dictionary:
	return {"sworn":sworn,"tracked":tracked,"cleared":cleared.duplicate(),"repaired":repaired.duplicate(),"disciples":disciples.duplicate(),"mode":mode,"devices":devices.duplicate(),"victories":victories,"on_watch":on_watch,"last_alarm":last_alarm,"repelled":repelled}

func restore(raw: Variant) -> void:
	if not raw is Dictionary or raw.get("sworn") != true: return
	sworn = true
	tracked = raw.get("tracked") == true
	for id: String in BUILDINGS:
		if raw.get("cleared") is Array and id in raw.cleared: cleared.append(id)
		if id in cleared and raw.get("repaired") is Array and id in raw.repaired: repaired.append(id)
	for id: String in DISCIPLES:
		if raw.get("disciples") is Array and id in raw.disciples and DISCIPLES[id].requires in repaired: disciples.append(id)
	if can_form() and MODES.has(raw.get("mode")): mode = raw.mode
	if raw.get("devices") is Dictionary:
		for pad: String in PADS:
			var item: Variant = raw.devices.get(pad)
			if item is String and available(item): devices[pad] = item
	if not mode.is_empty(): victories = clampi(int(raw.get("victories",0)),0,WAVES.size())
	if victories == WAVES.size():
		on_watch = raw.get("on_watch") == true
		last_alarm = clampi(int(raw.get("last_alarm",0)),0,int(Time.get_unix_time_from_system()))
		repelled = maxi(0,int(raw.get("repelled",0)))

func salvage(id: String) -> bool:
	if not sworn or not BUILDINGS.has(id) or id in cleared: return false
	cleared.append(id)
	return true

func repair(id: String) -> bool:
	if id not in cleared or id in repaired: return false
	var need: String = BUILDINGS[id].need
	if need != "" and need not in disciples: return false
	repaired.append(id)
	return true

func enlist(id: String) -> bool:
	if not sworn or not DISCIPLES.has(id) or id in disciples or DISCIPLES[id].requires not in repaired: return false
	disciples.append(id)
	return true

func can_form() -> bool:
	return "tower" in repaired and "lan" in disciples

func available(id: String) -> bool:
	if "shop" not in repaired: return false
	return id == "star" or (id == "frost" and "lan" in disciples) or (id == "thunder" and "ning" in disciples)

func set_formation(id: String) -> bool:
	if not can_form() or not MODES.has(id) or mode == id: return false
	mode = id
	return true

func equip(pad: String, id: String) -> bool:
	if not PADS.has(pad) or not available(id) or devices.get(pad) == id: return false
	devices[pad] = id
	return true

static func threshold(id: String) -> Vector2:
	return BUILDINGS[id].point + Vector2(0,4.5)

func next_step() -> Dictionary:
	if not sworn: return {"text":"去营建坪的宗谱碑立愿，也可找庭院的桃枝。","point":BOARD}
	for id: String in BUILDINGS:
		if id in repaired: continue
		var need: String = BUILDINGS[id].need
		if id in cleared and need != "" and need not in disciples: return invitation(need)
		return {"text":("修复" if id in cleared else "清点")+"营建坪的"+str(BUILDINGS[id].title)+"。","point":threshold(id)}
	if "ning" not in disciples: return invitation("ning")
	if mode.is_empty(): return {"text":"去北界阵眼，选择护山大阵。","point":CORE}
	for pad: String in PADS:
		if not devices.has(pad): return {"text":"去北界"+str(PAD_NAMES[pad])+"布置防御设备。","point":PADS[pad]}
	if victories<WAVES.size(): return {"text":"到阵眼启动「"+str(WAVES[victories])+"」守山试阵。","point":CORE}
	return {"text":"三关已守住。可在阵眼开启巡防，沿北界山径巡查兽潮。","point":CORE}

func invitation(id: String) -> Dictionary:
	var person: Dictionary = DISCIPLES[id]
	return {"text":"到%s，邀请%s入宗。"%[person.site,person.title],"point":person.point}

func ready_for_wave() -> bool:
	return not mode.is_empty() and disciples.size()==DISCIPLES.size() and devices.size()==PADS.size()

func summary_text() -> String:
	return "建筑 %d/3　弟子 %d/3　阵位 %d/3　守山 %d/3" % [repaired.size(),disciples.size(),devices.size(),victories]
