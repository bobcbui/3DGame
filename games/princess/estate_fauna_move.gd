extends MeshInstance3D
## Local telegraph and hit areas share one snapshot. Targets can leave the
## highlighted ground while the attack winds up, even on a moving charge.
const Fauna := preload("res://games/princess/estate_fauna.gd")
const M := Fauna.Move
const Warning:=preload("res://games/princess/assets/estate_vault_warning.gdshader")
var _warning:ShaderMaterial
const Geo := preload("res://games/princess/estate_survey.gd")
const NAMES := ["跃击","急袭","俯冲","震地","落孢","外环震荡","缠根花阵","玄壳潮环","赤羽扇舞","云雷落阵","霜月三相","熔火裂谷"]
const RANGE := [3.9,5.6,6.0,2.6,7.6,4.4,8.6,7.8,8.0,10.,9.,8.]
const COLORS := ["ffbb57","ff805d","82daff","ffa153","db9cff","83ecce","c3ef54","37eade","ff6845","79ceff","caa0ff","ff823c"]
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

func move_title() -> String:
	# The same move alternates between two footprints, even at one range.
	if move==M.RING and not impacts.is_empty() and impacts[0].w==0.: return "近身震荡"
	return NAMES[move]

func covers(point: Vector3) -> bool:
	if absf(point.y-target.y)>3.6: return false
	var p:=Vector2(point.x,point.z)
	for area in impacts:
		# Compare metres at the same precision as the drawn radii. Squaring
		# a Vector4 radius in double precision can exclude the exact rim.
		var d:=p.distance_to(Vector2(area.x,area.y))
		if d<=area.z and d>=area.w: return true
	return false

func step(actor, hero: Vector3, alert: bool, delta: float) -> int:
	if not alert:
		actor.warmup=0.
		hide()
		return 0
	if actor.warmup>0.:
		actor.warmup=maxf(0.,actor.warmup-delta)
		if actor.warmup>0.:
			sync_progress(actor.warmup)
			return 0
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

# Each caster owns one clock. LAN snapshots may arrive partway through a cast.
func sync_progress(remaining:float) -> void:
	if _warning: _warning.set_shader_parameter("progress",clampf(1.-remaining/windup,0.,1.))

func _area_shader() -> Shader:
	return Warning

func _draw_areas(vault:bool) -> void:
	if not _warning:
		_warning=ShaderMaterial.new()
		_warning.shader=_area_shader()
		_warning.render_priority=12
		_warning.set_shader_parameter("element",Color(COLORS[move]))
		material_override=_warning
	_warning.set_shader_parameter("enraged",angry)
	_warning.set_shader_parameter("progress",0.)
	_warning.set_shader_parameter("outdoors",not vault)
	_warning.set_shader_parameter("dash_step",Vector2.ZERO)
	var surface:=mesh as ImmediateMesh
	surface.clear_surfaces()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if vault: _flat_areas(surface)
	else: _field_areas(surface)
	surface.surface_end()

func _flat_areas(surface:ImmediateMesh) -> void:
	const STEPS:=48
	for area in impacts:
		var center:=Vector3(area.x,origin.y+.075,area.y)-origin
		var prev:=Vector2.RIGHT
		surface.surface_set_uv2(Vector2(area.z,area.w))
		for i in range(1,STEPS+1):
			var dir:=Vector2.from_angle(TAU*i/STEPS)
			var points:=[prev*area.w,dir*area.z,prev*area.z]
			if area.w>0.: points.append_array([prev*area.w,dir*area.w,dir*area.z])
			for p:Vector2 in points:
				surface.surface_set_uv(p)
				surface.surface_add_vertex(center+Vector3(p.x,0.,p.y))
			prev=dir

# A dash hits the union of five equally spaced disks. Shade it once using
# the nearest disk so overlapping sections cannot hide the countdown.
func _field_areas(surface:ImmediateMesh) -> void:
	_warning.set_shader_parameter("floor_normal",Geo.floor_normal(Vector2(origin.x,origin.z)))
	_warning.set_shader_parameter("target_y",target.y-origin.y)
	if move==M.DASH:
		var stride:=Vector2(impacts[4].x-impacts[0].x,impacts[4].y-impacts[0].y)*.25
		_warning.set_shader_parameter("dash_step",stride)
		_patch(surface,impacts[2],stride.abs()*2.)
		return
	for area in impacts: _patch(surface,area)

# Subdivide the walking grid on its own diagonal, including across ridges.
# UV stays in horizontal metres even on steep folds. The shader clips the
# exact radii and any unreachable height before drawing the rim.
func _patch(surface:ImmediateMesh,area:Vector4,extension:=Vector2.ZERO) -> void:
	var mid:=Vector2(area.x,area.y)
	var reach:=Vector2.ONE*area.z+extension
	var cell:=1. if Geo.on_yunlan(mid) else Geo.CELL*.5
	var corner:=((mid-reach)/cell).floor()
	var span:=Vector2i(((mid+reach)/cell).ceil()-corner)
	var stride:=span.x+1
	var points:=PackedVector3Array()
	surface.surface_set_uv2(Vector2(area.z,area.w))
	for z in span.y+1:
		for x in stride:
			var p:=(corner+Vector2(x,z))*cell
			points.append(Vector3(p.x,Geo.floor_at(p),p.y))
			if x==0 or z==0: continue
			var i:=z*stride+x
			for index:int in [i-stride-1,i-stride,i-1,i-1,i-stride,i]:
				var v:=points[index]
				surface.surface_set_uv(Vector2(v.x,v.z)-mid)
				surface.surface_add_vertex(v-origin)
