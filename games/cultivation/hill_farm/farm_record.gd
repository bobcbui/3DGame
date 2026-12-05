extends RefCounted
const Profile := preload("res://scripts/character_profile.gd")
const GROW_TIME := 28.0
const REST_TIME := 72.0
const CORE_MAX := 150
const RANGED_WEAPONS := ["staff", "bow"]
# Each construction price is (grain, spirit stones).
const COST := {"tower":Vector2i(3,3), "factory":Vector2i(5,5)}
const EXPANSIONS := [Vector2i(8,6), Vector2i(16,12)]
const BARRICADE_COST := Vector2i(4,2)
const BARRICADE_MAX := 120
const BARRICADE_REPAIR := 2
const SKILLS := {
	"pulse": {"title":"震山印", "key":"E", "price":4, "cooldown":8.0, "desc":"震击身边 12 米的群怪"},
	"mend": {"title":"固元阵", "key":"R", "price":8, "cooldown":22.0, "desc":"远程恢复阵心 35 耐久"},
	"stars": {"title":"引星雷", "key":"3", "price":12, "cooldown":12.0, "desc":"落雷打击近处至多三个敌人"},
}
const SUPPLY_AMOUNT := [3,2]
var grain := 5
var stones := 6
var tier := 1
var skills := {}
var supply_masks := [0,0]
var plots := [-1.0,16.0,GROW_TIME,-1.0]
var pads := ["","","","","","","",""]
var barricades := [0,0,0,0]
var core := CORE_MAX
var wave := 0
var clock := 100.0
var active := false
var pending := 0
var spawn_clock := 0.0
var weapon := "staff"
var path := ""
var hostiles: Array = []
var guards: Array = []
var devices := [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var harvests := 0
var expedition := {}

func _init(profile := "") -> void:
	if profile.is_empty(): return
	path=profile.get_basename()+".hill-farm.json"
	if not FileAccess.file_exists(path): return
	var data: Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("format") not in ["hill-farm-1","hill-farm-2"]: return
	grain=maxi(0,int(data.get("grain",5)))
	stones=maxi(0,int(data.get("stones",6)))
	tier=clampi(int(data.get("tier",1)),1,EXPANSIONS.size()+1)
	harvests=maxi(0,int(data.get("harvests",0)))
	for id in SKILLS:
		if data.get("skills",{}) is Dictionary and data.get("skills",{}).has(id):
			skills[id]=clampf(float(data.skills[id]),0,SKILLS[id].cooldown)
	for i in mini(data.get("supply_masks",[]).size(),2):
		supply_masks[i]=int(data.supply_masks[i]) & 7
	for i in mini(data.get("plots",[]).size(),plots.size()):
		plots[i]=clampf(float(data.plots[i]),-1,GROW_TIME)
	for i in mini(data.get("pads",[]).size(),pad_count()):
		if data.pads[i] in COST: pads[i]=data.pads[i]
	var saved_barricades: Variant=data.get("barricades")
	if saved_barricades is Array:
		for lane in mini(saved_barricades.size(),barricades.size()):
			barricades[lane]=clampi(int(saved_barricades[lane]),0,BARRICADE_MAX)
	core=clampi(int(data.get("core",CORE_MAX)),0,core_capacity())
	wave=clampi(int(data.get("wave",0)),0,9999)
	clock=clampf(float(data.get("clock",100)),0,100)
	active=bool(data.get("active",false)) and core>0
	pending=clampi(int(data.get("pending",0)),0,32) if active else 0
	spawn_clock=clampf(float(data.get("spawn_clock",0)),0,4)
	if data.get("weapon") in RANGED_WEAPONS:
		weapon=data.weapon
	if data.get("guards") is Array:
		for guard in data.guards.slice(0,pad_count()*3):
			if guard is Dictionary and guard.has_all(["station","x","z"]) and int(guard.station) in range(pad_count()):
				guards.append(guard)
	if data.get("devices") is Array:
		for i in mini(pad_count(),data.devices.size()): devices[i]=clampf(float(data.devices[i]),0,10)
	if not active and data.get("expedition") is Dictionary and int(data.expedition.get("kind",-1)) in [0,1]:
		expedition=data.expedition
	if active and data.get("hostiles") is Array:
		for unit in data.hostiles.slice(0,32):
			if unit is Dictionary and unit.has_all(["x","z","hp","gate"]) and float(unit.hp)>0:
				hostiles.append(unit)
	if data.format=="hill-farm-1":
		for kind in COST:
			stones+=maxi(0,int(data.get("kits",{}).get(kind,0)))*COST[kind].y
		if not expedition.is_empty():
			for i in 3:
				if int(expedition.get("mask",0)) & (1<<i): gather(int(expedition.kind),i)
			expedition.erase("mask")

func save() -> Error:
	if path.is_empty(): return OK
	return Profile.write_record({"format":"hill-farm-2","grain":grain,"stones":stones,"tier":tier,"skills":skills,
		"supply_masks":supply_masks,"plots":plots,"pads":pads,"barricades":barricades,"core":core,"wave":wave,"clock":clock,
		"active":active,"pending":pending,"spawn_clock":spawn_clock,"weapon":weapon,"hostiles":hostiles,
		"harvests":harvests,"expedition":expedition,"guards":guards,"devices":devices},path)

func crop_stage(i: int) -> int:
	return 0 if plots[i]<0 else (2 if plots[i]>=GROW_TIME else 1)

func tend(i: int) -> bool:
	match crop_stage(i):
		0: plots[i]=0.0
		2:
			plots[i]=-1.0
			grain+=4
			harvests+=1
		_: return false
	return true

func pad_count() -> int: return 4+2*(tier-1)
func core_capacity() -> int: return CORE_MAX+60*(tier-1)

func can_afford(cost: Vector2i) -> bool:
	return grain>=cost.x and stones>=cost.y

func build(i: int, kind: String) -> bool:
	if i<0 or i>=pad_count() or not COST.has(kind) or pads[i]!="" or core<=0: return false
	var cost: Vector2i=COST[kind]
	if not can_afford(cost): return false
	grain-=cost.x
	stones-=cost.y
	pads[i]=kind
	return true

func expand_sect() -> bool:
	if tier>EXPANSIONS.size() or active or core<=0: return false
	var cost: Vector2i=EXPANSIONS[tier-1]
	if not can_afford(cost): return false
	grain-=cost.x
	stones-=cost.y
	tier+=1
	core+=60
	return true

func fortify_pass(lane: int) -> bool:
	var durability: int=barricades[lane]
	if core<=0 or durability>=BARRICADE_MAX: return false
	var cost:=BARRICADE_COST if durability==0 else Vector2i(BARRICADE_REPAIR,0)
	if not can_afford(cost): return false
	grain-=cost.x
	stones-=cost.y
	barricades[lane]=mini(BARRICADE_MAX,durability+55) if durability>0 else BARRICADE_MAX
	return true

func learn(id: String) -> bool:
	if core<=0 or not SKILLS.has(id) or skills.has(id) or stones<SKILLS[id].price: return false
	stones-=int(SKILLS[id].price)
	skills[id]=0.0
	return true

func gather(kind: int, index: int) -> bool:
	if (supply_masks[kind] & (1<<index)) != 0: return false
	supply_masks[kind] |= 1<<index
	if kind==0: grain+=SUPPLY_AMOUNT[0]
	else: stones+=SUPPLY_AMOUNT[1]
	return true
