extends MeshInstance3D
## The two rakes leave the actual talons and skim across the last warning.
## The impact mesh lives in world space even as the owl banks away.
const Geo:=preload("res://games/princess/estate_survey.gd")
const Paint:=preload("res://games/princess/assets/estate_moon_claw.gdshader")
const LIFE:=.59
var _age:=0.
var _air:=MeshInstance3D.new()

static func play(warning:MeshInstance3D,claws:PackedVector3Array,center:Vector3,heading:Vector3,vault:bool) -> MeshInstance3D:
	var camera:=warning.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(center)>45.*45.: return null
	var attack:=new()
	attack.name="MoonClaw"
	attack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attack.top_level=true
	# Unlike the next warning, this impression will not advance its clock.
	attack.mesh=warning.mesh
	var paint:=warning.material_override.duplicate() as ShaderMaterial
	paint.set_shader_parameter("claw_age",0.)
	paint.set_shader_parameter("claw_axis",Vector2(heading.x,heading.z))
	attack.material_override=paint
	warning.get_parent().add_child(attack)
	attack.global_transform=warning.global_transform
	attack._strokes(claws,center,heading,vault)
	return attack

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	if mesh:
		if _age>=.43: mesh=null
		else: material_override.set_shader_parameter("claw_age",_age)
	_air.material_override.set_shader_parameter("age",_age)

static func _height(at:Vector3,vault:bool) -> float:
	return at.y if vault else Geo.floor_at(Vector2(at.x,at.z))

func _strokes(claws:PackedVector3Array,center:Vector3,heading:Vector3,vault:bool) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side:=Vector3.UP.cross(heading)
	var n:=0
	for foot in 2:
		var sign_x:float=1. if foot else -1.
		for j in 3:
			var base:=claws[foot]+side*(j-1)*.058
			var tip:=center+heading*(1.09-.10*j)+side*(.39+.14*j)*sign_x
			tip.y=_height(tip,vault)
			var mid:=center+side*(.10+j*.08)*sign_x
			mid.y=_height(mid,vault)
			tool.set_uv2(Vector2(0.,j))
			for k in 25:
				var u:=k/24.
				var here:=base.bezier_interpolate(mid-heading*.22,mid+heading*.41,tip,u)
				here.y+=.076+(.76-.15*j)*sin(PI*u)+.19*u*u
				var cross_section:=(side*sign_x*.69+Vector3.UP*.72)*sin(PI*u)*(.078-.016*j)
				for edge:float in [-1.,1.]:
					tool.set_uv(Vector2(u,edge))
					tool.add_vertex(here+cross_section*edge-center)
				if k>0:
					for index in [n-2,n-1,n,n,n-1,n+1]: tool.add_index(index)
				n+=2
	# Small, pointed, two-tone quills break away from the descending arc.
	var origin:=Vector3(0.,_height(center,vault)-center.y,0.)
	for i in 16:
		var seed:=fposmod((i+1)*.618034,1.)
		var away:=heading.rotated(Vector3.UP,2.4*i)
		tool.set_uv2(Vector2(1.,seed))
		for k in 6:
			for edge:float in [-1.,1.]:
				tool.set_uv(Vector2(.2*k,edge))
				tool.add_vertex(origin+away*(.39+.47*seed))
			if k>0:
				for index in [n-2,n-1,n,n,n-1,n+1]: tool.add_index(index)
			n+=2
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	_air.mesh=tool.commit()
	_air.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air.extra_cull_margin=1.85
	_air.material_override=paint
	add_child(_air)
	_air.global_position=center
