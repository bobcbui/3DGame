extends RefCounted
## The lake depth survey samples the same grid as the visible terrain.

const Geo := preload("res://games/princess/estate_survey.gd")
const Field := preload("res://games/princess/estate_field.gd")
const Landmark := preload("res://games/princess/estate_landmark.gd")
const Bridge := preload("res://games/princess/assets/lakeside_ashlar_bridge.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Limestone := preload("res://games/princess/assets/lakeside_limestone.glb")
const ShoreGate := preload("res://games/princess/assets/lakeside_shore_gate.glb")
const DEPTH_ORIGIN := Vector2(-352,48)
const DEPTH_EXTENT := Vector2(704,400)
const OVERLOOK_PATH := [Vector2(-45,41),Vector2(-52,48),Vector2(-63,50),Geo.LAKE_OVERLOOK]
const COVE_PATH := [Vector2(-29,55),Vector2(-32,63),Vector2(-28,68),Geo.LAKE_COVE]
const GATE_SITE := Vector2(-57,49)
static var _survey: ImageTexture
static var _yunlan_bed: ImageTexture
static var _headland_route := Geo.route_points(Geo.HEADLAND_GRADE)
static var _island_route := Geo.route_points(Geo.ISLAND_GRADE)
static var _dock_route := Geo.route_points(Geo.Harbor.island_approach)

static func bind_water(material: ShaderMaterial) -> void:
	if _survey == null:
		var size := Vector2i(DEPTH_EXTENT / Geo.CELL) + Vector2i.ONE
		var depths := PackedFloat32Array()
		depths.resize(size.x*size.y)
		for z in size.y:
			for x in size.x:
				var point := DEPTH_ORIGIN + Vector2(x,z)*Geo.CELL
				depths[z*size.x+x] = Geo.LAKE_LEVEL - Geo.elevation(point)
		_survey = ImageTexture.create_from_image(Image.create_from_data(size.x,size.y,false,Image.FORMAT_RF,depths.to_byte_array()))
	material.set_shader_parameter(&"lake_depth",_survey)
	material.set_shader_parameter(&"lake_origin",DEPTH_ORIGIN)
	material.set_shader_parameter(&"lake_extent",DEPTH_EXTENT)
	# The main lake grid is 4 m. Keep the island's 25 cm shelf and small
	# inlets at their native resolution, using the same vertices as the shore.
	var island := Geo.yunlan_terrain()
	if _yunlan_bed == null:
		var size := island.STRIDE
		_yunlan_bed = ImageTexture.create_from_image(Image.create_from_data(
			size,size,false,Image.FORMAT_RF,island.height_bytes()))
	material.set_shader_parameter(&"yunlan_bed",_yunlan_bed)
	material.set_shader_parameter(&"yunlan_grid",Vector4(Geo.YUNLAN_CENTER.x,Geo.YUNLAN_CENTER.y,
		island.HALF,island.sea_level))
	material.set_shader_parameter(&"yunlan_max_depth",island.sea_level-island.SEABED)
	Geo.Atlas.bind_water_field(material)

static func build(world) -> void:
	var parent := Node3D.new()
	parent.name = "LakefrontVista"
	world.outside.add_child(parent)
	var west: Vector3 = world.ground(Geo.LAKE_BRIDGE_WEST)
	var east: Vector3 = world.ground(Geo.LAKE_BRIDGE_EAST)
	var span := east-west
	var along := span.normalized()
	var width := along.cross(Vector3.UP).normalized()
	var deck := Node3D.new()
	deck.name = "LakeViaduct"
	deck.position = (west+east)*.5+Vector3.UP*.05
	deck.basis = Basis(along,width.cross(along),width)
	parent.add_child(deck)
	var span_length := span.length()
	var bridge := Landmark.place(deck,Bridge,Vector3.DOWN*.035)
	bridge.scale.x = span_length/35.0
	world.solid(deck,Vector3.DOWN*.14,Vector3(span_length,.28,5.47))
	for side: float in [-1.0,1.0]:
		world.solid(deck,Vector3(0,.46,side*2.65),Vector3(span_length,.92,.20))
	for offset: Vector2 in [Vector2(-12,-2.35),Vector2(0,2.35),Vector2(12,-2.35)]:
		var lantern: Vector3 = deck.to_global(Vector3(offset.x,0,offset.y))
		world._place_lantern(Vector2(lantern.x,lantern.z),false,lantern.y)
	world._path(_headland_route,3.6,"请给通往城堡的步道留出空间",Color("#bcad8d"))
	world._path(_island_route,3.9,"请给城堡的进门步道留出空间",Color("#b7ae9c"))
	for at: Vector2 in [Vector2(-170,102),Vector2(-147,167),Vector2(-132,173),Vector2(-133,184),Vector2(-123,184)]:
		world._place_lantern(at)
	world._placard(parent,"湖心岛步行区 · 请在桥头停车、下马",world.ground(Vector2(-178.0,104.0))+Vector3.UP*2.1,Color("fff0c9"),21)
	world._path(OVERLOOK_PATH,1.95,"湖景台步道需要留出通行空间",Color("#c3a67d"))
	world._path(COVE_PATH,1.8,"浅湾小径需要留出通行空间",Color("#d8bd91"))
	_shore_gate(world,parent)
	for at: Vector2 in [Vector2(-60,43),Vector2(-52,54)]:
		world._place_lantern(at)
	for at: Vector2 in [Vector2(-64,53),Vector2(-34,65),Vector2(-20,70)]:
		world._place_lantern(at,true)
	_cove(world,parent)
	_decorate(world,parent)

static func _shore_gate(world, parent: Node3D) -> void:
	var gate := Landmark.place(parent,ShoreGate,world.ground(GATE_SITE)-Vector3.UP*.55,-1.40)
	gate.name = "LakesideWatchGate"
	for side: float in [-1.0,1.0]:
		world.solid(gate,Vector3(side*3.85,2.25,0),Vector3(2.88,5.3,2.6))
	var axis := Vector2.from_angle(1.40)
	for paint: ShaderMaterial in [world.stream.ground_material,world._get_road_paint()]:
		paint.set_shader_parameter("paving_gate",Vector4(GATE_SITE.x,GATE_SITE.y,axis.x,axis.y))

static func _cove(world, parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Geo.SEED + 7993
	var stones: Array[Transform3D] = []
	for ledge: Vector4 in [
		Vector4(-55,67,5.8,.22),Vector4(-48,68,4.6,-.36),Vector4(-43,71,3.85,.27),
		Vector4(-38,73,2.65,.85),Vector4(-37,78,1.62,.62),Vector4(-32,81,1.13,.8),
		Vector4(-12,77,2.6,-.82),Vector4(-15,73,2.11,.40),Vector4(-15,81,1.28,.3),
	]:
		var point := Vector2(ledge.x,ledge.y)
		var base: Vector3 = world.ground(point)
		var anchored := base - Vector3.UP * ledge.z * .22
		var rock := Landmark.place(parent,Limestone,anchored,ledge.w,ledge.z)
		rock.scale.y *= .82
		for face: MeshInstance3D in rock.find_children("*","MeshInstance3D",true,false):
			face.create_trimesh_collision()
	for at: Vector2 in [Vector2(-47,62),Vector2(-41,57),Vector2(-39,64),Vector2(-51,59),
		Vector2(-58,63),Vector2(-63,58),Vector2(-16,67)]:
		var base: Vector3 = world.ground(at)
		var tree := Landmark.place(parent,Oak,base-Vector3.UP*.24,random.randf_range(0,TAU),random.randf_range(.74,1.22))
		world.solid(tree,Vector3.UP*1.5,Vector3(.64,3.0,.64))
	var grass: Array[Transform3D] = []
	var blossoms: Array[Transform3D] = []
	for i in 2050:
		var at := Vector2(random.randf_range(-70,-11),random.randf_range(53,82))
		if Geo.on_road(at,OVERLOOK_PATH,1.33) or Geo.on_road(at,COVE_PATH,1.35) or Geo.on_road(at,world.CART_ROAD,3.1):
			continue
		var height := Geo.floor_at(at)
		if height < Geo.LAKE_LEVEL+.35 or Geo.floor_normal(at).y < .75:
			continue
		var scale := random.randf_range(.92,1.54)
		var placement := Transform3D(Basis(Vector3.UP,random.randf_range(0,TAU)).scaled(Vector3.ONE*scale),
			Vector3(at.x,height-.04,at.y))
		if i%19 == 0: blossoms.append(placement)
		else: grass.append(placement)
	for i in 34:
		var point := Vector2(random.randf_range(-38,-12),random.randf_range(75,88))
		var below := Geo.floor_at(point)
		if below > Geo.LAKE_LEVEL-.12 or below < Geo.LAKE_LEVEL-2.1:
			continue
		var scale := random.randf_range(.25,.88)
		var stance := Basis(Vector3.UP,random.randf_range(0,TAU)).scaled(Vector3(scale,.36*scale,scale))
		stones.append(Transform3D(stance,Vector3(point.x,below-.015,point.y)))
	var sample := Limestone.instantiate()
	var rock_mesh := sample as MeshInstance3D
	if rock_mesh == null:
		for part: MeshInstance3D in sample.find_children("*","MeshInstance3D",true,false):
			rock_mesh = part
			break
	if rock_mesh != null:
		Field.batch_mesh(parent,"SubmergedShingle",rock_mesh.mesh,stones,115)
	sample.free()
	Field.batch(parent,Field.Model.GRASS,grass,1,120.0)
	Field.batch(parent,Field.Model.FLOWERS,blossoms,0,100.0)

static func _decorate(world, parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = Geo.SEED + 45126
	for at: Vector2 in [
		Vector2(-69,65),Vector2(-91,41),Vector2(-102,72),Vector2(-147,81),
		Vector2(-187,107),Vector2(-159,122),Vector2(85,67),Vector2(118,72),Vector2(141,89),
		Vector2(-156,167),Vector2(-158,186),Vector2(-105,164),Vector2(-89,192),
		Vector2(-102,221),Vector2(-153,216),
	]:
		var base: Vector3 = world.ground(at)
		if base.y > Geo.LAKE_LEVEL+.8 and not _castle_landmark(at):
			Landmark.place(parent,Oak,base-Vector3.UP*.18,random.randf_range(0,TAU),random.randf_range(.86,1.21))
	var trees: Array[Transform3D] = []
	var conifers: Array[Transform3D] = []
	for center: Vector2 in [Vector2(-188,72),Vector2(127,85),Geo.CASTLE_ISLAND,Vector2(-305,374),Vector2(-440,489),Vector2(121,607)]:
		for i in 32:
			var reach := random.randf_range(13,42) if center.y<240 else random.randf_range(29,112)
			var p := center+Vector2.from_angle(random.randf()*TAU)*reach
			var height := Geo.floor_at(p)
			if height < Geo.LAKE_LEVEL+1.2 or Geo.floor_normal(p).y < .74 or _castle_landmark(p):
				continue
			var size := random.randf_range(1.1,2.1) if center.y<240 else random.randf_range(2.0,3.7)
			var stance := Transform3D(Basis(Vector3.UP,random.randf()*TAU).scaled(Vector3.ONE*size), Vector3(p.x,height-.14,p.y))
			if i%5<2 and center.y>230: conifers.append(stance)
			else: trees.append(stance)
	var boulders: Array[Transform3D] = []
	for shelf: Vector2 in [Vector2(-100,84),Vector2(-169,120),Vector2(-189,140),Vector2(-129,146),
		Vector2(-164,175),Vector2(-74,199),Vector2(-104,229),Vector2(122,128),Vector2(71,102),Vector2(-22,82),
		Vector2(-145,247),Vector2(-106,243)]:
		for i in 6:
			var p := shelf+Vector2(random.randf_range(-10,10),random.randf_range(-7,7))
			var height := Geo.floor_at(p)
			if height < -1.65 or _castle_landmark(p): continue
			var size := random.randf_range(1.35,3.6)
			var frame := Basis(Quaternion(Vector3.UP,Geo.floor_normal(p)))*Basis(Vector3.UP,random.randf()*TAU)
			boulders.append(Transform3D(frame.scaled_local(Vector3(size*1.12,size*.74,size)),Vector3(p.x,height-size*.23,p.y)))
	# Follow the shoulder below the shops, leaving daylight around the doors
	# and a clear path down to the jetty. Reuse the banks' instanced trees.
	for p: Vector2 in [Vector2(-151,236),Vector2(-144,240),Vector2(-137,238),Vector2(-114,239),Vector2(-101,231)]:
		var height := Geo.floor_at(p)
		if _castle_landmark(p) or height < Geo.LAKE_LEVEL+1.2: continue
		var size := random.randf_range(1.03,1.55)
		var crown := Basis(Vector3.UP,random.randf()*TAU).scaled(Vector3.ONE*size)
		trees.append(Transform3D(crown,Vector3(p.x,height-.28,p.y)))
	var flowers: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	for center: Vector2 in [Vector2(-69,62),Vector2(-82,51),Vector2(-65,45),Vector2(-60,64),Vector2(66,63)]:
		for i in 85:
			var p := center+Vector2.from_angle(random.randf()*TAU)*sqrt(random.randf())*8.6
			if p.distance_squared_to(Geo.LAKE_OVERLOOK)<5.0 or Geo.on_road(p,OVERLOOK_PATH,1.7):
				continue
			var h := Geo.floor_at(p)
			var normal := Geo.floor_normal(p)
			if h < Geo.LAKE_LEVEL+1.2 or normal.y<.72: continue
			var size := random.randf_range(.92,1.64)
			var frame := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,random.randf()*TAU)
			var plant := Transform3D(frame.scaled(Vector3.ONE*size),Vector3(p.x,h-.03,p.y))
			if i%8 == 0: flowers.append(plant)
			else: grass.append(plant)
	Field.understory(parent,trees+conifers,Vector2.ZERO,func(p: Vector2) -> bool:
		if _castle_landmark(p) or Geo.on_road(p,OVERLOOK_PATH,2.0) or Geo.on_road(p,COVE_PATH,2.0): return false
		return not Geo.GROUNDS.has_point(p) or world._meadow_point_open(p))
	Field.batch(parent,Field.Model.BROADLEAF,trees,0,950.0)
	Field.batch(parent,Field.Model.PINE,conifers,1,960.0)
	Field.batch(parent,Field.Model.STONES,boulders,0,380.0)
	Field.batch(parent,Field.Model.FLOWERS,flowers,1,130.0)
	Field.batch(parent,Field.Model.GRASS,grass,0,130.0)

static func _castle_landmark(p: Vector2) -> bool:
	if p.x < -140.0 and p.y > 176.0 and p.y < 249.0 and Geo.on_road(p,_dock_route,3.5): return true
	var court_back := -float(Geo.CASTLE_PLAN.data.district.back)
	if p.y < 39.0 or p.y > Geo.CASTLE_ISLAND.y+court_back+2.0: return false
	var local := p-Geo.CASTLE_ISLAND
	return (absf(local.x)<25.0 and local.y>=-12.0 and local.y<court_back+1.2) \
		or Geo.on_road(p,_headland_route,3.0) \
		or Geo.on_road(p,_island_route,3.2) \
		or Geo.on_road(p,Geo.LAKE_BRIDGE_PATH,6.2)
