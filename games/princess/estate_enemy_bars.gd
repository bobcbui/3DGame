extends RefCounted
## Keep a small, short-lived set of injured enemies. A Tab target has
## priority and its own colour, even when it hasn't taken a hit yet.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const HOLD:=4.2
const LIMIT:=6
const RIM:=Color("11182a")
const HURT:=Color("ff9178")
const LOCKED:=Color("ffdc8e")
const BASE:=Color("543840")
static var _crowns:Dictionary[int,float]={}

class Entry:
	var unit:Beast
	var remaining:=0.
	var trailing:=0.
	var visible:=false
	var probe:=0.

# Only the detached artwork survives a lethal hit. Never keep the dead
# physics body selectable just to display its health until contact.
class Finisher extends Entry:
	var model:Node3D
	var foot:Vector3
	var top:float
	var origin:Vector3
	var vault:bool
	var title:String
	var amount:int
	var maximum:int

	func health() -> int:
		return mini(maximum,amount+int(model.get_meta("pending_damage",0)))

	func caption() -> String:
		return "%s   %d / %d"%[title,health(),maximum]

var _list:Array[Entry]=[]
var _selected:Entry
var finishing:Finisher

func retain(unit:Beast,amount:int,origin:Vector3) -> void:
	# Area damage temporarily changes the combat target for each recipient.
	# Only the actual gold bar should survive, never the last splash victim.
	if not _selected or _selected.unit!=unit: return
	finishing=Finisher.new()
	finishing.visible=_selected.visible
	finishing.model=unit.visual
	finishing.foot=unit.global_position
	finishing.top=crown(unit)
	finishing.origin=origin
	finishing.vault=unit.in_vault
	finishing.title="%s  Lv.%d"%[Beast.SPECIES[unit.kind][0],unit.level]
	finishing.amount=amount
	finishing.maximum=unit.maximum

func _find(unit:Beast) -> Entry:
	for entry in _list:
		if entry.unit==unit: return entry
	var entry:=Entry.new()
	entry.unit=unit
	# Never displace the selected bar with splash or burning damage.
	if _list.size()>=LIMIT:
		var oldest:Entry
		for other in _list:
			if other==_selected: continue
			if not oldest or other.remaining<oldest.remaining: oldest=other
		_list.erase(oldest)
	_list.append(entry)
	return entry

func contact(unit:Beast,amount:int,life:int) -> void:
	var entry:=_find(unit)
	entry.remaining=HOLD
	entry.trailing=maxf(entry.trailing,minf(1.,float(life+amount)/unit.maximum))

func tick(selected:Beast,delta:float) -> bool:
	var previous:=_selected
	_selected=_find(selected) if is_instance_valid(selected) else null
	if previous!=_selected:
		if previous: previous.probe=0.
		if _selected: _selected.probe=0.
	for i in range(_list.size()-1,-1,-1):
		var entry:=_list[i]
		entry.remaining-=delta
		entry.probe-=delta
		entry.trailing=maxf(0.,entry.trailing-delta*.8)
		var unit:=entry.unit
		if (entry!=_selected and entry.remaining<=0.) or not is_instance_valid(unit) or unit.health<=0 or unit.is_queued_for_deletion():
			if entry==_selected: _selected=null
			_list.remove_at(i)
	return not _list.is_empty() or finishing!=null

# Probe only live bars, not every animal in the loaded territory.
func check_sight(game) -> void:
	if _list.is_empty() or not is_instance_valid(game.camera): return
	for entry in _list:
		if entry.probe>0. or not is_instance_valid(entry.unit) or not entry.unit.is_inside_tree(): continue
		var origin:Vector3=game.camera.global_position
		var point:Vector3=game.combat.aim_point(entry.unit)
		# Do not float a rear animal's bar over the one in front of it.
		var mask:=1 if entry==_selected else 1|Beast.LAYER
		var query:=PhysicsRayQueryParameters3D.create(origin,point,mask,[game.player.get_rid(),entry.unit.get_rid()])
		entry.visible=game.player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		entry.probe=.12

# Use the visible mesh in model space, before the hit reaction tilts the
# whole animal. A damage aim point misses antlers, ears and dorsal crystals.
static func crown(unit:Beast) -> float:
	# The crown travels with the upper body. Cache only static silhouettes.
	if unit._golem_pose: return unit._golem_pose.crown_height(unit.global_position.y)
	if unit._crane_pose: return unit._crane_pose.crown_height(unit.global_position.y)
	if unit.animated_cast: return unit.animated_cast.pose.crown_height(unit.global_position.y)
	if _crowns.has(unit.kind): return _crowns[unit.kind]
	var model:=unit.visual
	var local:=model.global_transform.affine_inverse()
	var height:=0.
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.is_visible_in_tree(): continue
		var bounds:AABB=(local*part.global_transform)*part.get_aabb()
		height=maxf(height,bounds.end.y)
	height=unit.rest_height+height*model.scale.y
	var aim:=Beast.Fauna.aim_height(unit.kind)
	_crowns[unit.kind]=maxf(height,aim*1.3)
	return _crowns[unit.kind]

func draw(canvas:Control,game,occupied:Array[Rect2],hero:Rect2,ceiling:float) -> void:
	if _list.is_empty() and not finishing: return
	var pixel:=canvas.size/Vector2(game.viewport.size)
	if finishing: _draw_one(canvas,game,finishing,pixel,occupied,hero,ceiling)
	if _selected: _draw_one(canvas,game,_selected,pixel,occupied,hero,ceiling)
	for entry in _list:
		if entry!=_selected: _draw_one(canvas,game,entry,pixel,occupied,hero,ceiling)

func _draw_one(canvas:Control,game,entry:Entry,pixel:Vector2,occupied:Array[Rect2],hero:Rect2,ceiling:float) -> void:
	if not entry.visible or game.visits.active() or game.indoors or game.underground: return
	var foot:Vector3
	var top:float
	var life:float
	if entry is Finisher:
		if not is_instance_valid(entry.model) or not entry.model.is_visible_in_tree(): return
		foot=entry.foot
		top=entry.top
		life=float(entry.health())/entry.maximum
	else:
		var unit:=entry.unit
		if not is_instance_valid(unit) or unit.health<=0 or not unit.is_visible_in_tree() or unit.in_vault!=game.dungeons.active(): return
		foot=unit.global_position
		top=crown(unit)
		life=float(game.combat.target_health(unit))/unit.maximum
	var primary:=entry==_selected or entry==finishing
	var camera:Camera3D=game.camera
	if camera.is_position_behind(foot): return
	if not primary and foot.distance_squared_to(game.player.global_position)>34.*34.: return
	var head:=foot+Vector3.UP*(top+.08)
	if camera.is_position_behind(head): return
	var pos:=camera.unproject_position(head)*pixel
	pos.y-=10.
	var width:=80. if primary else 60.
	if pos.x<width*.5+4. or pos.x>canvas.size.x-width*.5-4. or pos.y>canvas.size.y-100.: return
	if hero.has_area() and pos.y<hero.end.y:
		var dx:=absf(pos.x-hero.get_center().x)-hero.size.x*.5
		pos.y=lerpf(minf(pos.y,hero.position.y-10.),pos.y,smoothstep(width*.5+3.,width*.5+36.,dx))
	var slot:=Rect2(pos.round()-Vector2(width*.5,3.),Vector2(width,6. if primary else 5.))
	# Resolve a tight pair vertically. Don't let a pile of bars drift away
	# from their owners when several enemies project onto the same pixel.
	for prior in occupied:
		if slot.grow(3.).intersects(prior):
			slot.position.y=prior.position.y-slot.size.y-6.
	if slot.position.y<ceiling or pos.y-slot.position.y>31.: return
	for prior in occupied:
		if slot.grow(3.).intersects(prior): return
	occupied.append(slot.grow(5.))
	var alpha:=1. if primary else .93*smoothstep(0.,.52,entry.remaining)
	canvas.draw_rect(slot.grow(2.),Color(RIM,alpha))
	canvas.draw_rect(slot,Color(BASE,alpha))
	var fill:=slot
	if not primary and entry.trailing>life:
		fill.size.x=roundf(width*entry.trailing)
		canvas.draw_rect(fill,Color(LOCKED,alpha))
	fill.size.x=maxf(1.,roundf(width*life))
	canvas.draw_rect(fill,Color(LOCKED if primary else HURT,alpha))
	if primary:
		for x in [slot.position.x-4.,slot.end.x+1.]:
			var edge:=Rect2(x,slot.position.y-1.,3.,slot.size.y+2.)
			canvas.draw_rect(edge.grow(1.),RIM)
			canvas.draw_rect(edge,LOCKED)
