extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Gondola := preload("res://games/princess/estate_gondola.gd")
const Plan := Gondola.Plan
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const MeadowRing := preload("res://games/princess/assets/atlas_frontier_meadow_ring.glb")
const Basalt := preload("res://games/princess/assets/atlas_frontier_basalt.glb")
const Lavender := preload("res://games/princess/assets/atlas_frontier_lavender.glb")
const Palm := preload("res://games/princess/assets/atlas_frontier_oasis_palm.glb")
const Steam := preload("res://games/princess/assets/estate_frontier_steam.gdshader")
const Shelter := preload("res://games/princess/assets/atlas_wetlands_pavilion.glb")
const Spring := preload("res://games/princess/assets/atlas_wetlands_spring.glb")
const Cottage := preload("res://games/princess/assets/atlas_country_farmhouse.glb")
const Shed := preload("res://games/princess/assets/atlas_country_open_shed.glb")
const Rock := preload("res://games/princess/assets/lakeside_limestone.glb")
const Maple := preload("res://games/defense/assets/models/maple.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const SaltArch := preload("res://games/princess/assets/atlas_coast_sea_arch.glb")
const Surf := preload("res://games/princess/assets/estate_coast_surf.gdshader")
const SaltWindmill := preload("res://games/princess/assets/atlas_woodland_windmill.glb")
const SaltWindmillSails := preload("res://games/princess/assets/atlas_woodland_windmill_sails.glb")
const SaltFall := preload("res://games/princess/assets/estate_spring_fall.gdshader")
const FIRST := 91
const END := 101
static var _pins := _places()


static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id in range(FIRST,END): result[Atlas.source_point(id).name] = Atlas.position_of(id)
	var final := Gondola.station(1)
	result[Gondola.NAMES[1]] = Vector2(final.x,final.z)
	return result

static func pins() -> Dictionary:
	return _pins

static func name_at(at: Vector2) -> String:
	var closest := 70.0*70.0
	var name := ""
	for title: String in _pins:
		var distance := at.distance_squared_to(_pins[title])
		if distance>=closest: continue
		closest = distance
		name = title
	return name

static func routes() -> Array[Array]:
	var result: Array[Array] = [_trace(Plan.data.stone_span)]
	for spec: Array in Plan.data.routes: result.append(_trace(spec[2]))
	return result

static func _trace(grade: Array) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for row: Array in grade: result.append(pixel(row[0],row[1]))
	return result

static func tended(at: Vector2) -> bool:
	var coordinate := Atlas.to_pixel(at)
	if coordinate.y<779.0 or coordinate.x<500.0: return false
	for title: String in _pins:
		if at.distance_squared_to(_pins[title])<48.0*48.0: return true
	return false

static func build(world) -> void:
	var frontier := Node3D.new()
	frontier.name = "AtlasSouthernFrontier"
	world.outside.add_child(frontier)
	var sand := Atlas.position_of(98)
	var beach := Atlas.position_of(95)
	var springs := Atlas.position_of(91)
	var gorge := Atlas.position_of(96)
	var lavender := Atlas.position_of(94)
	world.stream.ground_material.set_shader_parameter("frontier_dunes",Vector4(sand.x,sand.y,187.0,112.0))
	world.stream.ground_material.set_shader_parameter("frontier_basalt",Vector4(beach.x,beach.y,142.0,91.0))
	world.stream.ground_material.set_shader_parameter("frontier_foothills",Vector4(springs.x+425.0,springs.y+106.0,620.0,175.0))
	world.stream.ground_material.set_shader_parameter("frontier_gorge",Vector4(gorge.x,gorge.y,101.0,140.0))
	world.stream.ground_material.set_shader_parameter("frontier_meadow",Vector4(lavender.x,lavender.y,138.0,91.0))
	for id in range(FIRST,END):
		var root := Node3D.new()
		root.name = "Frontier%d" % id
		frontier.add_child(root)
		var at := Atlas.position_of(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 71999+id*237
		match id:
			91: _hot_springs(world,root,at)
			92:
				_stone_forest(world,root,at,rng)
				_house(world,root,Shed,at+Vector2(-13.2,7.9),.61,.82,"WindStoneWaystation")
			93:
				_meadow(world,root,at,rng)
				_house(world,root,Cottage,at+Vector2(-8.2,-13.2),-.48,.85,"RingTrailCottage")
			94:
				for i in 3: _lavender(world,root,at+Vector2((i-1)*36.0,15.2-(i-1)*9.6),rng,"LavenderRows%d" % i)
				_house(world,root,Shed,at+Vector2(6.42,16.8),1.78,1.06,"LavenderDryingShed")
			95: _black_beach(world,root,at,rng)
			96:
				var outlook := pixel(512,895)
				world.Landmark.place(root,Oak,world.ground(outlook),.19,1.05)
			97:
				_saltworks(world,root,at,rng)
				_salt_windmill(world,root,at+Vector2(10.0,5.0))
			98: _oasis(world,root,at,rng)
			99:
				_house(world,root,Shelter,at+Vector2(-5.8,9.4),-.58,1.30,"FrontierWeatherShelter")
				_lavender(world,root,at+Vector2(7.2,-12.6),rng,"WaystationWildLavender",46)
			100:
				Gondola.build(world,root)
				var island := Gondola.station(1)
				var beach_path := Vector2(island.x,island.z)+Vector2(15.1,-9.6)
				_house(world,root,Shed,beach_path,1.18,.83,"IslandLookoutShelter")
				_garden(world,root,beach_path,rng,27.0)
		var post := _marker(world,at,id)
		world.Landmark.place(root,Uplands.Mark,world.ground(post),.34,.77)
		world._placard(root,Atlas.source_point(id).name,world.ground(post)+Vector3.UP*2.31,Color("f9e5bd"),56.0)
		if id!=96 and Atlas.water_kind(post)==Atlas.WATER_NONE: world._place_lantern(post+Vector2(.99,-1.43),false)
		var green := id in [91,92,93,94,96,99]
		_garden(world,root,at,rng,48.0 if green else 25.0,510 if green else 165)

static func _marker(world,at: Vector2,id: int) -> Vector2:
	if id==96: return pixel(510,898)
	for i in 10:
		var post := at+Vector2(-3.52,5.26).rotated(i*.628)
		if Atlas.water_kind(post)==Atlas.WATER_NONE and Atlas.road_at(post)<.38 and world.Geo.floor_normal(post).y>.80:
			return post
	return at+Vector2(-5.1,5.7)

static func _house(world,root: Node3D,asset: PackedScene,at: Vector2,yaw: float,scale: float,title: String) -> void:
	var base: Vector3 = world.ground(at)
	var cabin: Node3D = world.Landmark.place(root,asset,base-Vector3.UP*.13,yaw,scale)
	cabin.name = title
	world.lighting.bind_windows(cabin)
	if asset==Cottage:
		world.solid(cabin,Vector3(0,1.60,0),Vector3(5.0,3.25,3.26))
	elif asset==Shelter:
		for x: float in [-2.43,2.43]:
			for z: float in [-1.94,1.94]: world.solid(cabin,Vector3(x,1.6,z),Vector3(.49,3.25,.49))

static func _hot_springs(world,root: Node3D,at: Vector2) -> void:
	var steam := ShaderMaterial.new()
	steam.shader = Steam
	world.lighting.water_materials.append(steam)
	for i in 2:
		var pool: Array = Plan.data.springs[i]
		var center := pixel(pool[0],pool[1])
		for n in 6:
			var cloud := MeshInstance3D.new()
			var mist := QuadMesh.new()
			mist.size = Vector2(9.7+n*.39,3.2+float(i)*.84)
			cloud.name = "RisingSpringMist"
			cloud.mesh = mist
			cloud.material_override = steam
			cloud.rotation.y = n*1.606
			cloud.position = Vector3(center.x+cos(float(n))*6.4,pool[4]+1.4,center.y+sin(float(n))*5.1)
			cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cloud.visibility_range_end = 117.0
			root.add_child(cloud,true)
		var rocks: Array[Transform3D] = []
		for n in 40:
			var angle := float(n)*TAU/40.0
			var reach := Vector2(pool[2],pool[3])*Atlas.METRES_PER_PIXEL*1.02
			var shore := center+Vector2.from_angle(angle)*reach
			if Atlas.road_at(shore)>.20 or (i==0 and absf(sin(angle))<.35 and cos(angle)<0.0): continue
			var scale := Vector3(.48+sin(angle*7.0)*.13,.31+cos(angle*11.0)*.10,.38)
			rocks.append(Transform3D(Basis(Vector3.UP,-angle).scaled(scale),world.ground(shore)-Vector3.UP*.10))
		Kit._batch(world,root,Rock,"SpringBankStones%d" % i,rocks,186.0)
	var spring := at+Vector2(7.9,8.1)
	var source: Node3D = world.Landmark.place(root,Spring,world.ground(spring),1.29,1.18)
	source.name = "TerraceSpringSource"
	_house(world,root,Cottage,at+Vector2(-6.6,-11.1),.46,1.02,"MapleSpringHouse")
	for off: Vector2 in [Vector2(9.2,-10.5),Vector2(-10.7,11.3),Vector2(18.7,-3.6),Vector2(-2.2,18.8)]:
		var p := at+off
		world.Landmark.place(root,Maple,world.ground(p),.23+off.x*.089,.73)

static func _stone_forest(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var stones: Array[Transform3D] = []
	for i in 66:
		var p := at+Vector2.from_angle(rng.randf_range(0.0,TAU))*rng.randf_range(10.3,58.0)*Vector2(1.27,.80)
		if Atlas.road_at(p)>.10 or world.Geo.floor_normal(p).y<.72: continue
		var base: Vector3 = world.ground(p)
		var xz := rng.randf_range(1.07,3.16)
		var y := rng.randf_range(1.83,6.40)
		stones.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(xz,y,xz)),base-Vector3.UP*.46))
	Kit._batch(world,root,Basalt,"WindCutStoneForest",stones,438.0)
	var grid := root.get_node_or_null("WindCutStoneForest") as MultiMeshInstance3D
	if grid!=null: grid.material_override = Uplands._weathered_stone(Color("aab19b"),.58)

static func _meadow(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var p := at+Vector2(33.5,-11.74)
	var base: Vector3 = world.ground(p)
	var hoop: Node3D = world.Landmark.place(root,MeadowRing,base-Vector3.UP*1.32,-1.61,1.39)
	hoop.name = "MeadowStoneRing"
	for part: MeshInstance3D in hoop.find_children("*","MeshInstance3D",true,false):
		part.material_override = Uplands._weathered_stone(Color("9da092"),.51)
		part.create_trimesh_collision()
	_garden(world,root,p+Vector2(-8.0,2.04),rng,35.0)
	world.Landmark.place(root,Oak,world.ground(at+Vector2(-7.2,8.3)),.41,1.1)

static func _lavender(world,root: Node3D,center: Vector2,rng: RandomNumberGenerator,title: String,count := 130) -> void:
	var stems: Array[Transform3D] = []
	for i in count:
		var column := float(i%18)-8.5
		var row := floorf(float(i)/18.0)-3.7
		var offset := Vector2(column*1.68,row*2.52+sin(column*.28)*1.43).rotated(-.32)
		var p := center+offset+Vector2(rng.randf_range(-.79,.79),rng.randf_range(-.56,.59))
		if Atlas.water_kind(p)!=Atlas.WATER_NONE or Atlas.road_at(p)>.22 or world.Geo.floor_normal(p).y<.69: continue
		var scale := rng.randf_range(.75,1.30)
		stems.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*scale),world.ground(p)))
	Kit._batch(world,root,Lavender,title,stems,144.0)
	var patch := root.get_node_or_null(NodePath(title)) as MultiMeshInstance3D
	if patch!=null: patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _black_beach(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var shore_path: Array[Vector2] = [at+Vector2(20,24),at+Vector2(27,18),at+Vector2(39,9),
		at+Vector2(52,0),at+Vector2(68,-12)]
	var distant_arch_at := at+Vector2(89,-6)
	var arch_sightline: Array[Vector2] = [at+Vector2(24,24),distant_arch_at]
	var reefs: Array[Transform3D] = []
	for i in 130:
		var p := at+Vector2(rng.randf_range(-22.8,58.26),rng.randf_range(-16.97,37.5))
		if Atlas.road_at(p)>.18 or is_finite(Atlas.deck_at(p,2.88)) or _beach_path_distance(p,shore_path)<5.2 or _beach_path_distance(p,arch_sightline)<5.5: continue
		var y: Vector3 = world.ground(p)
		if y.y < -1.27 or y.y>6.4: continue
		var s := rng.randf_range(.24,1.68)
		var form := Vector3(s,rng.randf_range(.42,1.68)*s,s)
		reefs.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(form),y-Vector3.UP*.18))
	Kit._batch(world,root,Basalt,"BlackStoneTidalReefs",reefs,215.0)
	_beach_path(world,root,shore_path)
	_house(world,root,Shed,at+Vector2(35,0),.68,.78,"BasaltCoveShed")
	_garden(world,root,at+Vector2(20,8),rng,21.0,130)
	var distant_arch: Node3D = world.Landmark.place(root,Uplands.RockArch,world.ground(distant_arch_at)-Vector3.UP*.18,1.84,2.0)
	distant_arch.name = "BlackBeachFarSeaArch"
	for detail: MeshInstance3D in distant_arch.find_children("*","MeshInstance3D",true,false):
		detail.material_override = Uplands._weathered_stone(Color("666e70"),.48)
		if detail.mesh!=null and detail.mesh.get_surface_count()>0: detail.create_trimesh_collision()
	for foam: Vector2 in [Vector2(14,43),Vector2(30,34),Vector2(45,23)]:
		_beach_wash(root,at+foam,Vector2(18.0,3.6),.74)

static func _beach_path_distance(point: Vector2,route: Array[Vector2]) -> float:
	var closest := INF
	for index in range(1,route.size()):
		var first := route[index-1]
		var span := route[index]-first
		var along := clampf((point-first).dot(span)/maxf(span.length_squared(),.001),0.0,1.0)
		closest = minf(closest,point.distance_to(first+span*along))
	return closest

static func _beach_path(world,root: Node3D,route: Array[Vector2]) -> void:
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(1,route.size()):
		var first := route[index-1]
		var last := route[index]
		var direction := first.direction_to(last)
		var side := direction.orthogonal()*1.30
		var steps := maxi(1,ceili(first.distance_to(last)/1.25))
		for step in steps:
			var a := first.lerp(last,float(step)/steps)
			var b := first.lerp(last,float(step+1)/steps)
			var left_a: Vector3 = world.ground(a+side)+Vector3.UP*.095
			var right_a: Vector3 = world.ground(a-side)+Vector3.UP*.095
			var left_b: Vector3 = world.ground(b+side)+Vector3.UP*.095
			var right_b: Vector3 = world.ground(b-side)+Vector3.UP*.095
			for vertex: Vector3 in [left_a,left_b,right_a,right_a,left_b,right_b]:
				mesh_builder.add_vertex(vertex)
	mesh_builder.generate_normals()
	var path := MeshInstance3D.new()
	path.name = "BlackBasaltCoastTrail"
	path.mesh = mesh_builder.commit()
	path.material_override = Uplands._weathered_stone(Color("343b3e"),.68)
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(path)
	path.create_trimesh_collision()

static func _beach_wash(root: Node3D,at: Vector2,extent: Vector2,angle: float) -> void:
	if Atlas.water_kind(at)==Atlas.WATER_NONE: return
	var surf := MeshInstance3D.new()
	surf.name = "BlackBeachBreakingSurf"
	var plane := PlaneMesh.new()
	plane.size = extent
	surf.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = Surf
	surf.material_override = paint
	surf.position = Vector3(at.x,Atlas.water_level(at)+.046,at.y)
	surf.rotation.y = angle
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surf.visibility_range_end = 260.0
	root.add_child(surf)

static func _saltworks(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var rows: Array[Transform3D] = []
	var heaps: Array[Transform3D] = []
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("c9bea8")
	rim_mat.roughness = .88
	var pan_colors := [Color("65b5c5"),Color("cf8ead"),Color("69b7bd"),Color("c983a0")]
	var pan_index := 0
	for row: Array in Plan.data.salt_pans:
		var center := pixel(row[0],row[1])
		var extent := Vector2(row[2],row[3])*Atlas.METRES_PER_PIXEL
		var pan := MeshInstance3D.new()
		pan.name = "ShallowSaltPan%02d" % pan_index
		var pan_mesh := PlaneMesh.new()
		pan_mesh.size = extent*.94
		pan_mesh.subdivide_width = 12
		pan_mesh.subdivide_depth = 12
		var pan_arrays := pan_mesh.get_mesh_arrays()
		var pan_vertices: PackedVector3Array = pan_arrays[Mesh.ARRAY_VERTEX]
		var pan_ground: Vector3 = world.ground(center)
		for vertex_index in pan_vertices.size():
			var vertex := pan_vertices[vertex_index]
			var sample: Vector3 = world.ground(center+Vector2(vertex.x,vertex.z))
			vertex.y = sample.y-pan_ground.y+.08
			pan_vertices[vertex_index] = vertex
		pan_arrays[Mesh.ARRAY_VERTEX] = pan_vertices
		var draped_mesh := ArrayMesh.new()
		draped_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,pan_arrays)
		pan.mesh = draped_mesh
		var pan_material := StandardMaterial3D.new()
		pan_material.albedo_color = pan_colors[pan_index%pan_colors.size()]
		pan_material.roughness = .27
		pan_material.metallic = .035
		pan_material.emission_enabled = true
		pan_material.emission = pan_colors[pan_index%pan_colors.size()].darkened(.50)
		pan_material.emission_energy_multiplier = .16
		pan.material_override = pan_material
		pan.position = Vector3(center.x,maxf(pan_ground.y,float(row[4]))+.045,center.y)
		pan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pan)
		var rim := Node3D.new()
		rim.name = "SaltPanStoneFrame%02d" % pan_index
		rim.position = Vector3(center.x,pan.position.y+.20,center.y)
		root.add_child(rim)
		var long_edge := BoxMesh.new()
		long_edge.size = Vector3(extent.x*.94,.34,.28)
		var short_edge := BoxMesh.new()
		short_edge.size = Vector3(.28,.34,extent.y*.94)
		for side: float in [-1.0,1.0]:
			var horizontal := MeshInstance3D.new()
			horizontal.mesh = long_edge
			horizontal.material_override = rim_mat
			horizontal.position.z = side*extent.y*.47
			rim.add_child(horizontal)
			var vertical := MeshInstance3D.new()
			vertical.mesh = short_edge
			vertical.material_override = rim_mat
			vertical.position.x = side*extent.x*.47
			rim.add_child(vertical)
		pan_index += 1
		for side: float in [-1.0,1.0]:
			for n in 9:
				var f := lerpf(-1.0,1.0,float(n)/8.0)
				for outline: Vector2 in [Vector2(f,side),Vector2(side,f)]:
					var boundary := center+outline*extent*1.05
					if Atlas.road_at(boundary)>.35: continue
					var base: Vector3 = world.ground(boundary)
					rows.append(Transform3D(Basis(Vector3.UP,side*.35).scaled(Vector3(.42,.23,.43)),base-Vector3.UP*.10))
		for corner: Vector2 in [Vector2(-.93,.82),Vector2(.81,-.81)]:
			var position := center+corner*extent
			var base: Vector3 = world.ground(position)
			base.y = maxf(base.y,row[4]-.31)
			heaps.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(.74,.96,.72)),base))
	Kit._batch(world,root,Rock,"SaltPansStoneRims",rows,230.0)
	Kit._batch(world,root,Rock,"EvaporatedSaltHeaps",heaps,209.0)
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("e8dfd8")
	snow.roughness = .84
	(root.get_node("EvaporatedSaltHeaps") as MultiMeshInstance3D).material_override = snow
	_house(world,root,Shed,at+Vector2(-24.0,12.0),-2.15,.93,"SaltHarvestShed")
	_ground_ribbon(world,root,"SaltworksDirtTrack",[at+Vector2(-10.0,-40.0),at+Vector2(-11.0,-23.0),at+Vector2(-18.0,-6.0),at+Vector2(-24.0,12.0)],3.2,Color("827058"))
	var cliff := at+Vector2(13.0,20.0)
	var arch: Node3D = world.Landmark.place(root,SaltArch,world.ground(cliff)+Vector3.UP*.22,0.0,.68)
	arch.name = "SaltworksSeaCliffArch"
	var palette := [Color("a5a18f"),Color("c0b495"),Color("b0a281"),Color("9a9b8e"),Color("888c85"),Color("b3ab91")]
	for part: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		for surface_index in part.mesh.get_surface_count():
			part.set_surface_override_material(surface_index,Uplands._weathered_stone(palette[surface_index%palette.size()],.38))
	_salt_arch_fall(world,root,cliff)

static func _salt_windmill(world,root: Node3D,site: Vector2) -> void:
	var base: Vector3 = world.ground(site)
	if Atlas.water_kind(site)!=Atlas.WATER_NONE and base.y<Atlas.water_level(site)-.25:
		for radius_step in range(1,19):
			var found := false
			for spoke in 24:
				var candidate := site+Vector2.from_angle(TAU*float(spoke)/24.0)*float(radius_step)*2.0
				var floor_point: Vector3 = world.ground(candidate)
				if Atlas.water_kind(candidate)!=Atlas.WATER_NONE and floor_point.y<Atlas.water_level(candidate)-.25: continue
				site = candidate
				base = floor_point
				found = true
				break
			if found: break
	var tower: Node3D = world.Landmark.place(root,SaltWindmill,base,-.45,1.02)
	tower.name = "SaltworksWindmill"
	world._finish_stone(tower)
	world.lighting.bind_windows(tower)
	var axle := Node3D.new()
	axle.name = "SaltworksWindmillAxle"
	axle.position = Vector3(0,5.16,2.84)
	tower.add_child(axle)
	var sails: Node3D = world.Landmark.place(axle,SaltWindmillSails,Vector3.ZERO)
	sails.name = "SaltworksWindmillSails"
	sails.rotation.z = .29

static func _ground_ribbon(world,root: Node3D,title: String,points: Array[Vector2],width: float,color: Color) -> void:
	var centers := PackedVector2Array()
	for segment in range(1,points.size()):
		var first := points[segment-1]
		var last := points[segment]
		var distance := first.distance_to(last)
		var steps := maxi(1,ceili(distance/1.5))
		for index in steps:
			centers.append(first.lerp(last,float(index)/float(steps)))
	centers.append(points.back())
	var mesh_builder := SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(centers.size()-1):
		var first := centers[index]
		var last := centers[index+1]
		var tangent := first.direction_to(last)
		var side := tangent.orthogonal()*width*.5
		var left_first := first+side
		var right_first := first-side
		var left_last := last+side
		var right_last := last-side
		var a: Vector3 = world.ground(left_first)+Vector3.UP*.035
		var b: Vector3 = world.ground(left_last)+Vector3.UP*.035
		var c: Vector3 = world.ground(right_first)+Vector3.UP*.035
		var d: Vector3 = world.ground(right_last)+Vector3.UP*.035
		mesh_builder.add_vertex(a)
		mesh_builder.add_vertex(b)
		mesh_builder.add_vertex(c)
		mesh_builder.add_vertex(c)
		mesh_builder.add_vertex(b)
		mesh_builder.add_vertex(d)
	mesh_builder.generate_normals()
	var ribbon := MeshInstance3D.new()
	ribbon.name = title
	ribbon.mesh = mesh_builder.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .96
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ribbon.material_override = material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon)

static func _salt_arch_fall(world,root: Node3D,site: Vector2) -> void:
	var water_site := site+Vector2(10.0,9.0)
	if Atlas.water_kind(water_site)==Atlas.WATER_NONE:
		var closest := INF
		for radius_step in range(1,20):
			for spoke in 24:
				var candidate := site+Vector2.from_angle(TAU*float(spoke)/24.0)*float(radius_step)*2.0
				if Atlas.water_kind(candidate)==Atlas.WATER_NONE: continue
				var distance := candidate.distance_squared_to(site)
				if distance>=closest: continue
				closest = distance
				water_site = candidate
			if closest<INF: break
		if closest==INF: return
	var bottom := Atlas.water_level(water_site)+.08
	var top := maxf(world.ground(site).y+7.8,bottom+5.0)
	var curtain := MeshInstance3D.new()
	curtain.name = "SaltCliffWaterfall"
	var sheet := QuadMesh.new()
	sheet.size = Vector2(6.2,top-bottom)
	curtain.mesh = sheet
	var material := ShaderMaterial.new()
	material.shader = SaltFall
	curtain.material_override = material
	curtain.position = Vector3((site.x+water_site.x)*.5,(top+bottom)*.5,(site.y+water_site.y)*.5)
	curtain.rotation.y = 2.66
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.visibility_range_end = 300.0
	root.add_child(curtain)

static func _oasis(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var trees: Array[Transform3D] = []
	var pool: Array = Plan.data.springs[2]
	var center := pixel(pool[0],pool[1])
	for i in 27:
		var a := float(i)*2.39996
		var p := center+Vector2.from_angle(a)*rng.randf_range(15.3,31.0)*Vector2(1.26,.87)
		if Atlas.road_at(p)>.18 or Atlas.water_kind(p)!=Atlas.WATER_NONE: continue
		var scale := rng.randf_range(.76,1.54)
		trees.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*scale),world.ground(p)))
	Kit._batch(world,root,Palm,"OasisDatePalms",trees,320.0)
	_house(world,root,Shed,at+Vector2(-4.13,10.36),2.66,1.16,"OasisCanopy")
	_garden(world,root,center,rng,39.0)

static func _garden(world,root: Node3D,center: Vector2,rng: RandomNumberGenerator,reach: float,count := 236) -> void:
	var bouquets: Array[Transform3D] = []
	var turf: Array[Transform3D] = []
	for i in count:
		var yaw := rng.randf_range(0.0,TAU)
		var at := center+Vector2.from_angle(yaw)*sqrt(rng.randf())*reach
		if Atlas.road_at(at)>.37 or Atlas.water_kind(at)!=Atlas.WATER_NONE or is_finite(Atlas.deck_at(at,1.1)): continue
		var normal: Vector3 = world.Geo.floor_normal(at)
		if normal.y<.74: continue
		var basis := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,yaw)
		var pose := Transform3D(basis.scaled(Vector3.ONE*rng.randf_range(.74,1.77)),world.ground(at))
		if i%5==0: bouquets.append(pose)
		else: turf.append(pose)
	world.Field.batch(root,world.Field.Model.GRASS,turf,1,151.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,bouquets,0,147.0)
