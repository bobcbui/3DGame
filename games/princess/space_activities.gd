extends RefCounted

const Estate := preload("res://games/princess/princess_world.gd")
const Room := preload("res://games/princess/space_room.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
const Kart := preload("res://games/racing/racing_kart.gd")
const CAR_LIFT := Vector3.UP * .04
const Touring := preload("res://engine/vehicles/touring_body.gd")
const TOURING_SCENE := preload("res://games/harbor/assets/models/car.scn")
const Inventory := preload("res://scripts/space_inventory.gd")
const Combat := preload("res://games/princess/princess_combat.gd")
const PACKS := [[0,1],[1,2,4,1],[2,3,5],[3,6]]
const GATES := [0, 2, 4, 6, 8, 0]
const COLORS := {"rose": Color("ba5f52"), "touring": Color("478772"), "sprint": Color("647bb5")}

var lap := preload("res://games/princess/estate_lap.gd").new()
var marks := preload("res://games/princess/estate_party_marks.gd").new()
var kart: Node3D
var car := false
var heading := 0.0
var speed := 0.0
var steer := 0.0
var selected_vehicle := "rose"
var hunt_active := false
var hunt_left := 0
var hunt_started := false
var hunt_region := 0
var encounter := ""
var followed_trails := {}
var _away_time := 0.0
var herds:=preload("res://games/princess/estate_herds.gd").new()
var _origin := Vector2.ZERO
var paints := {}
var drifting := false
var range_marks := {}
var races := {}
var _wolves: Dictionary[int, Wildling] = {}
var _hunt_sync_left := 0.0
var _marks_next := 0.0
var _last_hunt_hit := {}
var _hunt_clock := 0.0
var _track_mark: Label3D

func setup(game) -> void:
	herds.setup(game.inventory)
	paints = game.inventory.preference("vehicle_paints",{})
	selected_vehicle = str(game.inventory.preference("vehicle","rose"))
	if not COLORS.has(selected_vehicle) or (selected_vehicle=="touring" and game.inventory.count(Inventory.TOURING)==0) or (selected_vehicle=="sprint" and game.inventory.count(Inventory.SPRINT)==0):
		selected_vehicle="rose"
	kart = make_vehicle(selected_vehicle)
	kart.name="EstateVehicle"
	park_at_garage(game)
	game.estate.outside.add_child(kart)
	_track_mark = Label3D.new()
	_track_mark.text = "下一检查点"
	_track_mark.font = preload("res://assets/ui_font.ttc")
	_track_mark.font_size = 24
	_track_mark.outline_size = 8
	_track_mark.modulate = Color("fff0a9")
	_track_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_track_mark.pixel_size = .008
	game.estate.outside.add_child(_track_mark)
	_track_mark.hide()

func park_at_garage(game) -> void:
	kart.position = game.estate.ground(Estate.GARAGE+Vector2(0,2)) + Vector3.UP * .12
	kart.rotation.y = PI

func enter_car(game) -> void:
	var point := Vector2(game.player.position.x,game.player.position.z)
	if Estate.Geo.pedestrian_only(point) or Estate.Geo.pedestrian_only(Vector2(kart.position.x,kart.position.z)):
		game._note("湖心岛是步行区，请在本岸取车")
		return
	if game.mounted or (game.indoors and game.estate.room_at(Vector2(game.player.position.x,game.player.position.z))!="跑车收藏馆"):
		return
	if not game._set_crouched(false): return
	car = true
	speed = 0.0
	steer = 0.0
	drifting = false
	heading = kart.rotation.y
	game.combat.clear()
	game._clear_weapon_input()
	game.weapon_hand.hide()
	if kart is Touring:
		kart.show_occupants(true)
		game.character.hide()
	# Invert the driving offset before the first pose so quick re-entry cannot lift the kart.
	game._walk_to(kart.position - CAR_LIFT if kart is Kart else kart.position, heading)
	if kart is Kart: _step_car(game, 0.)
	var col: CollisionShape3D = game.player.get_child(0)
	var capsule := col.shape as CapsuleShape3D
	capsule.radius = .59
	capsule.height = 1.48
	col.position.y = capsule.height * .5 + .025
	if _near(game.player.global_position, Estate.RACE_SITE, 6.4):
		request(game, "race_begin")
	game._note("W 前进 · S 倒车 · A/D 转向 · 空格刹车 · F 下车")

func leave_car(game) -> void:
	if not car:
		return
	car = false
	speed = 0.0
	if kart is Touring:
		kart.show_occupants(false)
	request(game, "race_leave")
	var position: Vector3 = game.player.global_position
	var side := Vector3(cos(heading), 0, -sin(heading))
	game._walk_to(game.estate.ground(Vector2(position.x + side.x * 1.45, position.z + side.z * 1.45)) + Vector3.UP * .08, heading)
	game._set_capsule(false)
	game.character.show()
	game.weapon_hand.visible = not game.indoors
	if kart is Kart:
		steer = 0.
		drifting = false
		kart.step(0., 0., 0., false, false)
		# The capsule moved at vehicle speed. Start walking from rest at the exit.
		var motion = game.character.motion
		motion.gait = 0.
		motion.lean = 0.
		motion.turn = 0.
		if motion.contact_body == game.player: motion.follow_ground(game.player)
		game.character.animate(0.)

func select_vehicle(game, id: String,remember:=true) -> void:
	if car or not COLORS.has(id):
		return
	var at := kart.transform
	kart.get_parent().remove_child(kart)
	kart.queue_free()
	kart = make_vehicle(id)
	kart.name = "RoyalKart"
	kart.transform = at
	game.estate.outside.add_child(kart)
	selected_vehicle = id
	if remember: game.inventory.set_preference("vehicle",id)

func make_vehicle(id: String) -> Node3D:
	var tint := Color.from_string(str(paints.get(id,"")),COLORS[id]) if paints.has(id) else Color(COLORS[id])
	if id == "touring":
		var touring := Touring.new()
		touring.mount_body(TOURING_SCENE, tint)
		return touring
	var racer := Kart.new()
	racer.build(tint)
	return racer

func drive(axis: Vector2, delta: float) -> Vector3:
	steer = axis.x
	var cap := {"rose": 26.0, "touring": 30.0, "sprint": 34.0}[selected_vehicle] as float
	var reverse_cap := maxf(9.0,cap*.40)
	var brake := Input.is_physical_key_pressed(KEY_SPACE)
	drifting = brake and absf(steer)>.2 and absf(speed)>6.0
	var requested_speed := -axis.y*(cap if axis.y<=0.0 else reverse_cap)
	var desired := speed*.84 if drifting else (0.0 if brake else requested_speed)
	speed = move_toward(speed, desired, delta * (23.0 if brake else (9.8 if axis.y==0.0 else 9.0)))
	heading = wrapf(heading - steer * delta * (1.52 if drifting else 1.0) * clampf(absf(speed) * .48, 0.0, 2.75) * signf(speed), -PI, PI)
	return Vector3(-sin(heading), 0, -cos(heading)) * signf(speed)

func _step_car(game, delta: float) -> void:
	kart.global_position = game.player.global_position + CAR_LIFT
	kart.rotation.y = heading
	if kart is Kart:
		kart.step(delta, speed, steer, drifting, false)
		kart.place_driver(game.character)
	elif kart is Touring:
		kart.step_wheels(delta, speed, -steer * .39)
	game.yaw = lerp_angle(game.yaw, heading, 1.0 - exp(-delta * 4.3))

func step(game, delta: float) -> void:
	_hunt_clock+=delta
	if car:
		if not races.has(game.inventory.player_id()) and _near(game.player.global_position,Estate.RACE_SITE,6):
			request(game,"race_begin")
		_step_car(game, delta)
	if game.room.mode != Room.Mode.GUEST and game.room.mode != Room.Mode.CONNECTING:
		_step_hunt(game, delta)
		_step_residents(game,delta)
		_step_races(game)
	elif game.room.mode==Room.Mode.GUEST:
		for beast: Wildling in herds.live.values(): beast.follow_echo(delta)
	if not marks.active.is_empty():
		_marks_next-=delta
		if _marks_next<=0:
			_marks_next=.12
			if game.room.mode!=Room.Mode.GUEST: marks.prune(game)
			marks.update_display(game)
	var race: Dictionary = races.get(game.inventory.player_id(), {})
	lap.update(game,race)
	var gate := int(race.get("gate", GATES.size()))
	_track_mark.visible = car and gate < GATES.size()
	if _track_mark.visible:
		_track_mark.position = game.estate.ground(Estate.RACE_POINTS[GATES[gate]]) + Vector3.UP * 1.63

func request(game, kind: String, values := {}) -> void:
	if game.room.mode == Room.Mode.GUEST:
		game.room.broadcast_activity(kind, values)
	else:
		receive(game, kind, values, game.inventory.player_id())

func receive(game, kind: String, values: Dictionary, actor: String) -> void:
	if game.room.mode == Room.Mode.GUEST:
		_receive_snapshot(game, kind, values)
		return
	var position: Vector3 = game.player.global_position
	var mount := 2 if car else int(game.mounted)
	if actor != game.inventory.player_id():
		var state: Array = game.room.positions.get(actor, [])
		if state.is_empty():
			return
		position = state[0]
		mount = int(state[2])
	if kind.begins_with("manor_"):
		game.outings.receive(kind.trim_prefix("manor_"),values,actor,Vector2(position.x,position.z),mount)
		return
	match kind:
		"party_mark":
			marks.accept(game,values,actor,position)
		"trail_begin":
			var clue := Estate.Trails.clue(Vector2(position.x,position.z),6)
			if clue.x>=0 and clue.y in [1,3] and not hunt_active and not followed_trails.has(clue.x):
				_start_hunt(game,clue.x,Estate.Trails.TRAILS[clue.x][-1])
		"hunt_begin":
			var region := Estate.Geo.camp_at(Vector2(position.x,position.z),9.0)
			if region>=0 and not hunt_active:
				_start_hunt(game,region,Estate.Trails.TRAILS[region][-1])
		"hunt_hit":
			_hunt_hit(game, values, actor, position)
		"range_begin":
			if _near(position, Estate.RANGE_SITE, 5.0):
				range_marks[actor] = 0
				_share(game, "range", range_marks)
		"range_mark":
			var id := int(values.get("id", -1))
			if id in range(3) and _near(position, Estate.RANGE_SITE, 36.0):
				range_marks[actor] = int(range_marks.get(actor, 0)) | (1 << id)
				_share(game, "range", range_marks)
				if actor != game.inventory.player_id():
					game.estate.targets[id].hit()
		"race_begin":
			if mount == 2 and _near(position, Estate.RACE_SITE, 8.0) and (not races.has(actor) or int(races[actor].time)>0):
				var vehicle: String=selected_vehicle if actor==game.inventory.player_id() else str(game.room.positions[actor][3])
				races[actor] = {"lap":Inventory.make_id(),"vehicle":vehicle,"gate":0,"start":0,"time":0,"elapsed":0,"sectors":[]}
				_share(game, "race", races)
		"race_leave":
			if races.has(actor) and int(races[actor].time) == 0:
				races.erase(actor)
				_share(game, "race", races)

func _start_hunt(game,region: int, origin: Vector2) -> void:
	hunt_region = region
	if origin==Estate.Trails.TRAILS[region][-1]: followed_trails[region]=true
	_origin = origin
	_away_time=0
	encounter = Inventory.make_id()
	hunt_started = true
	hunt_active = true
	var base := randi() & 0x3fffff00
	for slot in PACKS[region].size():
		var point := origin + Vector2(-5.0+slot*8,-3.0-slot*2)
		if region==0 and slot==0 and origin==Estate.Trails.TRAILS[0][-1]:
			point=Estate.Geo.DRINK+Vector2(-6,3)
		if region==1 and origin==Estate.Trails.TRAILS[1][-1]:
			point=[Estate.Trails.WOLF_GROVE+Vector2(-4,0),Estate.Trails.BASK_BANK,origin+Vector2(14,-14),Estate.Trails.WOLF_GROVE+Vector2(4,0)][slot]
		_spawn_wolf(game,base+slot,game.estate.ground(point)+Vector3.UP*.06,PACKS[region][slot],Estate.Geo.beast_level(region,slot,game.inventory.hunter_level()))
		if region==1 and origin==Estate.Trails.TRAILS[1][-1]:
			_wolves[base+slot].habitat=["greet","bask","","greet"][slot]
		if region==0 and slot==0 and origin==Estate.Trails.TRAILS[0][-1]:
			_wolves[base+slot].habitat="drink"
			var bearing:=point.direction_to(Estate.Geo.DRINK)
			_wolves[base+slot].rotation.y=atan2(bearing.x,bearing.y)
	hunt_left = _wolves.size()
	_share_hunt(game)

func animal(id: int) -> Wildling:
	return herds.live.get(id) if id<0 else _wolves.get(id)

func _spawn_wolf(game,id: int,position: Vector3,species: int,level:=1) -> Wildling:
	var wolf := Wildling.new()
	wolf.name = "HuntAnimal%d" % id
	wolf.set_meta("space_wolf", id)
	wolf.setup(position,species,level)
	wolf.resident=id<0
	if wolf.resident: wolf.observation_clock=posmod(-id,37)*.35
	wolf.reward_key = encounter+str(id)
	game.estate.outside.add_child(wolf)
	game._wildlings.append(wolf)
	if id<0: herds.live[id]=wolf
	else: _wolves[id]=wolf
	return wolf

func _remove_wolf(game, id: int) -> void:
	var wolf := animal(id)
	game._wildlings.erase(wolf)
	if game.combat.target == wolf:
		game.combat.target = null
	wolf.collision_layer = 0
	wolf.hide()
	wolf.queue_free()
	if id<0: herds.live.erase(id)
	else: _wolves.erase(id)
	_last_hunt_hit.erase(id)

func _hunt_hit(game, values: Dictionary, actor: String, from: Vector3) -> void:
	var id := int(values.get("id", -1))
	var wolf:=animal(id)
	if not is_instance_valid(wolf) or wolf.health<=0: return
	if game.outings.runes.blocked(id): return
	var weapon := Combat.WIRE_WEAPONS.find(int(values.get("weapon",-1)))
	var skill := int(values.get("skill",-1))
	if weapon<0 or weapon>=Combat.LOADOUTS.size() or skill<0 or skill>=4: return
	var attack: Array = Combat.LOADOUTS[weapon][skill]
	var model:=str(values.get("model","carbine" if weapon==Combat.Weapon.GUN else "sword"))
	var reach:=float(attack[2])
	if weapon==Combat.Weapon.SWORD:
		# Older clients always sent their firearm ID with a sword swing.
		if model in game.Armory.FIELD_DAMAGE: model="sword"
		if model not in game.Armory.BLADES: return
		attack=Combat.melee_skills(model)[skill]
		reach=float(attack[2])
	else:
		if not game.Armory.FIELD_DAMAGE.has(model): return
		reach=float(game.Armory.REACH[model])*(49.0/37.0 if skill==Combat.Skill.CHARGED else 1.0)
	if not Estate.Geo.hunt_contains(Vector2(from.x,from.z)) or from.distance_to(wolf.position)>reach+3: return
	var sight := PhysicsRayQueryParameters3D.create(from+Vector3.UP*1.3,wolf.position+Vector3.UP*.61,1,[game.player.get_rid()])
	if not game.player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(): return
	# The player can switch to a different weapon class with a shorter or longer
	# fire interval. Cooldowns are per concrete weapon so a valid first shot from
	# the newly equipped model is not rejected using the previous model's timer.
	var key := "%s/%d/%d/%s" % [actor,weapon,skill,model]
	var shots: Dictionary=_last_hunt_hit.get(id,{})
	var interval:=float(attack[1])
	var amount := int(attack[3])
	if weapon==Combat.Weapon.GUN:
		var damage := int(game.Firearm.FIELD_DAMAGE.get(model,0))
		if damage<=0: return
		if skill==Combat.Skill.NORMAL: interval=float(game.Firearm.Arsenal.PROFILES[model].interval)
		amount=mini(66,roundi(damage*([1.,2.,4.,1.55][skill] as float)))
	amount=game.Armory.boosted(amount,int(values.get("level",1)))
	if actor==game.inventory.player_id():
		amount=game.armory.pve_damage(model,amount)
	else:
		var presence: Array=game.room.positions.get(actor,[])
		var rank:=int(presence[5]) if presence.size()>5 else 1
		amount=roundi(amount*game.Armory.multiplier(rank,int(values.get("refinement",0))))
	if _hunt_clock-float(shots.get(key,-20.0))<interval*.85: return
	shots[key]=_hunt_clock
	_last_hunt_hit[id]=shots
	if wolf.kind==Wildling.TIGER and wolf.tiger_move==Wildling.TigerMove.EXPOSED: amount=roundi(amount*1.5)
	wolf.participants[actor]=str(game.room.members.get(actor,{}).get("name",game.character_data.name))
	var role: Dictionary=wolf.roles.get(actor,{})
	role.hits=int(role.get("hits",0))+1
	wolf.roles[actor]=role
	wolf.health = maxi(0,wolf.health-amount)
	if wolf.kind==6 and wolf.health*2<=wolf.maximum and not wolf.has_meta("shield_used"):
		wolf.health=ceili(wolf.maximum*.5)
		game.outings.runes.raise_shield(wolf,id)
	if wolf.health==0: _settle_animal(game,id)
	if id<0: herds.sync_left=0
	else: _share_hunt(game)

func _settle_animal(game,id: int) -> void:
	var beast:=animal(id)
	var resident:=id<0
	var boss:=Wildling.Fauna.tier(beast.kind)==Wildling.Fauna.Tier.BOSS
	var region:=Estate.Geo.biome(Vector2(beast.home.x,beast.home.z)) if resident else hunt_region
	var due:=Time.get_unix_time_from_system()+(480.0 if boss else 120.0)
	if not game.inventory.record_hunt(beast.reward_key,beast.participants,boss,region,beast.kind,beast.roles,beast.level,id if resident else 0,due): return
	var title: String=Wildling.SPECIES[beast.kind][0]
	_remove_wolf(game,id)
	if resident:
		herds.respawns[str(id)]=due
		herds.shelved.erase(id)
	else:
		hunt_left=_wolves.size()
		hunt_active=hunt_left>0
	game.room.deliver_hunt_rewards()
	if boss and game.inventory.count(Inventory.TIGER_CLOTH)>0:
		game.horse.set_tiger_cloth(game.inventory.preference("tiger_cloth",true))
	game.room.publish_boss_report()
	if boss: game._note(title+"讨伐结束 · L 查看队伍收获")
	elif not resident and not hunt_active: game._note("狩猎完成 · 战利品可带回装备收藏馆")

func _step_hunt(game,delta: float) -> void:
	if not hunt_active: return
	var present: bool=Vector2(game.player.position.x,game.player.position.z).distance_squared_to(_origin)<100*100 and game.health>0
	for state: Array in game.room.positions.values():
		if Vector2(state[0].x,state[0].z).distance_squared_to(_origin)<95*95: present=true
	_away_time=0.0 if present else _away_time+delta
	if _away_time>3:
		reset_activities(game,false)
		_share_hunt(game)
		return
	for id: int in _wolves.keys(): _advance_animal(game,id,delta)
	_hunt_sync_left-=delta
	if _hunt_sync_left<=0.0:
		_hunt_sync_left=.18
		_share_hunt(game)

func _step_residents(game,delta: float) -> void:
	var visitors: Array=[]
	if herds.scan_left<=delta:
		visitors.append({"point": Vector2(game.player.position.x,game.player.position.z),"rank":game.inventory.hunter_level()})
		for id: String in game.room.positions:
			if id==game.inventory.player_id(): continue
			var state:Array=game.room.positions[id]
			visitors.append({"point":Vector2(state[0].x,state[0].z),"rank":int(state[5]) if state.size()>5 else 1})
	var changed:=herds.refresh(game,visitors,delta)
	for id: int in herds.live.keys(): _advance_animal(game,id,delta)
	if game.room.mode!=Room.Mode.HOST: return
	herds.sync_left-=delta
	if changed or (herds.sync_left<=0 and (not herds.live.is_empty() or herds.published)):
		herds.sync_left=.12 if herds.live.values().any(func(b): return b.attack or b.kind==Wildling.TIGER) else .24
		herds.published=not herds.live.is_empty()
		var stream: Dictionary={}
		for id: int in herds.live:
			var beast:=herds.live[id]
			var frame: Array=[beast.position,beast.rotation.y,beast.health,beast.kind,beast.level,beast.home]
			if beast.kind==Wildling.TIGER: frame.append_array([beast.tiger_move,beast.tiger_time,beast.tiger_speed,beast.phase,beast.velocity.length()])
			else:
				frame.append_array([beast.velocity.slide(Vector3.UP).length(),beast.drink_pose])
				if beast.attack and beast.warmup>0:
					frame.append_array([beast.warmup,beast.attack.origin,beast.attack.target,beast.attack.angry,beast.attack.surge])
			stream[id]=frame
		_share(game,"residents",stream)

func _advance_animal(game,id: int,delta: float) -> void:
	var beast:=animal(id)
	if beast.health<=0:
		_settle_animal(game,id)
		return
	if game.outings.runes.blocked(id): return
	var local_id: String=game.inventory.player_id()
	var target_id:=local_id
	var nearest: Vector3=game.player.position if not game.indoors else Vector3.INF
	for other: String in game.room.positions:
		if other==local_id: continue
		var p: Vector3=game.room.positions[other][0]
		if p.distance_squared_to(beast.position)<nearest.distance_squared_to(beast.position):
			nearest=p
			target_id=other
	if not nearest.is_finite(): return
	if id<0 and nearest.distance_squared_to(beast.position)>76*76: return
	if id<0 and beast.kind!=Wildling.TIGER:
		var pos:=Vector2(nearest.x,nearest.z)
		if Estate.Geo.camp_at(pos,34)>=0 or not Estate.Geo.hunt_contains(pos): nearest=beast.home+Vector3(300,0,300)
	if beast.habitat=="greet":
		beast.partner=Vector3.INF
		for other: Wildling in _wolves.values():
			if other!=beast and other.habitat=="greet" and other.health==other.maximum:
				beast.partner=other.position
				beast.meeting=beast.home.lerp(other.home,.5)
	var damage:=beast.step(delta,nearest,herds.live if id<0 else _wolves)
	if damage>0:
		if target_id==local_id: game.health-=game.combat.defend(damage)
		else: _share(game,"hunt_damage",{"actor":target_id,"amount":damage})

func _step_races(game) -> void:
	for id: String in races.keys():
		var current: Dictionary = races[id]
		if int(current.gate) >= GATES.size():
			continue
		var point: Vector3 = game.player.global_position
		if id != game.inventory.player_id():
			if not game.room.positions.has(id) or int(game.room.positions[id][2]) != 2:
				continue
			point = game.room.positions[id][0]
		elif not car:
			continue
		if not _near(point, Estate.RACE_POINTS[GATES[int(current.gate)]], 6.8):
			continue
		var tick := Time.get_ticks_msec()
		if int(current.gate) == 0: current.start = tick
		current.elapsed=maxi(0,tick-int(current.start))
		if int(current.gate) in [2,4,5]:
			var accounted:=0
			for split in current.sectors: accounted+=int(split)
			current.sectors.append(maxi(0,current.elapsed-accounted))
		current.gate += 1
		if int(current.gate) == GATES.size():
			current.time = maxi(1, tick - int(current.start))
			if id==game.inventory.player_id(): _save_lap(game,int(current.time))
			if id == game.inventory.player_id():
				game._note("完成湖岸环道 · %.2f 秒" % (current.time / 1000.0))
		_share(game, "race", races)

func _share_hunt(game) -> void:
	if game.room.mode!=Room.Mode.HOST: return
	var wolves := {}
	for id in _wolves:
		var wolf := _wolves[id]
		wolves[id] = [wolf.position, wolf.rotation.y, wolf.health,wolf.kind,wolf.warmup,wolf.drink_pose,wolf.observation,wolf.level]
	_share(game, "hunt", {"active":hunt_active,"wolves":wolves,"left":hunt_left,"region":hunt_region,"origin":_origin})

func _share(game, kind: String, values: Dictionary) -> void:
	if game.room.mode == Room.Mode.HOST:
		game.room.broadcast_activity(kind, values)

func _receive_snapshot(game, kind: String, values: Dictionary) -> void:
	if kind.begins_with("manor_"):
		game.outings.snapshot(kind.trim_prefix("manor_"),values)
		return
	match kind:
		"party_marks":
			marks.apply(game,values)
		"boss_report":
			var encounter_id:=str(values.get("encounter",""))
			if not encounter_id.is_empty() and encounter_id!=str(game.get_meta("seen_boss_report","")):
				game.set_meta("seen_boss_report",encounter_id)
				game._note(Wildling.Fauna.boss_name(int(values.get("species",6)))+"讨伐结束 · L 查看队伍收获")
			if game._page=="quest": game._show("quest")
		"residents":
			for id: int in herds.live.keys():
				if not values.has(id): _remove_wolf(game,id)
			for id: int in values:
				var state: Array=values[id]
				var beast:=animal(id)
				if not is_instance_valid(beast):
					beast=_spawn_wolf(game,id,state[5],int(state[3]),int(state[4]))
					beast.position=state[0]
				beast.echo_position=state[0]
				beast.echo_heading=float(state[1])
				beast.health=int(state[2])
				if beast.kind==Wildling.TIGER:
					beast.tiger_move=int(state[6]) as Wildling.TigerMove
					beast.tiger_time=float(state[7])
					beast.tiger_speed=float(state[8])
					beast.phase=float(state[9])
					beast.echo_speed=float(state[10])
				else:
					beast.echo_speed=float(state[6])
					beast.bask_pose=float(state[7])
					if beast.attack:
						beast.warmup=float(state[8]) if state.size()>=13 else 0.
						if beast.warmup>0. and (not beast.attack.visible or beast.attack.origin!=state[9] or beast.attack.target!=state[10]):
							beast.attack.cast(state[9],state[10],state[11],state[12],false)
		"hunt":
			hunt_active = values.active
			hunt_region = int(values.region)
			_origin = values.origin
			hunt_started = true
			hunt_left = int(values.left)
			for id in _wolves.keys():
				if not values.wolves.has(id):
					_remove_wolf(game, id)
			for id: int in values.wolves:
				var state: Array = values.wolves[id]
				if not _wolves.has(id):
					_spawn_wolf(game,id,state[0],int(state[3]),int(state[7]) if state.size()>7 else 1)
				var wolf := _wolves[id]
				wolf.position = state[0]
				wolf.rotation.y = float(state[1])
				wolf.health = int(state[2])
				wolf.warmup=float(state[4])
				if wolf.head and state.size()>5: wolf.pose_stag(float(state[5]))
				if state.size()>6:
					wolf.observation=str(state[6])
					wolf.visual.position.y=wolf.rest_height
					if wolf.serpent_neck: wolf.pose_basking(wolf.observation=="bask",.18)
				if wolf.telegraph: wolf.telegraph.visible=wolf.warmup>0
		"hunt_damage":
			if values.actor == game.inventory.player_id():
				game.health -= game.combat.defend(int(values.amount))
		"range":
			for actor: String in values:
				if actor == game.inventory.player_id():
					continue
				var fresh := int(values[actor]) & ~int(range_marks.get(actor, 0))
				for i in range(3):
					if (fresh & (1 << i)) != 0:
						game.estate.targets[i].hit()
			range_marks = values.duplicate(true)
		"race":
			races = values.duplicate(true)
			lap.update(game,races.get(game.inventory.player_id(),{}))
			_save_lap(game,int(races.get(game.inventory.player_id(),{}).get("time",0)))

func status(game) -> String:
	var id: String = game.inventory.player_id()
	if car:
		var race: Dictionary = races.get(id, {})
		if float(race.get("time", 0)) > 0:
			return "一圈完成 · %.2f 秒 · 起点按 V 再跑" % (float(race.time) / 1000.0)
		if race.has("gate"):
			return "路段 %d / 3 · 检查点 %d / %d\n%s" % [mini(3,race.get("sectors",[]).size()+1),maxi(0,int(race.gate)-1),GATES.size()-1,lap.split_text]
		return "驾驶中 · 可沿道路探索庄园"
	var point: Vector3=game.player.global_position
	var tiger:=animal(herds.TIGER_ID)
	if is_instance_valid(tiger) and point.distance_squared_to(tiger.position)<48*48:
		var tell:=tiger.combat_hint().trim_prefix(" · ")
		if tell=="破绽": tell+="，反击伤害 ×1.5"
		if tell=="伏身蓄势": tell+="，向侧面闪避"
		return "白石崖白虎  Lv.18\n"+(tell if not tell.is_empty() else "留意脚下的飞扑方向")
	for guardian: int in herds.GUARDIANS:
		var chief:=animal(guardian)
		if not is_instance_valid(chief) or not chief.attack or point.distance_squared_to(chief.position)>=48*48: continue
		var hint:=chief.combat_hint().trim_prefix(" · ")
		return "%s  Lv.%d\n%s"%[Wildling.SPECIES[chief.kind][0],chief.level,hint if not hint.is_empty() else "留意地面预警，及时离开攻击范围"]
	if hunt_started and _near(game.player.global_position,_origin,95):
		return "%s · 剩余 %d" % [Estate.Geo.NAMES[hunt_region],hunt_left] if hunt_active else "猎场 · 已完成"
	if _near(game.player.global_position, Estate.RANGE_SITE, 12.0) and range_marks.has(id):
		var marks := int(range_marks[id])
		return "庄园训练场 · %d / 3" % (int(bool(marks & 1)) + int(bool(marks & 2)) + int(bool(marks & 4)))
	var region:=Estate.Geo.biome(Vector2(point.x,point.z))
	if region>=0:
		var nearby:=0
		for beast: Wildling in herds.live.values():
			if point.distance_squared_to(beast.position)<80*80: nearby+=1
		return "狩猎 Lv.%d  ·  附近猎物 %d" % [game.inventory.hunter_level(),nearby] if nearby else "狩猎 Lv.%d  ·  沿林道寻找兽群" % game.inventory.hunter_level()
	return ""

func _near(position: Vector3, point: Vector2, reach: float) -> bool:
	return Vector2(position.x, position.z).distance_to(point) <= reach

func visitor_left(game,actor: String) -> void:
	game.outings.courses.cancel(actor)
	game.outings.bells.leave(actor)
	if races.has(actor) and int(races[actor].time)==0:
		races.erase(actor)
		_share(game,"race",races)
	marks.prune(game)

func reset_activities(game,all := true) -> void:
	game.outings.runes.reset()
	for id in _wolves.keys():
		_remove_wolf(game, id)
	hunt_active = false
	hunt_started = false
	hunt_left = 0
	if all:
		herds.reset(game)
		followed_trails.clear()
		marks.expiry.clear()
		marks.apply(game,{})
		lap.clear()
		range_marks.clear()
		races.clear()

func results(game) -> Array[String]:
	var lines: Array[String] = []
	if hunt_started:
		lines.append("%s · 剩余 %d" % [Estate.Geo.NAMES[hunt_region],hunt_left] if hunt_active else "猎场 · 已通关")
	for id: String in range_marks:
		var marks := int(range_marks[id])
		var count := int(bool(marks & 1)) + int(bool(marks & 2)) + int(bool(marks & 4))
		lines.append("%s · 靶盘 %d / 3" % [game.room.members.get(id, {}).get("name", "我"), count])
	for id: String in races:
		var result: Dictionary = races[id]
		if int(result.time) > 0:
			lines.append("%s · 湖岸环道 %.2f 秒" % [game.room.members.get(id, {}).get("name", "我"), result.time / 1000.0])
	var report: Dictionary=game.room.actor_states.get("boss_report",{}) if game.room.mode==Room.Mode.GUEST else game.inventory.data.last_boss
	if not report.is_empty():
		lines.append(Wildling.Fauna.boss_name(int(report.get("species",6)))+" · 参战者与个人收获")
		for entry: Dictionary in report.players.values():
			var loot: Array=entry.get("items",[])
			lines.append("%s · %s%s" % [entry.name,str(entry.get("actions",""))+" · " if not str(entry.get("actions","")).is_empty() else "","、".join(loot) if not loot.is_empty() else entry.status])
		match int(report.get("species",6)):
			Wildling.TIGER: lines.append("在马术课中可为栗子换上白虎纹马毯")
			Wildling.Fauna.TORTOISE,Wildling.Fauna.PHOENIX,Wildling.Fauna.DRAGON: lines.append("额外训练点可在武器库中使用")
			_: lines.append("古岩核心可陈列于装备收藏馆的标本展台")
	lines.append("狩猎等级 Lv.%d · 沿风铃草原西侧的梅花爪印追踪白虎（Lv.18）" % game.inventory.hunter_level())
	return lines

func _save_lap(game,ms: int) -> void:
	if ms>0 and ms<int(game.inventory.preference("best_lap",2147483647)):
		game.inventory.set_preference("best_lap",ms)
