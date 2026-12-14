extends MultiMeshInstance3D
## One bolt from the visible lamp to the confirmed ground point, then one
## fork per recipient. Only presentation follows movement after release.
const Path:=preload("res://games/princess/estate_projectile.gd")
const Paint:=preload("res://games/princess/assets/estate_chain_arc.gdshader")
const SPLIT:=.065
const LIFE:=1.05
static var _bolt:ArrayMesh
var _links:Array[Path]=[]
var _age:=0.
var _lamp:Node3D
var _origin:Vector3
var _flash:OmniLight3D

static func cast(game,pulse:Node3D,point:Vector3,units:Array[Node3D],delay:float) -> void:
	if not _bolt: _bolt=_build()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=_bolt
	batch.instance_count=2+units.size()
	var view:=new()
	view.multimesh=batch
	view.name="ChainLightning"
	view._age=-delay
	view._lamp=pulse
	view._origin=pulse.global_position
	view.visible=false
	view.cast_shadow=SHADOW_CASTING_SETTING_OFF
	var ink:=ShaderMaterial.new()
	ink.shader=Paint
	view.material_override=ink
	for unit in units:
		view._links.append(Path.new(game.combat.aim_point(unit),unit))
	for i in batch.instance_count:
		batch.set_instance_custom_data(i,Color(fposmod(.618*i,1.),float(i==0),float(i==1),0.))
	var parent:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	parent.add_child(view)
	view.global_position=point
	view.extra_cull_margin=1.4
	if point.distance_squared_to(game.player.global_position)<900.:
		view._flash=OmniLight3D.new()
		view._flash.light_color=Color("a4b4ff")
		view._flash.omni_range=4.5
		view._flash.position.y=1.32
		view._flash.shadow_enabled=false
		view.add_child(view._flash)
	game.combat_audio.landing(view,&"chain",game.player,delay+SPLIT)

func _place(i:int,a:Vector3,b:Vector3) -> void:
	var span:=b-a
	var d:=span.length()
	var axis:=span/d if d>.001 else Vector3.UP
	var up:=Vector3.UP if absf(axis.y)<.97 else Vector3.RIGHT
	var align:=Basis.looking_at(-axis,up).scaled_local(Vector3(1.,1.,maxf(.001,d)))
	multimesh.set_instance_transform(i,Transform3D(align,a-global_position))

func _process(delta:float) -> void:
	_age+=delta
	if _age>LIFE:
		queue_free()
		return
	if not visible:
		if is_instance_valid(_lamp): _origin=_lamp.global_position
		if _age<0.: return
		visible=true
		_place(0,_origin,global_position)
		# A short return stroke rises at the fixed point. It remains visible
		# above high grass even when a cast catches no creatures.
		_place(1,global_position,global_position+Vector3(.21,2.92,-.13))
	for i in _links.size():
		var path:=_links[i]
		path.sample(_age)
		_place(i+2,global_position,path.point)
	material_override.set_shader_parameter("age",_age)
	if _flash:
		var t:=_age-SPLIT
		_flash.light_energy=1.05*exp(-absf(t)*17.)+.49*exp(-absf(t-.22)*19.)

# A continuous ribbon, including its narrow bright core and dim outer edge.
# Offsets are local to a unit-length bolt; the vertex shader faces the strip
# to the camera, even for a vertical strike or one seen along its path.
static func _strip(st:SurfaceTool,path:PackedVector3Array,weight:float) -> void:
	for layer in 2:
		var width:=weight*(1. if layer==1 else 3.9)
		for i in range(1,path.size()):
			for k:int in [0,1,2,1,3,2]:
				var j:=i-1+(k>>1)
				var taper:=1. if weight==1. else 1.-float(j)/(path.size()-1)
				st.set_uv(Vector2(width*taper*(-1. if (k&1)==0 else 1.),float(layer)))
				st.add_vertex(path[j])

static func _build() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path:=PackedVector3Array()
	for i in 23:
		var t:=i/22.
		var p:=Vector3(sin(4.7*i)+.62*sin(i*1.42),cos(i*3.84)+.41*sin(i*.57),0.)
		p*=sin(PI*t)
		p.z=t
		path.append(p)
	_strip(st,path,1.)
	for k in 4:
		var p:=path[4+k*4]
		var spur:=PackedVector3Array([p])
		for j in range(1,5):
			var angle:=k*2.4+.58*sin(3.*j+k)
			p+=Vector3(cos(angle)*.69,sin(angle)*.69,.023)
			spur.append(p)
		_strip(st,spur,.5)
	# Small loose sparks at the contact, expanded in view space. One seed
	# per kite keeps its four corners together as the target moves.
	for i in 8:
		for j:int in [0,1,2,0,2,3]:
			st.set_uv(Vector2(i/8.,2.))
			var p:=Vector2.from_angle(j*PI*.5)
			st.add_vertex(Vector3(p.x*.030,p.y*.115,1.))
	return st.commit()
