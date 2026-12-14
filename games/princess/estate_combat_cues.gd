extends Control
## A single click-through HUD layer. All labels use the actual gameplay camera,
## including the subviewport's stretch, and expire without touching the actors.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Fx:=preload("res://games/princess/estate_skill_fx.gd")
const PetPanel:=preload("res://games/princess/estate_pet_panel.gd")
const Runes:=preload("res://games/princess/estate_runestones.gd")
const RangedImpact:=preload("res://games/princess/estate_ranged_impact.gd")
const WARM:=Color("ffd889")
const DANGER:=Color("ff846d")
const COOL:=Color("8fffe2")
const DARK:=Color("0c172be8")
const HOLD:=.86
const BURST_WINDOW:=.18
const MAX_FLY:=14
const WARD:=preload("res://games/princess/assets/estate_ward.gdshader")

class FloatText:
	var age:=0.
	var point:Vector3
	var caption:String
	var ink:Color
	var lane:int
	var hero:bool
	var pet_id:String
	var total:=0
	var hits:=0
	var guarded:=false

var _game
var _fly:Array[FloatText]=[]
var _bars:=preload("res://games/princess/estate_enemy_bars.gd").new()
var _danger:=preload("res://games/princess/estate_danger_arc.gd").new()
var _tracked:Beast
var _winding:=false
var _caster:Beast
var _exposed:=false
var _recent:=0.
var _trailing:=0.
var _lane:=0
var _plate:=StyleBoxFlat.new()
var _was_visible:=false
var _ward:MeshInstance3D
var _ward_time:=0.
var _impact:=0.
var _evade_time:=0.

func setup(game) -> void:
	_game=game
	name="CombatFeedback"
	mouse_filter=MOUSE_FILTER_IGNORE
	game.hud.add_child(self)
	game.hud.move_child(self,game.hud.target_name.get_index())
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_plate.bg_color=DARK
	_plate.set_corner_radius_all(9)
	_plate.border_color=Color("8296b366")
	_plate.set_border_width_all(1)

func _popup(point:Vector3,caption:String,ink:Color,hero:=false,pet_id:="") -> FloatText:
	var entry:=FloatText.new()
	entry.point=point
	entry.caption=caption
	entry.ink=ink
	entry.hero=hero
	entry.pet_id=pet_id
	if not hero and pet_id.is_empty():
		entry.lane=_lane%3-1
		_lane+=1
	if _fly.size()>=MAX_FLY: _fly.pop_front()
	_fly.append(entry)
	return entry

func _received(point:Vector3,taken:int,guarded:bool) -> void:
	# Show the sum actually removed by a pack, keeping blocks and direct hits distinct.
	var entry:FloatText
	for live in _fly:
		if live.hits>0 and live.guarded==guarded and live.age<BURST_WINDOW:
			entry=live
			break
	if not entry:
		entry=_popup(point,"",Color("a7deff") if guarded else DANGER,true)
		entry.guarded=guarded
	entry.hits+=1
	entry.total+=taken
	entry.caption=("格挡  " if guarded else "")+"−%d"%entry.total
	if entry.hits>1: entry.caption+="（%d击）"%entry.hits

func restored(amount:int) -> void:
	_popup(_game.player.global_position+Vector3.UP*1.58,"+%d"%amount,COOL,true)

func evaded() -> void:
	if _evade_time>0.: return
	_evade_time=.27
	_popup(_game.player.global_position+Vector3.UP*1.62,"闪避",COOL,true)

func perfect_evade(refund:int) -> void:
	_evade_time=.27
	for cue in _fly:
		if cue.hero and cue.caption=="闪避" and cue.age<.27:
			_fly.erase(cue)
			break
	var amount:="  +%d 耐力"%refund if refund>0 else ""
	_popup(_game.player.global_position+Vector3.UP*1.62,"精准闪避"+amount,COOL,true)

func defend(harm:int,taken:int) -> void:
	var point:Vector3=_game.player.global_position+Vector3.UP*1.62
	if taken==0:
		evaded()
	else:
		if taken<harm: _impact=1.
		_received(point,taken,taken<harm)
		_game.combat_audio.play(&"block" if taken<harm else &"hurt")
		Fx.impact(_game,point-Vector3.UP*.54,_game.camera.global_basis.z,DANGER if taken==harm else COOL,.72)

func clear_finisher() -> bool:
	if not _bars.finishing: return false
	_bars.finishing=null
	if not _game.combat.valid_target(_game,_game.combat.target):
		if not _game._zone: _game.hud.target_name.text=""
		if is_instance_valid(_game.target_ring): _game.target_ring.hide()
	queue_redraw()
	return true

# A finisher belongs to one view and one selection. Once dismissed, it must
# not come back if a menu closes or the player switches back before contact.
func finisher_point() -> Vector3:
	var held:=_bars.finishing
	if not held: return Vector3.INF
	if _game._zone or not _game._skills_ready() or _game.is_loading() or _game.health<=0 \
			or _game.combat.valid_target(_game,_game.combat.target) or held.vault!=_game.dungeons.active() \
			or not is_instance_valid(held.model) or not held.model.is_visible_in_tree() \
			or held.origin.distance_squared_to(_game.player.global_position)>12.*12.:
		clear_finisher()
		return Vector3.INF
	_game.hud.target_name.text=held.caption()
	_recent=float(held.health())/held.maximum
	return held.foot

static func _pending(model:Node3D,change:int,pet_id:String) -> void:
	var remaining:=int(model.get_meta("pending_damage",0))+change
	var labels:Dictionary=model.get_meta("pending_labels",{})
	labels[pet_id]=int(labels.get(pet_id,0))+change
	if labels[pet_id]==0: labels.erase(pet_id)
	if remaining>0:
		model.set_meta("pending_damage",remaining)
		model.set_meta("pending_labels",labels)
	else:
		model.remove_meta("pending_damage")
		model.remove_meta("pending_labels")

# If a fast killing blow overtakes a flying hit, include the outstanding
# damage here. Keep the pet badge separate and never issue a second impact.
func _finish(model:Node3D,point:Vector3,pet_id:String,burn:bool) -> int:
	model.set_meta("finished",true)
	if _bars.finishing and _bars.finishing.model==model: clear_finisher()
	var extra:=0
	var labels:Dictionary=model.get_meta("pending_labels",{})
	for source:String in labels:
		if source==pet_id and not burn:
			extra+=labels[source]
		else:
			var ink:Color=PetPanel.Data.PETS[source].tint if not source.is_empty() else WARM
			_popup(point,str(labels[source]),ink,false,source)
	if not labels.is_empty():
		model.remove_meta("pending_damage")
		model.remove_meta("pending_labels")
	return extra

func strike(beast:Beast,amount:int,color:Color,delay:float,burn:bool,strength:=1.,attacker:=Vector3.INF,falling:=false,pet_id:="",move:="") -> void:
	if amount<=0: return
	var model:=beast.visual
	var base:=beast.global_position
	var height:=Beast.Fauna.aim_height(beast.kind)
	var pos:=beast.impact_center()
	var pose:=beast.animated_cast.pose if beast.animated_cast else null
	var text_lift:=maxf(.38+height*.62,_bars.crown(beast)-height+.10)
	var source:Vector3=attacker if attacker.is_finite() else _game.player.global_position
	var direction:=Vector3.DOWN if falling else pos-(source+Vector3.UP*1.26)
	var killed:=beast.health<=0
	if killed:
		if delay>0. and _tracked==beast and not _game._zone:
			_bars.retain(beast,amount,_game.player.global_position)
			_tracked=null
		var region:Node3D=_game.dungeons.arena if _game.dungeons.active() else _game.estate.outside
		model.reparent(region,true)
		model.set_meta("defeated",base)
	if delay>0. and not killed:
		_pending(model,amount,pet_id)
	var cue:=model.create_tween()
	if delay>0.: cue.tween_interval(delay)
	cue.tween_callback(func():
		if model.has_meta("finished"): return
		if delay>0. and not killed:
			_pending(model,-amount,pet_id)
			if _bars.finishing and _bars.finishing.model==model: finisher_point()
		if not killed:
			var body:=model.get_parent_node_3d() as Beast
			if body and body.health>0: _bars.contact(body,amount,_game.combat.target_health(body))
		var foot:Vector3=model.get_meta("defeated",model.get_parent_node_3d().global_position)
		var head:Vector3=pose.center() if pose else foot+Vector3.UP*height
		var ink:=Fx.FIRE if burn else (WARM if killed else Color("fff5d6"))
		if not pet_id.is_empty() and not killed: ink=color
		var point:=head+Vector3.UP*text_lift
		var total:=amount+(_finish(model,point,pet_id,burn) if killed else 0)
		_popup(point,("灼烧 " if burn else "")+str(total),ink,false,pet_id)
		if not burn:
			var sound:=&"arrow_hit" if move=="bow_release" else (&"spell_hit" if move=="cast" else &"hit")
			_game.combat_audio.play(sound)
			var receiver:=model.get_parent_node_3d() as Beast
			if receiver: receiver.react_to_hit(direction,strength)
		var contact:=head if burn else head-direction.normalized()*minf(.55,height*.42)
		if move in ["bow_release","cast"]:
			RangedImpact.play(_game,model,head,direction,color,move=="bow_release",strength*(1.16 if killed else 1.))
		elif not move.is_empty():
			Fx.blade_impact(_game,model,head,direction,color,move,killed)
		else:
			Fx.impact(_game,contact,direction,color,.52 if burn else (1.42 if killed else strength))
		if killed:
			Fx.petals(_game,head,Color("ffc678"),clampf(height*1.75,1.2,3.),true)
	)
	if killed:
		cue.tween_interval(.09)
		cue.tween_callback(Fx.dissolve.bind(model,base,maxf(.7,height*2.35),color))

func _make_ward(parent:Node3D) -> MeshInstance3D:
	var orb:=SphereMesh.new()
	orb.rings=14
	orb.radial_segments=32
	var paint:=ShaderMaterial.new()
	paint.shader=WARD
	var ward:=MeshInstance3D.new()
	ward.name="StarWard"
	ward.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ward.mesh=orb
	ward.material_override=paint
	parent.add_child(ward)
	return ward

func visitor_ward(actor:MorphAvatar,seconds:float) -> void:
	var previous:=actor.get_node_or_null("StarWard")
	if previous:
		actor.remove_child(previous)
		previous.queue_free()
	var view:=_make_ward(actor)
	var center:float=actor.eye_y*actor.model.scale.y*.575
	# The visitor mesh is scaled below the world root. Keep shield width in metres.
	var width:=1.78/actor.global_basis.x.length()
	view.position.y=center
	var paint:=view.material_override as ShaderMaterial
	var tween:=view.create_tween()
	tween.tween_method(func(age:float):
		view.scale=Vector3(width,2.2*center,width)*(.8+.2*smoothstep(0.,.15,age))
		paint.set_shader_parameter("age",age)
		paint.set_shader_parameter("remaining",seconds-age)
	,0.,seconds,seconds)
	tween.tween_callback(view.queue_free)

func _guard(delta:float) -> void:
	var left:float=_game.combat.guard
	if left<=0. or _game.indoors or _game.mounted or _game.activities.car:
		if _ward:
			_ward.queue_free()
			_ward=null
		_impact=0.
		return
	if not _ward:
		_ward=_make_ward(_game.player)
		_ward_time=0.
	var center:float=_game.character.eye_y*_game.character.model.scale.y*_game.character.scale.y*.575
	_ward_time+=delta
	_impact=maxf(0.,_impact-delta*3.3)
	_ward.position.y=center
	_ward.scale=Vector3(1.78,2.2*center,1.78)*(.8+.2*smoothstep(0.,.15,_ward_time)+_impact*.07)
	_ward.material_override.set_shader_parameter("age",_ward_time)
	_ward.material_override.set_shader_parameter("remaining",left)
	_ward.material_override.set_shader_parameter("impact",_impact)

func _physics_process(_delta:float) -> void:
	_bars.check_sight(_game)
	_danger.update(_game)

func _process(delta:float) -> void:
	if not is_instance_valid(_game.camera): return
	_guard(delta)
	_evade_time=maxf(0.,_evade_time-delta)
	for i in range(_fly.size()-1,-1,-1):
		_fly[i].age+=delta
		if _fly[i].age>=HOLD: _fly.remove_at(i)
	var unit:=_game.combat.target as Beast if is_instance_valid(_game.combat.target) else null
	if _bars.finishing: finisher_point()
	if _bars.finishing:
		_tracked=null
		_exposed=false
		_trailing=move_toward(_trailing,_recent,delta*.76)
	elif not is_instance_valid(unit) or unit.health<=0 or _game.hud.target_name.text.is_empty():
		_tracked=null
		_exposed=false
	else:
		var life:=float(_game.combat.target_health(unit))/unit.maximum
		var exposed:bool=unit.kind==Beast.TIGER and unit.tiger_move==Beast.TigerMove.EXPOSED \
			and unit.tiger_time>0. and unit.health>0 and not _game._zone
		# The general HUD refreshes at a lower rate. Update the text in the
		# same frame as the meter, without overwriting a placement prompt.
		var winding:=unit.warmup>0.
		if not _game._zone and (_tracked!=unit or life!=_recent or winding!=_winding or unit.kind in [Beast.TIGER,Beast.CRANE,6]):
			_winding=winding
			var caption:String=_game.combat.caption()
			if _game.hud.target_name.text!=caption: _game.hud.target_name.text=caption
		_exposed=exposed
		if _tracked!=unit:
			_tracked=unit
			_trailing=life
			_recent=life
		if life<_recent: _trailing=maxf(_trailing,_recent)
		_recent=life
		_trailing=move_toward(_trailing,life,delta*.76)
	_caster=null
	if _game.dungeons.active():
		for beast:Beast in _game.dungeons.roster:
			if beast.attack and beast.attack.tier==Beast.Fauna.Tier.BOSS and beast.warmup>0.:
				_caster=beast
				break
	var injured:=_bars.tick(_tracked,delta)
	var draw_now:bool=_game._page.is_empty() and (injured or _game._zone or is_instance_valid(_caster) or not _fly.is_empty() or not _danger.visible_arcs.is_empty() or not _game.outings.runes.state.is_empty())
	if draw_now or _was_visible: queue_redraw()
	_was_visible=draw_now

func _hero_bounds(cam:Camera3D) -> Rect2:
	if _game._camera_in_first_person: return Rect2()
	var feet:Vector3=_game.player.global_position
	var hero:MorphAvatar=_game.character
	var height:=hero.eye_y*hero.model.scale.y*hero.scale.y/.897
	var head:=feet+Vector3.UP*height
	if cam.is_position_behind(head) or cam.is_position_behind(feet): return Rect2()
	var pixel:=size/Vector2(_game.viewport.size)
	var top:=cam.unproject_position(head)*pixel
	var bottom:=cam.unproject_position(feet)*pixel
	var span:=absf(bottom.y-top.y)
	return Rect2(top-Vector2(.15*span,10),Vector2(.30*span,span+10))

func _tiger_window(font:Font,plate:Rect2) -> Rect2:
	# The second pounce can start behind the player. Tell them which side
	# to check without turning the camera or adding a reticle.
	var text:String
	var ink:Color
	var fraction:float
	if _exposed:
		var remaining:=_tracked.tiger_time
		text="伤害 +50%%   %.1f秒"%(ceilf(remaining*10.)*.1)
		fraction=clampf(remaining/Beast.EXPOSED_SECONDS,0.,1.)
		ink=COOL
	elif _tracked.tiger_move==Beast.TigerMove.WARN:
		var cam:Camera3D=_game.camera
		var point:=_tracked.global_position+Vector3.UP
		var visible_rect:=Rect2(Vector2.ZERO,Vector2(_game.viewport.size)).grow(-26.)
		if not cam.is_position_behind(point) and visible_rect.has_point(cam.unproject_position(point)):
			return Rect2()
		var offset:Vector3=(_tracked.global_position-_game.player.global_position).slide(Vector3.UP).normalized()
		var side:=offset.dot(cam.global_basis.x)
		var rear:=offset.dot(cam.global_basis.z)
		var direction:="左" if side<0. else "右"
		if absf(side)<.32: direction="正"
		if absf(rear)>.30: direction+="后" if rear>0. else "前"
		text=direction+"方 · "+("再扑" if _tracked.pounces>0 else "飞扑")
		fraction=_tracked.warning_progress()
		ink=WARM
	else:
		return Rect2()
	var box:=Rect2(plate.end.x+8.,plate.position.y,172.,plate.size.y)
	if box.end.x+8.>_game.hud.tracker_stack.position.x:
		var notice:Label=_game.hud.notice
		box.position.x=plate.get_center().x-box.size.x*.5
		box.position.y=plate.end.y+4. if notice.text.is_empty() else notice.get_rect().end.y+4.
	draw_style_box(_plate,box)
	draw_string(font,box.position+Vector2(0,26),text,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,17,ink)
	var bar:=Rect2(box.position+Vector2(12,33),Vector2(box.size.x-24,4))
	draw_rect(bar,Color("41495b"))
	bar.size.x*=fraction
	draw_rect(bar,ink)
	return box

# Independent of Tab selection, camera direction and the player's ground preview.
func _boss_window(font:Font) -> Rect2:
	var attack:=_caster.attack
	var combat=_game.combat
	var threatened:=attack.covers(_game.player.global_position)
	var ink:=COOL
	var hint:="范围外"
	if threatened:
		ink=DANGER
		if combat.evasive and combat.motion_left>=_caster.warmup:
			ink=COOL
			hint="闪避中"
		elif combat.endurance>=combat.dodge_cost and combat.motion_left<=0. and _game.player.is_on_floor():
			hint="V 闪避"
		else:
			hint="移出光圈"
	var notice:Label=_game.hud.notice
	var top:=notice.get_rect().end.y+4. if notice.visible else 64.
	var box:=Rect2(size.x*.5-154.,top,308.,40.)
	draw_style_box(_plate,box)
	var title:="%s   %.1f 秒"%[attack.move_title(),ceilf(_caster.warmup*10.)*.1]
	draw_string(font,box.position+Vector2(16,25),title,HORIZONTAL_ALIGNMENT_LEFT,179,18,Color("fff2d4"))
	draw_string(font,box.position+Vector2(191,25),hint,HORIZONTAL_ALIGNMENT_RIGHT,101,18,ink)
	var meter:=Rect2(box.position+Vector2(13,32),Vector2(box.size.x-26.,4))
	draw_rect(meter,Color("41495b"))
	meter.size.x*=1.-clampf(_caster.warmup/attack.windup,0.,1.)
	draw_rect(meter,ink)
	return box

func _rune_guide(font:Font,cam:Camera3D,hero:Rect2) -> Rect2:
	var ward:Runes=_game.outings.runes
	if ward.state.is_empty() or _game.indoors or _game.underground or _game.dungeons.active() or _game.visits.active(): return Rect2()
	var next:=int(ward.state.next)
	var point:=ward.stones[next].global_position
	var offset:Vector3=(point-_game.player.global_position).slide(Vector3.UP)
	var gap:=offset.length()
	if gap>90.: return Rect2()
	var ready:=gap<=ward.REACH and ward.ride()==0
	var ink:=WARM if ready else COOL
	var title:="西侧符石" if next==0 else "东侧符石"
	var hint:="F  激活" if ready else "%.1f 米"%gap
	var text:=title+"   "+hint
	var width:=ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)+36.
	var half:=width*.5
	var low:=Vector2(half+30.,size.y*.34)
	var high:=size-Vector2(low.x,size.y*.25)
	var at:=point+Vector3.UP*1.67
	var pos:=cam.unproject_position(at)*size/Vector2(_game.viewport.size)
	var center:=pos.clamp(low,high)
	var arrow:=Vector2.DOWN
	if cam.is_position_behind(at) or pos.x<half+15. or pos.x>size.x-half-15. or pos.y>size.y*.87:
		# The offscreen arrow follows camera heading, including in first person.
		arrow=Vector2(offset.dot(cam.global_basis.x),offset.dot(cam.global_basis.z)).normalized()
		center=(size*.5+arrow*size).clamp(low,high)
	var box:=Rect2(center.round()-Vector2(half,19.),Vector2(width,38.))
	if hero.has_area() and box.intersects(hero.grow(7.)): box.position.y=maxf(95.,hero.position.y-53.)
	draw_style_box(_plate,box)
	draw_string(font,box.position+Vector2(18,25),text,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
	var tip:=box.get_center()+arrow/maxf(.001,maxf(absf(arrow.x)/(half+6.),absf(arrow.y)/25.))
	var stroke:=PackedVector2Array([tip+arrow.orthogonal()*8.,tip+arrow*8.,tip-arrow.orthogonal()*8.])
	draw_polyline(stroke,DARK,7.,true)
	draw_polyline(stroke,ink,3.,true)
	if next==1:
		var bar:=Rect2(box.position+Vector2(12,34),Vector2(width-24.,3.))
		draw_rect(bar,Color("415066"))
		bar.size.x*=float(ward.state.seconds)/ward.WINDOW
		draw_rect(bar,WARM if int(ward.state.seconds)>5 else DANGER)
	return box.grow(9.)

func _draw() -> void:
	if not _was_visible: return
	var font:Font=_game.hud.target_name.get_theme_font("font")
	var counter:=Rect2()
	var plate:=Rect2()
	var live:=is_instance_valid(_tracked)
	if live or _bars.finishing or _game._zone:
		var center:=size.x*.5
		var text_width:float=_game.hud.target_name.get_combined_minimum_size().x
		var w:=minf(maxf(418.,text_width+30.),size.x*.47)
		plate=Rect2(center-w*.5,18,w,41)
		draw_style_box(_plate,plate)
	if (live or _bars.finishing) and not _game._zone:
		if live and _tracked.kind==Beast.TIGER: counter=_tiger_window(font,plate)
		var meter:=Rect2(plate.position.x+12,51,plate.size.x-24,4)
		draw_rect(meter,Color("41495b"))
		draw_rect(Rect2(meter.position,Vector2(meter.size.x*_trailing,4)),WARM)
		draw_rect(Rect2(meter.position,Vector2(meter.size.x*_recent,4)),DANGER)
		if live and _tracked.kind==Beast.TIGER and _tracked.tiger_move==Beast.TigerMove.WARN:
			draw_rect(Rect2(meter.position+Vector2(0,-30),Vector2(meter.size.x*_tracked.warning_progress(),3)),WARM)
		elif live and _tracked.warmup>0. and not _tracked.attack and _tracked.kind!=Beast.TIGER:
			var t:=1.-clampf(_tracked.warmup/_tracked.windup_duration(),0.,1.)
			draw_rect(Rect2(meter.position+Vector2(0,-30),Vector2(meter.size.x*t,3)),WARM)
	if is_instance_valid(_caster) and _caster.warmup>0.: counter=_boss_window(font)
	var cam:Camera3D=_game.camera
	var occupied:Array[Rect2]=[]
	var hero_rect:=_hero_bounds(cam)
	if hero_rect.has_area(): occupied.append(hero_rect)
	var guide:=_rune_guide(font,cam,hero_rect)
	if guide.has_area(): occupied.append(guide)
	for card:Control in [_game.hud.location_card,_game.hud.tracker_stack,_game.hud.tips_card,_game.hud.quick_menu,_game.hud.combat_row]:
		if card.is_visible_in_tree(): occupied.append(card.get_rect().grow(3.))
	_danger.draw(self,_game,hero_rect,occupied)
	_bars.draw(self,_game,occupied,hero_rect,maxf(83.,counter.end.y+7.))
	for item:FloatText in _fly:
		var t:=item.age/HOLD
		var p:Vector2
		if item.hero:
			# The hero may already have dodged out of the original camera view.
			# Project the current actor, never the old world-space hit point.
			if _game._camera_in_first_person:
				p=size*Vector2(.5,.55)
			else:
				var actor:Vector3=_game.player.global_position+Vector3.UP*1.58
				if cam.is_position_behind(actor): continue
				p=cam.unproject_position(actor)*size/Vector2(_game.viewport.size)
		else:
			if cam.is_position_behind(item.point): continue
			p=cam.unproject_position(item.point)*size/Vector2(_game.viewport.size)
		p.y-=12.+58.*(1.-pow(1.-t,2.))+absf(item.lane)*12.
		var pulse:=sin(minf(1.,t*4.)*PI)
		var pet:=not item.pet_id.is_empty()
		var pts:=roundi(23.+4.*pulse) if pet else roundi((25 if item.hero else 27)+7.*pulse)
		var width:=font.get_string_size(item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x
		var paw:=roundf(pts*.84) if pet else 0.
		if pet:
			# Reserve the entire badge and number on the target's left. A pet
			# hitting first should never change the lane of the player's shot.
			width+=paw+6.
			p.x+=-width-22. if p.x>=width+26. else 22.
		elif item.hits>0 and hero_rect.has_area() and hero_rect.position.y>128.:
			# Keep incoming damage over the player's head. A fixed offset to
			# the left can put it over the attacker instead in shoulder view.
			p=Vector2(hero_rect.get_center().x-width*.5,hero_rect.position.y-5.-43.*t*(2.-t))
		elif item.hero: p.x-=91.+width
		else: p.x+=38.+item.lane*28.-width*.5
		p.x=clampf(p.x,6.,maxf(6.,size.x-width-6.))
		# Each number keeps its own lane even when several actors project to one point.
		var rect:=Rect2(p-Vector2(0,pts),Vector2(width,pts+4)).grow(3.)
		for pass_index in occupied.size()+1:
			var prior:=rect.position.y
			for label in occupied:
				if item.hero and label==hero_rect: continue
				if label.intersects(rect): rect.position.y=label.position.y-rect.size.y-1.
			if rect.position.y==prior: break
		# A rising number can be pushed back into the warning by the
		# selected health strip. Slide it clear of both readouts last.
		if plate.intersects(rect) or counter.intersects(rect) or rect.position.y<6.:
			var bottom:=maxf(plate.end.y,counter.end.y)
			rect.position.y=bottom+5.
			for pass_index in occupied.size():
				var last_y:=rect.position.y
				for label in occupied:
					if label==hero_rect: continue
					if label.intersects(rect): rect.position.y=label.end.y+1.
				if last_y==rect.position.y: break
		occupied.append(rect)
		p.y=rect.position.y+pts+3.
		var alpha:=1.-smoothstep(.56,1.,t)
		if pet:
			var center:=(p+Vector2(paw*.5,-pts*.39)).round()
			draw_circle(center,paw*.56,Color(DARK,alpha*.84),true,-1.,true)
			draw_texture_rect(PetPanel.paw(),Rect2(center-Vector2.ONE*paw*.5,Vector2.ONE*paw),false,Color(Color.WHITE,alpha))
			p.x+=paw+6.
		draw_string_outline(font,p.round(),item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,6,Color(DARK,alpha*.9))
		draw_string(font,p.round(),item.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,pts,Color(item.ink,alpha))
