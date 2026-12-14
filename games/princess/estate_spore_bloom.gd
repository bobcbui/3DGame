extends Node3D
## One short impression on the exact warning surface and one spray of
## lifted pollen. Only MovePattern.step decides whether the strike hit.
const Geo:=preload("res://games/princess/estate_survey.gd")
const Powder:=preload("res://games/princess/assets/estate_spore_bloom.gdshader")
const LIFE:=.79
# Keep shared meshes outside the cast inheritance chain. Static fields
# on both leaf scripts retained preloaded resources at shutdown in Godot 4.7.
static var _plume:ArrayMesh
static var _cluster:ArrayMesh
var _age:=0.
var print_mesh:=MeshInstance3D.new()
var spray:=MeshInstance3D.new()

static func play(warning:MeshInstance3D,soil:Vector3,radius:float,vault:bool,powder:Shader=Powder) -> Node3D:
	var camera:=warning.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(soil)>45.*45.: return null
	var effect:=new()
	effect.name="SporeBloom"
	effect.top_level=true
	# A killing blow on the next tick hides the caster immediately.
	# Keep a confirmed bloom alive alongside it until the area unloads.
	var caster:=warning.get_parent()
	caster.get_parent().add_child(effect)
	effect.global_position=soil
	effect._open(warning,radius,vault,powder)
	return effect

# UV.x goes from root to tip, UV.y from one edge to the other. UV2
# identifies the strand and its phase, held constant along the strip.
static func strip(tool:SurfaceTool,first:int,steps:int,at:Vector3,tag:Vector2) -> int:
	tool.set_uv2(tag)
	for k in steps+1:
		for edge:float in [-1.,1.]:
			tool.set_uv(Vector2(float(k)/steps,edge))
			tool.add_vertex(at)
		if k>0:
			for index:int in [first-2,first-1,first,first,first-1,first+1]:
				tool.add_index(index)
		first+=2
	return first

static func moth_seed() -> ArrayMesh:
	if not _plume:
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Two seeds split from the same star and close on the same
		# point. From behind the player at least one arc stays legible.
		var first:=strip(surface,0,1,Vector3.ZERO,Vector2.ZERO)
		first=strip(surface,first,1,Vector3.ZERO,Vector2(0.,.5))
		for i in 14:
			first=strip(surface,first,1,Vector3.ZERO,Vector2(1.,i/14.))
		for i in 4:
			first=strip(surface,first,24,Vector3.ZERO,Vector2(2.,i/4.))
		_plume=surface.commit()
	return _plume

static func parasol_seed() -> ArrayMesh:
	if not _cluster:
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var first:=0
		for i in 3:
			first=strip(surface,first,18,Vector3.ZERO,Vector2(2.,i/3.))
		for i in 21:
			first=strip(surface,first,1,Vector3.ZERO,Vector2(1.,i/21.))
		strip(surface,first,1,Vector3.ZERO,Vector2.ZERO)
		_cluster=surface.commit()
	return _cluster

func _open(warning:MeshInstance3D,radius:float,vault:bool,powder:Shader) -> void:
	for part:MeshInstance3D in [print_mesh,spray]:
		add_child(part)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_mesh.global_transform=warning.global_transform
	print_mesh.mesh=warning.mesh
	var footprint:=warning.material_override.duplicate() as ShaderMaterial
	footprint.set_shader_parameter("bloom_age",0.)
	print_mesh.material_override=footprint
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=0
	for i in 42:
		var petal:=i<12
		var phase:=i/12. if petal else fposmod((i+1)*.618034,1.)
		var ray:=Vector2.from_angle(TAU*phase)
		var reach:=.94-.25*(i%2) if petal else .33+.62*fposmod(i*.417,1.)
		var tip:=Vector3(ray.x,0.,ray.y)*radius*reach
		if not vault:
			var at:=global_position+tip
			tip.y=Geo.floor_at(Vector2(at.x,at.z))-global_position.y
		n=strip(tool,n,12 if petal else 1,tip,Vector2(0. if petal else 1.,phase))
	var paint:=ShaderMaterial.new()
	paint.shader=powder
	paint.render_priority=13
	spray.mesh=tool.commit()
	spray.extra_cull_margin=1.65
	spray.material_override=paint

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	if print_mesh.mesh:
		if _age>=.51: print_mesh.mesh=null
		else: print_mesh.material_override.set_shader_parameter("bloom_age",_age)
	spray.material_override.set_shader_parameter("age",_age)
