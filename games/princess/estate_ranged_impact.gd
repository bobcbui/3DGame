extends MeshInstance3D
## The hit is attached to the near side of the target at contact, then
## left behind in world space as the creature recoils or turns away.
const PAINT:=preload("res://games/princess/assets/estate_ranged_impact.gdshader")
const LIFE:=.52
static var _pattern:ArrayMesh
var _age:=0.

static func play(game,model:Node3D,center:Vector3,dir:Vector3,tint:Color,arrow:bool,force:float) -> void:
	var camera:Camera3D=game.camera
	var toward:=center.direction_to(camera.global_position)
	var axis:=dir.normalized()
	if axis.is_zero_approx(): axis=-toward
	if axis.is_zero_approx(): axis=Vector3.FORWARD
	var view:=new()
	if not _pattern: _pattern=_make_pattern()
	view.mesh=_pattern
	view.name="ArrowImpact" if arrow else "SpellImpact"
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin=2.45
	var paint:=ShaderMaterial.new()
	paint.shader=PAINT
	paint.set_shader_parameter("tint",tint)
	paint.set_shader_parameter("arrow",arrow)
	var distance:=center.distance_to(camera.global_position)
	paint.set_shader_parameter("force",force*lerpf(.87,1.55,smoothstep(5.,28.,distance)))
	view.material_override=paint
	var area:Node3D=game.dungeons.arena if game.dungeons.active() else game.estate.outside
	area.add_child(view)
	var size:=clampf(model.global_basis.x.length(),.52,1.92)
	var basis:=Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.94 else Vector3.RIGHT)
	view.global_transform=Transform3D(basis,center+(toward*.24-axis*.22)*size)

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)

static func _make_pattern() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two curved strokes, six long petals and a second layer of short
	# flecks. All vertices carry a point along their own curved path.
	var start:=0
	for i in 22:
		var n:=24 if i<2 else (10 if i<8 else 4)
		var part:=0 if i<2 else (1 if i<8 else 2)
		var phi:=PI*i if part==0 else ((i-2)*TAU/6. if part==1 else i*2.39996)
		var ray:=Vector3(cos(phi),sin(phi),.47*sin(float(i)*2.18))
		t.set_uv2(Vector2(part,fposmod(float(i)*.618034,1.)))
		for seg in n+1:
			for edge in [-1.,1.]:
				t.set_uv(Vector2(float(seg)/n,edge))
				t.add_vertex(ray)
			if seg>0:
				var v:=start+seg*2
				for k in [v-2,v-1,v,v,v-1,v+1]: t.add_index(k)
		start+=(n+1)*2
	return t.commit()
