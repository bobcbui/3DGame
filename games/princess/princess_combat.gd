extends RefCounted

const SparringPost := preload("res://games/princess/estate_sparring_post.gd")
const Target := preload("res://engine/world/training_plate.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
enum Weapon { SWORD, STAFF, BOW }
const WIRE_WEAPONS := [1,3,4]
enum Skill { NORMAL, TECHNIQUE, BURST, CHARGED, FINISHER }
const TITLES := ["玫瑰长剑","流萤法杖","湖光长弓"]
const LOADOUTS := [
	[["迎锋",.55,2.8,34],["追影",4.,5.,52],["回旋",7.,4.,54],["守心",12.,3.,40],["落霞",18.,5.,95]],
	[["星芒",.85,26.,39],["霜环",5.,24.,48],["春潮",9.,22.,45],["流火",12.,25.,65],["星陨",20.,26.,100]],
	[["光矢",.65,37.,30],["双星",4.,32.,57],["跃风",8.,30.,38],["散华",12.,28.,55],["流星雨",18.,34.,85]]
]
const VaultBurst:=preload("res://games/princess/estate_vault_burst.gd")
const AreaPreview:=preload("res://games/princess/estate_skill_area.gd")
const Fx := preload("res://games/princess/estate_skill_fx.gd")
const EXTRA := [
	[["破空",5.,16.,54],["焰轮",12.,5.,72],["掠影",9.,6.,62]],
	[["连雷",7.,25.,62],["花潮",15.,6.,44],["冰绽",13.,26.,83]],
	[["扇射",6.,24.,50],["贯星",9.,38.,72],["爆矢",12.,33.,84]]
]
const EXTRA_TIPS := [
	["剑气沿直线穿过敌人","旋斩周围敌人，减伤 3 秒","向前突进，闪避并攻击沿途敌人"],
	["电光跳向落点周围的敌人","自身与 6 米内队友各回复 22 点生命，同时攻击范围内的敌人","冰晶在落点爆开，范围 5 米"],
	["五道光矢覆盖前方扇形区域","穿透直线上的敌人","光矢在落点爆开，范围 3.5 米"]
]
const SUPPORT := [["愈合",18.],["疾行",16.],["星盾",22.],["振奋",25.],["共鸣",45.]]
# Keep combat and LAN skill IDs independent of the order on the hotbar.
const SKILL_KEYS := [KEY_E,KEY_R,KEY_T,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]
const ITEM_KEYS := [KEY_X,KEY_C]
const BAR_ORDER := [0,11,12,1,2,3,4,10]
const BAR_SETTING := "estate_combat_bar"
var bar_order := BAR_ORDER.duplicate()
const FIRE_SKILLS := [11,3,12]
const CHAIN_SLOT := 10
const FAN_SLOT := 10
const BLOOM_SLOT := 11
const BLOOM_HEAL := 22
const Gear:=preload("res://games/princess/estate_combat_gear.gd")
const DASH_COST := 50.
const Evade:=preload("res://games/princess/estate_evade_window.gd")
var evade:=Evade.new()
const STOW_DELAY := 5.0
var gear:Gear
var dodge_cost:=DASH_COST
var stamina_regen:=10.
var stow_left:=0.
const SWORD_CHAIN := ["slash", "rising_slash", "finishing_slash"]
const CHAIN_SECONDS := 1.05
const FINISH_ANGLE := .96
var blade_step := 0
var _chain_left := 0.
var equipped := Weapon.SWORD:
	set(value):
		if value != equipped: end_chain()
		equipped = value
var active_skill := 0
var cooldowns := []
var shared := [0.,0.,0.,0.,0.]
var endurance := 100.
var energy := 100.
var aim_left:=0.
var _turn_left:=0.
var _turn_to:=0.
var _normal_pixel:=Vector2.INF
var brake_left:=0.
var motion_left := 0.
var evasive := false
var motion := Vector3.ZERO
var motion_speed := 0.
var target: Node3D
var _cycle_order:Dictionary[int,int]={}
var _cycle_left:=0.
var _retry_left:=0.
var automatic := false:
	set(value):
		if not value: _retry_left=0.
		automatic=value
var guard := 0.
var haste := 0.
var resonance := 0.
var _swing := 0.
const FOLLOW_UP:=.16
var queued_slot:=-1
var _queued_area:AreaPreview
var _queued_weapon:=-1
const HOLD_DELAY:=.5
var held_slot:=-1
var held_key:Key=KEY_NONE
var _held_time:=0.

func _init() -> void:
	for row in LOADOUTS:
		var timers: Array[float]=[]
		timers.resize(10+EXTRA[0].size())
		cooldowns.append(timers)

func refresh_gear() -> void:
	var stats:=gear.stats()
	dodge_cost=stats.dodge_cost
	stamina_regen=stats.regen

func keep_drawn() -> void:
	stow_left=STOW_DELAY

func ready_to_stow() -> bool:
	# Successful attacks refresh stow_left. A distant or blocked target can
	# keep auto-attack retrying even after the encounter has ended.
	return stow_left<=0. and queued_slot<0 and _swing<=0. and motion_left<=0. and aim_left<=0.

static func shows_recipients(weapon:int,slot:int) -> bool:
	return (weapon==Weapon.STAFF and slot==CHAIN_SLOT) or (weapon==Weapon.BOW and slot==FAN_SLOT)

static func is_fire(weapon:int,slot:int) -> bool:
	return FIRE_SKILLS[weapon]==slot

func loadout() -> Array:
	return LOADOUTS[equipped]

static func weapon_skill(weapon:int,slot:int) -> Array:
	if slot>=0 and slot<5: return LOADOUTS[weapon][slot]
	if slot>=10 and slot<10+EXTRA[weapon].size(): return EXTRA[weapon][slot-10]
	return []

static func skill_for(weapon:int,slot:int) -> Array:
	return SUPPORT[slot-5] if slot>=5 and slot<10 else weapon_skill(weapon,slot)

func skill(slot: int) -> Array:
	return skill_for(equipped,slot)

func load_bar(saved:Variant) -> void:
	stop_hold()
	bar_order = BAR_ORDER.duplicate()
	if not saved is Array or saved.size()!=SKILL_KEYS.size(): return
	var order := []
	for id:Variant in saved:
		if not (id is int or id is float) or int(id)!=id: return
		if id<0 or id>=10+EXTRA[0].size() or int(id) in order: return
		order.append(int(id))
	if order[SKILL_KEYS.find(KEY_E)]==Skill.NORMAL: bar_order=order

func with_skill(index:int,slot:int) -> Array:
	if index<0 or index>=bar_order.size() or SKILL_KEYS[index]==KEY_E: return []
	if slot<=Skill.NORMAL or slot>=10+EXTRA[0].size(): return []
	var next:=bar_order.duplicate()
	var previous:=next.find(slot)
	if previous>=0: next[previous]=next[index]
	next[index]=slot
	return next

func remaining(slot: int) -> float:
	return cooldowns[equipped][slot] if slot<5 or slot>=10 else shared[slot-5]

func end_chain() -> void:
	blade_step = 0
	_chain_left = 0.

static func blade_action(slot:int,step:int) -> String:
	if slot==0: return SWORD_CHAIN[clampi(step-1,0,SWORD_CHAIN.size()-1)]
	return "thrust" if slot in [1,12] else "heavy"

func cancel_queued() -> void:
	if is_instance_valid(_queued_area): _queued_area.queue_free()
	_queued_area=null
	queued_slot=-1

func hold(slot:int,key:Key) -> void:
	stop_hold()
	held_slot=slot
	held_key=key

func repeating() -> bool:
	return _held_time>=HOLD_DELAY

func holding_area() -> bool:
	return held_slot>=0 and AreaPreview.PATTERNS[equipped].has(held_slot)

func cancel_hold() -> void:
	# Explicit cancellation also wins during the tap/hold decision window.
	if held_slot==Skill.NORMAL: automatic=false
	stop_hold()

func stop_hold() -> void:
	# A quick E tap still toggles target lock auto-attack. A sustained
	# press owns it only until the matching release.
	if held_slot==Skill.NORMAL and repeating(): automatic=false
	held_slot=-1
	held_key=KEY_NONE
	_held_time=0.

func _tick_hold(game,delta:float) -> void:
	if not game._locked or not game._skills_ready() or game.health<=0:
		game._clear_weapon_input()
		return
	_held_time+=delta
	if queued_slot>=0: return
	var slot:=held_slot
	var area:=holding_area()
	# During a long cooldown leave the view clear. Show the next footprint
	# just before it is due, using the latest pointer and player position.
	if area and not game._zone and remaining(slot)<=HOLD_DELAY and game._orbit_button==0:
		game._preview_skill(slot,held_key)
	if remaining(slot)>0. or (motion_left>0. and evasive): return
	if _swing>0. and not (slot>=5 and slot<10): return
	if area:
		if repeating() and game._zone and game._zone.allowed: game._end_zone(true,true)
	elif slot==Skill.NORMAL and is_instance_valid(target) and not game._attack_pixel().is_finite():
		# Use the existing range, obstruction and retry rules for a lock.
		if repeating(): automatic=not game.outings.bells.busy()
	else:
		cast(game,slot,true)
		if slot==Skill.NORMAL and repeating():
			automatic=is_instance_valid(target) and not game.outings.bells.busy()

func buffer_skill(slot:int,area:AreaPreview=null) -> bool:
	# Buffer a single deliberate attack. The toggle for automatic attacks
	# and instant support skills stay responsive during recovery.
	if slot==0 or (slot>=5 and slot<10) or remaining(slot)>0.: return false
	var recovery:=maxf(_swing,motion_left if evasive else 0.)
	if recovery<=0. or recovery>FOLLOW_UP: return false
	cancel_queued()
	queued_slot=slot
	_queued_weapon=equipped
	_queued_area=area
	return true

func _play_queued(game) -> void:
	var slot:=queued_slot
	var area:=_queued_area
	queued_slot=-1
	_queued_area=null
	if is_instance_valid(area):
		if area.confirm_point(game): cast(game,slot,true,area.point,area)
		else: game._note("技能位置受阻，已取消")
		area.queue_free()
	elif not AreaPreview.PATTERNS[equipped].has(slot):
		cast(game,slot,true)

func advance_timers(delta:float) -> void:
	stow_left=maxf(0.,stow_left-delta)
	for weapon in cooldowns.size():
		for n in cooldowns[weapon].size():
			cooldowns[weapon][n] = maxf(0.0,cooldowns[weapon][n]-delta)
	_swing = maxf(0.0,_swing-delta)
	_retry_left=maxf(0.,_retry_left-delta)
	_cycle_left=maxf(0.,_cycle_left-delta)
	if blade_step>0:
		_chain_left-=delta
		if _chain_left<=0.: end_chain()
	aim_left=maxf(0.,aim_left-delta)
	if aim_left<=0.: _turn_left=0.
	brake_left=.14 if motion_left>0. else maxf(0.,brake_left-delta)
	var regen_time:=maxf(0.,delta-motion_left) if evasive else delta
	motion_left = maxf(0.0,motion_left-delta)
	if motion_left<=0. and evade.origin.is_finite(): evade.after_motion(regen_time)
	for i in shared.size(): shared[i] = maxf(0.,shared[i]-delta)
	guard = maxf(0.,guard-delta)
	haste = maxf(0.,haste-delta)
	resonance = maxf(0.,resonance-delta)
	endurance = clampf(endurance+stamina_regen*regen_time,0.0,100.0)

func tick(game, delta: float) -> void:
	advance_timers(delta)
	if is_instance_valid(target) and target is Wildling and target.shielded:
		automatic=false
		if held_slot==Skill.NORMAL: stop_hold()
		if queued_slot==Skill.NORMAL: cancel_queued()
	if queued_slot>=0:
		if equipped!=_queued_weapon or not game._locked or not game._skills_ready(): cancel_queued()
		elif _swing<=0. and (motion_left<=0. or not evasive): _play_queued(game)
	if not valid_target(game,target):
		target = null
		automatic = false
	if held_slot>=0: _tick_hold(game,delta)
	if automatic and _retry_left<=0. and game._locked and not game.sandbox.active and _swing<=0 and remaining(0)<=0:
		cast(game,0,reaiming(game))

# During recovery the legs may strafe or backpedal. Keep the torso facing
# the selected actor instead of alternating between target and travel yaw.
func update_facing(game,delta:float,steering:=false) -> void:
	# Let the camera orbit freely. The avatar stays on the committed heading
	# until the blade makes contact or the projectile leaves the hand.
	if steering and motion_left<=0.:
		var pose:Fx.Pose=game.character.motion.combat
		if aim_left<=0. or pose.kind.is_empty() or pose.progress()>=Fx.Pose.CONTACT:
			_turn_left=0.
			game.character.rotation.y=rotate_toward(game.character.rotation.y,game.yaw+PI,game.CAMERA_TURN_SPEED*delta)
			return
	if _turn_left>0.:
		var weight:=minf(1.,delta/_turn_left)
		game.character.rotation.y=lerp_angle(game.character.rotation.y,_turn_to,weight)
		_turn_left=maxf(0.,_turn_left-delta)
		return
	if steering or not automatic or motion_left>0. or aim_left>.10 or not valid_target(game,target): return
	var gap:Vector3=aim_point(target)-game.player.global_position
	var reach:float=loadout()[0][2]
	if absf(gap.y)>minf(reach,14.) or Vector2(gap.x,gap.z).length_squared()>reach*reach: return
	if gap.x*gap.x+gap.z*gap.z<.01: return
	var facing:float=game.character.rotation.y
	game.character.rotation.y=rotate_toward(facing,atan2(gap.x,gap.z),delta*11.)
	aim_left=maxf(aim_left,delta)

func valid_target(game,node) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_inside_tree(): return false
	if node is Wildling and node.health<=0: return false
	return game.player.global_position.distance_to(node.global_position)<=44.

func cycle(game,step := 1) -> void:
	var list := _nearby(game,game.player.global_position,44.)
	list = list.filter(func(unit): return _line_open(game,aim_point(unit)))
	# During a short burst of Tab presses preserve order as the pack crosses,
	# removing expired targets and appending newcomers. Shift+Tab retraces it.
	if _cycle_left<=0. or not is_instance_valid(target) or not _cycle_order.has(target.get_instance_id()):
		_cycle_order.clear()
	var cost:Dictionary[Node3D,float]={}
	for unit in list:
		var previous:int=_cycle_order.get(unit.get_instance_id(),-1)
		cost[unit]=float(previous) if previous>=0 else _cycle_order.size()+_selection_cost(game,unit)
	list.sort_custom(func(a,b):return cost[a]<cost[b])
	_cycle_order.clear()
	for index in list.size(): _cycle_order[list[index].get_instance_id()]=index
	_cycle_left=1.4
	var i := list.find(target) if is_instance_valid(target) else -1
	target = list[posmod(i+step if i>=0 else (0 if step>0 else -1),list.size())] if list else null
	automatic = false

func _selection_cost(game,unit:Node3D) -> float:
	var feet:Vector3=game.player.global_position
	var distance:=feet.distance_to(unit.global_position)
	if equipped==Weapon.SWORD: return distance
	var camera:Camera3D=game.camera
	var aim:=aim_point(unit)
	if camera.is_position_behind(aim): return distance+60.
	var pixel:=camera.unproject_position(aim)
	var screen:=Vector2(game.viewport.size)
	if not Rect2(Vector2.ZERO,screen).has_point(pixel): return distance+60.
	# Prefer visible enemies near the centre over a similar-distance enemy
	# hidden by the player. The camera and pointer never move on selection.
	var foot:=camera.unproject_position(feet)
	var head:=camera.unproject_position(feet+Vector3.UP*1.75)
	var offset:=Geometry2D.get_closest_point_to_segment(pixel,foot,head)-pixel
	var covered:=offset.length()<foot.distance_to(head)*.19
	return distance+pixel.distance_to(screen*.5)/screen.y*9.+(5. if covered else 0.)

func clear() -> void:
	_normal_pixel=Vector2.INF
	evade.reset()
	_cycle_order.clear()
	end_chain()
	stop_hold()
	cancel_queued()
	automatic = false
	target = null
	aim_left=0.
	_turn_left=0.
	brake_left=0.
	motion_left = 0.0

func defend(damage: int) -> int:
	return 0 if motion_left > 0.0 and evasive else (roundi(damage*.35) if guard>0 else damage)

func step_foe(game,beast:Wildling,delta:float,pack:Dictionary={}) -> void:
	# A dash can move us outside the strike before invulnerability is tested.
	# Only acknowledge an evade when a live strike actually finished.
	var pouncing:=beast.kind==Wildling.TIGER and beast.tiger_move==Wildling.TigerMove.POUNCE and not beast.struck
	var before:=beast.position
	var preparing:=beast.warmup>0.
	var damage:=beast.step(delta,game.player.position,pack)
	if beast.warmup>0. and beast.position.distance_to(game.player.position)<=beast.attack_range+3.:
		keep_drawn()
	if beast.in_vault and beast.attack and beast.attack.tier==Wildling.Fauna.Tier.BOSS:
		if not preparing and beast.warmup>0.:
			game.combat_audio.landing(beast.attack,&"omen",game.player,0.)
		elif preparing and beast.warmup<=0. and beast.recovery>0.:
			# The area still erupts when the player has moved away.
			VaultBurst.release(game,beast.attack)
	if damage>0:
		receive_hit(game,damage,beast)
	elif preparing and beast.warmup<=0. and beast.recovery>0.:
		missed_strike(game,beast)
	elif pouncing and evade.crossed_origin(beast,before):
		missed_strike(game,beast)

func missed_strike(game,beast:Wildling) -> void:
	if not (evasive and motion_left>0.) and not evade.awaiting_echo(beast): return
	if evade.origin.is_finite():
		evade.resolve(game,beast,false)
	elif beast.attack and beast.in_vault and beast.attack.tier==Wildling.Fauna.Tier.BOSS:
		game.cues.evaded()

static func restore(game,amount:int) -> int:
	if game.health<=0: return 0
	var gain:=mini(100-game.health,game.combat.gear.healing(amount))
	if gain>0:
		game.health+=gain
		game.cues.restored(gain)
	return gain

func receive_hit(game,damage:int,source:Wildling=null) -> void:
	keep_drawn()
	damage=gear.taken(damage)
	var taken:=defend(damage)
	if (taken==0 or evade.awaiting_echo(source)) and evade.resolve(game,source,true): return
	game.health-=taken
	if taken>0: game.character.motion.play_hit_response(taken,taken<damage)
	game.cues.defend(damage,taken)

# Combat resolves immediately. Time the visual response to the projectile
# that was fired, independently of later gear changes or auto-attacks.
func contact(game,beast:Wildling,damage:int,weapon:int,slot:int,step:=0,attacker:=Vector3.INF) -> float:
	var burn:=slot<0
	var tint:=Fx.FIRE if burn or is_fire(weapon,slot) else [Fx.SUN,Fx.ICE,Color("ffe590")][weapon] as Color
	var origin:Vector3=attacker if attacker.is_finite() else game.player.global_position
	var delay:=contact_delay(weapon,slot,step,origin,aim_point(beast))
	var strength:=1.
	var move:=""
	if not burn and weapon==Weapon.SWORD:
		move=blade_action(slot,step)
		strength=1.45 if move in ["finishing_slash","heavy"] else (1.08 if move=="rising_slash" else .87)
	elif not burn:
		move="bow_release" if weapon==Weapon.BOW else "cast"
		if weapon==Weapon.STAFF and slot==CHAIN_SLOT: tint=Fx.LILAC
		if weapon==Weapon.BOW and slot==11: strength=1.15
	if delay>0. and is_fire(weapon,slot): beast.align_burn(delay)
	game.cues.strike(beast,damage,tint,delay,burn,strength,attacker,slot==4 and weapon!=Weapon.SWORD,"",move)
	return delay

static func contact_delay(weapon:int,slot:int,step:int,origin:Vector3,destination:Vector3) -> float:
	if slot<0: return 0.
	if weapon==Weapon.SWORD: return Fx.Pose.DURATIONS[blade_action(slot,step)]*Fx.Pose.CONTACT
	if slot==4: return Fx.Skyfall.FIRST_HIT
	if weapon==Weapon.STAFF and slot==CHAIN_SLOT: return Fx.release_time(false)+Fx.Chain.SPLIT
	if weapon==Weapon.STAFF and slot==BLOOM_SLOT: return 0.
	var source:=origin+Vector3.UP*1.32
	if weapon==Weapon.BOW and slot==11:
		# The front of the piercing shot sweeps the whole line at the same
		# speed. A short-range target must not wait for a normal shot's minimum.
		return Fx.release_time(true)+Fx.pierce_time(maxf(0.,source.distance_to(destination)-.85))
	return Fx.release_time(weapon==Weapon.BOW)+Fx.flight_time(source.distance_to(destination))*.92

func dash(game, heading: Vector3) -> bool:
	if game.mounted or not game.player.is_on_floor() or motion_left > 0.0 or endurance < dodge_cost:
		return false
	cancel_queued()
	_turn_left=0.
	endurance -= dodge_cost
	game.combat_audio.play(&"dodge")
	_move(heading,12.8,Evade.DURATION,true)
	evade.begin(game)
	aim_left=motion_left+.14
	game.character.play_dodge_pose(heading,motion_left)
	Fx.slipstream(game,heading,game.player.global_position)
	game.combat_link.cast(game,equipped,-1,0,game.player.global_position+heading)
	game._burst(game.player.global_position+Vector3.UP*.09,Color("bfe6dc"),.95)
	return true

func _move(heading: Vector3,speed: float,duration: float,dodging: bool) -> void:
	evade.reset()
	motion = heading
	motion_speed = speed
	motion_left = duration
	evasive = dodging

# The server owns damage immediately. Delay only its presentation until contact.
static func target_health(beast:Wildling) -> int:
	var pending:=int(beast.visual.get_meta("pending_damage",0)) if is_instance_valid(beast.visual) else 0
	return clampi(beast.health+pending,0,beast.maximum)

func caption() -> String:
	if not is_instance_valid(target): return ""
	if target.has_meta("relay_bell"): return "接力钟"
	if target is SparringPost: return "庄园练剑木桩"
	if target is Target: return "训练靶盘 %d" % (int(target.get_meta("target_id"))+1)
	if target is Wildling: return "%s  Lv.%d   %d / %d%s" % [Wildling.SPECIES[target.kind][0],target.level,target_health(target),target.maximum,target.combat_hint()]
	return ""

func aim_point(node: Node3D) -> Vector3:
	if node.has_meta("relay_bell"): return node.global_position+Vector3.DOWN*.47
	if node is SparringPost: return node.global_position+Vector3.UP*1.14
	return node.impact_center() if node is Wildling else node.global_position

# One description drives both the local hit test and the spectator's effects.
# Only cast() below applies costs, movement, healing, targets or damage.
class SkillCast:
	var weapon:int
	var slot:int
	var reach:float
	var move:String
	var forward:Vector3
	var point:Vector3
	var center:Vector3
	var radial:=false
	var radius:=0.
	var fan:=false
	var half_angle:=0.
	var line_width:=0.
	var cleave:=false

	# Give the five visible streaks to separate confirmed recipients in
	# angular order. Unclaimed lanes still reach the edge of an empty fan.
	# This is a display budget, not a cap on how many units can be hit.
	func fan_targets(at:Vector3,units:Array[Node3D]) -> Array[Node3D]:
		var lanes:Array[Node3D]=[]
		lanes.resize(5)
		var points:Array[Node3D]=units.duplicate()
		if points.size()>5:
			points.sort_custom(func(a,b):return at.distance_squared_to(a.global_position)<at.distance_squared_to(b.global_position))
			points.resize(5)
		var angle:=func(unit:Node3D) -> float:
			return forward.signed_angle_to((unit.global_position-at).slide(Vector3.UP),Vector3.UP)
		points.sort_custom(func(a,b):return angle.call(a)<angle.call(b))
		var first:=0
		for i in points.size():
			var preferred:=roundi(2.+2.*float(angle.call(points[i]))/half_angle)
			var lane:=clampi(preferred,first,5-points.size()+i)
			lanes[lane]=points[i]
			first=lane+1
		return lanes

	func play(game,actor:MorphAvatar,view:Node3D,focus:Node3D,links:Array[Node3D]=[]) -> void:
		var at:=actor.global_position
		var source:=at+Vector3.UP*1.32
		var fiery:bool=FIRE_SKILLS[weapon]==slot
		var color:Color=Fx.FIRE if fiery else [Color("ff9872"),Color("84caff"),Color("ffe590")][weapon]
		var arrival:=0.
		var line_end:=AreaPreview.path_end(game,source,forward,reach) if line_width>0 or fan else point
		if weapon==Weapon.SWORD:
			Fx.blade(game,actor,view,move,forward,reach,radial,FINISH_ANGLE,color)
			match slot:
				10: Fx.crescent(game,source,line_end,Fx.SUN)
				11: Fx.petals(game,source,Fx.SUN,2.2,true)
				12: Fx.crescent(game,source,line_end,Fx.MINT)
				3: Fx.Sigil.cast(game,at,1.2,Fx.LILAC)
		else:
			var magic:=weapon==Weapon.STAFF
			var eyes:float=actor.eye_y*actor.model.scale.y*actor.scale.y
			var release:=at+Vector3.UP*clampf(eyes*(.87 if magic else .94),1.1,2.1)+forward*.34
			if magic and slot==4:
				actor.motion.raise_stars()
				Fx.StarRise.cast(game,view,forward)
			elif not radial: actor.motion.aim_ranged(line_end-release)
			if magic:
				color=[Fx.ICE,Color("86deff"),Fx.MINT,Fx.FIRE,Fx.LILAC][slot] if slot<5 else [Fx.LILAC,Fx.MINT,Fx.ICE][slot-10]
			var pulse:MeshInstance3D
			if slot!=4 and not (magic and slot==BLOOM_SLOT):
				pulse=Fx.gather(game,release,color,not magic,view)
				arrival=Fx.release_time(not magic)+Fx.flight_time(release.distance_to(line_end))*.92
			if magic and slot==BLOOM_SLOT:
				Fx.bloom(game,actor)
			elif magic and slot==CHAIN_SLOT:
				arrival=Fx.release_time(false)+Fx.Chain.SPLIT
				Fx.Chain.cast(game,pulse,point,links,Fx.release_time(false))
			elif fan:
				var lanes:=fan_targets(at,links)
				for i in lanes.size():
					var unit:=lanes[i]
					if unit:
						Fx.bolt(game,pulse,game.combat.aim_point(unit),color,true,false,unit)
					else:
						var dir:=forward.rotated(Vector3.UP,(i-2)*half_angle*.5)
						var end:=line_end if i==2 else AreaPreview.path_end(game,source,dir,reach)
						Fx.bolt(game,pulse,end,color,true)
			elif not magic and slot==11:
				Fx.pierce(game,pulse,source,line_end,color)
			elif slot!=4:
				if slot==1 and not magic:
					for sign_x in [-1,1]: Fx.bolt(game,pulse,point,color,true,false,focus,forward.cross(Vector3.UP)*.19*sign_x)
				else:
					Fx.bolt(game,pulse,line_end,color,not magic,slot>=10,focus)
				if slot==12: Fx.petals(game,point,color,2.,false,arrival)
		if radius>0:
			var surface:=Fx.Sigil.cast(game,center,radius,color,arrival)
			if fiery:
				Wildling.Fire.field(game,center,radius,weapon==Weapon.SWORD,arrival,surface)
			elif weapon==Weapon.STAFF and slot in [1,12]:
				Fx.frost(game,center,radius,arrival,surface)
			elif slot==4 and weapon!=Weapon.SWORD:
				Fx.Skyfall.cast(game,center,radius,color,weapon==Weapon.BOW,surface)

static func describe(weapon:int,slot:int,step:int,at:Vector3,point:Vector3,heading:Vector3,amplified:bool) -> SkillCast:
	var action:=SkillCast.new()
	action.weapon=weapon
	action.slot=slot
	action.forward=heading
	action.point=point
	action.center=point
	action.reach=weapon_skill(weapon,slot)[2]
	action.move=blade_action(slot,step) if weapon==Weapon.SWORD else ("cast" if weapon==Weapon.STAFF else "bow_release")
	action.cleave=action.move=="finishing_slash"
	var shape:Array=AreaPreview.PATTERNS[weapon].get(slot,[])
	if shape:
		match shape[0]:
			AreaPreview.Shape.SELF:
				action.radial=true
				action.center=at
				action.radius=shape[1]
			AreaPreview.Shape.GROUND: action.radius=shape[1]
			AreaPreview.Shape.FAN:
				action.fan=true
				action.half_angle=shape[1]
			AreaPreview.Shape.LINE: action.line_width=shape[1]
	if amplified: action.radius=maxf(action.radius,3.5)
	return action

static func support_fx(game,at:Vector3,index:int) -> void:
	var tint:Color=[Fx.MINT,Fx.ICE,Fx.LILAC,Fx.SUN,Color("ff9d76")][index-5]
	Fx.Sigil.cast(game,at,1.48,tint)
	if index!=7: Fx.petals(game,at,tint,1.45,true)

static func turn_duration(angle:float) -> float:
	var arc:=absf(angle)
	return minf(.12,.055+arc*.024) if arc>.25 else 0.

func reaiming(game) -> bool:
	# E at the same point toggles the auto-attack. A deliberate move and
	# a new press should redirect the next available swing instead.
	if remaining(0)>0. or _swing>0.: return false
	var pixel:Vector2=game._attack_pixel()
	return pixel.is_finite() and pixel.distance_squared_to(_normal_pixel)>16.

func cast(game,index: int,manual := false,aim:=Vector3.INF,zone:AreaPreview=null,pixel:=Vector2.INF) -> void:
	if index<0 or index>=10+EXTRA[equipped].size() or game.indoors or game.mounted or game.activities.car or game.building or game.sandbox.active or game.outings.tool_active() or game._in_transit() or game.underground: return
	if remaining(index)>0. or (motion_left>0 and evasive): return
	if index>=5 and index<10:
		match index:
			5:
				if game.health>=100: return
				restore(game,45)
			6: haste = 7.
			7: guard = 4.
			8: endurance = 100.
			9:
				resonance = 8.
				cooldowns[equipped].fill(0.)
				game.activities.request(game,"hunt_resonance",{"weapon":WIRE_WEAPONS[equipped]})
		keep_drawn()
		shared[index-5] = skill(index)[1]
		support_fx(game,game.player.global_position,index)
		game.combat_link.cast(game,equipped,index,0,game.player.global_position)
		game._note(skill(index)[0])
		return
	if _swing>0: return
	var entry := skill(index)
	var reach: float = entry[2]
	var at: Vector3 = game.player.global_position
	var source := at+Vector3.UP*1.32
	var forward := Vector3(-sin(game.yaw),0,-cos(game.yaw))
	var melee := equipped==Weapon.SWORD and index!=10
	var focus: Node3D
	if manual and not zone and not aim.is_finite():
		if not pixel.is_finite(): pixel=game._attack_pixel()
		if pixel.is_finite():
			var ray:=_pointer_ray(game,pixel)
			aim=ray.point
			focus=_pointer_target(game,at,reach,pixel,ray)
			target=focus
			if not focus: automatic=false
	if valid_target(game,target) and (not aim.is_finite() or focus==target):
		if target is Wildling and target.shielded and index==Skill.NORMAL:
			automatic=false
			return
		var point := aim_point(target)
		if (point-at).slide(Vector3.UP).length()<=reach and absf(point.y-at.y)<=minf(reach,14.) and _line_open(game,point):
			focus=target
		elif not manual:
			# A range or sight check is never a real attack recovery.
			_retry_left=.10
			return
	if not aim.is_finite():
		aim = free_aim(game,Vector2(game.viewport.size)*.5)
	var direction := source.direction_to(aim)
	if direction.is_zero_approx(): direction=forward
	if not zone and not focus and melee and not pixel.is_finite():
		if direction.slide(Vector3.UP).length()>.01: forward=direction.slide(Vector3.UP).normalized()
		focus=_autotarget(game,at,forward,reach)
	var spot:=aim_point(focus) if focus else source+direction*reach
	# Freeze membership at release, before turning or resolving any hits.
	var recipients:Array[Node3D]=[]
	if zone:
		recipients=zone_units(game,zone)
		spot=zone.point
		forward=zone.heading
		# A self-centred circle never moves off the caster's feet. Its
		# strike can still face the point chosen when the key was released.
		if melee and zone.shape==AreaPreview.Shape.SELF and not zone.pointer_heading and valid_target(game,target) and recipients.has(target):
			var toward:=(aim_point(target)-at).slide(Vector3.UP)
			if toward.length_squared()>.01: forward=toward.normalized()
		if zone.shape!=AreaPreview.Shape.GROUND: spot.y=source.y
	elif not focus and not melee:
		var hit: Dictionary=game._trace(source,spot)
		if not hit.is_empty():
			spot=hit.position
			if targetable(hit.collider): focus=hit.collider
	var gap:=(spot-at).slide(Vector3.UP)
	if not gap.is_zero_approx(): forward=gap.normalized()
	if melee and not focus and not zone: spot=source+forward*reach
	# The body must hold the cast direction even when a retreat carries it backwards.
	aim_left=.34
	_turn_to=atan2(forward.x,forward.z)
	# For a sharp reversal, spend the first part of the existing wind-up
	# turning. Even the shortest move is aligned before its contact frame.
	_turn_left=turn_duration(angle_difference(game.character.rotation.y,_turn_to))
	if _turn_left==0.: game.character.rotation.y=_turn_to
	# A failed range check must not draw the weapon or restart combat.
	if game.holstered: game._set_holstered(false)
	keep_drawn()
	if manual and index==Skill.NORMAL: _normal_pixel=pixel
	active_skill=index
	cooldowns[equipped][index]=entry[1]
	_swing=.27
	var id:String=game._gear_id()
	var damage:int=game.Armory.boosted(entry[3],game.armory.level(id))
	if equipped==Weapon.SWORD:
		if index==0:
			blade_step=blade_step%SWORD_CHAIN.size()+1
			_chain_left=CHAIN_SECONDS
		else:
			end_chain()
		if index==1 and gap.length()>2.5: _move(forward,9.,.2,false)
		if index==3: guard=2.
		if index==11: guard=3.
		if index==12: _move(forward,13.,minf(.42,gap.length()/13.),true)
	elif equipped==Weapon.STAFF:
		if index==2: restore(game,16)
		if index==BLOOM_SLOT: restore(game,BLOOM_HEAL)
	elif index==2: _move(-forward,8.,.25,true)
	var amplified:=resonance>0 and not zone
	var action:=describe(equipped,index,blade_step,at,spot,forward,amplified)
	game.combat_audio.cast(equipped,is_fire(equipped,index),action.move)
	game.character.play_combat_pose(action.move)
	var links:Array[Node3D]=[]
	if shows_recipients(equipped,index): links=recipients
	action.play(game,game.character,game.weapon_view,focus if not zone else null,links)
	game.combat_link.cast(game,equipped,index,blade_step,spot,focus,amplified,links,forward)
	var busy:bool=game.outings.bells.busy()
	# A kill can award enough experience to level up before the next target.
	var cast_rank:int=game.inventory.hunter_level()
	if is_instance_valid(focus):
		game._hit({"position":spot,"collider":focus,"rank":cast_rank},damage,true)
	if (busy and not zone) or (not action.cleave and not action.fan and action.radius<=0 and action.line_width<=0): return
	var locked=target
	var candidates:=recipients if zone else _nearby(game,at,reach)
	for unit in candidates:
		if unit==focus: continue
		var point:=aim_point(unit)
		if not zone:
			var diff:=point-source
			var along:=diff.dot(source.direction_to(spot))
			var in_line:=action.line_width>0 and along>0 and diff.distance_to(source.direction_to(spot)*along)<=action.line_width
			var in_cone:=action.fan and diff.normalized().dot(source.direction_to(spot))>=cos(action.half_angle)
			if action.cleave: in_cone=diff.slide(Vector3.UP).normalized().dot(forward)>=cos(FINISH_ANGLE)
			var in_area:=action.radius>0 and (point-action.center).length()<=action.radius
			if not (in_line or in_cone or in_area) or not _line_open(game,point): continue
		game._hit({"position":point,"collider":unit,"rank":cast_rank},damage,false)
		if busy: break
	target=locked if valid_target(game,locked) else null

# Re-evaluate the same world footprint at release, including buffered casts.
func zone_units(game,zone:AreaPreview) -> Array[Node3D]:
	var units:Array[Node3D]=[]
	if not zone.allowed: return units
	var radial:=zone.shape in [AreaPreview.Shape.GROUND,AreaPreview.Shape.SELF]
	for unit in _nearby(game,zone.origin,zone.reach+zone.width):
		var p:=aim_point(unit)
		if radial and absf(p.y-zone.point.y)>maxf(zone.width,3.): continue
		if not zone.covers(p) or not _line_open(game,p): continue
		units.append(unit)
		if game.outings.bells.busy(): break
	return units

func targetable(body:Node) -> bool:
	return body is Wildling or body is Target or body is SparringPost or body.has_meta("relay_bell")

func _pointer_ray(game,pixel:Vector2) -> Dictionary:
	var origin:Vector3=game.camera.project_ray_origin(pixel)
	var far_point:Vector3=origin+game.camera.project_ray_normal(pixel)*65.
	var hit:Dictionary=game._trace(origin,far_point)
	return {"point":hit.get("position",far_point),"unit":hit.get("collider")}

func free_aim(game,pixel:Vector2) -> Vector3:
	return _pointer_ray(game,pixel).point

# A direct pick wins. Otherwise favour a visible silhouette under the
# pointer, then a narrow lane through the indicated point on the ground.
# Never let a nearby enemy far off that lane absorb a deliberate free cast.
func _pointer_target(game,at:Vector3,reach:float,pixel:Vector2,ray:Dictionary) -> Node3D:
	var camera:Camera3D=game.camera
	var screen:=Vector2(game.viewport.size)
	var heading:Vector3=(ray.point-at).slide(Vector3.UP).normalized()
	var best:Node3D
	var cost:=INF
	for unit in _nearby(game,at,reach):
		if not unit.is_visible_in_tree(): continue
		var point:=aim_point(unit)
		if camera.is_position_behind(point): continue
		var center:=camera.unproject_position(point)
		if not Rect2(Vector2.ZERO,screen).has_point(center): continue
		var gap:=(point-at).slide(Vector3.UP)
		var angle:=gap.normalized().dot(heading)
		var foot:=camera.unproject_position(unit.global_position)
		var closest:=Geometry2D.get_closest_point_to_segment(pixel,center,foot)
		var offset:=pixel.distance_to(closest)/screen.y
		var score:=0.
		if unit!=ray.unit:
			if offset<.055:
				score=offset+.00025*gap.length()
			elif angle>=cos(deg_to_rad(9.)):
				score=.1+4.*(1.-angle)+.08*offset+.00055*gap.length()
			else: continue
		if score>=cost or not _line_open(game,point): continue
		if unit==ray.unit: return unit
		cost=score
		best=unit
	return best

func color_for_weapon() -> Color:
	return [Color("ff9872"),Color("84caff"),Color("ffe590")][equipped]

func _autotarget(game, at: Vector3, facing: Vector3, radius: float) -> Node3D:
	var best: Node3D
	var cost := INF
	for unit in _nearby(game,at,radius):
		var gap := (aim_point(unit)-at).slide(Vector3.UP)
		var alignment := gap.normalized().dot(facing)
		if alignment < .44:
			continue
		var score := gap.length()+radius*(1.0-alignment)*.63
		if score < cost and _line_open(game,aim_point(unit)):
			best = unit
			cost = score
	return best

func _line_open(game,to: Vector3) -> bool:
	var player_at: Vector3 = game.player.global_position
	var ray := PhysicsRayQueryParameters3D.create(player_at+Vector3.UP*1.35,to,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _nearby(game,point: Vector3,radius: float) -> Array[Node3D]:
	var units: Array[Node3D] = []
	if game.indoors or game.mounted:
		return units
	var groups := [game._wildlings,game.estate.targets]
	if game.outings.bells.busy():
		groups.append(game.outings.bells.bells.map(func(hinge): return hinge.get_parent()))
	if equipped==Weapon.SWORD and game.estate.sparring_post: groups.append([game.estate.sparring_post])
	for group: Array in groups:
		for unit in group:
			if not valid_target(game,unit):
				continue
			var gap := aim_point(unit)-point
			if absf(gap.y) < minf(14.0,radius) and Vector2(gap.x,gap.z).length() <= radius:
				units.append(unit)
	return units
