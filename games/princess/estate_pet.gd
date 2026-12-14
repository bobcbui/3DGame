extends RefCounted
## A flying follower with its own cooldown. It never takes the player's
## target, participates in collision queries or refreshes its own engagements.
const Data:=preload("res://games/princess/estate_pet_data.gd")
const View:=preload("res://games/princess/estate_pet_view.gd")
const Beast:=preload("res://games/princess/princess_wildling.gd")
const AUTO_KEY:="estate_pet_auto"
var equipped:=""
var automatic:=true
var view:View
var focus:Beast
var _recent:Dictionary[int,Dictionary]={}
var _time:=0.
var _ready_at:=0.
var _think_at:=0.
var _owner_at:=Vector3.INF
var _speed:=Vector3.ZERO
var _room_check:=0.
var _clearance:=1.

func setup(game) -> void:
	automatic=game.inventory.preference(AUTO_KEY,true)!=false
	game.hud.pet_auto=automatic
	_show(game,Data.selected(game.inventory))

func set_automatic(game,enabled:bool) -> bool:
	if not game.inventory.set_preference(AUTO_KEY,enabled): return false
	automatic=enabled
	game.hud.pet_auto=enabled
	game.hud.set_pet(equipped)
	if not automatic:
		_recent.clear()
		focus=null
	return true

func select(game,id:String) -> bool:
	if id!="" and not Data.PETS.has(id): return false
	if id==equipped: return true
	if not game.inventory.set_preference(Data.SAVE_KEY,id): return false
	_show(game,id)
	return true

func _show(game,id:String) -> void:
	equipped=id
	game.hud.set_pet(id)
	if id.is_empty():
		if is_instance_valid(view): view.queue_free()
		view=null
		_forget()
		return
	if not is_instance_valid(view):
		view=View.new()
		view.name="EstateCompanion"
		view.hide()
		game.estate.add_child(view)
	view.setup(id)
	_ready_at=maxf(_ready_at,_time+.36)

func _forget() -> void:
	focus=null
	_recent.clear()
	_owner_at=Vector3.INF
	_speed=Vector3.ZERO

func engage(beast:Beast) -> void:
	if not automatic or equipped=="" or not is_instance_valid(beast) or beast.health<=0: return
	if _recent.is_empty(): _ready_at=maxf(_ready_at,_time+.32)
	_recent[beast.get_instance_id()]={"node":beast,"until":_time+Data.ENGAGE_TIME}
	_think_at=0.

func _allowed(game) -> bool:
	return not (game.swim.active or game.indoors or game.underground or game.mounted or game.building or game.activities.car or
		game.sandbox.active or game.outings.tool_active() or game.visits.active() or game.visits.crossing() or
		game._in_transit() or game.health<=0 or game.is_loading())

func tick(game,delta:float) -> void:
	_time+=delta
	if equipped=="": return
	if not _allowed(game):
		if view.visible:
			view.hide()
			view.step(0.,0.)
		_forget()
		return
	var here:Vector3=game.player.global_position
	if _owner_at.is_finite() and here.distance_squared_to(_owner_at)>64.:
		_forget()
	view.show()
	if not _recent.is_empty() and _time>=_think_at:
		_think_at=_time+.12
		focus=_choose(game,here)
	_follow(game,here,delta)
	view.step(delta,_speed.length())
	if not automatic or not is_instance_valid(focus) or _time<_ready_at or not game._page.is_empty() or not game._locked: return
	if focus.health<=0 or focus.is_queued_for_deletion(): return
	var point:Vector3=game.combat.aim_point(focus)
	_ready_at=_time+.14
	if not _trace(game,view.global_position,point).is_empty(): return
	if not game.activities.pet_attack(game,focus,equipped): return
	view.strike(point)
	_ready_at=_time+float(Data.PETS[equipped].interval)
	game.combat_audio.play(Data.PETS[equipped].cue,-7.)

func _choose(game,here:Vector3) -> Beast:
	var result:Beast
	var nearest:=INF
	for key:int in _recent.keys():
		var entry:Dictionary=_recent[key]
		if _time>=entry.until or not is_instance_valid(entry.node):
			_recent.erase(key)
			continue
		var beast:Beast=entry.node
		if beast.health<=0 or beast.is_queued_for_deletion() or not beast.is_inside_tree() or beast.in_vault!=game.dungeons.active():
			_recent.erase(key)
			continue
		var dist:=here.distance_squared_to(beast.global_position)
		if dist>Data.RANGE*Data.RANGE: continue
		if not beast.in_vault and game.outings.runes.blocked(int(beast.get_meta("space_wolf",0))): continue
		if not _trace(game,here+Vector3.UP*1.3,game.combat.aim_point(beast)).is_empty(): continue
		if beast==game.combat.target: dist=-2.
		elif beast==focus: dist=-1.
		if dist<nearest:
			result=beast
			nearest=dist
	return result

func _trace(game,start:Vector3,end:Vector3) -> Dictionary:
	var ray:=PhysicsRayQueryParameters3D.create(start,end,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray)

func _follow(game,here:Vector3,delta:float) -> void:
	var forward:Vector3=game.character.global_basis.z.normalized()
	var shoulder:=here+Vector3.UP*1.42
	var pack:Dictionary=game.dungeons._pack if game.dungeons.active() else game.activities._field_pack
	var rise:=view.above_pack(here,pack,delta,not _owner_at.is_finite())
	var hovering:=Vector3.UP*(.12+rise+.085*sin(_time*2.35))
	var offset:=Vector3.UP.cross(forward)*(1.18+.08*sin(_time*1.6))+hovering
	offset+=forward*(.46 if is_instance_valid(focus) else -.24)
	# Shorten the flight leash at walls, then ease back to the open side.
	if _time>=_room_check or not _owner_at.is_finite():
		var wall:=_trace(game,shoulder,shoulder+offset)
		_clearance=1. if wall.is_empty() else clampf((shoulder.distance_to(wall.position)-.24)/offset.length(),0.,1.)
		_room_check=_time+.09
	var goal:=shoulder+offset*_clearance+Vector3.UP*(1.-_clearance)*.76
	if not _owner_at.is_finite() or view.global_position.distance_squared_to(goal)>49.:
		view.global_position=goal
		view.rotation.y=atan2(forward.x,forward.z)
		view.reset_physics_interpolation()
		_speed=Vector3.ZERO
	else:
		# Analytic critically damped follow, stable over variable physics steps.
		var lag:=view.global_position-goal
		var rate:=11.
		var blend:=exp(-rate*delta)
		var change:=(_speed+lag*rate)*delta
		view.global_position=goal+(lag+change)*blend
		_speed=(_speed-change*rate)*blend
	_owner_at=here
	var direction:=forward
	if is_instance_valid(focus): direction=focus.global_position-view.global_position
	elif _speed.length_squared()>1.: direction=_speed
	view.rotation.y=lerp_angle(view.rotation.y,atan2(direction.x,direction.z),1.-exp(-12.*delta))
