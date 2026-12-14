extends MeshInstance3D
## One contact stroke and a spray of glowing flecks in a single draw.
## The mesh stores directions and ribbon coordinates, not a camera-facing decal.
const Paint:=preload("res://games/princess/assets/estate_blade_impact.gdshader")
const LIFE:=.38
static var _rays:ArrayMesh
var _age:=0.

static func play(game,model:Node3D,center:Vector3,dir:Vector3,tint:Color,move:String,killed:bool) -> void:
	if not _rays: _rays=_make_rays()
	var view:=new()
	view.name="BladeImpact"
	view.mesh=_rays
	view.cast_shadow=SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin=1.6
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	var angle:float
	match move:
		"rising_slash": angle=1.03
		"finishing_slash": angle=-.40
		"heavy": angle=-1.31
		"thrust": angle=.22
		_: angle=-.82
	var weight:=1.14 if move in ["finishing_slash","heavy"] else .89
	paint.set_shader_parameter("angle",angle)
	paint.set_shader_parameter("power",weight*(1.19 if killed else 1.))
	paint.set_shader_parameter("tint",tint)
	view.material_override=paint
	var area:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	area.add_child(view)
	# Contact is on the near shoulder. A flash at the centre of a large
	# creature is almost entirely hidden, especially in a side view.
	var forward:=dir.slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): forward=Vector3.FORWARD
	var eye:=center.direction_to(game.camera.global_position)
	var span:=clampf(model.global_basis.x.length(),.54,1.9)
	var offset:=(eye*.44-forward*.37+Vector3.UP*.11)*span
	view.global_transform=Transform3D(Basis.looking_at(forward,Vector3.UP),center+offset)

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)

static func _line(t:SurfaceTool,axis:Vector3,part:int,seed:float,count:int,start:int) -> int:
	t.set_uv2(Vector2(part,seed))
	for j in count+1:
		for edge in [-1.,1.]:
			t.set_uv(Vector2(float(j)/count,edge))
			t.add_vertex(axis)
		if j>0:
			var i:=start+j*2
			for k in [i-2,i-1,i,i,i-1,i+1]: t.add_index(k)
	return start+(count+1)*2

static func _make_rays() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=_line(t,Vector3.RIGHT,0,0.,16,0)
	n=_line(t,Vector3.UP,1,0.,8,n)
	for i in 16:
		var a:=i*2.39996
		var dir:=Vector3(cos(a),sin(a),.10+.74*cos(i*3.12+.67)).normalized()
		n=_line(t,dir,2,fposmod(i*.732,.93),4,n)
	return t.commit()
