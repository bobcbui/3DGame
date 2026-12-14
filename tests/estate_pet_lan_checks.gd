extends "res://tests/estate_pet_checks.gd"
## Use two real ENet peers on loopback. Only the host needs a rendered world.
var guest:=Game.Room.new()
var impacts:Array[Dictionary]=[]

# As in the game, presence uses a repeating, unreliable position update.
func presence(id:String,pos:Vector3,automatic:bool) -> void:
	for tick in 80:
		if tick%5==0:
			guest.update_presence(pos,0.,0,"rose",false,1,"bow",false,false,"original",100,BIRD,automatic)
		await physics_frame
		if game.room.positions.has(id) and game.room.positions[id].slice(11)==[BIRD,automatic]:
			return
	assert(false,"Missing guest presence %s"%[game.room.positions.get(id,[])])

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	game.pitch=.275
	game._update_camera(1.)
	await frames(20)
	var store:=Game.Inventory.new(file.get_basename()+"-guest.json")
	var id:=store.player_id()
	var host:=game.inventory.player_id()
	var port:=32700+OS.get_process_id()%1500
	var world:=Game.Estate.new()
	var props:=Game.Construction.new()
	props.setup(world,store)
	root.add_child(guest)
	guest.setup(store,props,Game.Profile.defaults("male"))
	guest.activity_received.connect(func(kind:String,values:Dictionary,_actor:String):
		if kind=="pet_impact": impacts.append(values))
	assert(game.room.host(port)=="")
	assert(guest.join("127.0.0.1:%d"%port)=="")
	for tick in 300:
		await physics_frame
		if guest.mode==Game.Room.Mode.GUEST: break
	assert(guest.mode==Game.Room.Mode.GUEST)
	assert(game.pet.select(game,MOTH))
	var pos:=game.estate.ground(FIELD+Vector2(3.6,-1.4))
	await presence(id,pos,false)
	await frames(30)
	assert(game._visitors.has(id) and game._visitors[id].has_node("VisitorCompanion"))
	assert(game.room.positions[id].slice(11)==[BIRD,false])
	assert(guest.positions[host].slice(11)==[MOTH,true])
	await capture("pair")
	var wolf:=game.activities._spawn_wolf(game,FOE,game.estate.ground(FIELD+Vector2(2.,-12.)),5,8)
	guest.broadcast_activity("hunt_hit",{"id":FOE,"weapon":Game.Combat.WIRE_WEAPONS[Game.Weapon.BOW],"skill":0})
	await frames(10)
	assert(wolf.health==156 and not game.pet.focus)
	guest.broadcast_activity("pet_attack",{"id":FOE,"pet":BIRD})
	await frames(10)
	assert(wolf.health==156 and impacts.is_empty())
	await presence(id,pos,true)
	assert(game.room.positions[id][12])
	guest.broadcast_activity("pet_attack",{"id":FOE,"pet":MOTH})
	guest.broadcast_activity("pet_attack",{"id":FOE,"pet":BIRD})
	guest.broadcast_activity("pet_attack",{"id":FOE,"pet":BIRD})
	for frame in 40:
		await physics_frame
		if not impacts.is_empty(): break
	print("PET_PEER_HP ",wolf.health," actions ",impacts.size())
	assert(wolf.health==144 and impacts.size()==1 and impacts[0].actor==id and impacts[0].amount==12)
	assert(game._visitor_view._playback[id].pet_action>0.)
	await capture("ally-flight")
	assert(not game.pet.focus)
	key(KEY_F3)
	game.combat.target=wolf
	tap_skill(KEY_E)
	tap_skill(KEY_E)
	await frames(32)
	print("PET_BOTH_HP ",wolf.health," actions ",impacts.size())
	assert(impacts.size()==2 and impacts[1].actor==host and impacts[1].amount==22)
	assert(wolf.health==92 and not guest.actor_states.has("pet_impact"))
	guest.leave()
	await frames(24)
	assert(not game._visitors.has(id))
	game.room.leave()
	guest.free()
	props.free()
	world.free()
	var player_path:=game.inventory.path
	game.free()
	for path in [player_path,store.path,file,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_PET_LAN_OK two peers, shared pets, combat, passive, cooldown, cleanup")
	quit()
