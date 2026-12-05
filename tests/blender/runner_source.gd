extends RefCounted

const Builder := preload("res://games/cultivation/cultivation_field_models.gd").Builder

static func shapes() -> Dictionary:
	var coin := Builder.new()
	var gold := Color("d49b43")
	var edge := Color("fada82")
	var bronze := Color("ae713c")
	_rings(coin, [[0.001,-0.025,gold],[0.208,-0.025,edge],[0.224,-0.033,bronze],[0.251,-0.033,edge],[0.263,-0.024,gold],
		[0.263,0.024,bronze],[0.251,0.033,edge],[0.224,0.033,gold],[0.208,0.025,edge],[0.001,0.025,gold]], 36)
	for side: float in [-1,1]:
		for i in 8:
			var angle := TAU*i/8.0
			var a := Vector3(cos(angle),0,sin(angle)) * (0.16 if i%2 == 0 else 0.057)
			var b := Vector3(cos(angle+PI/4),0,sin(angle+PI/4)) * (0.057 if i%2 == 0 else 0.16)
			var rim := Vector3.UP * side*0.027
			if side > 0:
				coin.face(rim+a, rim+b, Vector3.UP*0.043, edge if i%2 == 0 else gold)
			else:
				coin.face(rim+b, rim+a, Vector3.DOWN*0.043, edge if i%2 == 0 else gold)
	var stone := Builder.new()
	_rings(stone, [[0.01,-1.0,Color("544664")],[0.37,-0.86,Color("79637c")],[0.68,-0.21,Color("94768a")],
		[0.85,0.24,Color("ab858c")],[1.0,0.88,Color("9c828b")],[0.91,1.0,Color("bca59c")],[0.01,1.0,Color("c9b29c")]],9,0.09)
	var roof := Builder.new()
	_rings(roof, [[0.01,-0.26,Color("5c575e")],[0.94,-0.26,Color("695565")],[1.0,-0.21,Color("bd9366")],
		[0.99,-0.17,Color("628279")],[0.65,0.04,Color("468177")],[0.68,0.07,Color("89a38a")],
		[0.35,0.245,Color("547e77")],[0.30,0.275,Color("cbab77")],[0.01,0.275,Color("b69b75")]],4)
	var mist := SphereMesh.new()
	mist.radial_segments = 20
	mist.rings = 10
	var arrays := mist.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for i in vertices.size():
		var dir := vertices[i].normalized()
		var lobe := 0.10*sin(5.0*dir.x+2.6*dir.z)*cos(3.2*dir.y-1.8*dir.z)
		vertices[i] *= 0.96 + lobe
		colors.append(Color("b79cb2").lerp(Color("ffebd8"), smoothstep(-0.8,0.65,dir.y + lobe*2.0)))
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var cloud := ArrayMesh.new()
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var cloud_paint := _paint()
	cloud_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud.surface_set_material(0,cloud_paint)
	return {"disc":coin.finish(_paint()), "rock":stone.finish(_paint()), "roof":roof.finish(_paint()), "mist":cloud}

static func _paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.68
	return paint

static func _rings(g: Builder, rows: Array, count: int, irregular := 0.0) -> void:
	for row in range(1,rows.size()):
		for i in count:
			var corners := PackedVector3Array()
			for slot: Vector2i in [Vector2i(row-1,i),Vector2i(row-1,(i+1)%count),Vector2i(row,(i+1)%count),Vector2i(row,i)]:
				var a := TAU*slot.y/count
				var radius: float = rows[slot.x][0]*(1.0+irregular*sin(a*3.0+slot.x*0.42))
				corners.append(Vector3(radius*cos(a),rows[slot.x][1],radius*sin(a)))
			g.face(corners[0],corners[1],corners[2],rows[row][2])
			g.face(corners[0],corners[2],corners[3],rows[row][2])
