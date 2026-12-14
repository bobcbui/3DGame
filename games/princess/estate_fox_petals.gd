extends MeshInstance3D
## The spent ground print uses the same union of discs as the warning.
## One separate strip batch throws petals off the actual sloping route.
const Paint:=preload("res://games/princess/assets/estate_fox_petals.gdshader")
const Geo:=preload("res://games/princess/estate_survey.gd")
const LIFE:=.72
static var _shape:ArrayMesh
var _spray:=MeshInstance3D.new()
var _age:=0.

static func play(warning:MeshInstance3D,from:Vector3,target:Vector3,heading:Vector3,vault:bool) -> MeshInstance3D:
	var camera:=warning.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(target)>45.*45.: return null
	var effect:=new()
	effect.name="FoxPetals"
	effect.top_level=true
	effect.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not vault:
		effect.mesh=warning.mesh
		var mark:=warning.material_override.duplicate() as ShaderMaterial
		mark.set_shader_parameter("rush_age",0.)
		mark.set_shader_parameter("claw_axis",Vector2(heading.x,heading.z))
		effect.material_override=mark
	warning.get_parent().add_child(effect)
	effect.global_transform=warning.global_transform
	effect._launch(from,target,heading,vault)
	return effect

func _launch(from:Vector3,target:Vector3,heading:Vector3,vault:bool) -> void:
	if not _shape:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var index:=0
		for i in 26:
			var ribbon:=i<4
			var points:=16 if ribbon else 5
			var seed:=float(i)/3. if ribbon else fposmod(float(i)*.618034,1.)
			tool.set_uv2(Vector2(0. if ribbon else 1.,seed))
			for j in points+1:
				var t:=float(j)/points
				for side:float in [-1.,1.]:
					tool.set_uv(Vector2(t,side))
					tool.add_vertex(Vector3(side*.1,0.,t))
				if j:
					for vertex:int in [index-2,index-1,index,index,index-1,index+1]: tool.add_index(vertex)
				index+=2
		_shape=tool.commit()
	var paint:=ShaderMaterial.new()
	paint.shader=Paint
	var heights:=PackedFloat32Array()
	for i in 9:
		var p:=from.lerp(target,float(i)/8.)
		heights.append(0. if vault else Geo.floor_at(Vector2(p.x,p.z))-from.y)
	paint.set_shader_parameter("profile",heights)
	paint.set_shader_parameter("distance_m",(target-from).slide(Vector3.UP).length())
	_spray.mesh=_shape
	_spray.material_override=paint
	_spray.extra_cull_margin=8.5
	_spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spray)
	_spray.global_transform=Transform3D(Basis.looking_at(-heading,Vector3.UP),from)

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	if mesh:
		if _age>.36: mesh=null
		else: material_override.set_shader_parameter("rush_age",_age)
	_spray.material_override.set_shader_parameter("age",_age)
