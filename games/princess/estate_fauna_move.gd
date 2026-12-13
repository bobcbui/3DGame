extends MeshInstance3D
## Local telegraph and hit areas share one snapshot. Targets can leave the
## highlighted ground while the attack winds up, even on a moving charge.
const Fauna := preload("res://games/princess/estate_fauna.gd")
const M := Fauna.Move
const Geo := preload("res://games/princess/estate_survey.gd")
const NAMES := ["跃击","急袭","俯冲","震地","落孢","外环震荡","缠根花阵","玄壳潮环","赤羽扇舞","云雷落阵","霜月三相","熔火裂谷"]
const RANGE := [3.9,5.6,6.0,2.6,7.6,4.4,8.6,7.8,8.0,10.,9.,8.]
const COLORS := ["ffbb57","ff805d","82daff","ffa153","db9cff","83ecce","c3ef54","37eade","ff6845","79ceff","caa0ff","ff823c"]
static var paints: Dictionary = {}
var move: int
var tier: int
var windup: float
var origin: Vector3
var target: Vector3
var angry := false
var surge := false
var impacts: Array[Vector4] = [] # World XZ, outer radius, inner safe radius.

func configure(kind: int) -> void:
	move=Fauna.SPECIES[kind][5]
	tier=Fauna.tier(kind)
	windup=.60+.13*tier+(.26 if move>=M.SPORE else 0.)
	top_level=true
	visible=false
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh=ImmediateMesh.new()
	if not paints.has(move):
		var paint:=StandardMaterial3D.new()
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.vertex_color_use_as_albedo=true
		paint.cull_mode=BaseMaterial3D.CULL_DISABLED
		paint.albedo_color=Color(COLORS[move])
		paints[move]=paint
	material_override=paints[move]

func cast(from: Vector3, aim: Vector3, rage: bool, alternate: bool, vault: bool) -> void:
	origin=from
	target=aim
	angry=rage
	surge=alternate
	global_position=origin
	var center:=Vector2(from.x,from.z)
	var at:=Vector2(aim.x,aim.z)
	var forward:=center.direction_to(at)
	if forward==Vector2.ZERO: forward=Vector2.UP
	var side:=forward.orthogonal()
	var size:=1.18 if angry else 1.
	impacts.clear()
	match move:
		M.JUMP,M.DIVE: _zone(at,1.42+.19*tier)
		M.DASH:
			for step in 5: _zone(center.lerp(at,(step+1)*.2),1.06+.14*tier)
		M.SLAM: _zone(center,3.05+.35*tier)
		M.SPORE: _zone(at,1.76+.24*tier)
		M.RING,M.TIDE:
			if at.distance_to(center)<1.9 or (surge and at.distance_to(center)<3.15*size): _zone(center,3.15*size)
			else: _zone(center,5.15 if move==M.RING else 8.4,1.83)
		M.ROOT:
			_zone(at,2.18)
			for i in 4: _zone(at+Vector2.from_angle(i*PI*.5+(.78 if surge else .0))*3.1,size*1.34)
		M.SUN:
			for i in range(-2,3):
				_zone(center+forward.rotated(i*.36)*(3.1 if surge else 5.92),2.36*size)
			_zone(at,1.42)
		M.STORM:
			for i in range(-2,3): _zone(at+(side if surge else forward)*i*2.65,1.63*size)
		M.MOON:
			for i in range(-1,2):
				_zone(at+side*i*3.26+forward*absf(i)*(-1.77 if surge else 1.77),2.04*size)
		M.LAVA:
			_zone(center,3.46*size)
			for i in 4: _zone(center.lerp(at,(i+1)*.25),size*(1.25+i*.27))
	_draw_areas(vault)
	show()

func _zone(at: Vector2, radius: float, safe := 0.) -> void:
	impacts.append(Vector4(at.x,at.y,radius,safe))

func covers(point: Vector3) -> bool:
	if absf(point.y-target.y)>3.6: return false
	var p:=Vector2(point.x,point.z)
	for area in impacts:
		var d:=p.distance_squared_to(Vector2(area.x,area.y))
		if d<=area.z*area.z and d>=area.w*area.w: return true
	return false

func step(actor, hero: Vector3, alert: bool, delta: float) -> int:
	if not alert:
		actor.warmup=0.
		hide()
		return 0
	if actor.warmup>0.:
		actor.warmup=maxf(0.,actor.warmup-delta)
		if actor.warmup>0.: return 0
		hide()
		actor.recovery=1.22 if angry else 1.76
		if not covers(hero): return 0
		return roundi((8.+tier*6.5)*(1.+(actor.level-1)*.018))
	if actor.recovery<=0. and actor.position.distance_to(hero)<RANGE[move]:
		cast(actor.position,hero,tier==Fauna.Tier.BOSS and actor.health*2<=actor.maximum,not surge,actor.in_vault)
		actor.warmup=windup
	return 0

func motion(actor, desired: Vector3) -> Vector3:
	if actor.warmup>0.:
		if move<=M.DIVE and actor.warmup<windup*.57:
			var gap: Vector3=(target-actor.position).slide(Vector3.UP)
			return gap.normalized()*clampf((gap.length()-actor.stand_off)/maxf(.04,actor.warmup),0.,16.)
		return Vector3.ZERO
	if actor.recovery>.58:
		if move==M.DIVE or move==M.MOON: return desired.rotated(Vector3.UP,1.94)
		if move in [M.SPORE,M.RING,M.TIDE]: return -desired*.67
		return Vector3.ZERO
	return desired

func lift(remaining: float) -> float:
	if move>M.DIVE or remaining<=0.: return 0.
	var t:=clampf(remaining/(windup*.57),0.,1.)
	return sin(t*PI)*[.56,.075,.38][move]

func _draw_areas(vault: bool) -> void:
	var surface:=mesh as ImmediateMesh
	surface.clear_surfaces()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for area in impacts:
		var where:=Vector2(area.x,area.y)
		var last: PackedVector3Array
		# Only sample the outline and any inner safe boundary. The narrow
		# colored rim follows the same triangles as the fill.
		var ring:=area.w>0.
		var middle:=Vector3.ZERO if ring else _ground(where,vault)
		var rim:=.14/(area.z-area.w)
		var segments:=40 if area.z>3.0 else 20
		for i in segments+1:
			var dir:=Vector2.from_angle(i*TAU/segments)
			var inner:=_ground(where+dir*area.w,vault) if ring else middle
			var outer:=_ground(where+dir*area.z,vault)
			var edge:=PackedVector3Array([inner])
			if ring: edge.append(inner.lerp(outer,rim))
			edge.append(outer.lerp(inner,rim))
			edge.append(outer)
			if i>0:
				for q in edge.size()-1:
					var border:=q==edge.size()-2 or (ring and q==0)
					surface.surface_set_color(Color(1,1,1,.96 if border else .22))
					for v:Vector3 in [last[q],edge[q],edge[q+1],last[q],edge[q+1],last[q+1]]:
						surface.surface_add_vertex(v)
			last=edge
	surface.surface_end()

func _ground(p: Vector2,vault: bool) -> Vector3:
	var y:=origin.y if vault else Geo.floor_at(p)
	return Vector3(p.x,y+(.07 if vault else .145),p.y)-origin
