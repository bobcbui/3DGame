extends SceneTree
## Exercise both ends of the presence and impact handlers without a map or sockets.
const Activities:=preload("res://games/princess/space_activities.gd")
const Room:=Activities.Room
const Armory:=preload("res://games/princess/estate_armory.gd")
const MOTH:="star_moth"
const BIRD:="river_kingfisher"
const HERE:=Vector3(-62,4,-590)
const REMOTE:="visitor"
const ID:=-17

class TestRoom extends Room:
	var impacts:Array[Dictionary]=[]
	func broadcast_activity(kind:String,values:Dictionary) -> void:
		if kind=="pet_impact": impacts.append(values)
		super.broadcast_activity(kind,values)

var room:=TestRoom.new()
var inventory:=Room.Inventory.new()
var player:=CharacterBody3D.new()
var beast:=Activities.Wildling.new()
var activities:=Activities.new()
var combat:=Activities.Combat.new()
var combat_link:=preload("res://games/princess/estate_combat_link.gd").new()
var character_data:={"name":"local"}
var mounted:=false
var indoors:=false
var underground:=false
var outings:={"runes":self}
var cues:=preload("res://games/princess/estate_combat_cues.gd").new()
var combat_audio:=self
var _visitor_view=self
var launches:=[]

func _private_scene() -> bool: return false
func blocked(_id:int) -> bool: return false
func play(_id:StringName) -> void: pass
func _effect(mesh:Mesh,_color:Color,point:Vector3) -> MeshInstance3D:
	var light:=MeshInstance3D.new()
	light.mesh=mesh
	light.material_override=StandardMaterial3D.new()
	root.add_child(light)
	light.position=point
	return light
func pet_strike(actor:String,id:String,point:Vector3) -> void:
	launches.append([actor,id,point])

func _initialize() -> void:
	create_timer(12.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func report(id:String,automatic:bool) -> void:
	# Direct calls have peer 0. Bind it only for the position callback.
	room._visiting[0]=REMOTE
	room._report_position(HERE,0.,0,"rose",false,1,"bow",false,false,"original",100,id,automatic)
	room._visiting.clear()

func request(id:String) -> void:
	activities.receive(self,"pet_attack",{"id":ID,"pet":id,"damage":9999,"actor":"other"},REMOTE)

func run() -> void:
	cues._game=self
	room.mode=Room.Mode.HOST
	room._inventory=inventory
	room._api=SceneMultiplayer.new()
	room.members[REMOTE]={"name":"Guest"}
	var local:=inventory.player_id()
	room.update_presence(HERE,0.,0)
	assert(room.positions[local].slice(10)==[100,"",false])
	room.update_presence(HERE,0.,0,"rose",false,1,"bow",false,false,"original",53,BIRD,true)
	assert(room.positions[local].slice(10)==[53,BIRD,true])
	root.add_child(player)
	player.position=HERE
	root.add_child(beast)
	beast.position=HERE+Vector3.FORWARD*6
	beast.set_meta("space_wolf",ID)
	beast.health=160
	beast.maximum=160
	activities.herds.live[ID]=beast
	await physics_frame
	report(MOTH,true)
	request(MOTH)
	assert(beast.health==160)
	activities.receive(self,"hunt_hit",{"id":ID,"weapon":4,"skill":0},REMOTE)
	assert(beast.health==130)
	room.positions[REMOTE].resize(11)
	request(MOTH)
	report("unknown",true)
	assert(room.positions[REMOTE].slice(11)==["",false])
	request(MOTH)
	report(MOTH,false)
	assert(room.positions[REMOTE].slice(11)==[MOTH,false])
	request(MOTH)
	report(MOTH,true)
	request(BIRD)
	assert(beast.health==130 and launches.is_empty() and room.impacts.is_empty())
	request(MOTH)
	assert(beast.health==108 and room.impacts.size()==1 and room.impacts[0].actor==REMOTE)
	assert(not room.actor_states.has("pet_impact"))
	assert(launches==[[REMOTE,MOTH,combat.aim_point(beast)]])
	report(BIRD,true)
	activities._hunt_clock=1.25
	request(BIRD)
	assert(beast.health==108)
	activities._hunt_clock=2.1
	request(BIRD)
	assert(beast.health==96 and launches.size()==2)
	activities._hunt_clock=8.
	request(BIRD)
	assert(beast.health==96 and launches.size()==2)
	activities._apply_damage(self,ID,beast,12,0,-1,0,HERE,local,BIRD)
	assert(beast.health==84 and room.impacts.back().actor==local and launches.size()==2)
	room.mode=Room.Mode.GUEST
	launches.clear()
	var impact:=room.impacts[0].duplicate()
	activities.receive(self,"pet_impact",impact,"host")
	assert(launches==[[REMOTE,MOTH,combat.aim_point(beast)]])
	impact.actor=local
	activities.receive(self,"pet_impact",impact,"host")
	impact.erase("actor")
	activities.receive(self,"pet_impact",impact,"host")
	_visitor_view=null
	activities.receive(self,"pet_impact",room.impacts[1],"host")
	assert(launches.size()==1)
	# The moth and bird hit before the bow. Delayed feedback must preserve
	# each source even if the active companion has changed in the meantime.
	await create_timer(.55).timeout
	var counts:={}
	for popup in cues._fly:
		counts[popup.pet_id]=counts.get(popup.pet_id,0)+1
		if popup.pet_id.is_empty():
			assert(popup.caption=="30" and popup.lane==-1)
		else:
			assert(popup.ink==Activities.Pets.PETS[popup.pet_id].tint)
			assert(popup.caption==("22" if popup.pet_id==MOTH else "12"))
	assert(counts=={"":1,MOTH:4,BIRD:3} and cues._lane==1)
	cues.free()
	room.free()
	print("ESTATE_PET_ROOM_OK presence, owner, cooldown, expiry, remote presentation and damage labels")
	quit()
