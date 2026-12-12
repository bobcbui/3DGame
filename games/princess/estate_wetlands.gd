extends RefCounted

const Outcrop := preload("res://games/princess/estate_outcrop.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_wetlands_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const Pavilion := preload("res://games/princess/assets/atlas_wetlands_pavilion.glb")
const Cypress := preload("res://games/princess/assets/atlas_wetlands_cypress.glb")
const Lily := preload("res://games/princess/assets/atlas_wetlands_lilies.glb")
const Iris := preload("res://games/princess/assets/atlas_wetlands_iris.glb")
const Spring := preload("res://games/princess/assets/atlas_wetlands_spring.glb")
const Net := preload("res://games/princess/assets/atlas_wetlands_net_rack.glb")
const Shed := preload("res://games/princess/assets/atlas_country_open_shed.glb")
const Cottage := preload("res://games/princess/assets/atlas_country_farmhouse.glb")
const Boat := preload("res://games/princess/assets/atlas_country_river_skiff.glb")
const RiverMill := preload("res://games/princess/assets/atlas_riverside_mill.glb")
const RiverWheel := preload("res://games/princess/assets/atlas_riverside_wheel.glb")
const TimberBridge := preload("res://games/princess/assets/field_timber_bridge.glb")
const Stones := preload("res://games/princess/assets/lakeside_limestone.glb")
const PavilionOak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Mist := preload("res://games/princess/assets/estate_wetlands_mist.gdshader")
const Overflow := preload("res://games/princess/assets/estate_wetlands_overflow.gdshader")
const Waterfall := preload("res://games/princess/assets/estate_spring_fall.gdshader")
const SITES := [71,72,73,74,75,76,77,78,79,80,14,15,19]
static var _pins := _places()
static var _ford := _ford_points()


static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id: int in SITES:
		result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func _ford_points() -> PackedVector2Array:
	var result := PackedVector2Array()
	for row: Array in Plan.data.ford: result.append(pixel(row[0],row[1]))
	return result

static func pins() -> Dictionary:
	return _pins

static func ford_points() -> PackedVector2Array:
	return _ford

static func name_at(point: Vector2) -> String:
	var nearest := 77.0*77.0
	var result := ""
	for title: String in _pins:
		var distance := point.distance_squared_to(_pins[title])
		if distance >= nearest: continue
		nearest = distance
		result = title
	return result

static func tended(point: Vector2) -> bool:
	return point.distance_squared_to(Atlas.position_of(74)) < 51.0*51.0 \
		or point.distance_squared_to(Atlas.position_of(14)) < 28.0*28.0 \
		or point.distance_squared_to(Atlas.position_of(77)) < 29.0*29.0 \
		or point.distance_squared_to(Atlas.position_of(79)) < 32.0*32.0

static func routes() -> Array[Array]:
	var result: Array[Array] = []
	for spec: Array in Plan.data.routes:
		var route: Array[Vector2] = []
		for row: Array in spec[2]: route.append(pixel(row[0],row[1]))
		result.append(route)
	return result

static func build(world) -> void:
	var district := Node3D.new()
	district.name = "AtlasWetlands"
	world.outside.add_child(district)
	var bluffs := Node3D.new()
	bluffs.name = "WetlandBluffs"
	district.add_child(bluffs)
	_outcrop(world,bluffs,pixel(1085,650),1.03,1.51,"LotusBluff")
	_outcrop(world,bluffs,pixel(1003,690),.69,1.71,"MarshHeadland")
	_outcrop(world,bluffs,pixel(1029,782),-.43,1.41,"PeatMeadowRocks")
	for id: int in SITES:
		var root := Node3D.new()
		root.name = "Wetland%d" % id
		district.add_child(root)
		var at := Atlas.position_of(id)
		var seed := RandomNumberGenerator.new()
		seed.seed = 79483 + id * 23
		match id:
			71:
				_plant(world,root,Lily,"FloatingLilyPads",pixel(1064,647),Vector2(24.0,15.8),116,seed,true)
				_plant(world,root,Iris,"LilyBayIris",at+Vector2(3.7,9.0),Vector2(19.0,20.0),51,seed)
				_willow(world,root,at+Vector2(-9.2,-4.9),1.27)
				_hut(world,root,Shed,at+Vector2(-12.9,-11.7),-.62,.83,"LilyBayBoatShelter")
				_lily_shore(world,root,seed)
			72:
				_plant(world,root,Kit.Reeds,"MorningRushes",at,Vector2(37.0,22.0),146,seed)
				_mist(root,at+Vector2(-13.0,-18.0),Vector2(67.0,20.0),.71)
				_mist(root,at+Vector2(13.0,20.0),Vector2(58.0,19.0),1.12)
			73:
				for offset: Vector2 in [Vector2(-11.6,-7.4),Vector2(11.3,-9.9),Vector2(26.2,3.8),Vector2(-34.0,-5.6)]:
					_willow(world,root,at+offset,seed.randf_range(1.1,1.48))
				_bank_stones(world,root,at+Vector2(8.0,10.0),seed)
			74:
				_plant(world,root,Cypress,"RustCypressGrove",at+Vector2(4.7,9.6),Vector2(55.0,33.0),39,seed)
				for offset: Vector2 in [Vector2(8,-4), Vector2(25,-7)]:
					var site := at+offset
					if Atlas.water_kind(site)==Atlas.WATER_NONE and Atlas.road_at(site)<.12:
						world.Landmark.place(root,Cypress,world.ground(site),offset.x,.93)
				_plant(world,root,Iris,"CypressUnderstory",at,Vector2(41.0,22.0),83,seed)
				_hut(world,root,Shed,at+Vector2(-6.0,7.5),-1.39,.84,"CypressRangerShelter")
			75:
				_bank_stones(world,root,at+Vector2(-10.0,-13.0),seed)
				_plant(world,root,Iris,"BridgeVergeIrises",at+Vector2(3.6,4.8),Vector2(28.0,17.0),75,seed)
			76:
				_ford_stones(world,root,seed)
				_bank_stones(world,root,at+Vector2(-10.0,-12.0),seed)
				_watermill(world,root,at)
				for side: float in [-1.0,1.0]:
					_plant(world,root,Iris,"FordIrises%d" % int(side),at+Vector2(-side*6.1,side*11.2),Vector2(19.0,9.4),61,seed)
			77:
				_hut(world,root,Shed,at+Vector2(7.3,9.4),.75,1.02,"MeadowRestBarn")
				_plant(world,root,Kit.Reeds,"AmberPeatTufts",at+Vector2(-2.0,3.0),Vector2(42.0,25.0),190,seed)
				_bank_stones(world,root,at+Vector2(2.4,-10.0),seed)
			78:
				_pavilion(world,root,at)
				_pavilion_oak(world,root,at+Vector2(-1.0,0.0))
				_bank_stones(world,root,at+Vector2(-8.0,-9.0),seed)
				_plant(world,root,Iris,"PavilionBankFlowers",at+Vector2(-5.0,3.0),Vector2(32.0,21.0),64,seed)
				_pavilion_falls(world,root,at+Vector2(-4.0,34.0))
				_mist(root,at+Vector2(-2.0,32.0),Vector2(49.0,17.0),1.17)
			79:
				_spring(world,root,at)
				_bank_stones(world,root,at+Vector2(-11.0,7.2),seed)
				_plant(world,root,Lily,"SpringPoolLeaves",pixel(1068,770),Vector2(15.0,11.0),46,seed,true)
				_plant(world,root,Iris,"SpringIrisBanks",at,Vector2(23.0,18.0),88,seed)
				var fall_site := at+Vector2(-10.0,-25.0)
				_pavilion_stone_approach(world,root,at+Vector2(5.0,7.0),fall_site+Vector2(0.0,8.0))
				_pavilion_falls(world,root,fall_site,.84,10.0)
			80:
				_plant(world,root,Kit.Reeds,"MoonlitReedBanks",at+Vector2(8.7,-3.2),Vector2(48.0,23.0),218,seed)
				_mist(root,at+Vector2(-3.6,-19.0),Vector2(56.0,18.0),.59)
				for offset: Vector2 in [Vector2(-6.2,3.6),Vector2(10.4,-6.9)]:
					var post := at+offset
					if Atlas.water_kind(post)==Atlas.WATER_NONE: world._place_lantern(post,false,surface(world,post))
			14: _fishing_village(world,root,at,seed)
			15:
				_plant(world,root,Kit.Reeds,"EstuaryReedBeds",at+Vector2(1.0,9.0),Vector2(42.0,25.0),172,seed)
				_moor(world,root,at+Vector2(4.9,12.4),1.19,"EstuarySkiff")
				_estuary_rocks(world,root,at+Vector2(62.0,15.0))
			19:
				_plant(world,root,Kit.Reeds,"SandbarSeaGrasses",pixel(1358,790),Vector2(32.0,11.0),127,seed)
				_moor(world,root,at+Vector2(7.0,-9.8),.63,"SandbarSkiff")
		_verge(world,root,at,seed,id)
		var sign_at := at + (Vector2(2.9,1.0) if id in [72,75,19] else Vector2(-3.7,-4.60))
		var sign_y := surface(world,sign_at)
		var foot := Vector3(sign_at.x,sign_y,sign_at.y)
		if Atlas.water_kind(sign_at)==Atlas.WATER_NONE:
			world.Landmark.waymarker(world,root,foot,.22,Atlas.source_point(id).name,Color("f9e5bc"),56.0)
			var light := sign_at+Vector2(-1.85,.55)
			if id not in [72,75,19] and Atlas.water_kind(light)==Atlas.WATER_NONE:
				world._place_lantern(light,false,surface(world,light))
		else:
			world._placard(root,Atlas.source_point(id).name,foot+Vector3.UP*3.17,Color("f9e5bc"),56.0)

static func surface(world,at: Vector2) -> float:
	var base: Vector3 = world.ground(at)
	return maxf(base.y,Atlas.deck_at(at,.26))

static func _outcrop(world,district: Node3D,at: Vector2,yaw: float,scale: float,title: String) -> void:
	var base: Vector3 = world.ground(at)
	Outcrop.place(world,district,title,base,yaw,scale,Color("8f9887"))
	Uplands._slope_plants(world,district,at+Vector2(13.3,6.3),title+"Scree",24.0)

static func _lily_shore(world,root: Node3D,rng: RandomNumberGenerator) -> void:
	var pool: Array = Plan.data.pools[0]
	var center := pixel(pool[0],pool[1])
	var radius := Vector2(pool[2],pool[3])*Atlas.METRES_PER_PIXEL
	var stones: Array[Transform3D] = []
	var grasses: Array[Transform3D] = []
	for i in 126:
		var a := TAU*float(i)/126.0+rng.randf_range(-.021,.021)
		var at := center+Vector2.from_angle(a)*radius*rng.randf_range(.92,1.28)
		if Atlas.road_at(at)>.33 or is_finite(Atlas.deck_at(at,1.7)): continue
		var base: Vector3 = world.ground(at)
		if base.y<-.41 or base.y>3.3: continue
		var heading := Basis(Vector3.UP,a+rng.randf_range(-.66,.66))
		if i%3==0:
			var size := rng.randf_range(.69,1.53)
			stones.append(Transform3D(heading.scaled(Vector3(size,size*.53,size*.73)),base-Vector3.UP*.085))
		elif base.y>.56:
			grasses.append(Transform3D(heading.scaled(Vector3.ONE*rng.randf_range(1.24,1.83)),base))
	Kit._batch(world,root,Stones,"LilyPoolShoreRocks",stones,185.0)
	world.Field.batch(root,world.Field.Model.GRASS,grasses,2,148.0)

static func _verge(world,root: Node3D,center: Vector2,rng: RandomNumberGenerator,id: int) -> void:
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var span := 33.0 if id==77 else 25.0
	for i in 345:
		var a := rng.randf_range(0.0,TAU)
		var radius := span*sqrt(rng.randf())
		var at := center+Vector2.from_angle(a)*radius
		if Atlas.road_at(at)>.37 or Atlas.water_kind(at)!=Atlas.WATER_NONE or is_finite(Atlas.deck_at(at,1.4)): continue
		var normal: Vector3 = world.Geo.floor_normal(at)
		if normal.y<.70: continue
		var base: Vector3 = world.ground(at)
		var spin := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,a)
		var size := rng.randf_range(.68,1.61)
		var form := Transform3D(spin.scaled(Vector3.ONE*size),base-Vector3.UP*.041)
		if i%6==0: flowers.append(form)
		else: grass.append(form)
	world.Field.batch(root,world.Field.Model.GRASS,grass,id%3,160.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,(id+1)%3,139.0)

static func _plant(world,root: Node3D,asset: PackedScene,title: String,center: Vector2,extent: Vector2,
		attempts: int,rng: RandomNumberGenerator,floating := false) -> void:
	var bed: Array[Transform3D] = []
	for i in attempts:
		var at := center+Vector2.from_angle(rng.randf_range(0.0,TAU))*sqrt(rng.randf())*extent
		if asset == Cypress:
			# Preserve the ranger shelter forecourt and the lakeside vista.
			var yard := at - Atlas.position_of(74)
			if absf(yard.x) < 21. and yard.y > -4.: continue
		if Atlas.road_at(at)>.13 or is_finite(Atlas.deck_at(at,2.0 if asset==Cypress else .75)): continue
		var floor_point: Vector3 = world.ground(at)
		var wet := Atlas.water_kind(at)!=Atlas.WATER_NONE
		var depth := Atlas.water_level(at)-floor_point.y if wet else -.20
		if floating:
			if depth<.12 or depth>2.3: continue
			floor_point.y = Atlas.water_level(at)+.019
		elif depth>(.16 if asset==Cypress else .49) or not wet and floor_point.y>12.0:
			continue
		var scale := rng.randf_range(.71,1.48)
		if asset==Cypress: scale *= 1.11
		bed.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale),floor_point))
	Kit._batch(world,root,asset,title,bed,380.0 if asset==Cypress else 128.0)
	var patch := root.get_node_or_null(NodePath(title)) as MultiMeshInstance3D
	if patch!=null and asset!=Cypress: patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _willow(world,root: Node3D,at: Vector2,scale: float) -> void:
	var base: Vector3 = world.ground(at)
	if base.y < Atlas.water_level(at)-.12 or is_finite(Atlas.deck_at(at,1.4)): return
	var placement: Array[Transform3D] = [Transform3D(Basis(Vector3.UP,.22).scaled(Vector3.ONE*scale),base)]
	world.Field.batch(root,world.Field.Model.WILLOW,placement,0,360.0)
	world.solid(root,base+Vector3.UP*.73,Vector3(.75,1.5,.76)*scale)

static func _bank_stones(world,root: Node3D,center: Vector2,rng: RandomNumberGenerator) -> void:
	var stones: Array[Transform3D] = []
	for i in 29:
		var at := center+Vector2.from_angle(rng.randf_range(0.0,TAU))*rng.randf_range(3.8,24.0)
		if Atlas.road_at(at)>.23 or is_finite(Atlas.deck_at(at,1.9)): continue
		var ground: Vector3 = world.ground(at)
		if ground.y < -.45: continue
		var size := rng.randf_range(.16,.61)
		stones.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(size,size*.74,size)),ground-Vector3.UP*.25))
	Kit._batch(world,root,Stones,"LimestoneShore",stones,186.0)

static func _ford_stones(world,root: Node3D,rng: RandomNumberGenerator) -> void:
	var stones: Array[Transform3D] = []
	var forward := _ford[0].direction_to(_ford[-1])
	for index in 31:
		var at := _ford[0].lerp(_ford[-1],float(index)/30.0)+forward.orthogonal()*rng.randf_range(-2.15,2.15)
		var ground: Vector3 = world.ground(at)
		var radius := rng.randf_range(.48,.91)
		var orientation := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(radius*1.38,radius*.36,radius*.88))
		if Atlas.water_kind(at)!=Atlas.WATER_NONE:
			# Keep the stepping slabs visibly breaking the water surface; the old
			# riverbed offset buried their low-profile mesh beneath the water shader.
			ground.y = maxf(ground.y,Atlas.water_level(at)+.05)
		stones.append(Transform3D(orientation,ground-Vector3.UP*.035))
	Kit._batch(world,root,Stones,"FordSteppingSlabs",stones,140.0)
	var crossing := root.get_node_or_null("FordSteppingSlabs") as MultiMeshInstance3D
	if crossing!=null: crossing.material_override = Uplands._weathered_stone(Color("858b83"),.82)

static func _watermill(world,root: Node3D,at: Vector2) -> void:
	# The reference for the shallow crossing includes a timber mill and wheel on
	# the west bank. Keep them beside the ford so the camera sees both shore and
	# stepping stones without narrowing the traversable crossing.
	var site: Vector2 = at+world.Geo.Foundations.IRIS_MILL
	var base: Vector3 = world.ground(site)
	var mill: Node3D = world.Landmark.place(root,RiverMill,base-Vector3.UP*.08,PI,.94)
	mill.name = "IrisFordWatermill"
	world.lighting.bind_windows(mill)
	var rotor := Node3D.new()
	rotor.name = "IrisFordWheelAxis"
	rotor.position = base+Vector3(7.53,.48,.4)
	rotor.rotation.y = PI
	root.add_child(rotor)
	var wheel: Node3D = world.Landmark.place(rotor,RiverWheel,Vector3.ZERO,0.0,.94)
	wheel.name = "IrisFordWaterwheel"
	var bank_tree: Array[Transform3D] = []
	for candidate: Vector2 in [at+Vector2(18,0),at+Vector2(25,-4),at+Vector2(30,13)]:
		if Atlas.water_kind(candidate)!=Atlas.WATER_NONE: continue
		bank_tree.append(Transform3D(Basis(Vector3.UP,.26).scaled(Vector3.ONE*1.8),world.ground(candidate)))
		break
	world.Field.batch(root,world.Field.Model.BROADLEAF,bank_tree,1,260.0)

static func _pavilion(world,root: Node3D,at: Vector2) -> void:
	var pavilion_site := at+Vector2(-15.0,22.0)
	var base: Vector3 = world.ground(pavilion_site)
	if Atlas.water_kind(pavilion_site)!=Atlas.WATER_NONE:
		base.y = maxf(base.y,Atlas.water_level(pavilion_site)+.06)
	var hut: Node3D = world.Landmark.place(root,Pavilion,base+Vector3.DOWN*.15,0.04)
	hut.name = "LakeFogPavilion"
	var boardwalk_site := at+Vector2(-15.0,11.5)
	var boardwalk_base: Vector3 = world.ground(boardwalk_site)
	if Atlas.water_kind(boardwalk_site)!=Atlas.WATER_NONE:
		boardwalk_base.y = maxf(boardwalk_base.y,Atlas.water_level(boardwalk_site)+.15)
	# Shorten only the plan of the 35 m bridge. Its 1.1 m rails remain
	# full height and the open ends connect the stone path to the pavilion.
	var boardwalk := Node3D.new()
	boardwalk.name = "LakeFogTimberBoardwalk"
	boardwalk.position = boardwalk_base
	boardwalk.rotation.y = PI*.5
	root.add_child(boardwalk)
	var plan := Vector3(.48,1.0,.60)
	var boards: Node3D = world.Landmark.place(boardwalk,TimberBridge,Vector3.ZERO)
	boards.scale = plan
	world.solid(boardwalk,Vector3(0,-.09,0),Vector3(35,.18,5.52)*plan)
	for side in [-1.0,1.0]:
		world.solid(boardwalk,Vector3(0,.55,2.59*side)*plan,Vector3(33.9,1.1,.29)*plan)
	_pavilion_stone_approach(world,root,at+Vector2(-12.0,-8.0),boardwalk_site-Vector2(0,8.4))
	for x: float in [-2.43,2.43]:
		for z: float in [-1.94,1.94]: world.solid(hut,Vector3(x,1.62,z),Vector3(.44,3.24,.44))
	world._lamp(base+Vector3.UP*2.80,Color("ffd9a2"),1.06,13.0)

static func _pavilion_oak(world,root: Node3D,at: Vector2) -> void:
	var base: Vector3 = world.ground(at)
	var oak: Node3D = world.Landmark.place(root,PavilionOak,base,.22,1.60)
	oak.name = "LakeFogOverhangingOak"
	world.solid(root,base+Vector3.UP*1.0,Vector3(1.0,2.0,1.0))

static func _pavilion_stone_approach(world,root: Node3D,first: Vector2,last: Vector2) -> void:
	var steps: Array[Transform3D] = []
	var heading := first.direction_to(last)
	for index in 30:
		var at := first.lerp(last,float(index)/29.0)+heading.orthogonal()*sin(float(index)*.49)*.45
		var base: Vector3 = world.ground(at)
		if Atlas.water_kind(at)!=Atlas.WATER_NONE and base.y<Atlas.water_level(at)-.25:
			base.y = Atlas.water_level(at)+.04
		var size := .78+float(index%4)*.10
		steps.append(Transform3D(Basis(Vector3.UP,float(index)*.41).scaled(Vector3(size*1.55,.22,size*.86)),base-Vector3.UP*.035))
	Kit._batch(world,root,Stones,"LakeFogStonePath",steps,105.0)
	var path := root.get_node_or_null("LakeFogStonePath") as MultiMeshInstance3D
	if path!=null: path.material_override = Uplands._weathered_stone(Color("786f5e"),.91)

static func _pavilion_falls(world,root: Node3D,site: Vector2,fall_width := .94,fall_height := 7.6) -> void:
	var top: float = maxf(world.ground(site).y+fall_height,Atlas.water_level(site)+fall_height if Atlas.water_kind(site)!=Atlas.WATER_NONE else -INF)
	var water_site := site+Vector2(0.0,8.0)
	var found_water := Atlas.water_kind(water_site)!=Atlas.WATER_NONE
	if not found_water:
		var closest := INF
		for radius_step in range(1,19):
			var radius := float(radius_step)*2.0
			for spoke in 20:
				var candidate := site+Vector2.from_angle(TAU*float(spoke)/20.0)*radius
				if Atlas.water_kind(candidate)==Atlas.WATER_NONE: continue
				var distance := candidate.distance_squared_to(site)
				if distance>=closest: continue
				closest = distance
				water_site = candidate
				found_water = true
			if found_water: break
		if not found_water: return
	var bottom := Atlas.water_level(water_site)+.08
	var height := maxf(4.8,top-bottom)
	var curtain := MeshInstance3D.new()
	curtain.name = "LakeFogWaterfall"
	var mesh := QuadMesh.new()
	mesh.size = Vector2(5.6*fall_width/.94,height)
	curtain.mesh = mesh
	var fall := ShaderMaterial.new()
	fall.shader = Waterfall
	curtain.material_override = fall
	var forward := site.direction_to(water_site)
	var face := site.lerp(water_site,.5)
	var scale := height/9.1
	var cliff := face-forward*1.75*scale
	Outcrop.place(world,root,"LakeFogWaterfallLedge",Vector3(cliff.x,bottom,cliff.y),atan2(forward.x,forward.y),
		scale,Color("8f9887"),Outcrop.Form.FALL)
	curtain.position = Vector3(face.x,(top+bottom)*.5,face.y)
	curtain.rotation.y = atan2(forward.x,forward.y)
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curtain)
	var foam := MeshInstance3D.new()
	foam.name = "LakeFogFallsPlunge"
	var foam_mesh := PlaneMesh.new()
	foam_mesh.size = Vector2(11.0*fall_width/.94,5.6*fall_width/.94)
	foam.mesh = foam_mesh
	foam.position = Vector3(face.x,bottom-.035,face.y)
	var surface := ShaderMaterial.new()
	surface.shader = Overflow
	foam.material_override = surface
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(foam)

static func _hut(world,root: Node3D,asset: PackedScene,at: Vector2,yaw: float,size: float,title: String) -> void:
	var base: Vector3 = world.ground(at)
	if Atlas.water_kind(at)!=Atlas.WATER_NONE and base.y<Atlas.water_level(at)+.09: return
	var hut: Node3D = world.Landmark.building(world,root,asset,base,yaw,size)
	hut.name = title
	world.lighting.bind_windows(hut)

static func _spring(world,root: Node3D,at: Vector2) -> void:
	var inlet := at+Vector2(-8.1,6.8)
	var origin: Vector3 = world.ground(inlet)
	var basin: Node3D = world.Landmark.place(root,Spring,origin,1.07,1.34)
	basin.name = "LimestoneSpringSource"
	world.solid(basin,Vector3(0,.53,-.27),Vector3(2.26,1.05,.59))
	var sheet := MeshInstance3D.new()
	sheet.name = "SpringOverflow"
	var form := QuadMesh.new()
	form.size = Vector2(.67,.66)
	sheet.mesh = form
	sheet.position = Vector3(0,.40,.78)
	sheet.rotation_degrees.x = -22.0
	var water := ShaderMaterial.new()
	water.shader = Overflow
	sheet.material_override = water
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basin.add_child(sheet)

static func _fishing_village(world,root: Node3D,at: Vector2,seed: RandomNumberGenerator) -> void:
	_hut(world,root,Cottage,at+Vector2(3.5,-9.4),.12,.96,"FishingCottage")
	_hut(world,root,Shed,at+Vector2(-7.9,10.2),2.87,1.06,"NetMendingShed")
	for offset: Vector2 in [Vector2(6.7,5.8),Vector2(15.6,6.4)]:
		var base: Vector3 = world.ground(at+offset)
		var rack: Node3D = world.Landmark.place(root,Net,base,.30)
		rack.name = "FishingNetRack"
		for x: float in [-2.3,2.3]: world.solid(rack,Vector3(x,1.25,0),Vector3(.24,2.53,.28))
	_moor(world,root,at+Vector2(4.6,19.4),1.24,"FishingVillageSkiff")
	_plant(world,root,Kit.Reeds,"FishingCoveRushes",at+Vector2(0,13.5),Vector2(31.1,15.4),97,seed)

static func _estuary_rocks(world,root: Node3D,site: Vector2) -> void:
	var base: Vector3 = world.ground(site)
	if Atlas.water_kind(site)!=Atlas.WATER_NONE:
		base.y = maxf(base.y,Atlas.water_level(site)-.82)
	Outcrop.place(world,root,"EstuarySandbarStacks",base,.91,1.36,Color("aea793"),Outcrop.Form.STACKS)

static func _moor(world,root: Node3D,at: Vector2,yaw: float,title: String) -> void:
	if Atlas.water_kind(at)==Atlas.WATER_NONE: return
	var water := Atlas.water_level(at)
	if water-world.ground(at).y<.32: return
	var skiff: Node3D = world.Landmark.place(root,Boat,Vector3(at.x,water-.083,at.y),yaw,.88)
	skiff.name = title

static func _mist(root: Node3D,at: Vector2,size: Vector2,elevation: float) -> void:
	var ribbon := MeshInstance3D.new()
	ribbon.name = "LowMarshMist"
	var plane := QuadMesh.new()
	plane.size = size
	ribbon.mesh = plane
	ribbon.position = Vector3(at.x,elevation,at.y)
	ribbon.rotation.x = -PI*.5
	ribbon.material_override = ShaderMaterial.new()
	ribbon.material_override.shader = Mist
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.visibility_range_end = 210.0
	root.add_child(ribbon)
