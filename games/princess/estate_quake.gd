extends MeshInstance3D
## Freeze the actual warning surface in world space, even when the golem
## turns to pursue. Both hands launch fragments from their own contact.
const CHIPS:=preload("res://games/princess/assets/estate_stone_chips.gdshader")
const LIFE:=.92
static var _facets:ArrayMesh
var _time:=0.
var _chips:=MeshInstance3D.new()

static func strike(warning:MeshInstance3D,hands:PackedVector3Array,radius:float,angry:bool) -> void:
	var camera:=warning.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(warning.global_position)>60.*60.: return
	var wave:=new()
	wave.name="Quake"
	wave.top_level=true
	wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.mesh=warning.mesh
	var paint:=warning.material_override.duplicate() as ShaderMaterial
	wave.material_override=paint
	var a:=warning.to_local(hands[0])
	var b:=warning.to_local(hands[1])
	paint.set_shader_parameter("knuckles",Vector4(a.x,a.z,b.x,b.z)/radius)
	paint.set_shader_parameter("quake",0.)
	paint.set_shader_parameter("edge",Color("ff7544") if angry else Color("ffba54"))
	warning.get_parent().add_child(wave)
	wave.global_transform=warning.global_transform
	wave._scatter(a,b,radius,angry)

func _scatter(a:Vector3,b:Vector3,radius:float,angry:bool) -> void:
	if not _facets: _facets=_stones()
	_chips.mesh=_facets
	_chips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chips.extra_cull_margin=radius
	var paint:=ShaderMaterial.new()
	paint.shader=CHIPS
	paint.set_shader_parameter("left",a)
	paint.set_shader_parameter("right",b)
	paint.set_shader_parameter("size_factor",radius/4.85)
	paint.set_shader_parameter("hot",Color("ff733e") if angry else Color("ffcd69"))
	_chips.material_override=paint
	add_child(_chips)

func _process(delta:float) -> void:
	_time+=delta
	if _time>=LIFE:
		queue_free()
		return
	material_override.set_shader_parameter("quake",_time)
	_chips.material_override.set_shader_parameter("age",_time)

static func _stones() -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=627
	for i in 56:
		var theta:=i*2.39996
		var scale:=rng.randf_range(.026,.094) if i%3 else rng.randf_range(.085,.148)
		var launch:=Vector2(cos(theta),sin(theta))*rng.randf_range(1.3,4.8)
		var cap:=Vector3(.1,rng.randf_range(.8,1.6),.08)*scale
		var foot:=Vector3(-.15,-.79,-.18)*scale
		t.set_uv(launch)
		t.set_uv2(Vector2(float(i%2),rng.randf()))
		for k in 4:
			var u:=Vector3.RIGHT.rotated(Vector3.UP,k*PI*.5)*scale
			var v:=Vector3.RIGHT.rotated(Vector3.UP,(k+1)*PI*.5)*scale
			for p:Vector3 in [cap,u,v,foot,v,u]: t.add_vertex(p)
	t.generate_normals()
	return t.commit()
