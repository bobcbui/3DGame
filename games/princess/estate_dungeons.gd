extends RefCounted

const Store := preload("res://scripts/space_inventory.gd")
const Beast := preload("res://games/princess/princess_wildling.gd")
const Vault := preload("res://games/princess/estate_vault.gd")
const Pets := preload("res://games/princess/estate_pet_data.gd")
const RUNS := [
	{"name":"苔光遗庭","power":155,"reward":3,"waves":[[1,1,8],[4,36],[Beast.Fauna.ELDER]]},
	{"name":"霜羽石窟","power":210,"reward":5,"waves":[[9,9,2],[8,38,21],[Beast.Fauna.NINE_TAILS,32]]},
	{"name":"熔星神殿","power":290,"reward":8,"waves":[[5,39,29],[40,41],[Beast.Fauna.WYRM,35]]},
]

var arena: Vault
var roster: Array[Beast]=[]
var _pack:Dictionary={}
var index:=-1
var wave:=0
var wait:=0.0
var cleared:=false
var settled:=false
var _contact_left:=0.
var origin: Vector3
var heading: float
var was_inside: bool
var was_stowed: bool
var previous_health: int

func active() -> bool:
	return is_instance_valid(arena)

func can_exit(at: Vector3) -> bool:
	return active() and (_contact_left<=0. if cleared else at.distance_to(Vault.PORTAL)<2.6)

func start(game,id: int) -> void:
	if active() or id<0 or id>=RUNS.size(): return
	if game.inventory.hunter_level()<Store.LEVEL_CAP:
		game._note("达到 Lv.20 后开放副本")
		return
	if game.room.mode!=game.Room.Mode.SOLO:
		game._note("副本为单人挑战，请先退出同游房间")
		return
	if game.building or game.underground or game.visits.active() or game.visits.crossing() or game.mounted or game.activities.car or game._in_transit() or game._teleporting or game.activities.hunt_active:
		game._note("请先结束活动，回到地表或自己的城堡")
		return
	if game.health<=0:
		game._note("恢复气血后再进入副本")
		return
	if not game.player.is_on_floor():
		game._note("请在平地站稳后进入副本")
		return
	if not game._trial.is_empty(): game._return_trial()
	# Solo bell practice otherwise stays frozen and limits AoE to one target.
	if game.outings.bells.busy(): game.outings.bells.leave(game.inventory.player_id())
	index=id
	origin=game.player.global_position
	heading=game.yaw
	was_inside=game.indoors
	was_stowed=game.holstered
	previous_health=game.health
	wave=0
	wait=1.35
	cleared=false
	settled=false
	_contact_left=0.
	arena=Vault.new()
	arena.name="AdventureVault"
	game.estate.add_child(arena)
	arena.build(game,index)
	game.combat.clear()
	game._clear_weapon_input()
	game.indoors=false
	game._set_holstered(false)
	game.weapon_hand.show()
	game.health=100
	game._walk_to(Vault.START)
	game._show("")
	game._note(RUNS[index].name+" · 三波挑战，击败首领获得星晶")

func _next_wave(game) -> void:
	var lineup: Array=RUNS[index].waves[wave]
	wave+=1
	for i in lineup.size():
		var x: float=(i-(lineup.size()-1)*.5)*6
		var at:=Vault.BASE+Vector3(x,.06,-8.5+absf(x)*.42)
		if at.distance_to(game.player.position)<6: at.z=7.5
		var creature:=Beast.new()
		creature.in_vault=true
		creature.setup(at,lineup[i],Store.LEVEL_CAP)
		if creature.kind==5:
			creature.bite_warning.connect(game.combat_audio.growl.bind(game.player))
		creature.maximum=roundi(creature.maximum*(1.0+index*.32))
		creature.health=creature.maximum
		game.estate.add_child(creature)
		roster.append(creature)
		_pack[creature.get_instance_id()]=creature
		game._wildlings.append(creature)
		game._burst(at+Vector3.UP*.12,Vault.TONES[index],1.5)
	game._note("第 %d 波  ·  %s"%[wave,Beast.SPECIES[lineup[0]][0]])

func step(game,delta: float) -> void:
	if _contact_left>0.:
		_contact_left=maxf(0.,_contact_left-delta)
		if _contact_left<=0. and cleared and settled:
			game._note("通关 %s · 星晶 +%d　按 O 从属性页打开武器库精炼"%[RUNS[index].name,RUNS[index].reward])
		elif _contact_left<=0. and not cleared and roster.is_empty() and wait>0.:
			game._note("波次完成 · 恢复 22 点气血")
	if cleared: return
	if roster.is_empty():
		wait-=delta
		if wait<=0: _next_wave(game)
		return
	# A burn may remove a beast or finish this wave during the step.
	for beast:Beast in roster.duplicate():
		var burn:=beast.step_burn(delta)
		if burn>0:
			_apply_damage(game,beast,burn)
			if beast.health<=0: continue
		var before:int=game.health
		game.combat.step_foe(game,beast,delta,_pack)
		if game.health<=0:
			leave(game,true)
			return
		if game.health<before: game.pet.engage(beast)

func _remove(game,beast: Beast) -> void:
	game._wildlings.erase(beast)
	roster.erase(beast)
	_pack.erase(beast.get_instance_id())
	if game.combat.target==beast: game.combat.target=null
	beast.collision_layer=0
	beast.queue_free()

func hit(game,beast: Beast,damage: int,reward: bool) -> void:
	if not active() or not beast in roster or cleared: return
	game.combat.target=beast
	game._shake_time=.18
	if reward: game.combat.energy=minf(100.0,game.combat.energy+28)
	var amount: int=game.armory.pve_damage(game._gear_id(),damage)
	if beast.kind==Beast.TIGER and beast.tiger_move==Beast.TigerMove.EXPOSED:
		amount=roundi(amount*1.5)
	if game.combat.is_fire(game.combat.equipped,game.combat.active_skill): beast.ignite(amount)
	_apply_damage(game,beast,game.combat.gear.damage(amount),game.combat.active_skill)
	if beast.health>0: game.pet.engage(beast)

func pet_attack(game,beast:Beast,pet_id:String) -> bool:
	if not active() or cleared or beast not in roster or beast.health<=0: return false
	_apply_damage(game,beast,Pets.damage(pet_id,game.inventory.hunter_level()),-1,pet_id)
	return true

func _apply_damage(game,beast:Beast,amount:int,slot:=-1,pet_id:="") -> void:
	var before:=beast.health
	beast.health=maxi(0,beast.health-amount)
	var delay:float
	if pet_id.is_empty():
		delay=game.combat.contact(game,beast,before-beast.health,game.combat.equipped,slot,game.combat.blade_step)
	else:
		delay=game.activities.pet_contact(game,beast,before-beast.health,game.player.global_position,pet_id)
	if beast.health>0: return
	# A finishing volley can land on several actors at different times.
	# Keep the reward durable immediately and reveal it after the last hit.
	_contact_left=maxf(_contact_left,delay+.12)
	_remove(game,beast)
	if not roster.is_empty(): return
	if wave<RUNS[index].waves.size():
		wait=2.3
		game.health=mini(100,game.health+22)
		return
	cleared=true
	_settle(game)

func _settle(game) -> bool:
	if not cleared or not active(): return false
	if settled: return true
	var next: Dictionary=game.inventory.snapshot()
	var counts: Dictionary=next.settings.get("dungeon_clears",{})
	counts[str(index)]=int(counts.get(str(index),0))+1
	next.settings.dungeon_clears=counts
	for lineup: Array in RUNS[index].waves:
		for kind: int in lineup: Store.record_beast(next.settings,kind)
	next.settings.star_crystals=game.armory.crystals()+int(RUNS[index].reward)
	if game.inventory.commit(next)!=OK:
		game._note("奖励未写入，按 F 重试")
		return false
	settled=true
	return true

func leave(game,failed:=false) -> void:
	if not active() or (cleared and not _settle(game)): return
	while not roster.is_empty(): _remove(game,roster.back())
	game._clear_weapon_input()
	game.combat.clear()
	game.health=previous_health
	game._walk_to(origin,heading)
	game.indoors=was_inside
	game._set_holstered(was_stowed)
	game.weapon_hand.visible=not was_inside
	arena.queue_free()
	arena=null
	game._show("")
	if failed: game._note("挑战失败 · 未消耗星晶，可在手记重试")
	elif not cleared: game._note("已退出挑战 · 未结算奖励")
	else: game._note("通关奖励已入库 · 按 O 从属性页打开武器库")

func description() -> String:
	if cleared and _contact_left>0.: return "第 %d / 3 波"%wave
	if cleared:
		return "通关 · 星晶 +%d　F 返回"%RUNS[index].reward if settled else "按 F 重试保存奖励"
	if roster.is_empty(): return "第 %d 波即将开始 · L 可退出"%(wave+1)
	return "第 %d / 3 波 · 剩余 %d　L 退出"%[wave,roster.size()]

func panel(hud) -> void:
	var body: VBoxContainer=hud._page_body
	if active():
		body.add_child(hud._heading(RUNS[index].name+"　·　"+description(),"journal",16))
		var caption:="返回出发点" if cleared else "放弃本次挑战并返回"
		body.add_child(hud._shortcut(caption,"","map",hud.dungeon_requested.emit.bind(-1),true))
		return
	if hud.armory.inventory.hunter_level()<Store.LEVEL_CAP: return
	var counts: Dictionary=hud.armory.inventory.preference("dungeon_clears",{})
	body.add_child(hud._heading("满级副本　·　星晶 %d"%hud.armory.crystals(),"weapon",16))
	body.add_child(hud._paragraph("单人挑战三波敌人，通关可重复获得星晶。按 O，从属性页进入武器库精炼。",13))
	for i in RUNS.size():
		var run: Dictionary=RUNS[i]
		var chief: String=Beast.SPECIES[run.waves[-1][0]][0]
		var caption:="%s · %s　推荐战力 %d　星晶 ×%d　通关 %d 次"%[run.name,chief,run.power,run.reward,counts.get(str(i),0)]
		body.add_child(hud._shortcut(caption,"","map",hud.dungeon_requested.emit.bind(i),i==0))
