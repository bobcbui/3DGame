extends MultiMeshInstance3D
## One draw for all three waves of the bow or staff ground finisher.
const Paint:=preload("res://games/princess/assets/estate_skyfall.gdshader")
const Floor:=preload("res://games/princess/estate_cast_ground.gd")
const Pose:=preload("res://scripts/character_combat_motion.gd")
const FIRST_HIT:=.46
const COUNT:=27
const LIFE:=1.6
static var _shapes:Dictionary[bool,ArrayMesh]={}
var _age:=0.
var _player:Node3D

static func offset(radius:float,i:int) -> Vector2:
	return Vector2.from_angle(i*2.399963)*radius*.91*sqrt(float(i)/COUNT)

static func landing(game,center:Vector3,radius:float,i:int) -> Vector3:
	var at:=offset(radius,i)
	return Floor.impact_point(game,center+Vector3(at.x,0,at.y))-center

static func timing(i:int) -> Color:
	var arrival:=FIRST_HIT+.215*(i%3)+.10*fposmod(i*.371,1.)
	return Color(arrival,fposmod(i*2.399963/TAU,1.),fposmod(i*.713,1.),fposmod(i*.517,1.))

static func cast(game,center:Vector3,radius:float,tint:Color,arrows:bool,surface:Floor.Patch=null) -> void:
	if not surface: surface=Floor.surface(game,center,radius) as Floor.Patch
	if not _shapes.has(arrows): _shapes[arrows]=_shape(arrows)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=_shapes[arrows]
	batch.instance_count=COUNT
	var bounds:=AABB(Vector3.ZERO,Vector3.ZERO)
	for i in COUNT:
		var frame:=surface.tangent_frame(offset(radius,i),0.)
		bounds=bounds.expand(frame.origin)
		batch.set_instance_transform(i,frame)
		batch.set_instance_custom_data(i,timing(i))
	batch.custom_aabb=bounds.grow(1.8).expand(bounds.end+Vector3.UP*10.)
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	paint.set_shader_parameter("accent",tint)
	paint.set_shader_parameter("edge",Color("e88743") if arrows else Color("7499ff"))
	paint.set_shader_parameter("arrows",arrows)
	paint.set_shader_parameter("release_at",0. if arrows else Pose.STAR_PEAK)
	var view:=new()
	view.name="Skyfall"
	view.multimesh=batch
	view.material_override=paint
	view.cast_shadow=SHADOW_CASTING_SETTING_OFF
	view._player=game.player
	var area:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	area.add_child(view)
	view.global_position=center
	game.combat_audio.landing(view,&"shower" if arrows else &"starlight",game.player,FIRST_HIT-.15)

func _process(delta:float) -> void:
	_age+=delta
	if _age>LIFE or not is_instance_valid(_player):
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)
	material_override.set_shader_parameter("hero",_player.global_position+Vector3.UP*1.2)

# UV.x selects the motion, UV.y blends the rim, body and white core.
static func _v(t:SurfaceTool,p:Vector3,part:int,tone:float,opacity:=1.) -> void:
	t.set_uv(Vector2(part,tone))
	t.set_uv2(Vector2(opacity,0.))
	t.add_vertex(p)

static func _shape(arrows:bool) -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides:=6 if arrows else 10
	for i in sides:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/sides)
		var b:=a.rotated(Vector3.UP,TAU/sides)
		var p:=a*(.065 if arrows else (.23 if i%2 else .10))+Vector3.UP*.25
		var q:=b*(.065 if arrows else (.10 if i%2 else .23))+Vector3.UP*.25
		_v(t,Vector3.ZERO,0,1.)
		_v(t,p,0,.05)
		_v(t,q,0,.58)
		_v(t,p,0,.32)
		_v(t,q,0,.8)
		_v(t,Vector3.UP*(.84 if arrows else .54),0,1.)
	for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		var c:=Vector3.UP*.28
		for sign_x:float in [-1.,1.]:
			_v(t,c,0,1.)
			_v(t,c+axis*sign_x*(.065 if arrows else .11),0,.25,.76)
			_v(t,Vector3.UP*(2.22 if arrows else 1.48),0,.12,0.)
	for i in 16:
		var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)
		var b:=a.rotated(Vector3.UP,TAU/16.)
		_v(t,a*.56,1,.62,.85)
		_v(t,a*.445,1,.2,.16)
		_v(t,b*.56,1,1.,.85)
		_v(t,a*.445,1,.2,.16)
		_v(t,b*.445,1,.2,.16)
		_v(t,b*.56,1,1.,.85)
		if i%3==0:
			_v(t,a*.56,2,.64)
			_v(t,b*.52,2,.16)
			_v(t,a*.79+Vector3.UP*(.12+.12*sin(i)),2,1.)
	if not arrows:
		# The star-shaped core rides inside the crystal, flashing once
		# on impact. Use the same instance and draw as the 3D facets.
		t.set_uv(Vector2(3.,0.))
		for corner:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,1),Vector2(1,-1),Vector2(1,1)]:
			t.set_uv2(corner)
			t.add_vertex(Vector3.UP*.24)
	return t.commit()
