extends RefCounted
## Short moving strokes around the projected avatar. Direction is relative
## to the camera even if the attacker is behind it or covered by spell art.
const WindowTime:=preload("res://games/princess/estate_evade_window.gd")
const Beast:=WindowTime.Beast
const LIMIT:=3
const KEYLINE:=Color("391c2a")
const EMBER:=Color("ff623c")
const GOLD:=Color("ffcb55")
const LIGHT:=Color("fff9d7")
const MINT:=Color("80ffde")
var _attacks:Array[Vector2]=[] # Bearing, seconds until the strike.
var visible_arcs:Array[Vector2]=[]

func update(game) -> bool:
	_attacks.clear()
	visible_arcs.clear()
	if game._wildlings.is_empty() or not game._locked or not game._skills_ready() or game.health<=0: return false
	var feet:Vector3=game.player.position
	var right:Vector3=game.camera.global_basis.x.slide(Vector3.UP).normalized()
	var rear:=right.cross(Vector3.UP)
	var vault:bool=game.dungeons.active()
	var id:String=game.inventory.player_id()
	for unit:Beast in game._wildlings:
		if not WindowTime.local_threat(unit,vault,id): continue
		var left:=WindowTime.remaining(unit,feet)
		if left>WindowTime.LEAD: continue
		var from:=unit.position-feet
		var bearing:=atan2(from.dot(rear),from.dot(right))
		_attacks.append(Vector2(bearing,left))
	if _attacks.is_empty(): return false
	_attacks.sort_custom(func(a:Vector2,b:Vector2): return a.y<b.y)
	# Only the most urgent strike in a direction gets a clock.
	for strike in _attacks:
		var close:=false
		for prior in visible_arcs:
			if absf(angle_difference(strike.x,prior.x))<.66:
				close=true
				break
		if not close: visible_arcs.append(strike)
		if visible_arcs.size()==LIMIT: break
	return true

func draw(canvas:Control,game,hero:Rect2,occupied:Array[Rect2]) -> void:
	if visible_arcs.is_empty() or not hero.has_area(): return
	var center:=hero.get_center()
	var tall:=clampf(hero.size.y*.5+24.,88.,canvas.size.y*.36)
	var radius:=Vector2(clampf(hero.size.y*.29,78.,160.),tall)
	var combat=game.combat
	var can_dodge:bool=combat.endurance>=combat.dodge_cost and combat.motion_left<=0. and game.player.is_on_floor()
	var anchors:=PackedVector2Array()
	for strike in visible_arcs:
		var anchor:=center+Vector2.from_angle(strike.x)*radius
		anchor.y=clampf(anchor.y,103.,canvas.size.y-198.)
		anchors.append(anchor)
	for i in visible_arcs.size():
		var strike:=visible_arcs[i]
		var anchor:=anchors[i]
		var side:=Vector2.from_angle(strike.x).orthogonal()
		var tangent:=(side*radius).normalized()
		var normal:=-tangent.orthogonal()
		var covered:bool=combat.evasive and combat.motion_left>=strike.y
		var gold:=can_dodge and strike.y<=WindowTime.PRECISE
		var ink:=MINT if covered else (GOLD if gold else EMBER)
		var progress:=1.-strike.y/WindowTime.LEAD
		var half_width:=46.+progress*11.
		# The projection is narrowest above the head. Keep adjacent tells
		# distinct there even when their clocks run at different rates.
		for j in anchors.size():
			if i!=j: half_width=minf(half_width,anchor.distance_to(anchors[j])*.43)
		if half_width<12.: continue
		var stroke:=Rect2(anchor,Vector2.ZERO).expand(anchor-tangent*half_width).expand(anchor+tangent*half_width)
		occupied.append(stroke.grow(14.))
		# Two points close in on the centre. The colour and size both change
		# inside the precise window; the cue is still readable without hue.
		var alpha:=smoothstep(0.,.12,progress)*(.82 if covered else 1.)
		_ribbon(canvas,anchor,tangent,normal,half_width,6.,Color(KEYLINE,alpha*.86))
		_ribbon(canvas,anchor,tangent,normal,half_width-3.,3.4,Color(ink,alpha))
		for sign_x:float in [-1.,1.]:
			var p:=anchor-normal*9.*(1.-progress)**2+tangent*sign_x*(1.-progress)*half_width
			_gem(canvas,p,tangent,normal,3.8,Color(LIGHT,alpha))
		if gold or covered:
			_gem(canvas,anchor,tangent,normal,10.,Color(KEYLINE,alpha))
			_gem(canvas,anchor,tangent,normal,8.,Color(ink,alpha))
			_gem(canvas,anchor,tangent,normal,4.5,Color(LIGHT,alpha))

static func _gem(canvas:Control,p:Vector2,x:Vector2,y:Vector2,r:float,ink:Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p+x*r*.77,p+y*r,p-x*r*.77,p-y*r]),ink)

static func _ribbon(canvas:Control,p:Vector2,x:Vector2,y:Vector2,r:float,width:float,ink:Color) -> void:
	var edge:=PackedVector2Array()
	for i in 24:
		var t:=1.-absf(i-12.)/6.
		var w:=width*(1.-t*t)
		edge.append(p+x*t*r+y*((w if i<12 else -w)-9.*t*t))
	canvas.draw_colored_polygon(edge,ink)
