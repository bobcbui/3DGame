extends "res://tests/space_lan_checks.gd"
## Run two real-time Godot processes, using the four arguments of space_lan_checks.
## Either role can render the other. Separate profiles and a common seed keep
## reconnects in the same grove with no pre-existing inventory or rewards.
const FIELD:=Vector2(-62,-590)
const FOE:=38561
var other: String
var owner:bool
var seen:Array[String]=[]
var damage:Array[int]=[]
var old_body:Node3D
var ward_seen:=false
var visitor:MorphAvatar
var _failed:=false
var _pictures:=false

func verify(ok:bool,label:String) -> void:
	if ok or _failed: return
	_failed=true
	push_error(role+" failed "+label)
	_mark("abort",label)
	quit(1)

func wait_until(predicate: Callable, label: String, limit_ms := 22000) -> void:
	var deadline:=Time.get_ticks_msec()+limit_ms
	while not predicate.call() and Time.get_ticks_msec()<deadline and _read("abort").is_empty():
		await process_frame
	verify(predicate.call(),"waiting for "+label)

func sync(tag:String) -> void:
	_mark(role+tag)
	await wait_until(func():return not _read(("guest" if owner else "host")+tag).is_empty(),tag,60000)

func frames(count:int) -> void:
	for i in count: await physics_frame

func snap(title:String,delay:=.0) -> void:
	if not _pictures: return
	if delay>0: await create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	verify(image.save_jpg(folder.path_join(role+"-"+title+".jpg"),.95)==OK,"picture "+title)

func listen(kind:String,values:Dictionary,sender:String) -> void:
	if kind=="combat_impact":
		if int(values.id)!=FOE: return
		var beast:=game.activities.animal(FOE)
		verify(not owner and is_instance_valid(beast),"impact before despawn")
		damage.append(int(values.amount))
		verify(beast.health==values.health,"authoritative hp")
		if damage.size()==1:
			verify(beast.health==156 and game.combat.target_health(beast)==186,"hold hp until impact")
		if values.health==0:
			old_body=beast.visual
			verify(old_body.has_meta("defeated"),"preserve finishing pose")
		print("CONTACT ",values.amount," health ",values.health)
	if kind!="combat_cast": return
	var actor:String=sender if owner else values.actor
	if actor!=other: return
	var slot:int=values.slot
	var movement:String=visitor.motion.combat.kind
	if slot==-1: movement="dodge"
	if slot==11 and owner:
		verify(game.room.positions[actor][6]=="bow","instant cast before gear update")
	if slot==Game.Combat.FAN_SLOT and movement=="bow_release":
		verify(values.get("links",[]).size()==2,"two fan recipients")
	if slot==7:
		ward_seen=visitor.has_node("StarWard")
		movement="ward"
	seen.append(movement)
	print("VISITOR ",actor.left(5)," ",movement," ",slot)
	if slot==0 and movement!="bow_release":
		snap(movement,.15)
	elif movement=="bow_release":
		snap("draw",.104)
		snap("shot",.245)
	elif slot==3:
		snap("flare",.42)
	elif slot==4:
		snap("stars",.51)

func ready_pair() -> bool:
	if not game._visitors.has(other) or not game.room.positions.has(other): return false
	var at:Vector3=game.room.positions[other][0]
	return at.distance_to(game.player.position)<6. and game._visitors[other].global_position.distance_to(at)<.4

func ally_health() -> int:
	var state:Array=game.room.positions.get(other,[])
	return int(state[10]) if state.size()>10 else -1

func check_bloom() -> void:
	game.health=47 if owner else 100
	if owner: game._switch_slot(Game.Weapon.STAFF)
	await wait_until(func():return ally_health()==(100 if owner else 47),"ally health")
	if not owner:
		# A hit can land after the last health snapshot but before a heal.
		game._presence_left=10.
		game.health=61
	await sync("party")
	var at:=game.player.global_position
	verify(game.activities._within_bloom(game,at,visitor.global_position,6.),"ally in ring")
	verify(not game.activities._within_bloom(game,at,at+Vector3.RIGHT*6.01,6.),"outside ring")
	verify(not game.activities._within_bloom(game,at,at+Vector3.UP*4.,6.),"different floor")
	if owner:
		verify(ally_health()==100,"stale ally hp")
		game.combat.cast(game,11,true)
		game.activities.share_bloom(game,game.inventory.player_id())
	await wait_until(func():return game.health==(69 if owner else 83),"host bloom")
	if not owner: game._presence_left=0.
	await wait_until(func():return ally_health()==(83 if owner else 69),"host bloom sync")
	await frames(6)
	var plate:=visitor.get_node("VisitorNameplate") as Game.Visitors.Nameplate
	verify(plate.health==ally_health() and plate.visible,"ally nameplate")
	await snap("flower",.25)
	if not owner:
		game.activities.request(game,"party_bloom",{"allies":[other],"amount":1000})
	await sync("healed")
	await frames(6)
	verify(game.health==(69 if owner else 83),"standalone request ignored")
	await sync("swap")
	if not owner:
		game._presence_left=.35
		game._switch_slot(Game.Weapon.STAFF)
		game.combat.cast(game,11,true)
	await wait_until(func():return game.health==(91 if owner else 100),"guest bloom")
	await frames(22)
	verify(game.health==(91 if owner else 100),"no repeated healing")
	await wait_until(func():return ally_health()==(100 if owner else 91),"final health replicated")
	print("BLOOM ",role," hp ",game.health," ally ",ally_health())
	await sync("bloom")

func check_chain() -> void:
	var acts:=game.activities
	if owner:
		acts.hunt_active=true
		acts.hunt_left=2
		acts.encounter=Inventory.make_id()
		for i in 2:
			acts._spawn_wolf(game,FOE+1+i,game.estate.ground(FIELD+Vector2(-1.+2.*i,-11.)),5,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(acts.animal(FOE+2)),"lightning pair")
	await sync("electric")
	var a:=acts.animal(FOE+1)
	var b:=acts.animal(FOE+2)
	var level:int=game.room.positions[other][5] if owner else game.inventory.hunter_level()
	var expected:=a.maximum-roundi(62*Game.Armory.multiplier(level,0))
	if not owner:
		var midpoint:Vector3=(a.global_position+b.global_position)*.5
		game._skill_cursor=game.camera.unproject_position(midpoint)*root.get_visible_rect().size/Vector2(game.viewport.size)
		game._begin_skill(Game.Combat.CHAIN_SLOT,KEY_5)
		verify(game._zone and game._zone.hit_count==2,"preview two forks")
		game._end_zone(true)
	var field:=game.estate.outside
	await wait_until(func():return field.has_node("ChainLightning"),"guest cast and host playback")
	var effect:=field.get_node("ChainLightning") as Game.Combat.Fx.Chain
	verify(effect.multimesh.instance_count==4 and effect._links.size()==2,"single linked batch")
	await wait_until(func():return a.health<a.maximum and b.health<b.maximum,"two confirmed lightning hits",3000)
	print("ARC_HP ",role," ",a.health," ",b.health," expected ",expected)
	verify(a.health==expected and b.health==expected,"one hit with the sender's current rank")
	await wait_until(func():return game.combat_audio._cache.has(&"chain"),"lightning audio")
	if owner: verify(game.combat.remaining(Game.Combat.CHAIN_SLOT)==0.,"guest-only cooldown")
	await snap("arcs")
	await sync("arcs")
	if owner:
		for i in 2: acts._remove_wolf(game,FOE+1+i)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return not field.has_node("ChainLightning"),"arc cleanup after despawn")
	verify(not is_instance_valid(acts.animal(FOE+1)),"no leftover wolves")
	print("LIGHTNING ",role," 2 links, one hit per target")
	await sync("finish_arcs")

func check_fan() -> void:
	var acts:=game.activities
	if owner:
		acts.hunt_active=true
		acts.hunt_left=2
		acts.encounter=Inventory.make_id()
		for i in 2:
			acts._spawn_wolf(game,FOE+3+i,game.estate.ground(FIELD+Vector2(.4+2.*i,-16.)),5,8)
		acts._share_hunt(game)
	else: game._switch_slot(Game.Weapon.BOW)
	await wait_until(func():return is_instance_valid(acts.animal(FOE+4)),"fan pair")
	await sync("draw_fan")
	var a:=acts.animal(FOE+3)
	var b:=acts.animal(FOE+4)
	var level:int=game.room.positions[other][5] if owner else game.inventory.hunter_level()
	var expected:=a.maximum-roundi(50*Game.Armory.multiplier(level,0))
	if not owner:
		var middle:Vector3=(a.global_position+b.global_position)*.5
		game._skill_cursor=game.camera.unproject_position(middle)*root.get_visible_rect().size/Vector2(game.viewport.size)
		game._begin_skill(Game.Combat.FAN_SLOT,KEY_5)
		verify(game._zone and game._zone.hit_count==2,"fan preview")
		game._end_zone(true)
	var field:=game.estate.outside
	var trails:=func():return field.get_children().filter(func(node):return node.has_node("FlightRibbon"))
	await wait_until(func():return trails.call().size()==5,"five fan trails",3000)
	await wait_until(func():return a.health==expected and b.health==expected,"two confirmed fan hits",3000)
	if owner: verify(game.combat.remaining(Game.Combat.FAN_SLOT)==0.,"fan cooldown belongs to guest")
	print("FAN ",role," 5 trails, two recipients HP ",a.health," ",b.health)
	await sync("impact_fan")
	if owner:
		for i in 2: acts._remove_wolf(game,FOE+3+i)
		acts.hunt_active=false
		acts.hunt_left=0
		acts._share_hunt(game)
	await wait_until(func():return trails.call().is_empty(),"fan cleanup")
	await sync("end_fan")

func start_pair() -> void:
	owner=role=="host"
	_pictures=DisplayServer.get_name()!="headless"
	var profile_data:=Game.Profile.defaults("female" if owner else "male")
	profile_data.name="晴岚" if owner else "暮舟"
	verify(Game.Profile.write(profile_data,profile)==OK,"profile")
	verify(Inventory.new(profile).set_preference(Game.WorldSeed.KEY,2013534544),"seed")
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=profile
	game.character_data=profile_data
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	while game.is_loading() or not game.room: await process_frame
	var room:=game.room
	var id:=game.inventory.player_id()
	if owner:
		verify(room.host(port).is_empty(),"host")
		game.estate.clock.follow_host(15.65)
		_mark("ready",id)
		await wait_until(func():return not _read("visitor").is_empty(),"visitor",65000)
		other=_read("visitor")
	else:
		await wait_until(func():return not _read("ready").is_empty(),"host",65000)
		other=_read("ready")
		verify(room.join(endpoint).is_empty(),"join")
		await wait_until(func():return room.mode==Game.Room.Mode.GUEST,"guest world")
		_mark("visitor",id)
	var x:=-1.48 if owner else 1.48
	var at:=game.estate.ground(FIELD+Vector2(x,-2.5))
	game._walk_to(at+Vector3.UP*.08)
	game.pitch=.32
	game._option_changed("shoulder",1.25 if owner else -1.25)
	game._update_location()
	game._focused=true
	game._sync_lock()
	var pointer:=InputEventMouseMotion.new()
	pointer.position=root.get_visible_rect().size*Vector2(.64,.32)
	pointer.global_position=pointer.position
	root.push_input(pointer,true)
	await wait_until(ready_pair,"shared grove")
	await frames(26)
	visitor=game._visitors[other]

func run() -> void:
	await start_pair()
	if _failed: return
	var room:=game.room
	room.activity_received.connect(listen)
	await sync("pair")
	await snap("pair")
	await sync("recording")
	if not owner:
		for step in 3:
			game.combat.cast(game,0,true,game.player.global_position+Vector3.FORWARD*9.+Vector3.UP)
			verify(game.combat.blade_step==step+1,"air chain")
			await wait_until(func():return game.combat.remaining(0)<=0.,"swing")
		game._switch_slot(Game.Weapon.BOW)
		game.combat.cast(game,7,true)
	else:
		await wait_until(func(): return seen.size()>=4,"three strokes and ward")
		verify(seen==["slash","rising_slash","finishing_slash","ward"] and ward_seen,"spectator poses")
		verify(game.combat.guard==0. and game.combat.blade_step==0 and game.combat.target==null,"no local casts")
		verify(game.combat_audio._allies.size()>0,"positional sound")
		game._switch_slot(Game.Weapon.STAFF)
	await sync("gear")
	if owner:
		var acts:=game.activities
		acts._origin=FIELD
		acts.encounter=Inventory.make_id()
		acts.hunt_active=true
		acts.hunt_left=1
		acts._spawn_wolf(game,FOE,game.estate.ground(FIELD+Vector2(1.,-14.)),5,8)
		acts._share_hunt(game)
	await wait_until(func():return is_instance_valid(game.activities.animal(FOE)),"cooperative hunt")
	var wolf:=game.activities.animal(FOE)
	game.combat.target=wolf
	if not owner:
		game.combat.cast(game,0,true)
		verify(wolf.health==186,"guest does not predict damage twice")
	else:
		await wait_until(func():return seen.has("bow_release"),"remote bow release")
		var grip:=visitor.skeleton.get_node("RoyalWeaponGrip") as BoneAttachment3D
		verify(grip.get_meta("item_id")=="bow" and grip.bone_name=="J_Bip_R_Hand","bow in hand")
		var outside:=game.estate.outside
		await wait_until(func():return outside.has_node("FlyingLight"),"remote flight")
		var arrow:=outside.get_node("FlyingLight") as Node3D
		var ward:=visitor.get_node("StarWard") as MeshInstance3D
		verify(absf(ward.global_basis.x.length()-1.78)<.03,"world scale of ally ward")
		verify(arrow.global_position.distance_to(visitor.global_position)<5.,"remote release position")
		verify((-arrow.global_basis.z).dot(arrow.global_position.direction_to(game.combat.aim_point(wolf)))>.94,"remote arrow facing")
	await wait_until(func():return wolf.health==156 and game.combat.target_health(wolf)==156,"single 30 hit")
	await sync("first")
	if owner:
		game.combat.cast(game,3,true)
	else:
		await wait_until(func():return seen.has("cast") and wolf.burn_left>0.,"fire performance")
		verify(game.combat.equipped==Game.Weapon.BOW and game.combat.remaining(3)==0.,"spectator cooldown")
		verify(game.estate.outside.has_node("FireBloom"),"remote fire area")
	await wait_until(func():return wolf.health==83,"delayed burn")
	await sync("burn")
	if owner:
		game.combat.cast(game,4,true)
	await wait_until(func():return not is_instance_valid(game.activities.animal(FOE)),"death")
	if not owner:
		verify(damage==[30,65,8,83],"single contact per projectile and burn")
		verify(is_instance_valid(old_body) and old_body.is_inside_tree(),"follow through")
		await wait_until(func():return not is_instance_valid(old_body),"dissolve cleanup")
		verify(seen==["cast","cast"],"ignore local echoes")
	await sync("finish")
	await check_bloom()
	await check_chain()
	await check_fan()
	if owner: game.combat.dash(game,Vector3.FORWARD)
	else: await wait_until(func():return seen.has("dodge"),"host dodge")
	for key in Game.Room.TRANSIENT: verify(not room.actor_states.has(key),"no stale "+key)
	await sync("exit")
	var count:=seen.size()
	if owner:
		await wait_until(func():return not game._visitors.has(other),"visitor leaves")
		_mark("empty")
	else:
		room.leave()
		verify(game._visitors.is_empty(),"guest teardown")
		await wait_marker("empty")
		verify(room.join(endpoint).is_empty(),"rejoin")
		await wait_until(func():return room.mode==Game.Room.Mode.GUEST,"second world")
	await wait_until(ready_pair,"rejoin presence")
	await frames(18)
	verify(seen.size()==count and game._visitors[other].motion.combat.kind=="","no attack replay")
	await sync("close")
	if owner:
		verify(not game.estate.stream.peers.is_empty(),"visiting floor")
		room.leave()
		verify(game.estate.stream.peers.is_empty() and game._visitors.is_empty(),"close cleanup")
	else:
		await wait_until(func():return room.mode==Game.Room.Mode.SOLO,"host closed room")
	game.free()
	if not _failed: print("ESTATE_COMBAT_LAN_OK ",role," ",seen," ",damage)
	quit(int(_failed))
