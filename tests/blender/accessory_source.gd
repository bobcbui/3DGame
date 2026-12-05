extends RefCounted

const Wardrobe := preload("res://scripts/character_wardrobe.gd")
static var _materials: Dictionary[Color, StandardMaterial3D] = {}

static func mesh(slot: String, id: String) -> ArrayMesh:
	if id in ["herb_lilac","herb_mugwort"]:
		return preload("res://tests/blender/herb_pouch_source.gd").model(id)
	var entry := Wardrobe.item(slot, id)
	var models := Node3D.new()
	match slot:
		"hat": _hat(models, id, entry[2], entry[3])
		"glasses": _glasses(models, id, entry[2], entry[3])
		"backpack": _backpack(models, id, entry[2], entry[3])
	var result := _bake(models)
	models.free()
	return result

static func _hat(root: Node3D, id: String, tint: Color, binding: Color) -> void:
	if id in ["pine_water_hat","pine_bamboo_hat"]:
		var straw := Color("79a7a5") if id=="pine_water_hat" else Color("c5a168")
		if id=="pine_water_hat":
			for k in 2:
				for j in 60:
					var a:=j*TAU/60.0
					var b:=(j+1)*TAU/60.0
					var ra:=.231+.008*sin(a*6)+k*.015
					var rb:=.231+.008*sin(b*6)+k*.015
					_rod(root,Vector3(ra*cos(a),.130+(.267-ra)*.65,.95*ra*sin(a)),Vector3(rb*cos(b),.130+(.267-rb)*.65,.95*rb*sin(b)),.0027,Color("d9ece1"))
		_disc(root,Vector3(0,.201,0),Vector3(.267,.154,.254),straw,.10)
		_disc(root,Vector3(0,.125,0),Vector3(.268,.008,.255),Color("7c674e"),.99)
		_disc(root,Vector3(0,.236,0),Vector3(.112,.014,.107),binding,.84)
		for i in 36:
			var angle:=TAU*i/36.0
			var edge:=Vector3(cos(angle)*.267,.127,sin(angle)*.254)
			_rod(root,Vector3(.030*cos(angle),.277,.029*sin(angle)),edge,.0016,straw.lightened(.19))
		for side: float in [-1,1]:
			var a:=Vector3(side*.163,.179,-.066)
			var b:=Vector3(side*.106,.166,-.163)
			_rod(root,a,b,.0034,binding)
			for i in 6:
				var stem:=a.lerp(b,i/6.0)
				_rod(root,stem,stem+Vector3(side*.019,-.006,-.010),.0025,binding)
				_rod(root,stem,stem+Vector3(-side*.013,.013,.002),.0025,binding.lightened(.16))
	elif id == "field_hat":
		_disc(root, Vector3(0, 0.145, 0.006), Vector3(0.226, 0.010, 0.218), tint.darkened(0.12))
		_disc(root, Vector3(0, 0.155, 0.006), Vector3(0.223, 0.007, 0.216), tint)
		_disc(root, Vector3(0, 0.196, 0.006), Vector3(0.166, 0.088, 0.155), tint, 0.88)
		_ball(root, Vector3(0, 0.237, 0.006), Vector3(0.146, 0.053, 0.138), tint)
		_disc(root, Vector3(0, 0.170, 0.006), Vector3(0.168, 0.023, 0.157), binding)
		_rounded(root, Vector3(0.064, 0.173, -0.145), Vector3(0.038, 0.023, 0.010), Color("debf8c"),.004)
		for i in 3:
			var leaf := Vector3(.119+i*.008,.170+i*.012,-.084+i*.017)
			_ball(root,leaf,Vector3(.013,.009,.026),binding.lightened(.18*i))
		_rod(root,Vector3(.114,.165,-.104),Vector3(.143,.210,-.032),.0025,Color("dfbf85"))
	elif id == "navy_cap":
		_crown(root, Vector3(0, 0.164, 0.012), Vector3(0.160, 0.119, 0.155), tint)
		_disc(root, Vector3(0, 0.164, 0.013), Vector3(0.158, 0.021, 0.151), tint.darkened(0.25))
		_visor(root, tint, binding)
		for side: float in [-1, 1]:
			var prev := Vector3(0, 0.282, 0.012)
			for j in range(1, 7):
				var angle := 1.49 * j / 6.0
				var point := Vector3(side * 0.095 * sin(angle), 0.195 + 0.089 * cos(angle), 0.012 - 0.125 * sin(angle))
				_rod(root, prev, point, 0.0015, binding.darkened(0.20))
				prev = point
		_rounded(root, Vector3(0, 0.203, -0.140), Vector3(0.054, 0.038, 0.008), tint.darkened(.31), .007)
		for side: float in [-1,1]:
			_rod(root, Vector3(side*.017,.198,-.146),Vector3(0,.214,-.146),.0024,binding)
			_rod(root, Vector3(side*.013,.190,-.146),Vector3(0,.202,-.146),.0018,binding)
		_ball(root, Vector3(0, 0.282, 0.010), Vector3(0.012, 0.009, 0.012), binding)
	else:
		_crown(root, Vector3(0, 0.153, 0.016), Vector3(0.151, 0.171, 0.156), tint)
		_disc(root, Vector3(0, 0.151, 0.016), Vector3(0.154, 0.038, 0.158), tint.darkened(0.20))
		for i in 18:
			var angle := TAU * i / 18.0
			var point := Vector3(sin(angle) * 0.154, 0.15, 0.016 + cos(angle) * 0.158)
			_rod(root, point - Vector3.UP * 0.014, point + Vector3.UP * 0.014, 0.0022, tint.lightened(0.24))
		_ball(root, Vector3(0.006, 0.321, 0.024), Vector3.ONE * 0.042, binding)

static func _visor_point(angle: float, reach: float) -> Vector3:
	var side := sin(angle)
	var front := cos(angle)
	return Vector3(side * (0.147 + 0.023 * reach), 0.170 - 0.007 * side * side
		- 0.012 * reach + 0.005 * sin(PI * reach) * front, 0.013 - front * (0.137 + 0.096 * reach))

static func _crown(root: Node3D, rim: Vector3, size: Vector3, tint: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.is_hemisphere = true
	mesh.radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 40
	mesh.rings = 12
	_part(root, mesh, rim, tint).scale = size

static func _visor(root: Node3D, tint: Color, binding: Color) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thickness := Vector3.DOWN * 0.005
	for i in 32:
		var a := lerpf(-1.36, 1.36, i / 32.0)
		var b := lerpf(-1.36, 1.36, (i + 1) / 32.0)
		for step in 4:
			var inner := step / 4.0
			var outer := (step + 1) / 4.0
			var p := _visor_point(a, inner)
			var q := _visor_point(a, outer)
			var r := _visor_point(b, outer)
			var s := _visor_point(b, inner)
			_visor_quad(surface, p, q, r, s)
			_visor_quad(surface, s + thickness, r + thickness, q + thickness, p + thickness)
			if step == 3:
				_visor_quad(surface, q, q + thickness, r + thickness, r)
			if i == 0:
				_visor_quad(surface, p, p + thickness, q + thickness, q)
			if i == 31:
				_visor_quad(surface, r, r + thickness, s + thickness, s)
		if i % 2 == 0:
			var stitch := Vector3.UP * 0.0012
			_rod(root, _visor_point(a, 0.86) + stitch, _visor_point(b, 0.86) + stitch, 0.0008, binding)
	# The crown already uses indices when these panels are merged into its surface.
	surface.index()
	_part(root, surface.commit(), Vector3.ZERO, tint)

static func _visor_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for corner in [a, b, c, a, c, d]:
		surface.set_normal(normal)
		surface.add_vertex(corner)

static func _glasses(root: Node3D, id: String, tint: Color, shine: Color) -> void:
	var squared := id == "square_ink"
	var oval := id == "oval_teal"
	var y_radius := 0.029 if oval else 0.036
	var width := 0.044 if squared else 0.041
	for side: float in [-1, 1]:
		var lens := Vector3(side * 0.053, -0.003, -0.118)
		for i in 24:
			var here := TAU * i / 24.0
			var next := TAU * (i + 1) / 24.0
			var a := _lens_point(here, width, y_radius, squared)
			var b := _lens_point(next, width, y_radius, squared)
			_rod(root, lens + a, lens + b, 0.0034 if squared else 0.00265, tint)
		var pad := lens + Vector3(-side*.036,-.009,.009)
		_ball(root,pad,Vector3(.004,.009,.004),shine.lightened(.12))
		var hinge := lens + Vector3(side * (width + 0.003), 0.013, 0.0)
		_ball(root, hinge, Vector3(0.007, 0.0045, 0.0042), shine)
		_rod(root, hinge, Vector3(side * 0.112, 0.009, -0.019), 0.0031, tint)
		_rod(root, Vector3(side * 0.112, 0.009, -0.019), Vector3(side * 0.103, -0.008, 0.023), 0.0031, tint)
	_rod(root, Vector3(-0.018, 0.014, -0.121), Vector3(0, 0.018, -0.128), 0.003, tint)
	_rod(root, Vector3(0, 0.018, -0.128), Vector3(0.018, 0.014, -0.121), 0.003, tint)

static func _lens_point(angle: float, width: float, height: float, squared: bool) -> Vector3:
	var x := cos(angle)
	var y := sin(angle)
	if squared:
		x = signf(x) * pow(absf(x), 0.45)
		y = signf(y) * pow(absf(y), 0.45)
	return Vector3(x * width, y * height, 0.0)

static func _backpack(root: Node3D, id: String, tint: Color, trim: Color) -> void:
	var city := id == "violet_pack"
	var mail := id == "sand_pack"
	var body := Vector3(0.0, -0.115, 0.228)
	var width := 0.299 if mail else 0.259
	var depth := 0.143 if city else 0.148
	var height := 0.289 if mail else 0.326
	_rounded(root, body, Vector3(width, height, depth), tint, 0.031)
	_rounded(root, body + Vector3(0, -0.048, depth * 0.42), Vector3(width * 0.74, 0.129, 0.058), tint.darkened(0.16), 0.019)
	var lid := body + Vector3(0, height * 0.315, depth * 0.32)
	_rounded(root, lid, Vector3(width * 0.94, 0.088, depth * 0.73), tint.lightened(0.13), 0.019)
	_rod(root, body + Vector3(-0.092, -0.034, depth * 0.72), body + Vector3(0.092, -0.034, depth * 0.72), 0.0034, trim)
	_box(root, body + Vector3(0.072, -0.041, depth * 0.748), Vector3(0.009, 0.019, 0.007), trim)
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.365
		var path := PackedVector3Array([
			body + Vector3(x, 0.128, depth * 0.32), Vector3(x, 0.085, 0.088),
			Vector3(x, 0.106, 0.007), Vector3(x, 0.070, -0.073),
			Vector3(x * 1.08, 0.009, -0.135), Vector3(x * 1.10, -0.054, -0.152),
			Vector3(x, -0.132, -0.121), Vector3(x * 1.12, -0.215, -0.100),
			Vector3(x * 1.31, -0.251, 0.023), body + Vector3(x, -0.132, 0.003),
		])
		for i in range(1, path.size()):
			_ribbon(root, path[i - 1], path[i], 0.028, trim.darkened(0.47))
		_box(root, Vector3(x * 1.06, -0.166, -0.116), Vector3(0.034, 0.024, 0.009), trim.darkened(0.18))
		_rounded(root, body + Vector3(side * width * 0.48, -0.088, 0.008), Vector3(0.061, 0.109, 0.097), tint.darkened(0.21), 0.012)
		if not city:
			var latch := lid + Vector3(side * 0.076, -0.057, depth * 0.44)
			_rounded(root, latch, Vector3(0.026, 0.055, 0.009), trim, 0.004)
	# Piping follows the flap's curved edge. Contrasting hardware stands out in the rear game camera.
	for side: float in [-1,1]:
		var a := lid + Vector3(side*width*.415,.012,depth*.365)
		var b := lid + Vector3(side*width*.405,-.024,depth*.37)
		var c := lid + Vector3(side*width*.348,-.034,depth*.37)
		_rod(root,a,b,.0028,trim)
		_rod(root,b,c,.0028,trim)
		_rod(root,c,lid+Vector3(0,-.035,depth*.37),.0026,trim)
		var base := body+Vector3(side*.076,.045,depth*.69)
		for x: float in [-1,1]:
			_rod(root,base+Vector3(x*.013,-.007,0),base+Vector3(x*.013,.009,0),.0024,Color("daba82"))
		for h: float in [-.007,.009]:
			_rod(root,base+Vector3(-.013,h,0),base+Vector3(.013,h,0),.0024,Color("daba82"))
	for i in 12:
		var x := -.078+.014*i
		_rod(root,body+Vector3(x,-.093,depth*.615),body+Vector3(x+.007,-.093,depth*.615),.0015,trim.lightened(.24))
	var front := body + Vector3(0,0,depth*.72)
	for side: float in [-1,1]:
		var fastening := front+Vector3(side*width*.32,-.023,.002)
		if mail:
			_rounded(root,fastening,Vector3(.028,.105,.007),trim,.005)
			for dx: float in [-.013,.013]:
				_rod(root,fastening+Vector3(dx,-.029,.006),fastening+Vector3(dx,-.009,.006),.0026,Color("c8ab78"))
			for dy: float in [-.029,-.009]:
				_rod(root,fastening+Vector3(-.013,dy,.006),fastening+Vector3(.013,dy,.006),.0026,Color("c8ab78"))
		else:
			var tab := front + Vector3(side*.09,-.033,.004)
			_rod(root,tab,tab+Vector3(side*.012,-.020,.002),.003,trim)
	if not mail:
		var badge := lid+Vector3(0,.001,depth*.36)
		for side: float in [-1,1]:
			_rod(root,badge+Vector3(side*.020,-.009,.002),badge+Vector3(0,.010,.003),.0024,trim)
	var y := body.y + height * 0.52
	_rod(root, Vector3(-0.047, y, body.z), Vector3(-0.046, y + 0.023, body.z), 0.008, trim)
	_rod(root, Vector3(0.047, y, body.z), Vector3(0.046, y + 0.023, body.z), 0.008, trim)
	_rod(root, Vector3(-0.046, y + 0.023, body.z), Vector3(0.046, y + 0.023, body.z), 0.008, trim)
	_rounded(root, body + Vector3(0, -0.064, depth * 0.747), Vector3(0.050, 0.025, 0.009), trim, 0.005)

static func _ribbon(root: Node3D, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var strap := _box(root, (a + b) * 0.5, Vector3(width, a.distance_to(b), 0.015), tint)
	strap.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

static func _rounded(root: Node3D, at: Vector3, size: Vector3, tint: Color, bevel: float) -> void:
	# A continuous padded case. The five cross-sections round both the outline and the front lip.
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	var half := size*.5
	for section: Vector2 in [Vector2(-1,.80),Vector2(-.88,.24),Vector2(-.62,0),Vector2(.52,0),Vector2(.84,.24),Vector2(1,.84)]:
		var ring := PackedVector3Array()
		for quadrant in 4:
			var corner := Vector2(1 if quadrant in [0,3] else -1,1 if quadrant in [0,1] else -1)
			for j in 6:
				var angle := (quadrant+j/5.0)*PI*.5
				var r := bevel*(1.0-section.y*.60)
				var xy := corner*Vector2(half.x-bevel,half.y-bevel)+Vector2(cos(angle),sin(angle))*r
				ring.append(Vector3(xy.x,xy.y,section.x*half.z))
		if previous.is_empty() or section.x == 1:
			for i in ring.size():
				var next := (i+1)%ring.size()
				for v: Vector3 in [Vector3(0,0,section.x*half.z),ring[i] if section.x<0 else ring[next],ring[next] if section.x<0 else ring[i]]:
					brush.set_normal(Vector3(0,0,signf(section.x)))
					brush.add_vertex(v)
		if not previous.is_empty():
			for i in ring.size():
				var next := (i+1)%ring.size()
				for v: Vector3 in [previous[i],ring[next],previous[next],previous[i],ring[i],ring[next]]:
					var n := Vector3(v.x-clampf(v.x,-half.x+bevel,half.x-bevel),v.y-clampf(v.y,-half.y+bevel,half.y-bevel),
						signf(v.z)*bevel*smoothstep(.53,1,absf(v.z)/half.z))
					brush.set_normal(n.normalized())
					brush.add_vertex(v)
		previous=ring
	_part(root,brush.commit(),at,tint)

static func _disc(root: Node3D, at: Vector3, dimensions: Vector3, tint: Color, taper := 1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.rings = 0
	mesh.radial_segments = 22
	mesh.top_radius = taper
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	var part := _part(root, mesh, at, tint)
	part.scale = dimensions
	return part

static func _ball(root: Node3D, at: Vector3, radii: Vector3, tint: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 22
	mesh.rings = 10
	mesh.radius = 1.0
	mesh.height = 2.0
	_part(root, mesh, at, tint).scale = radii

static func _rod(root: Node3D, a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.rings = 0
	mesh.radial_segments = 7
	mesh.top_radius = width
	mesh.bottom_radius = width
	mesh.height = a.distance_to(b)
	_part(root, mesh, (a + b) * 0.5, tint).quaternion = Quaternion(Vector3.UP, (b - a).normalized())

static func _box(root: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _part(root, mesh, at, tint)

static func _part(root: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	if not _materials.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.roughness = 0.70
		_materials[tint] = paint
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _materials[tint]
	root.add_child(instance)
	return instance

static func _bake(root: Node3D) -> ArrayMesh:
	var groups: Dictionary = {}
	for instance: MeshInstance3D in root.get_children():
		var paint := instance.material_override
		if not groups.has(paint):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[paint] = tool
		var brush: SurfaceTool = groups[paint]
		brush.append_from(instance.mesh, 0, instance.transform)
	var result := ArrayMesh.new()
	for paint: Material in groups:
		var brush: SurfaceTool = groups[paint]
		brush.set_material(paint)
		brush.commit(result)
	return result
