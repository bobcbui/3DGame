extends MeshInstance3D
## Two mirrored swirls peel away from the lowered wings. Sample the same
## surface as the warning once, then leave the arcs behind in world space.
const Patch:=preload("res://games/princess/estate_ground_patch.gd")
const PAINT:=preload("res://games/princess/assets/estate_frost_gust.gdshader")
const LIFE:=.86
var _age:=0.
var _rim:=MeshInstance3D.new()

static func strike(warning:MeshInstance3D,heading:float,radius:float) -> void:
	var camera:=warning.get_viewport().get_camera_3d()
	if camera and camera.global_position.distance_squared_to(warning.global_position)>50.*50.: return
	var gust:=new()
	gust.name="FrostGust"
	gust.top_level=true
	gust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gust.extra_cull_margin=1.3
	var floor_mesh:=warning.mesh as Patch
	var slope:Vector2=warning.material_override.get_shader_parameter("slope")
	gust.mesh=_build(heading,radius,floor_mesh,slope)
	var paint:=ShaderMaterial.new()
	paint.shader=PAINT
	gust.material_override=paint
	# Show the entire reach on the damage frame, even before the two
	# spirals have travelled to the outside of the warning.
	gust._rim.mesh=warning.mesh
	gust._rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gust._rim.material_override=warning.material_override.duplicate()
	gust._rim.material_override.set_shader_parameter("frost_burst",0.)
	gust.add_child(gust._rim)
	warning.get_parent().add_child(gust)
	gust.global_transform=warning.global_transform

func _process(delta:float) -> void:
	_age+=delta
	if _age>=LIFE:
		queue_free()
		return
	material_override.set_shader_parameter("age",_age)
	if _rim.visible:
		if _age>=.22: _rim.hide()
		else: _rim.material_override.set_shader_parameter("frost_burst",_age)

static func _ground(p:Vector2,patch:Patch,slope:Vector2) -> Vector3:
	# The attack checks 3-D reach. Shorten the footprint uphill and
	# downhill instead of stretching the spirals past the warning.
	var reach:=p.length()
	for i in 2:
		var y:=patch.local_y(p) if patch else slope.dot(p)
		var distance:=sqrt(p.length_squared()+y*y)
		if absf(distance-reach)<.002 or distance<.001: break
		p*=reach/distance
	return Vector3(p.x,patch.local_y(p) if patch else slope.dot(p),p.y)

static func _build(yaw:float,radius:float,patch:Patch,slope:Vector2) -> ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=0
	for wing:float in [-1.,1.]:
		for layer in 3:
			t.set_uv2(Vector2(0.,layer))
			for i in 43:
				var u:=i/42.
				var angle:=yaw+wing*(2.88-u*3.06+.09*layer)
				var dir:=Vector2(sin(angle),cos(angle))
				var crest:=sin(PI*u)
				var r:float=radius*(.58+.40*u-.125*layer)
				var wide:float=(.13-.033*layer)*crest
				for edge:float in [-1.,1.]:
					var p:=_ground(dir*(r+edge*wide),patch,slope)
					p.y+=.04+crest*(.22+.09*edge+.12*layer)
					t.set_uv(Vector2(u,edge))
					t.add_vertex(p)
				if i>0:
					for k in [n-2,n-1,n,n,n-1,n+1]: t.add_index(k)
				n+=2
	# Bent, split-tone ice feathers carried up in the wind.
	for i in 34:
		var a:=i*2.39996+yaw
		var seed:=fposmod(i*.618034,1.)
		var offset:=Vector2(sin(a),cos(a))*radius*(.25+.63*seed)
		var p:=_ground(offset,patch,slope)
		t.set_uv2(Vector2(1.,seed))
		for j in 6:
			for side in [-1.,0.,1.]:
				t.set_uv(Vector2(j*.2,side))
				t.add_vertex(p)
			if j>0:
				for k in [n-3,n-2,n,n,n-2,n+1,n-2,n-1,n+1,n+1,n-1,n+2]: t.add_index(k)
			n+=3
	return t.commit()
