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
const Pets := preload("res://games/princess/estate_pet_data.gd")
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
# Hunts and residents have distinct replication and reward lifetimes, but
# should steer around one another when a pursuit crosses their boundaries.
var _field_pack: Dictionary[int, Wildling] = {}
var _hunt_sync_left := 0.0
var _marks_next := 0.0
var _last_hunt_hit := {}
var _last_resonance := {}
var _last_bloom:Dictionary[String,float]={}
var _pet_targets:Dictionary[int,Dictionary]={}
var _pet_ready:Dictionary[String,float]={}
var _hunt_clock := 0.0
var _finishing_models:Array[Node3D]=[]
var _hunt_result:=""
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

# Keep rewards and the roster authoritative immediately. Wait for the last
# visible hit of a finishing volley before announcing the result.
func finishing_hit(beast:Wildling) -> void:
	if beast.health==0 and beast.visual.has_meta("defeated"):
		_finishing_models.append(beast.visual)

func awaiting_contact() -> bool:
	return not _finishing_models.is_empty()

func loot_received(game) -> void:
	if _hunt_result.is_empty(): _result(game,"猎场战利品已放入背包")

func _result(game,caption:String) -> void:
	if awaiting_contact():
		_hunt_result=caption
	else:
		game._note(caption)

func _finish_contacts(game) -> void:
	for i in range(_finishing_models.size()-1,-1,-1):
		var model:=_finishing_models[i]
		if not is_instance_valid(model) or model.has_meta("finished"):
			_finishing_models.remove_at(i)
	if not awaiting_contact():
		if not _hunt_result.is_empty() and not game._private_scene() and not game.indoors:
			game._note(_hunt_result)
		_hunt_result=""
		game._refresh()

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
	if awaiting_contact(): _finish_contacts(game)
	if car:
		if not races.has(game.inventory.player_id()) and _near(game.player.global_position,Estate.RACE_SITE,6):
			request(game,"race_begin")
		_step_car(game, delta)
	if game.room.mode != Room.Mode.GUEST and game.room.mode != Room.Mode.CONNECTING:
		_step_hunt(game, delta)
		_step_residents(game,delta)
		_step_races(game)
	elif game.room.mode==Room.Mode.GUEST:
		# The room broadcasts the union of every visitor's territories.
		var player:=game.get("player") as Node3D
		var viewer:=player.position if is_instance_valid(player) else Vector3.INF
		for id in _field_pack: _field_pack[id].follow_echo(delta,viewer)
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
		"hunt_resonance":
			if mount==0: _resonate(actor,Combat.WIRE_WEAPONS.find(int(values.get("weapon",-1))))
		"hunt_hit":
			_hunt_hit(game, values, actor, position)
		"pet_attack":
			if game.room.mode!=Room.Mode.HOST or mount!=0 or actor==game.inventory.player_id() or actor not in game.room.members: return
			if not values.get("id") is int or not values.get("pet") is String: return
			var owner:Array=game.room.positions[actor]
			if owner.size()<13 or owner[6]=="" or owner[10]<=0: return
			if owner[11]!=values.pet or not owner[12]: return
			_pet_hit(game,animal(values.id),values.pet,actor,position,owner[5])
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
	_hunt_result=""
	_finishing_models.clear()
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

const STRIKE_SOUNDS:={
	Wildling.Fauna.AMBER_FOX:&"fox_rush",
	3:&"quake", 6:&"quake", Wildling.CRANE:&"frost_wing",
	Wildling.Fauna.MOON_OWL:&"moon_claw", Wildling.Fauna.STAR_MOTH:&"star_pollen",
	Wildling.Fauna.POND_TURTLE:&"pond_wave", Wildling.Fauna.PARASOL:&"spore_pop",
}

func _spawn_wolf(game,id: int,position: Vector3,species: int,level:=1,replicated:=false) -> Wildling:
	var wolf := Wildling.new()
	wolf.name = "HuntAnimal%d" % id
	wolf.set_meta("space_wolf", id)
	wolf.setup(position,species,level)
	if species==5 and game.get("combat_audio"):
		wolf.bite_warning.connect(game.combat_audio.growl.bind(game.player))
	if STRIKE_SOUNDS.has(species) and game.get("combat_audio"):
		wolf.ground_strike.connect(game.combat_audio.landing.bind(STRIKE_SOUNDS[species],game.player,0.))
	wolf.resident=id<0
	if wolf.resident: wolf.observation_clock=posmod(-id,37)*.35
	wolf.reward_key = encounter+str(id)
	game.estate.outside.add_child(wolf)
	if not replicated: wolf.place_in_field(id,game.get("player"))
	game._wildlings.append(wolf)
	if id<0: herds.live[id]=wolf
	else: _wolves[id]=wolf
	_field_pack[id]=wolf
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
	_field_pack.erase(id)
	_last_hunt_hit.erase(id)
	_pet_targets.erase(id)

# The host also keeps per-target hit timers. Resonance refreshes only the casting
# player's equipped weapon. A second request cannot refresh those timers
# again until the shared support cooldown expires.
func _resonate(actor:String, weapon:int) -> void:
	if weapon<0: return
	var cooldown:=float(Combat.SUPPORT[4][1])
	if _hunt_clock-float(_last_resonance.get(actor,-cooldown))<cooldown-.15: return
	_last_resonance[actor]=_hunt_clock
	if weapon==Combat.Weapon.STAFF: _last_bloom.erase(actor)
	var prefix:="%s/%d/"%[actor,weapon]
	for shots:Dictionary in _last_hunt_hit.values():
		for key:String in shots.keys():
			if key.begins_with(prefix): shots.erase(key)

# Select recipients once on the host, from the same radius as the targeting ring.
# A guest never sends a target list or a healing amount.
func share_bloom(game,actor:String) -> void:
	if game.room.mode!=Room.Mode.HOST: return
	var local:String=game.inventory.player_id()
	var origin:Vector3=game.player.global_position
	if actor==local:
		if game._gear_id()!="staff" or game._private_scene() or game.health<=0: return
	else:
		var caster:Array=game.room.positions.get(actor,[])
		if caster.size()<7 or caster[6]=="" or caster[2]!=0: return
		if caster.size()>10 and int(caster[10])<=0: return
		origin=caster[0]
	var skill:=Combat.weapon_skill(Combat.Weapon.STAFF,Combat.BLOOM_SLOT)
	var cooldown:float=skill[1]
	if _hunt_clock-float(_last_bloom.get(actor,-cooldown))<cooldown-.15: return
	_last_bloom[actor]=_hunt_clock
	var radius:float=skill[2]
	var targets:Array[String]=[]
	for id:String in game.room.members:
		if id==actor: continue
		var foot:Vector3
		if id==local:
			if not _can_receive_bloom(game): continue
			foot=game.player.global_position
		else:
			var ally:Array=game.room.positions.get(id,[])
			# The latest snapshot may predate a hit. Check the cap on receipt.
			if ally.size()<=10 or ally[2]!=0 or ally[6]=="" or ally[10]<=0: continue
			foot=ally[0]
		if not _within_bloom(game,origin,foot,radius): continue
		targets.append(id)
	if targets.is_empty(): return
	_share(game,"party_bloom",{"allies":targets})
	_restore_allies(game,targets)

func _within_bloom(game,origin:Vector3,foot:Vector3,radius:float) -> bool:
	var offset:=foot-origin
	if absf(offset.y)>3. or offset.slide(Vector3.UP).length_squared()>radius*radius: return false
	var ray:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP,foot+Vector3.UP,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _can_receive_bloom(game) -> bool:
	return game.health>0 and game.health<100 and not (game.indoors or game.underground or game.mounted or car or game._in_transit() or game._private_scene())

func _restore_allies(game,targets:Array) -> void:
	for id:String in targets:
		if id==game.inventory.player_id():
			if _can_receive_bloom(game) and Combat.restore(game,Combat.BLOOM_HEAL)>0:
				Combat.Fx.bloom(game,game.player)
		else:
			var ally:Node3D=game._visitors.get(id)
			if is_instance_valid(ally) and ally.global_position.distance_squared_to(game.player.global_position)<45.*45.:
				Combat.Fx.bloom(game,ally)

func _hunt_hit(game, values: Dictionary, actor: String, from: Vector3) -> void:
	var id := int(values.get("id", -1))
	var wolf:=animal(id)
	if not is_instance_valid(wolf) or wolf.health<=0: return
	if game.outings.runes.blocked(id): return
	var weapon := Combat.WIRE_WEAPONS.find(int(values.get("weapon",-1)))
	var skill := int(values.get("skill",-1))
	if weapon<0 or weapon>=Combat.LOADOUTS.size(): return
	var attack := Combat.weapon_skill(weapon,skill)
	if attack.is_empty(): return
	var model: String = game.Armory.IDS[weapon]
	if values.get("model",model)!=model: return
	var reach:=float(attack[2])
	var pattern:Array=Combat.AreaPreview.PATTERNS[weapon].get(skill,[])
	if pattern and pattern[0]==Combat.AreaPreview.Shape.GROUND: reach+=float(pattern[1])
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
	amount=game.Armory.boosted(amount,int(values.get("level",1)))
	if actor==game.inventory.player_id():
		var rank:=int(values.get("cast_rank",game.inventory.hunter_level()))
		amount=roundi(amount*game.Armory.multiplier(rank,game.armory.refinement(model)))
	else:
		var presence: Array=game.room.positions.get(actor,[])
		var rank:=int(presence[5]) if presence.size()>5 else 1
		amount=roundi(amount*game.Armory.multiplier(rank,int(values.get("refinement",0))))
	if _hunt_clock-float(shots.get(key,-20.0))<interval*.85: return
	shots[key]=_hunt_clock
	_last_hunt_hit[id]=shots
	if wolf.kind==Wildling.TIGER and wolf.tiger_move==Wildling.TigerMove.EXPOSED: amount=roundi(amount*1.5)
	_credit_hit(game,wolf,actor)
	if Combat.is_fire(weapon,skill): wolf.ignite(amount)
	var ring:Variant=game.combat.gear.equipped("ring") if actor==game.inventory.player_id() else values.get("ring","")
	amount=Combat.Gear.ring_damage(amount,ring)
	_apply_damage(game,id,wolf,amount,weapon,skill,int(values.get("step",0)),from,actor)

func _credit_hit(game,wolf:Wildling,actor:String) -> void:
	wolf.participants[actor]=str(game.room.members.get(actor,{}).get("name",game.character_data.name))
	var role: Dictionary=wolf.roles.get(actor,{})
	role.hits=int(role.get("hits",0))+1
	wolf.roles[actor]=role

# Only an exchange between the owner and this beast opens the window.
# A pet hit, a burn tick or another player's hit cannot keep it open.
func _engage(game,id:int,beast:Wildling,actor:String) -> void:
	if actor==game.inventory.player_id():
		if game.pet.equipped=="" or not game.pet.automatic: return
		game.pet.engage(beast)
	var owners:Dictionary=_pet_targets.get(id,{})
	owners[actor]=_hunt_clock+Pets.ENGAGE_TIME
	_pet_targets[id]=owners

func pet_attack(game,beast:Wildling,pet_id:String) -> bool:
	if not Pets.PETS.has(pet_id) or game.pet.equipped!=pet_id or not game.pet.automatic: return false
	if game.health<=0 or not game._skills_ready(): return false
	if not is_instance_valid(beast) or beast.health<=0 or beast.is_queued_for_deletion(): return false
	var origin:Vector3=game.player.global_position
	if game.dungeons.active():
		return _pet_sight(game,origin,beast) and game.dungeons.pet_attack(game,beast,pet_id)
	if not beast.has_meta("space_wolf") or game.room.mode==Room.Mode.CONNECTING: return false
	var id:int=beast.get_meta("space_wolf")
	if animal(id)!=beast: return false
	if game.room.mode==Room.Mode.GUEST:
		if game.outings.runes.blocked(id) or not _pet_sight(game,origin,beast): return false
		game.room.broadcast_activity("pet_attack",{"id":id,"pet":pet_id})
		return true
	return _pet_hit(game,beast,pet_id,game.inventory.player_id(),origin,game.inventory.hunter_level())

func _pet_sight(game,origin:Vector3,beast:Wildling) -> bool:
	if origin.distance_squared_to(beast.global_position)>Pets.RANGE*Pets.RANGE: return false
	var ray:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*1.3,game.combat.aim_point(beast),1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _pet_hit(game,beast:Wildling,pet_id:String,actor:String,origin:Vector3,rank:int) -> bool:
	if not Pets.PETS.has(pet_id) or not is_instance_valid(beast) or beast.health<=0: return false
	var id:int=beast.get_meta("space_wolf")
	if _hunt_clock>=float(_pet_targets.get(id,{}).get(actor,0.)): return false
	if _hunt_clock+.00001<float(_pet_ready.get(actor,0.)): return false
	if not Estate.Geo.hunt_contains(Vector2(origin.x,origin.z)) or game.outings.runes.blocked(id): return false
	if not _pet_sight(game,origin,beast): return false
	# One timer per owner, regardless of changes to the target or the pet.
	_pet_ready[actor]=_hunt_clock+maxf(1.25,Pets.PETS[pet_id].interval)
	var amount:=Pets.damage(pet_id,rank)
	if beast.kind==Wildling.TIGER and beast.tiger_move==Wildling.TigerMove.EXPOSED: amount=roundi(amount*1.5)
	_credit_hit(game,beast,actor)
	_apply_damage(game,id,beast,amount,0,-1,0,origin,actor,pet_id)
	return true

func pet_contact(game,beast:Wildling,dealt:int,origin:Vector3,pet_id:String,actor:="") -> float:
	# The owner already launched their projectile locally.
	if not actor.is_empty() and actor!=game.inventory.player_id() and is_instance_valid(game.get("_visitor_view")):
		game._visitor_view.pet_strike(actor,pet_id,game.combat.aim_point(beast))
	var delay:=clampf(origin.distance_to(beast.global_position)/44.,.11,.32)
	game.cues.strike(beast,dealt,Pets.PETS[pet_id].tint,delay,false,.74,origin,false,pet_id)
	if beast.has_meta("space_wolf"): finishing_hit(beast)
	return delay

func _apply_damage(game,id:int,wolf:Wildling,amount:int,weapon:=0,skill:=-1,blade_step:=0,origin:=Vector3.INF,actor:="",pet_id:="") -> void:
	var before:=wolf.health
	wolf.health = maxi(0,wolf.health-amount)
	if wolf.kind==6 and wolf.health*2<=wolf.maximum and not wolf.has_meta("shield_used"):
		wolf.health=ceili(wolf.maximum*.5)
		wolf.sync_burn(0.)
		game.outings.runes.raise_shield(wolf,id)
	var dealt:=before-wolf.health
	# Send contact before the hunt snapshot can unload a defeated creature.
	if pet_id.is_empty():
		game.combat.contact(game,wolf,dealt,weapon,skill,blade_step,origin)
		finishing_hit(wolf)
		if dealt>0 and wolf.health>0 and not actor.is_empty(): _engage(game,id,wolf,actor)
		if game.room.mode==Room.Mode.HOST and dealt>0:
			var impact:={"id":id,"health":wolf.health,"amount":dealt,"weapon":weapon,
				"slot":skill,"step":blade_step,"source":origin if origin.is_finite() else wolf.position,"burn":wolf.burn_left}
			if not actor.is_empty(): impact.actor=actor
			_share(game,"combat_impact",impact)
	elif dealt>0:
		pet_contact(game,wolf,dealt,origin,pet_id,actor)
		_share(game,"pet_impact",{"id":id,"health":wolf.health,"amount":dealt,"pet":pet_id,"source":origin,"actor":actor})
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
	if boss: _result(game,title+"讨伐结束 · L 查看队伍收获")
	elif not resident and not hunt_active: _result(game,"狩猎完成 · 战利品可带回装备收藏馆")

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
			if beast.kind==Wildling.TIGER: frame.append_array([beast.tiger_move,beast.tiger_time,beast.tiger_speed,beast.phase,beast.velocity.length(),beast.pounces])
			else:
				frame.append_array([beast.velocity.slide(Vector3.UP).length(),beast.drink_pose])
				if beast.attack and beast.warmup>0:
					frame.append_array([beast.warmup,beast.attack.origin,beast.attack.target,beast.attack.angry,beast.attack.surge])
			var winding:=beast.warmup>0. or beast.tiger_move in [Wildling.TigerMove.WARN,Wildling.TigerMove.POUNCE]
			if beast.animated_cast:
				var extra:={"burn":beast.burn_left,"prey":beast.prey}
				beast.animated_cast.snapshot(beast,extra)
				frame.append(extra)
			elif beast.kind in [3,6,Wildling.CRANE]:
				var extra:={"burn":beast.burn_left,"windup":beast.warmup,"prey":beast.prey}
				beast.store_strike(extra)
				frame.append(extra)
			elif winding or beast.burn_left>0:
				frame.append({"burn":beast.burn_left,"windup":beast.warmup,"prey":beast.prey,"struck":beast.struck})
			stream[id]=frame
		_share(game,"residents",stream)

func _advance_animal(game,id: int,delta: float) -> void:
	var beast:=animal(id)
	if beast.health<=0:
		_settle_animal(game,id)
		return
	if game.outings.runes.blocked(id):
		beast.step(delta,beast.position)
		return
	var burn:=beast.step_burn(delta)
	if burn>0:
		_apply_damage(game,id,beast,burn)
		if beast.health<=0 or game.outings.runes.blocked(id): return
	var local_id: String=game.inventory.player_id()
	var target_id:=local_id
	var nearest: Vector3=game.player.position if not game.indoors else Vector3.INF
	# Changing places during a warning must not transfer the pending hit
	# or the perfect-evade window to a different player.
	if beast.attack and beast.warmup>0. and not beast.prey.is_empty():
		target_id=beast.prey
		if target_id!=local_id:
			nearest=game.room.positions[target_id][0] if game.room.positions.has(target_id) else Vector3.INF
		if not nearest.is_finite():
			beast.attack.step(beast,beast.position,false,delta)
			beast.prey=""
			return
	else:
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
	beast.prey=target_id
	if target_id==local_id and nearest==game.player.position:
		var before:int=game.health
		game.combat.step_foe(game,beast,delta,_field_pack)
		if game.health>0 and game.health<before: _engage(game,id,beast,local_id)
	else:
		var was_winding:=beast.warmup>0.
		var damage:=beast.step(delta,nearest,_field_pack)
		if damage>0 and target_id!=local_id:
			_engage(game,id,beast,target_id)
			_share(game,"hunt_damage",{"actor":target_id,"amount":damage,"id":id})
		elif target_id!=local_id and was_winding and beast.warmup<=0. and beast.recovery>0.:
			# A guest can leave the circle before impact. A resolved miss
			# carries no damage and never engages the guest's companion.
			_share(game,"hunt_damage",{"actor":target_id,"amount":0,"id":id,"miss":true})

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
		# Preserve the eight original hunt slots and the optional burn map.
		var extra:={"pace":wolf.velocity.slide(Vector3.UP).length(),"burn":wolf.burn_left}
		if wolf.animated_cast: wolf.animated_cast.snapshot(wolf,extra)
		if wolf.kind in [3,6,Wildling.CRANE]: wolf.store_strike(extra)
		if wolf.kind in [3,6]:
			extra.shielded=wolf.shielded
			extra.stagger=wolf.stagger_left
		if wolf.warmup>0. or wolf.kind==Wildling.TIGER: extra.prey=wolf.prey
		if wolf.kind==Wildling.TIGER:
			extra.struck=wolf.struck
			extra.pounce=[wolf.tiger_move,wolf.tiger_time,wolf.tiger_speed,wolf.phase,wolf.velocity.length(),wolf.pounces]
		elif wolf.attack and wolf.warmup>0.:
			extra.cast=[wolf.warmup,wolf.attack.origin,wolf.attack.target,wolf.attack.angry,wolf.attack.surge]
		wolves[id]=[wolf.position,wolf.rotation.y,wolf.health,wolf.kind,wolf.warmup,wolf.drink_pose,wolf.observation,wolf.level,extra]
	_share(game, "hunt", {"active":hunt_active,"wolves":wolves,"left":hunt_left,"region":hunt_region,"origin":_origin})

func _sample_animal(game,id:int,state:Array) -> void:
	var resident:=id<0
	var species:=int(state[3])
	var count:=state.size()-int(state.back() is Dictionary)
	var extra:Dictionary=state.back() if count<state.size() else {}
	var beast:=animal(id)
	var level:=beast.level if is_instance_valid(beast) else 1
	if resident: level=int(state[4])
	elif count>7: level=int(state[7])
	if is_instance_valid(beast) and (beast.kind!=species or beast.level!=level):
		_remove_wolf(game,id)
		beast=null
	if not is_instance_valid(beast):
		beast=_spawn_wolf(game,id,state[5] if resident else state[0],species,level,true)
	if beast.animated_cast and beast._echo_age<=.75 and beast.animated_cast.stale(extra):
		# The local landing has already consumed this cast. A late pre-hit
		# sample must not restart the warning or rewind the flight path.
		return
	beast.health=int(state[2])
	beast.prey=str(extra.get("prey",""))
	beast.struck=bool(extra.get("struck",false))
	beast.sync_burn(float(extra.get("burn",0.)))
	var pace:=float(extra.get("pace",-1.))
	var period:=.18
	if resident: period=.12 if beast.attack or species==Wildling.TIGER else .24
	if species==Wildling.TIGER:
		var pounce:Array=state.slice(6,count) if resident else extra.get("pounce",[])
		if pounce.size()>=5:
			beast.tiger_move=int(pounce[0]) as Wildling.TigerMove
			beast.tiger_time=float(pounce[1])
			beast.tiger_speed=float(pounce[2])
			beast.phase=float(pounce[3])
			pace=float(pounce[4])
			beast.pounces=int(pounce[5]) if pounce.size()>5 else 0
			beast.tiger_dir=Basis(Vector3.UP,float(state[1])).z
		else:
			beast.tiger_move=Wildling.TigerMove.STALK
	else:
		if resident: pace=float(state[6])
		beast.echo_drink=float(state[7]) if resident else (float(state[5]) if count>5 else 0.)
		beast.observation=str(state[6]) if not resident and count>6 else ""
		if beast.attack:
			var cast:Array=state.slice(8,count) if resident else extra.get("cast",[])
			beast.warmup=float(cast[0]) if cast.size()>=5 else 0.
			if beast.warmup<=0.:
				beast.attack.hide()
			elif not beast.attack.visible or beast.attack.origin!=cast[1] or beast.attack.target!=cast[2] \
					or beast.attack.angry!=cast[3] or beast.attack.surge!=cast[4]:
				beast.attack.cast(cast[1],cast[2],cast[3],cast[4],false)
		else:
			beast.warmup=float(extra.get("windup",0.)) if resident else float(state[4])
	if species in [3,6,Wildling.CRANE]: beast.sample_strike(extra,state[0],float(state[1]))
	if beast.animated_cast: beast.animated_cast.receive(beast,extra,not beast.echo_position.is_finite() or beast._echo_age>.75)
	beast.sample_echo(state[0],float(state[1]),pace,period)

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
		"party_bloom":
			_restore_allies(game,values.allies)
		"boss_report":
			var encounter_id:=str(values.get("encounter",""))
			if not encounter_id.is_empty() and encounter_id!=str(game.get_meta("seen_boss_report","")):
				game.set_meta("seen_boss_report",encounter_id)
				_result(game,Wildling.Fauna.boss_name(int(values.get("species",6)))+"讨伐结束 · L 查看队伍收获")
			if game._page=="quest": game._show("quest")
		"residents":
			for id: int in herds.live.keys():
				if not values.has(id): _remove_wolf(game,id)
			for id: int in values:
				_sample_animal(game,id,values[id])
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
				_sample_animal(game,id,values.wolves[id])
		"hunt_damage":
			if values.actor == game.inventory.player_id():
				var beast:=animal(values.id) if values.has("id") else null
				if values.get("miss",false):
					if is_instance_valid(beast): game.combat.missed_strike(game,beast)
					return
				var before:int=game.health
				game.combat.receive_hit(game,int(values.amount),beast)
				if game.health>0 and game.health<before and values.has("id"):
					if is_instance_valid(beast) and beast.health>0: game.pet.engage(beast)
		"pet_impact":
			var beast:=animal(values.id)
			if not is_instance_valid(beast) or beast.health<=0 or not Pets.PETS.has(values.pet): return
			beast.health=values.health
			if game._private_scene() or game.indoors or game.underground: return
			if beast.global_position.distance_squared_to(game.player.global_position)>game.combat_link.VIEW_RANGE**2: return
			pet_contact(game,beast,values.amount,values.source,values.pet,values.get("actor",""))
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
			return "一圈完成 · %.2f 秒 · 起点按 F10 再跑" % (float(race.time) / 1000.0)
		if race.has("gate"):
			return "路段 %d / 3 · 检查点 %d / %d\n%s" % [mini(3,race.get("sectors",[]).size()+1),maxi(0,int(race.gate)-1),GATES.size()-1,lap.split_text]
		return "驾驶中 · 可沿道路探索庄园"
	var point: Vector3=game.player.global_position
	var tiger:=animal(herds.TIGER_ID)
	if is_instance_valid(tiger) and point.distance_squared_to(tiger.position)<48*48:
		var tell:=tiger.combat_hint().trim_prefix(" · ")
		if tell=="破绽": tell+="，反击伤害 ×1.5"
		if tell=="伏身蓄势": tell=("二次飞扑" if tiger.pounces>0 else "伏身蓄势")+"，向侧面闪避"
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
	_last_bloom.erase(actor)
	_last_resonance.erase(actor)
	_pet_ready.erase(actor)
	for owners:Dictionary in _pet_targets.values(): owners.erase(actor)
	game.outings.courses.cancel(actor)
	game.outings.bells.leave(actor)
	if races.has(actor) and int(races[actor].time)==0:
		races.erase(actor)
		_share(game,"race",races)
	marks.prune(game)

func reset_activities(game,all := true) -> void:
	_hunt_result=""
	_finishing_models.clear()
	game.outings.runes.reset()
	for id in _wolves.keys():
		_remove_wolf(game, id)
	hunt_active = false
	hunt_started = false
	hunt_left = 0
	if all:
		_last_resonance.clear()
		_last_bloom.clear()
		_pet_ready.clear()
		_pet_targets.clear()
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
