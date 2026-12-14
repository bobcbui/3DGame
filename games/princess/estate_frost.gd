extends MultiMeshInstance3D
## One terrain-aligned burst. Reuse a cluster with a central prism, two side
## facets, a ripple and a few loose chips at each point along the flower.
const Ground:=preload("res://games/princess/estate_cast_ground.gd")
const Paint:=preload("res://games/princess/assets/estate_frost.gdshader")
const LIFE:=1.95
static var _cluster:ArrayMesh
var _age:=0.
var _hero:Node3D
var _audio:Node

static func cast(game,point:Vector3,radius:float,delay:=0.,surface:Ground.Patch=null) -> void:
	if not surface: surface=Ground.surface(game,point,radius) as Ground.Patch
	var bloom:=radius>3.
	var arms:=6 if bloom else 12
	var rings:=3 if bloom else 1
	if not _cluster: _cluster=_build()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=_cluster
	batch.instance_count=arms*rings
	var bounds:=AABB(Vector3.ZERO,Vector3.ZERO)
	for i in batch.instance_count:
		var ring:=i/arms
		var angle:=TAU*(i%arms)/arms+(.26 if ring!=1 else .78)
		var out:=Vector2(sin(angle),cos(angle))
		var fraction:float=[.32,.62,.87][ring] if bloom else .81
		var frame:=surface.tangent_frame(out*radius*fraction,angle)
		bounds=bounds.expand(frame.origin)
		batch.set_instance_transform(i,frame)
		var size:=.77+.16*cos(i*3.7)+(.14 if bloom and ring==2 else 0.)
		var start:=.077*ring+.032*absf(sin(i*5.))
		batch.set_instance_custom_data(i,Color(start,size,fposmod(i*.618,1.),float(bloom)))
	batch.custom_aabb=bounds.grow(2.2)
	var view:=new()
	view.multimesh=batch
	view.name="FrostFlower"
	view.cast_shadow=SHADOW_CASTING_SETTING_OFF
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	view.material_override=paint
	view._hero=game.player
	view._audio=game.combat_audio
	view._age=-delay
	view.visible=delay<=0.
	var parent:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	parent.add_child(view)
	view.global_position=point

func _process(delta:float) -> void:
	_age+=delta
	if _age>LIFE or not is_instance_valid(_hero):
		queue_free()
		return
	if _age<0.: return
	visible=true
	if _audio:
		_audio.landing(self,&"frost",_hero,0.)
		_audio=null
	material_override.set_shader_parameter("age",_age)
	material_override.set_shader_parameter("hero",_hero.global_position+Vector3.UP*1.2)

# UV encodes the layer and tone on the painted face. UV2 stores opacity and phase.
static func _v(t:SurfaceTool,p:Vector3,part:int,tone:float,alpha:=1.,phase:=0.) -> void:
	t.set_uv(Vector2(part,tone))
	t.set_uv2(Vector2(alpha,phase))
	t.add_vertex(p)

static func _prism(t:SurfaceTool,root:Vector3,axis:Vector3,radius:float) -> void:
	var x:=axis.cross(Vector3.BACK).normalized()*radius
	var z:=x.cross(axis.normalized())
	var tip:=root+axis
	for j in 6:
		var a:=x*cos(j*TAU/6.)+z*sin(j*TAU/6.)
		var b:=x*cos((j+1)*TAU/6.)+z*sin((j+1)*TAU/6.)
		var high:=root+axis*.67+a
		var edge:=root+axis*.67+b
		var tone:float=[.28,.57,.37,.16,.30,.65][j]
		_v(t,root+a*.66,0,.04)
		_v(t,root+b*.66,0,.12)
		_v(t,high,0,tone)
		_v(t,root+b*.66,0,.12)
		_v(t,edge,0,tone+.09)
		_v(t,high,0,tone)
		_v(t,high,0,tone+.14)
		_v(t,edge,0,tone+.27)
		_v(t,tip,0,1.)
		if j%2==0:
			_v(t,root+a*.86+axis*.22,0,.50)
			_v(t,high+a*.02,0,1.)
			_v(t,high.lerp(edge,.095)+a*.02,0,.94)

static func _build() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prism(t,Vector3.DOWN*.23,Vector3(.03,1.24,.47),.174)
	_prism(t,Vector3(-.15,-.13,.02),Vector3(-.35,.75,.21),.107)
	_prism(t,Vector3(.16,-.11,.04),Vector3(.38,.54,-.02),.127)
	for i in 18:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/18.)
		var b:=Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/18.)
		_v(t,a,1,.94,.71)
		_v(t,b,1,.94,.71)
		_v(t,a*.62,1,.25,0.)
		_v(t,a*.62,1,.25,0.)
		_v(t,b,1,.94,.71)
		_v(t,b*.62,1,.25,0.)
	# Tiny, independently tumbling splinters, with a second flight on thaw.
	for i in 7:
		var phase:=float(i)/7.
		for j in 4:
			var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*j/4.)*.045
			var b:=a.rotated(Vector3.UP,TAU/4.)
			for sign_y in [-1.,1.]:
				_v(t,a,2,.65,.88,phase)
				_v(t,b,2,.39,.82,phase)
				_v(t,Vector3.UP*sign_y*.117,2,1.,1.,phase)
	return t.commit()
