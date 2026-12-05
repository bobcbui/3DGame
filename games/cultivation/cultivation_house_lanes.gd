extends RefCounted
## Batch the doorstep paths into one ground mesh per streamed settlement.

const Houses := preload("res://games/cultivation/cultivation_houses.gd")
const Atlas := Houses.Atlas
const Ground := preload("res://games/cultivation/cultivation_site_ground.gd")
static var _earth := Ground.soil(Color("a88f65"),Color("d4bd8c"))
static var _paving := Ground.soil(Color("a89d86"),Color("c9bb9f"))
static var _stone: StandardMaterial3D

static func build(parent: Node3D, region: Dictionary, lots: Array) -> void:
	if lots.is_empty(): return
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(_earth)
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	paving.set_material(_paving)
	var origin: Vector2 = region.point
	var heights := {}
	for plot: Dictionary in lots:
		var front := Vector2(sin(plot.yaw),cos(plot.yaw)).round()
		var side := front.orthogonal()
		var at: Vector2 = plot.point + front*(Houses.dimensions(plot.style,plot.variant).y*.5+.18)
		var bottom := at+front*(2.44 if plot.style=="stilt" else .58)
		if plot.level-Atlas.height(bottom)>.16:
			_threshold(parent,origin,bottom,front,side,plot.level)
		# Stop at the first existing street, or feed into the neighbouring alley.
		var length := 2
		while length<30:
			var p := at+front*length
			if Atlas.road_distance(p,region)<1.8: break
			var blocked := false
			for other: Dictionary in lots:
				if other != plot and other.yard.grow(.75).has_point(p+front*1.5):
					blocked = true
					break
			if blocked: break
			length += 1
		var previous := PackedVector2Array()
		for i in range(length+1):
			var t := float(i)/length
			var mid := at+front*i+side*sin(t*PI)*.36
			var width := lerpf(1.75,1.02,smoothstep(0,4,i)) + sin(i*2.4)*.08
			var row := PackedVector2Array()
			for across: float in [-1,-.72,.72,1]:
				row.append(mid+side*width*across)
			if i>0:
				for strip in 3:
					var corners := [previous[strip],row[strip],row[strip+1],previous[strip+1]]
					for k: int in [0,2,1,0,3,2]:
						var edge := (strip==0 and k in [0,1]) or (strip==2 and k in [2,3])
						var along := i if k in [1,2] else i-1
						var fade := maxf(.25,(along-length+2)*.5)
						_vertex(mesh,origin,corners[k],.033,1.0 if edge else fade,heights)
			if i%2==1 and i<8:
				_paver(paving,origin,mid+side*sin(i*5.3)*.31,front,side,heights)
			previous = row
	var path := MeshInstance3D.new()
	path.name = "HouseApproaches"
	path.mesh = paving.commit(mesh.commit())
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(path)

static func _threshold(parent: Node3D, origin: Vector2, bottom: Vector2, front: Vector2, side: Vector2, level: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in 5:
		var t := i*.25
		var row := PackedVector3Array()
		for signum: float in [-1,1]:
			var p := bottom+front*(t*3.2-.12)+side*signum*lerpf(1.23,1.45,t)
			var ground := Atlas.height(p)
			var h := maxf(ground+.035,lerpf(level+.10,ground+.035,t))
			row.append(Vector3(p.x-origin.x,h,p.y-origin.y))
			row.append(Vector3(p.x-origin.x,ground-.12,p.y-origin.y))
		if i>0:
			var points := previous+row
			for k: int in [0,2,4,2,6,4, 0,4,1,4,5,1, 2,3,6,3,7,6]:
				surface.add_vertex(points[k])
		previous = row
	surface.generate_normals()
	var ramp := MeshInstance3D.new()
	ramp.mesh = surface.commit()
	if _stone==null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = Color("bea98f")
		_stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	ramp.material_override = _stone
	parent.add_child(ramp)
	ramp.create_trimesh_collision()

static func _paver(mesh: SurfaceTool, origin: Vector2, mid: Vector2, front: Vector2, side: Vector2, heights: Dictionary) -> void:
	var corners := PackedVector2Array()
	for off: Vector2 in [Vector2(-.58,-.22),Vector2(.48,-.23),Vector2(.65,-.12),Vector2(.54,.23),Vector2(-.44,.25),Vector2(-.67,.11)]:
		corners.append(mid+side*off.x+front*off.y)
	for i in corners.size():
		for p: Vector2 in [mid,corners[i],corners[(i+1)%corners.size()]]:
			_vertex(mesh,origin,p,.057,.91 if p!=mid else 0.0,heights)

static func _vertex(mesh: SurfaceTool, origin: Vector2, p: Vector2, lift: float, fade: float, heights: Dictionary) -> void:
	if not heights.has(p):
		heights[p] = Atlas.height(p)
	mesh.set_uv(p-origin)
	mesh.set_uv2(Vector2(fade,0))
	mesh.set_normal(Vector3.UP)
	mesh.add_vertex(Vector3(p.x-origin.x,heights[p]+lift,p.y-origin.y))
