extends Node3D
## The inner and outer lips break at once. Both strips are sampled on
## the cast's original terrain and remain there while the turtle withdraws.
const Geo:=preload("res://games/princess/estate_survey.gd")
const Paint:=preload("res://games/princess/assets/estate_pond_water.gdshader")
const LIFE:=.72
static var _spirals:ArrayMesh
var wash:=MeshInstance3D.new()
var foam:=MeshInstance3D.new()
var _age:=0.

static func _part(node:MeshInstance3D,geometry:ArrayMesh,order:int) -> void:
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh=geometry
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	paint.render_priority=order
	node.material_override=paint
	node.extra_cull_margin=1.45

static func gather() -> MeshInstance3D:
	if not _spirals:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var first:=0
		for j in 3:
			tool.set_uv2(Vector2(0.,j/3.))
			for i in 25:
				first=_strip(tool,first,Vector3.ZERO,i/24.,i>0)
		_spirals=tool.commit()
	var swirl:=MeshInstance3D.new()
	swirl.name="ShellCurrent"
	_part(swirl,_spirals,14)
	return swirl

static func play(warning:MeshInstance3D,area:Vector4,vault:bool) -> Node3D:
	var center:=warning.global_position
	var cam:=warning.get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(center)>45.*45.: return null
	var effect:=new()
	effect.name="PondWave"
	effect.top_level=true
	warning.get_parent().get_parent().add_child(effect)
	effect.global_transform=warning.global_transform
	effect._open(warning,area,vault)
	return effect

static func _strip(tool:SurfaceTool,n:int,point:Vector3,u:float,connect_prev:bool) -> int:
	for v in 2:
		tool.set_uv(Vector2(u,v))
		tool.add_vertex(point)
	if connect_prev:
		for i:int in [n-2,n-1,n,n,n-1,n+1]: tool.add_index(i)
	return n+2

func _open(warning:MeshInstance3D,area:Vector4,vault:bool) -> void:
	add_child(wash)
	wash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wash.mesh=warning.mesh
	var paint:=warning.material_override.duplicate() as ShaderMaterial
	paint.set_shader_parameter("age",0.)
	paint.render_priority=7
	wash.material_override=paint
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=_lip(tool,area.z,-1.,vault,0)
	if area.w>0.: _lip(tool,area.w,1.,vault,count)
	_part(foam,tool.commit(),8)
	add_child(foam)

func _lip(tool:SurfaceTool,radius:float,inward:float,vault:bool,n:int) -> int:
	var steps:=ceili(radius*6.)*4
	var center:=global_position
	var drops:=PackedVector3Array()
	for i in steps+1:
		var u:=float(i)/steps
		var dir:=Vector2.from_angle(u*TAU)
		var point:=Vector3(dir.x,0.,dir.y)*radius
		if not vault:
			var at:=center+point
			point.y=Geo.floor_at(Vector2(at.x,at.z))-center.y
		if i%4==0 and i<steps: drops.append(point)
		tool.set_uv2(Vector2(1.,inward))
		n=_strip(tool,n,point,u,i>0)
	# The drops use the same footholds as the sheet, with no extra ground
	# samples. A four-sided kite splits the pale tip from the blue base.
	for i in drops.size():
		var u:=float(i)/drops.size()
		var point:=drops[i]
		tool.set_uv2(Vector2(2.,inward))
		for k in 4:
			tool.set_uv(Vector2(u,k))
			tool.add_vertex(point)
		for index:int in [0,1,2,0,2,3]: tool.add_index(n+index)
		n+=4
	return n

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	if wash.mesh:
		if _age>=.58: wash.mesh=null
		else: wash.material_override.set_shader_parameter("age",_age)
	foam.material_override.set_shader_parameter("age",_age)
