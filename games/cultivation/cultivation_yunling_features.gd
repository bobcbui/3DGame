extends RefCounted
## Small surface features follow the terrain survey and stream cross sections.
const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const FLIGHTS := [[0,2,.26,5],[0,4,.11,7],[1,1,.12,8],[1,3,.22,6],[1,5,.20,6],[2,1,.23,6],[3,4,.18,7],[4,5,.18,8]]
const SHALE := [Color(.33,.37,.31),Color(.24,.29,.24),Color(.35,.34,.25),Color(.27,.32,.31)]

static func _instance(parent: Node3D, label: String, mesh: ArrayMesh, paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = paint
	parent.add_child(part)
	return part

static func _join_rings(tool: SurfaceTool, lower: int, sides: int) -> void:
	for i in sides:
		var a := lower+i
		var b := lower+(i+1)%sides
		for index: int in [a,b,b+sides,a,b+sides,a+sides]: tool.add_index(index)

static func _cap(tool: SurfaceTool, ring: int, sides: int) -> void:
	for i in sides:
		for index: int in [ring+i,ring+(i+1)%sides,ring+sides]: tool.add_index(index)

static func _ground_vertex(point: Vector2, offset: float) -> Vector3:
	return Vector3(point.x,Geo.floor_at(point)+offset,point.y)

static func trail_stones(parent: Node3D, material: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51023
	for flight in FLIGHTS.size():
		var run: Array = FLIGHTS[flight]
		var path := Geo.trails[int(run[0])]
		var a := path[int(run[1])]
		var b := path[int(run[1])+1]
		var axis := a.direction_to(b)
		var across := Vector2(axis.y,-axis.x)
		var at := a.lerp(b,run[2])
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := 0
		for step in int(run[3]):
			var split := rng.randf_range(-.31,.30)
			var low := rng.randf_range(-1.11,-.69)
			var high := rng.randf_range(.69,1.11)
			var spans := [Vector2(low,split-.045),Vector2(split+.032,high)] if step%3 != 1 else [Vector2(low+.12,high-.16)]
			for span: Vector2 in spans:
				var depth := rng.randf_range(.20,.34)
				var skew := rng.randf_range(-.12,.12)
				var nick := rng.randf_range(.08,.19)
				var tone: Color = SHALE[rng.randi_range(0,SHALE.size()-1)]
				var half := (span.y-span.x)*.5
				var center := at+across*(span.x+half)
				var rim := [Vector2(-half+.09,-depth),Vector2(half-nick,-depth-.03),Vector2(half,-depth*.5),
					Vector2(half,depth*.45),Vector2(half-.10,depth),Vector2(-half+nick,depth+.03),
					Vector2(-half-.035,depth*.4),Vector2(-half,-depth*.55)]
				for band: Vector3 in [Vector3(1.03,-.13,.18),Vector3(1,.004,.18),Vector3(.89,.035,.64)]:
					for v: Vector2 in rim:
						var p := center+across*v.x*band.x+axis*(v.y*band.x+skew*v.x)
						tool.set_color(tone.darkened(.18) if band.y<0 else tone)
						tool.set_uv(Vector2(band.z,.5))
						tool.add_vertex(_ground_vertex(p,band.y))
				tool.set_color(tone)
				tool.set_uv(Vector2(1,.5))
				tool.add_vertex(_ground_vertex(center,.055))
				_join_rings(tool,base,8)
				_join_rings(tool,base+8,8)
				_cap(tool,base+16,8)
				base += 25
			at += axis*rng.randf_range(.71,1.08)
		tool.generate_normals()
		_instance(parent,"TrailTreads_%d"%flight,tool.commit(),material)

static func summit_shelf(parent: Node3D, label: String, center: Vector2, radii: Vector2, tilt: float, paint: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7602 if tilt<0 else 7603
	var rim := PackedVector2Array()
	for i in 24:
		var angle := TAU*i/24.0
		var offset := Vector2.from_angle(angle)*radii*(1+.12*sin(3*angle+tilt)+rng.randf_range(-.055,.055))
		rim.append(Vector2(offset.x+offset.y*tilt,offset.y))
	var bands := [Vector2(.87,-1.3),Vector2(1,-.04),Vector2(.94,.18),Vector2(.78,.27),Vector2(.32,.31)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in bands.size():
		var band: Vector2 = bands[k]
		for i in rim.size():
			tool.add_vertex(_ground_vertex(center+rim[i]*band.x,band.y+.07*sin(3*TAU*i/24.0+k*.22)))
		if k>0: _join_rings(tool,(k-1)*24,24)
	tool.add_vertex(_ground_vertex(center,.34))
	_cap(tool,96,24)
	tool.generate_normals()
	var shelf := _instance(parent,label,tool.commit(),paint)
	shelf.create_trimesh_collision()

static func cloudfall_rows() -> Array:
	var rows := []
	for z in range(-227,-195):
		rows.append([8+2.8*sin((-196-z)*.115),z,22.65+.12*(-196-z),2.7*smoothstep(-229,-222,z)])
	rows.append_array([[8,-195.4,22.55,2.85],[8,-194.55,21.7,3.1],[8,-193.6,18,3.3],
		[8,-192.8,12,3.55],[8,-192,5,3.8],[8,-191.4,-1.9,4.2],[8,-190.8,-2.23,4.6]])
	return rows

static func watercourse(parent: Node3D, label: String, rows: Array, paint: Material, stream: bool) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var travel := 0.0
	var previous := Vector3.ZERO
	for j in rows.size():
		var row: Array = rows[j]
		var center := Vector3(row[0],row[2],row[1])
		var width := float(row[3])
		if j>0: travel += center.distance_to(previous)*((width+float(rows[j-1][3]))*.5 if stream else 1.0)
		previous = center
		var z := center.z
		var h := center.y
		var cloud := label=="CloudfallRibbon"
		var spring := label=="SectSpringFalls"
		var fall := (1.0-smoothstep(17,22.4,h))*smoothstep(-195.7,-193.8,z) if cloud else 0.0
		if spring: fall = (1.0-smoothstep(59.7,65.7,h))*.65
		for k in 13:
			var t := k/6.0-1.0
			var bend := fall*(.32*sin(h*.28)+.24*sin(h*.53+t*4))
			var edge := fall*t*width*.13*sin(h*.32+t*2)
			var lip := .88*t*width*(1.0-smoothstep(-198,-194,z)) if label=="SnowmeltBrook" or spring else 0.0
			var strand := (.22 if cloud else .18*fall)*cos(t*7)
			tool.set_uv(Vector2((t+1)*.5,1.0-travel/6.0))
			tool.add_vertex(center+Vector3(t*width+bend+edge,.05*cos(t*10),lip+strand+.35*fall*sin(t*8+h*.17)))
			if j>0 and k<12:
				var a := (j-1)*13+k
				for index: int in [a,a+1,a+14,a,a+14,a+13]: tool.add_index(index)
	tool.generate_normals()
	var water := _instance(parent,label,tool.commit(),paint)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return water
