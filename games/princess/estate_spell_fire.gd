extends MeshInstance3D
## Animated fire tongues, sparks and a contour on the terrain in one mesh.
const Ground:=preload("res://games/princess/estate_cast_ground.gd")
const FIRE := preload("res://games/princess/assets/estate_spell_fire.gdshader")
const SECONDS := 3
const SIDES := 7
const PROFILE := [Vector2(0.,.57),Vector2(.17,1.),Vector2(.42,.78),Vector2(.68,.52),Vector2(.86,.25),Vector2(1.,.01)]
static var _aura_mesh: ArrayMesh
var age:=0.
var _arrival:=0.
var _light:OmniLight3D
var _hero:Node3D

static func field(game,center:Vector3,radius:float,ring:bool,delay:=0.,surface:Ground.Patch=null) -> void:
	if not surface: surface=Ground.surface(game,center,radius) as Ground.Patch
	var tool:=_begin()
	_pool(tool,surface,radius)
	var count:=clampi(roundi(radius*9.),24,42)
	for i in count:
		var a:=i*2.39996
		var fraction:=float(i)/count
		var r:=radius*(.77+.12*sin(a*3.)) if ring else radius*sqrt(fraction)*.89
		var offset:=Vector2(sin(a),cos(a))*r
		var root:=Vector3(offset.x,surface.local_y(offset),offset.y)
		var height:=.87+.29*sin(a*5.1)+(.0 if ring else .57*(1.-fraction))
		_plume(tool,root,height,height*.203,a)
		var side:=offset+Vector2(cos(a),sin(a))*.18
		_plume(tool,Vector3(side.x,surface.local_y(side),side.y),height*.70,height*.11,a+1.9)
		for n in 3: _ember(tool,root,1.7+.98*sin(a+n),fposmod(.773*i+n*.37,1.))
	var view:=new()
	view.name="FireBloom"
	view._setup(tool.commit())
	view._hero=game.player
	view.material_override.set_shader_parameter("field_cast",true)
	var parent:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	parent.add_child(view)
	view.global_position=center
	# One light per cast. Monsters share a mesh and never add more lights.
	view._light=OmniLight3D.new()
	view._light.light_color=Color("ff873f")
	view._light.light_specular=0.
	view._light.omni_range=radius+1.5
	view._light.position.y=1.05+surface.local_y(Vector2.ZERO)
	view.add_child(view._light)
	if delay>0.:
		view._arrival=delay
		view.hide()

static func aura(unit:Node3D,height:float,size:float) -> MeshInstance3D:
	if not _aura_mesh:
		var tool:=_begin()
		for i in 7:
			var a:=i*TAU/7.
			var root:=Vector3(sin(a),0,cos(a))*.33
			_plume(tool,root,.43+.14*cos(a*2),.086,a)
			for n in 2: _ember(tool,root,.89+.32*sin(a),fposmod(.618*i+.4*n,1.))
		_aura_mesh=tool.commit()
	var view:=new()
	view.name="BurnEmbers"
	view._setup(_aura_mesh)
	view.position.y=maxf(.08,height-size*.28)
	view.scale=Vector3.ONE*size
	unit.add_child(view)
	return view

func _setup(surface:ArrayMesh) -> void:
	mesh=surface
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	extra_cull_margin=3.
	var paint:=ShaderMaterial.new()
	paint.shader=FIRE
	paint.set_shader_parameter("duration",float(SECONDS))
	material_override=paint

func _process(delta:float) -> void:
	animate(age+delta)

func animate(elapsed:float) -> void:
	age=elapsed
	if _arrival>0.:
		if age<_arrival: return
		if not visible: show()
	if age>=SECONDS+.23:
		queue_free()
		return
	# The burn clock starts when the hit is accepted. Fit the bloom into
	# that same interval so embers do not linger after the last tick.
	var phase:=age
	if _arrival>0. and age<SECONDS:
		phase=(age-_arrival)*SECONDS/(SECONDS-_arrival)
	material_override.set_shader_parameter("age",phase)
	if _light:
		if is_instance_valid(_hero):
			material_override.set_shader_parameter("hero",_hero.global_position+Vector3.UP*1.2)
		var decay:=1.-smoothstep(SECONDS-.64,SECONDS+.22,age)
		_light.light_energy=decay*(1.12+.15*sin(11.*age)+.41*exp(-5.*fposmod(age,1.)))

class FireMesh extends SurfaceTool:
	var count:=0

	func vertex(pos:Vector3) -> void:
		add_vertex(pos)
		count+=1

static func _begin() -> FireMesh:
	var tool:=FireMesh.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

static func _quad(tool:FireMesh,a:int,b:int,c:int,d:int) -> void:
	for i in [a,b,c,a,c,d]: tool.add_index(i)

static func _pool(tool:FireMesh,surface:Ground.Patch,radius:float) -> void:
	tool.set_normal(Vector3.UP)
	tool.set_uv2(Vector2(0,2))
	for p in surface.points:
		tool.set_uv(Vector2(p.x,p.z)/radius)
		tool.vertex(p)
	for index in surface.triangles: tool.add_index(index)

static func _plume(tool:FireMesh,base:Vector3,h:float,r:float,phase:float) -> void:
	var offset:=tool.count
	tool.set_uv2(Vector2(h,0))
	for j in PROFILE.size():
		var row:Vector2=PROFILE[j]
		tool.set_uv(Vector2(row.x,phase))
		for i in SIDES:
			var a:=i*TAU/SIDES+phase+.56*row.x
			var side:=Vector3(sin(a),0,cos(a))
			tool.set_normal((side+Vector3.UP*row.x*.45).normalized())
			tool.vertex(base+Vector3.UP*row.x*h+side*row.y*r)
			if j>0:
				var a0:=offset+j*SIDES+i
				var a1:=offset+j*SIDES+(i+1)%SIDES
				_quad(tool,a0-SIDES,a1-SIDES,a1,a0)

static func _ember(tool:FireMesh,base:Vector3,h:float,phase:float) -> void:
	tool.set_uv2(Vector2(h,1))
	tool.set_uv(Vector2(0,phase))
	tool.set_normal(Vector3.UP)
	for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		var offset:=tool.count
		tool.vertex(base+Vector3.UP*.078)
		tool.vertex(base+axis*.026)
		tool.vertex(base-Vector3.UP*.055)
		tool.vertex(base-axis*.026)
		_quad(tool,offset,offset+1,offset+2,offset+3)
