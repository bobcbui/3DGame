extends RefCounted
## One-shot presentation events use the same reliable channel as hunt state.
## Only the host can confirm contact. Playback never calls cast(), _hit() or _move().
const Combat:=preload("res://games/princess/princess_combat.gd")
const Room:=preload("res://games/princess/space_room.gd")
const Armory:=preload("res://games/princess/estate_armory.gd")
const VIEW_RANGE:=70.
const MAX_LINKS:=24
const DODGE:=-1
var _next:Dictionary[String,Dictionary]={}

func prune(members:Dictionary) -> void:
	for id in _next.keys():
		if not members.has(id): _next.erase(id)

func cast(game,weapon:int,slot:int,step:int,point:Vector3,focus:Node3D=null,amplified:=false,links:Array[Node3D]=[],heading:=Vector3.ZERO) -> void:
	if game.room.mode not in [Room.Mode.GUEST,Room.Mode.HOST] or game._private_scene(): return
	# A cast can be sent before the character has finished turning.
	var direction:=heading
	if direction.is_zero_approx(): direction=game.character.global_basis.z.slide(Vector3.UP).normalized()
	if slot==DODGE: direction=game.player.global_position.direction_to(point)
	var data:={"weapon":Combat.WIRE_WEAPONS[weapon],"slot":slot,"step":step,
		"point":point,"direction":direction,"amplified":amplified}
	if focus and focus.has_meta("space_wolf"): data["target"]=focus.get_meta("space_wolf")
	if Combat.shows_recipients(weapon,slot):
		var ids:=PackedInt64Array()
		for unit in links:
			if unit.has_meta("space_wolf"): ids.append(unit.get_meta("space_wolf"))
			if ids.size()==MAX_LINKS: break
		data["links"]=ids
	if game.room.mode==Room.Mode.HOST: data["actor"]=game.inventory.player_id()
	_publish(game,data)

func _publish(game,data:Dictionary) -> void:
	game.room.broadcast_activity("combat_cast",data)
	# The reliable cast can arrive before the next gear/position update.
	if game.room.mode==Room.Mode.HOST and data.weapon==Combat.WIRE_WEAPONS[Combat.Weapon.STAFF] and data.slot==Combat.BLOOM_SLOT:
		game.activities.share_bloom(game,data.actor)

# Copy only bounded, known fields from a guest. Bind the actor to the room peer.
func _accept(room:Room,id:String,data:Dictionary) -> Dictionary:
	var state:Array=room.positions.get(id,[])
	if state.size()<4 or int(state[2])!=0 or not room.members.has(id): return {}
	if not data.get("weapon") is int or not data.get("slot") is int or not data.get("step") is int: return {}
	if not data.get("point") is Vector3 or not data.get("direction") is Vector3: return {}
	var weapon:=Combat.WIRE_WEAPONS.find(data.weapon)
	var slot:int=data.slot
	if weapon<0 or slot<DODGE or slot>=10+Combat.EXTRA[weapon].size(): return {}
	var point:Vector3=data.point
	var facing:Vector3=data.direction
	if not point.is_finite() or not facing.is_finite() or not is_equal_approx(facing.length(),1.) or absf(facing.y)>.001: return {}
	var attack:=Combat.weapon_skill(weapon,slot)
	var reach:=float(attack[2]) if not attack.is_empty() else 1.
	var offset:Vector3=point-state[0]
	if offset.slide(Vector3.UP).length()>reach+3. or absf(offset.y)>maxf(reach+3.,17.): return {}
	var bloom:=weapon==Combat.Weapon.STAFF and slot==Combat.BLOOM_SLOT
	var group:="bloom" if bloom else ("strike" if attack else str(slot))
	var now:=Time.get_ticks_msec()
	var times:Dictionary=_next.get(id,{})
	if now<times.get(group,0): return {}
	times[group]=now+(150 if attack else (210 if slot==DODGE else 1000))
	_next[id]=times
	var clean:={"actor":id,"weapon":data.weapon,"slot":slot,"step":clampi(data.step,0,3),
		"point":point,"direction":facing,"amplified":data.get("amplified") is bool and data.amplified}
	if data.get("target") is int: clean["target"]=data.target
	if Combat.shows_recipients(weapon,slot) and data.get("links") is PackedInt64Array:
		if data.links.size()<=MAX_LINKS: clean["links"]=data.links
	return clean

func receive(game,kind:String,data:Dictionary,sender:String) -> void:
	if kind=="combat_impact":
		if game.room.mode==Room.Mode.GUEST: _contact(game,data)
		return
	if game.room.mode==Room.Mode.HOST:
		data=_accept(game.room,sender,data)
		if data.is_empty(): return
		_publish(game,data)
	elif game.room.mode!=Room.Mode.GUEST: return
	var actor:String=data.actor
	if actor==game.inventory.player_id() or game._private_scene() or game.indoors or game.underground: return
	var visitor:=game._visitors.get(actor) as MorphAvatar
	if not is_instance_valid(visitor) or not visitor.is_visible_in_tree(): return
	var origin:=visitor.global_position
	if origin.distance_squared_to(game.player.global_position)>VIEW_RANGE*VIEW_RANGE: return
	var weapon:=Combat.WIRE_WEAPONS.find(data.weapon)
	var slot:int=data.slot
	var gear:String=Armory.IDS[weapon]
	if slot==DODGE:
		if game._visitor_view.perform(actor,gear,"dodge",data.direction):
			Combat.Fx.slipstream(game,data.direction,origin)
			game.combat_audio.nearby(&"dodge",origin,game.player)
		return
	if slot>=5 and slot<10:
		Combat.support_fx(game,origin,slot)
		if slot==7: game.cues.visitor_ward(visitor,4.)
		return
	var focus:Node3D
	var point:Vector3=data.point
	if data.has("target"):
		var beast:Combat.Wildling=game.activities.animal(data.target)
		if is_instance_valid(beast) and beast.health>0 and beast.global_position.distance_to(point)<6.:
			focus=beast
			point=game.combat.aim_point(beast)
	var action:=Combat.describe(weapon,slot,data.step,origin,point,data.direction,data.amplified)
	if not game._visitor_view.perform(actor,gear,action.move,data.direction): return
	var grip:=visitor.skeleton.get_node_or_null("RoyalWeaponGrip")
	if not grip or not grip.get_child_count(): return
	var links:Array[Node3D]=[]
	if Combat.shows_recipients(weapon,slot):
		for id:int in data.get("links",PackedInt64Array()):
			var unit:=game.activities.animal(id) as Combat.Wildling
			if not is_instance_valid(unit) or unit.health<=0 or unit in links: continue
			if action.fan:
				var gap:=unit.global_position-origin
				var flat:=gap.slide(Vector3.UP)
				if absf(gap.y)>15. or flat.length()>action.reach+2.: continue
				if flat.dot(action.forward)+1.<flat.length()*cos(action.half_angle): continue
				links.append(unit)
			elif unit.global_position.distance_squared_to(point)<36.:
				links.append(unit)
	action.play(game,visitor,grip.get_child(0),focus,links)
	if weapon==Combat.Weapon.SWORD and slot in [3,11]:
		game.cues.visitor_ward(visitor,2. if slot==3 else 3.)
	var sound:StringName=game.combat_audio.cast_sound(weapon,action.move)
	game.combat_audio.nearby(sound,origin,game.player)

func _contact(game,data:Dictionary) -> void:
	var beast:Combat.Wildling=game.activities.animal(data.id)
	if not is_instance_valid(beast) or beast.health<=0: return
	beast.health=data.health
	if game._private_scene() or game.indoors or game.underground: return
	if beast.global_position.distance_squared_to(game.player.global_position)>VIEW_RANGE*VIEW_RANGE: return
	if data.burn>0. and beast.health>0: beast.sync_burn(data.burn)
	# Only a confirmed direct hit belongs to the local companion. Older
	# packets and burning damage carry no actor.
	if data.get("actor")==game.inventory.player_id() and data.amount>0 and data.slot>=0 and beast.health>0:
		game.pet.engage(beast)
	game.combat.contact(game,beast,data.amount,data.weapon,data.slot,data.step,data.source)
	game.activities.finishing_hit(beast)
