extends Node3D

var front_wheels: Array[Node3D] = []
var rollers: Array[Node3D] = []
var brake_lamps: Array[MeshInstance3D] = []
var _stop_lamp: StandardMaterial3D
var _tail_lamp: StandardMaterial3D

func build(tint: Color) -> void:
	var paint := _material(tint, 0.30)
	paint.resource_name = "BodyPaint"
	paint.metallic = 0.33
	var edge := _material(tint.darkened(0.24), 0.36)
	edge.resource_name = "BodyTrim"
	var glass := _material(Color("#314b54"), 0.23)
	glass.resource_name = "CabinGlass"
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rubber := _material(Color("#1b2226"), 0.83)
	var bright := _material(Color("#afb3a7"), 0.31)
	var white := _material(Color("#fff3c8"), 0.35)
	_tail_lamp = _material(Color("#ac443d"), 0.39)
	_stop_lamp = _material(Color("#ff6b45"), 0.32)
	_stop_lamp.emission_enabled = true
	_stop_lamp.emission = Color("#ed3d29")
	_stop_lamp.emission_energy_multiplier = 0.48

	# The longitudinal sections narrow at the ends and rise over each axle.
	_body_shell(paint)
	_cabin(rubber, bright)
	var cream := _material(Color("#f9edd3"), 0.36)
	var amber := _material(Color("#eca14d"), 0.34)
	var low := [Vector3(-0.763,0.905,-0.99), Vector3(0.763,0.905,-0.99),
		Vector3(0.763,0.905,1.06), Vector3(-0.763,0.905,1.06)]
	var high := [Vector3(-0.598,1.425,-0.51), Vector3(0.598,1.425,-0.51),
		Vector3(0.603,1.425,0.58), Vector3(-0.603,1.425,0.58)]
	for i in 4:
		var j := (i + 1) % 4
		_quad(low[i], low[j], high[j], high[i], glass)
		_strut(low[i], high[i], .065, cream)
		_strut(low[i], low[j], .028, bright)
	var roof: Array[PackedVector3Array] = []
	for station: Vector3 in [Vector3(-.59,.55,1.47), Vector3(-.50,.625,1.51),
			Vector3(-.34,.651,1.535), Vector3(.40,.651,1.535), Vector3(.63,.63,1.50), Vector3(.68,.55,1.465)]:
		roof.append(_ring(station.x, station.y, 1.412, station.z, .065))
	_loft(roof, cream)
	for side: float in [-1.0, 1.0]:
		_strut(Vector3(side*.762,.92,.10), Vector3(side*.606,1.425,.16), .049, edge)
		_strut(Vector3(side*.755,.94,-.70), Vector3(side*.905,1.02,-.63), .029, bright)
		_box(self, Vector3(side*.905,1.037,-.61), Vector3(.165,.086,.132), edge)
		_box(self, Vector3(side*.906,1.042,-.537), Vector3(.125,.054,.014), glass)
		_box(self, Vector3(side*.868,.805,.31), Vector3(.032,.039,.18), bright)
		_strut(Vector3(side*.873,.686,-1.20),Vector3(side*.873,.686,1.14), .021, cream)
		for axle: float in [-1.28, 1.22]:
			_wheel(Vector3(side*.80,.333,axle), side, axle<0.0, rubber, bright)
			for arc in 12:
				var a := arc*PI/12.0
				var b := (arc+1)*PI/12.0
				_strut(Vector3(side*.856,.33+.355*sin(a),axle+.355*cos(a)),
					Vector3(side*.856,.33+.355*sin(b),axle+.355*cos(b)), .025, edge)
		# A pair of circular sealed beams and separate amber indicators on each wing.
		var center := Vector3(side*.585,.711,-1.946)
		_round_lamp(center, .172, .103, bright)
		_round_lamp(center+Vector3.FORWARD*.057, .137, .048, white)
		_box(self, Vector3(side*.576,.482,-1.943),Vector3(.27,.06,.038),amber)
		_box(self, Vector3(side*.586,.705,1.945),Vector3(.385,.185,.064), rubber)
		brake_lamps.append(_box(self, Vector3(side*.555,.724,1.983),Vector3(.223,.095,.040),_tail_lamp))
		_box(self, Vector3(side*.719,.721,1.983),Vector3(.082,.095,.036), amber)
		_box(self, Vector3(side*.586,.644,1.982),Vector3(.303,.019,.035), bright)
		for z: float in [-.28,.40]:
			_box(self,Vector3(side*.47,1.548,z),Vector3(.061,.083,.113),rubber)
		_strut(Vector3(side*.47,1.589,-.40),Vector3(side*.47,1.589,.51), .033,bright)
	for z in [-.26,.38]:
		_strut(Vector3(-.47,1.58,z),Vector3(.47,1.58,z),.025,bright)
	_box(self, Vector3(0,.643,-1.965), Vector3(.744,.164,.055), rubber)
	for rib in 4:
		_box(self,Vector3(0,.588+.037*rib,-1.998),Vector3(.703,.012,.012),bright)
	for side: float in [-1.0,1.0]:
		_strut(Vector3(side*.19,.925,-.981),Vector3(side*.55,.973,-.943),.016,rubber)
		_strut(Vector3(side*.236,.912,-.942),Vector3(side*.222,.838,-1.69),.014,cream)
	for z: float in [-1.946,1.95]:
		_box(self,Vector3(0,.411,z),Vector3(1.61,.092,.133),bright)
		for x in [-.55,.55]:
			_box(self,Vector3(x,.423,z+signf(z)*.062),Vector3(.102,.134,.061),rubber)
	_box(self,Vector3(0,.68,1.977),Vector3(.38,.137,.052),cream)
	_box(self,Vector3(0,.835,1.904),Vector3(.22,.029,.071),bright)

func _body_shell(paint: Material) -> void:
	var rings: Array[PackedVector3Array] = []
	var stations: Array[float] = [-1.976,-1.91,-1.77,-.88,-.61,-.12,.39,.79,1.72,1.88,1.965]
	for axle: float in [-1.28,1.22]:
		for i in 13:
			stations.append(axle-.363*cos(i*PI/12.0))
	stations.sort()
	for z in stations:
		var end := smoothstep(1.64,1.98,absf(z))
		var half_width := lerpf(.873,.766,end)
		var roofline := .922-.132*smoothstep(.81,1.99,absf(z))
		var axle_distance := minf(absf(z+1.28),absf(z-1.22))
		var bottom := .332 + sqrt(maxf(0.0,.363*.363-axle_distance*axle_distance))
		rings.append(_ring(z,half_width,bottom,roofline,.092))
	_loft(rings,paint,true)

func _cabin(lining: Material, trim: Material) -> void:
	var upholstery := _material(Color("#48615f"), .86)
	var piping := _material(Color("#c5b897"), .80)
	_box(self, Vector3(0,.421,-.04), Vector3(1.56,.10,1.73), lining)
	for side: float in [-1, 1]:
		_box(self, Vector3(side * .751,.678,-.04), Vector3(.077,.48,1.71), upholstery)
		var x := side * .34
		_box(self, Vector3(x,.444,.026), Vector3(.50,.095,.51), upholstery)
		var back := _box(self, Vector3(x,.69,.245), Vector3(.50,.49,.12), upholstery)
		back.rotation.x = .13
		_box(self, Vector3(x,.98,.268), Vector3(.285,.190,.135), upholstery)
		for edge: float in [-.191, .191]:
			var seam := _box(self, Vector3(x+edge,.698,.179), Vector3(.011,.35,.012), piping)
			seam.rotation.x = .13
	_box(self, Vector3(0,.77,.697), Vector3(1.46,.37,.16), upholstery)
	_box(self, Vector3(0,.887,-.743), Vector3(1.47,.117,.29), lining)
	_box(self, Vector3(-.34,.956,-.649), Vector3(.36,.129,.09), upholstery)
	for x: float in [-.41, -.275]:
		_box(self, Vector3(x,.976,-.594), Vector3(.089,.055,.012), piping)
	var wheel := TorusMesh.new()
	wheel.inner_radius = .135
	wheel.outer_radius = .164
	wheel.rings = 32
	wheel.ring_segments = 8
	var column := MeshInstance3D.new()
	column.mesh = wheel
	column.material_override = lining
	column.position = Vector3(-.34,.97,-.43)
	column.rotation.x = 1.16
	add_child(column)
	for i in 3:
		var angle := float(i) * TAU / 3.0
		var end := column.position + column.basis * Vector3(cos(angle) * .143, 0, sin(angle) * .143)
		_strut(column.position, end, .025, trim)

func _ring(z: float, w: float, bottom: float, top: float, rim: float) -> PackedVector3Array:
	var lower := bottom + minf(.039,(top-bottom)*.22)
	var upper := top - minf(.067,(top-bottom)*.42)
	return PackedVector3Array([Vector3(-w+rim,bottom,z),Vector3(-w,lower,z),
		Vector3(-w,upper,z),Vector3(-w+rim,top-.01,z),Vector3(0,top+.007,z),
		Vector3(w-rim,top-.01,z),Vector3(w,upper,z),Vector3(w,lower,z),Vector3(w-rim,bottom,z)])

func _loft(rings: Array[PackedVector3Array], material: Material, open_cabin := false) -> void:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	skin.set_material(material)
	var count := rings[0].size()
	for row in rings.size()-1:
		var a := rings[row]
		var b := rings[row+1]
		for i in count:
			if open_cabin and i in [3,4] and a[0].z >= -.881 and b[0].z <= .791:
				continue
			var j := (i+1)%count
			for p in [a[i],a[j],b[j],a[i],b[j],b[i]]:
				skin.add_vertex(p)
	for index in [0,rings.size()-1]:
		var rim := rings[index]
		var middle := Vector3.ZERO
		for vertex in rim:
			middle += vertex / count
		for i in count:
			var j := (i+1)%count
			skin.add_vertex(middle)
			skin.add_vertex(rim[j] if index==0 else rim[i])
			skin.add_vertex(rim[i] if index==0 else rim[j])
	skin.generate_normals()
	skin.index()
	var panel := MeshInstance3D.new()
	panel.mesh=skin.commit()
	add_child(panel)

func _strut(a: Vector3, b: Vector3, width: float, surface: Material) -> void:
	var bar := _box(self,(a+b)*.5,Vector3(width,a.distance_to(b),width),surface)
	bar.quaternion=Quaternion(Vector3.UP,(b-a).normalized())

func _round_lamp(center: Vector3,radius: float,depth: float,surface: Material) -> void:
	var glass := CylinderMesh.new()
	glass.radial_segments=24
	glass.rings=0
	glass.top_radius=radius
	glass.bottom_radius=radius
	glass.height=depth
	var light := MeshInstance3D.new()
	light.mesh=glass
	light.material_override=surface
	light.position=center
	light.rotation.x=PI*.5
	add_child(light)

func _wheel(at: Vector3, side: float, turns: bool, rubber: Material, metal: Material) -> void:
	var hub := Node3D.new()
	hub.position = at
	add_child(hub)
	if turns:
		front_wheels.append(hub)
	var roll := Node3D.new()
	hub.add_child(roll)
	rollers.append(roll)
	_disc(roll, Vector3.ZERO, 0.33, 0.24, rubber)
	_disc(roll, Vector3(side * 0.132, 0, 0), 0.234, 0.035, metal)
	_disc(roll, Vector3(side * 0.151, 0, 0), 0.076, 0.021, rubber)
	for spoke in 5:
		var angle := float(spoke) * TAU / 5.0
		var cap := _box(roll, Vector3(side * 0.154, cos(angle) * 0.133, sin(angle) * 0.133),
			Vector3(0.018, 0.12, 0.033), rubber)
		cap.rotation.x = angle

func _disc(parent: Node3D, point: Vector3, radius: float, length: float, surface: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.rings = 0
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	var face := MeshInstance3D.new()
	face.mesh = mesh
	face.material_override = surface
	face.position = point
	face.rotation.z = PI * 0.5
	parent.add_child(face)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, surface: Material) -> void:
	var panel := SurfaceTool.new()
	panel.begin(Mesh.PRIMITIVE_TRIANGLES)
	panel.set_material(surface)
	for vertex: Vector3 in [a, b, c, a, c, d]:
		panel.add_vertex(vertex)
	panel.generate_normals()
	var glass := MeshInstance3D.new()
	glass.mesh = panel.commit()
	add_child(glass)

func _box(parent: Node3D, point: Vector3, dimension: Vector3, surface: Material) -> MeshInstance3D:
	var cube := BoxMesh.new()
	cube.size = dimension
	var part := MeshInstance3D.new()
	part.mesh = cube
	part.material_override = surface
	part.position = point
	parent.add_child(part)
	return part

func _material(tint: Color, roughness: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = roughness
	return surface
