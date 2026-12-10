extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Survey := preload("res://games/princess/estate_survey.gd")
const Layout := preload("res://games/princess/assets/estate_highland_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Hut := preload("res://games/princess/assets/atlas_highland_pasture_hut.glb")
const Lookout := preload("res://games/princess/assets/atlas_highland_lookout.glb")
const Steps := preload("res://games/princess/assets/atlas_highland_stair_tread.glb")
const Parapet := preload("res://games/princess/assets/atlas_highland_parapet.glb")
const Mark := preload("res://games/princess/assets/atlas_highland_waymarker.glb")
const Eave := preload("res://games/princess/assets/atlas_highland_rock_eave.glb")
const Fern := preload("res://games/princess/assets/atlas_cave_ferns.glb")
const RockArch := preload("res://games/princess/assets/atlas_highland_wind_arch.glb")
const TrailShader := preload("res://games/princess/assets/estate_highland_trail.gdshader")
const RopeRail := preload("res://games/princess/assets/atlas_highland_rope_rail.glb")
const Maple := preload("res://games/defense/assets/models/maple.glb")
const Cherry := preload("res://games/cultivation/assets/models/yunling_cherry.glb")

static var _points := _landmarks()
static var tarn := pixel(Layout.data.tarn[0],Layout.data.tarn[1])
static var stair_foot := pixel(705,321)
static var stair_head := pixel(724,311)
static var eave_approach := pixel(790,334.0)

static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _landmarks() -> Dictionary:
	var result := {}
	for id in [21,22,23,24,25,26,27,28,29,30,102,103]:
		result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func name_at(at: Vector2) -> String:
	if not Atlas.HIGHLAND_CLEARANCE.grow(70.0).has_point(at): return ""
	var distance := 34.0*34.0
	var title := ""
	for label: String in _points:
		var candidate := at.distance_squared_to(_points[label])
		if candidate<distance:
			distance = candidate
			title = label
	return title

static func pins() -> Dictionary:
	return _points.duplicate()

static func build(world) -> void:
	var root := Node3D.new()
	root.name = "AtlasHighlands"
	world.outside.add_child(root)
	_hut(world,root)
	_lookout(world,root,"SunriseTerrace",pixel(839,204),.29,8.9)
	_lookout(world,root,"CliffOutpost",pixel(978.9,215.6),-.72,7.75)
	_mountain_path(world,root)
	_stairs(world,root)
	_ledge(world,root)
	_waterfront(world,root)
	_redstone(world,root)
	_cloud_arch(world,root)
	_cloud_basin(root)
	_autumn_ridge(world,root)
	for title: String in _points:
		var at: Vector2 = _points[title]
		if title in ["碎石天梯","崖边索桥","高原牧屋","鹰隼岩廊","高山草甸湖","日出观山台"]: continue
		var sign_at := world.ground(at+Vector2(0,5.5)) as Vector3
		world.Landmark.place(root,Mark,sign_at,.25,.93)
		world._placard(root,title,sign_at+Vector3.UP*2.63,Color("fff4d4"),34.0)
		world._place_lantern(at+Vector2(1,7.25),true)
		if title in ["盘山石道","云海鞍口","红石峡口","秋色山道","双峰山谷"]:
			_slope_plants(world,root,at,title,32.0)

static func _hut(world,root: Node3D) -> void:
	var at := pixel(720,230.0)
	var base: Vector3 = world.ground(at)
	var building: Node3D = world.Landmark.place(root,Hut,base-Vector3.UP*.06,.24,1.23)
	building.name = "PastureHut"
	world.solid(building,Vector3(0,1.55,0),Vector3(9.18,3.12,6.04))
	world._placard(root,"高原牧屋",base+Vector3(0,2.74,4.7),Color("ffe7b0"),32.0)
	world._place_lantern(at+Vector2(-3.68,5.5),true)
	var fences: Array[Transform3D] = []
	_fence(world,root,fences,at+Vector2(-12,3.3),at+Vector2(-7.5,11),3,1.0)
	_fence(world,root,fences,at+Vector2(8.5,-.7),at+Vector2(13.5,6.3),3,1.0)
	Kit._batch(world,root,Kit.TimberRail,"PastureFences",fences,370.0)
	_slope_plants(world,root,at,"PastureVerge",17.5)

static func _stairs(world,root: Node3D) -> void:
	var path: Array[Vector2] = [stair_foot,pixel(712,319),stair_head]
	var treads: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	for i in range(1,path.size()):
		var first := path[i-1]
		var last := path[i]
		var direction := first.direction_to(last)
		var normal := direction.orthogonal()
		var divisions := ceili(first.distance_to(last)/1.22)
		var step_length := first.distance_to(last)/divisions
		for j in divisions:
			var at := first.lerp(last,(float(j)+.5)/divisions)
			var base: Vector3 = world.ground(at)
			var yaw := atan2(direction.x,direction.y)
			var basis := Basis(Vector3.UP,yaw)*Basis.from_scale(Vector3(1.46,1.03,step_length/1.09))
			treads.append(Transform3D(basis,base+Vector3.UP*.052))
		for side: float in [-1,1]:
			_fence(world,root,rails,first+normal*side*3.36,last+normal*side*3.36,ceili(first.distance_to(last)/4.5),.93)
	Kit._batch(world,root,Steps,"TalusSteps",treads,390.0)
	(root.get_node("TalusSteps") as MultiMeshInstance3D).material_override = _weathered_stone(Color("818780"),.19)
	Kit._batch(world,root,Kit.TimberRail,"TalusHandrails",rails,390.0)
	var label := stair_foot-Vector2(3.1,3.5)
	world._placard(root,"碎石天梯",world.ground(label)+Vector3.UP*2.2,Color("fff3dd"),32.0)
	world._place_lantern(label,true)
	world._place_lantern(stair_head+Vector2(1.5,4.0),true)
	_slope_plants(world,root,stair_foot+Vector2(-2.1,12.0),"TalusLowerVerge",18.5)
	_slope_plants(world,root,pixel(713,317)+Vector2(-3.4,13.2),"TalusMiddleVerge",16.2)
	_slope_plants(world,root,stair_head+Vector2(-8,13.0),"TalusUpperVerge",17.2)

static func _lookout(world,root: Node3D,node_name: String,at: Vector2,yaw: float,radius: float) -> void:
	var base: Vector3 = world.ground(at)
	var platform := SurfaceTool.new()
	platform.begin(Mesh.PRIMITIVE_TRIANGLES)
	var panels: Array[Transform3D] = []
	var corners: Array[Vector2] = []
	for i in 21:
		corners.append(at+Vector2.from_angle(i*TAU/20.0)*radius)
	for i in 20:
		for p: Vector2 in [at,corners[i],corners[i+1]]:
			platform.set_uv(p-at)
			platform.add_vertex(world.ground(p)-base+Vector3.UP*.15)
		if i in [12,13,14,15,16,17,18,19]:
			_fence(world,root,panels,corners[i],corners[i+1],1,1.05)
	platform.generate_normals()
	var plaza := MeshInstance3D.new()
	plaza.name = node_name
	plaza.mesh = platform.commit()
	plaza.position = base
	plaza.material_override = Kit._deck_paint(true)
	root.add_child(plaza)
	plaza.create_trimesh_collision()
	Kit._batch(world,root,Parapet,node_name+"Parapet",panels,385.0)
	var shelter: Node3D = world.Landmark.place(root,Lookout,base+Vector3(-3.0,.16,-1.8),yaw,.92)
	for x: float in [-2.92,2.92]:
		for z: float in [-1.84,1.84]: world.solid(shelter,Vector3(x,1.9,z),Vector3(.49,3.8,.48))
	for side: float in [-1.0,1.0]: world._place_lantern(at+Vector2(side*(radius-1.02),-2.08),true)
	_slope_plants(world,root,at,node_name+"Verge",13.7)
	if node_name=="SunriseTerrace":
		var blossom_point := at+Vector2(21.0,-5.0)
		var blossom: Node3D = world.Landmark.place(root,Cherry,world.ground(blossom_point),.42,1.08)
		blossom.name = "SunriseTerraceCherry"
		world.woodland._flower_field(world,root,blossom_point+Vector2(0,2.0),Vector2(8.0,5.2),2,310,235.0,.92)

static func _mountain_path(world,root: Node3D) -> void:
	var route: Array[Vector2] = []
	var rows: Array = Layout.data.main
	for i in range(6,rows.size()): route.append(pixel(rows[i][0],rows[i][1]))
	var centers := PackedVector3Array()
	var distances := PackedFloat32Array()
	var travelled := 0.0
	for segment in range(1,route.size()):
		var first := route[segment-1]
		var last := route[segment]
		var length := first.distance_to(last)
		var divisions := maxi(1,ceili(length/2.2))
		for step in divisions:
			var at := first.lerp(last,float(step)/divisions)
			centers.append(_terrain_surface(at)+Vector3.UP*.27)
			distances.append(travelled+length*float(step)/divisions)
		travelled += length
	var endpoint: Vector2 = route.back()
	centers.append(_terrain_surface(endpoint)+Vector3.UP*.27)
	distances.append(travelled)
	var origin := centers[0]
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails: Array[Transform3D] = []
	for i in range(centers.size()-1):
		var before: Vector3 = centers[maxi(0,i-1)]
		var after: Vector3 = centers[mini(centers.size()-1,i+2)]
		var here: Vector3 = centers[i]
		var next: Vector3 = centers[i+1]
		var segment_mid := Vector2(here.x,here.z).lerp(Vector2(next.x,next.z),.5)
		var stair_axis := stair_foot.direction_to(stair_head)
		var stair_projection := clampf((segment_mid-stair_foot).dot(stair_axis),0.0,stair_foot.distance_to(stair_head))
		var stair_center := stair_foot+stair_axis*stair_projection
		if segment_mid.distance_to(stair_center)<3.8: continue
		var direction := Vector2(after.x-before.x,after.z-before.z).normalized()
		var side := Vector2(direction.y,-direction.x)*2.0
		var left_a: Vector2 = Vector2(here.x,here.z)-side
		var right_a: Vector2 = Vector2(here.x,here.z)+side
		var left_b: Vector2 = Vector2(next.x,next.z)-side
		var right_b: Vector2 = Vector2(next.x,next.z)+side
		var a_left: Vector3 = _terrain_surface(left_a)+Vector3.UP*.27-origin
		var a_right: Vector3 = _terrain_surface(right_a)+Vector3.UP*.27-origin
		var b_left: Vector3 = _terrain_surface(left_b)+Vector3.UP*.27-origin
		var b_right: Vector3 = _terrain_surface(right_b)+Vector3.UP*.27-origin
		var start_distance := distances[i]
		var end_distance := distances[i+1]
		for vertex: Array in [[a_left,start_distance,0.0],[b_left,end_distance,0.0],[a_right,start_distance,5.1],
				[a_right,start_distance,5.1],[b_left,end_distance,0.0],[b_right,end_distance,5.1]]:
			paving.set_uv(Vector2(vertex[1],vertex[2]))
			paving.add_vertex(vertex[0])
		if start_distance<180.0 and i%2==0:
			for edge: float in [-1.0,1.0]:
				var rail_side := Vector3(side.x,0,side.y)*edge*2.55
				var rail_a := _terrain_surface(Vector2(here.x,here.z))+Vector3.UP*.36+rail_side
				var rail_b := _terrain_surface(Vector2(next.x,next.z))+Vector3.UP*.36+rail_side
				rails.append(Kit._module(rail_a,rail_b,3.0))
	paving.generate_normals()
	var stones := MeshInstance3D.new()
	stones.name = "HighlandFlagstoneTrail"
	stones.mesh = paving.commit()
	var trail_paint := ShaderMaterial.new()
	trail_paint.shader = TrailShader
	stones.material_override = trail_paint
	stones.position = origin
	root.add_child(stones)
	stones.create_trimesh_collision()
	Kit._batch(world,root,RopeRail,"WindingPathRopeRails",rails,420.0)


static func _terrain_surface(point: Vector2) -> Vector3:
	# Follow the same two triangles used by the streamed terrain tile. Sampling the
	# continuous heightfield here can put a thin path underneath the rendered mesh.
	var cell := Survey.CELL
	var tile := float(128)
	var tile_origin := (point/tile).floor()*tile
	var local := point-tile_origin
	var grid := (local/cell).floor()*cell
	var fraction := (local-grid)/cell
	var h00 := Survey.elevation(tile_origin+grid)
	var h10 := Survey.elevation(tile_origin+grid+Vector2(cell,0))
	var h01 := Survey.elevation(tile_origin+grid+Vector2(0,cell))
	var h11 := Survey.elevation(tile_origin+grid+Vector2(cell,cell))
	var height: float
	if fraction.y <= 1.0-fraction.x:
		height = h00+fraction.x*(h10-h00)+fraction.y*(h01-h00)
	else:
		height = h10*(1.0-fraction.y)+h11*(fraction.x+fraction.y-1.0)+h01*(1.0-fraction.x)
	return Vector3(point.x,height,point.y)

static func _ledge(world,root: Node3D) -> void:
	var point := eave_approach+Vector2(0,-2.1)
	var at: Vector3 = world.ground(eave_approach)
	var canopy: Node3D = world.Landmark.place(root,Eave,Vector3(point.x,at.y+.8,point.y),.19,1.34)
	canopy.name = "FalconRockEave"
	var skin := _weathered_stone(Color("829095"),.92)
	for part: MeshInstance3D in canopy.find_children("*","MeshInstance3D",true,false):
		part.material_override = skin
		part.create_trimesh_collision()
	var rail: Array[Transform3D] = []
	_fence(world,root,rail,eave_approach+Vector2(-17,6.0),eave_approach+Vector2(20,8.1),11,.89)
	Kit._batch(world,root,Kit.TimberRail,"FalconLedgeRailing",rail,380.0)
	world._placard(root,"鹰隼岩廊",world.ground(eave_approach+Vector2(11.9,3.1))+Vector3.UP*2.2,Color("fff3dd"),35.0)
	world._place_lantern(eave_approach+Vector2(4.1,5.4),true)
	var shelter_at := eave_approach+Vector2(-8.0,3.0)
	var shelter: Node3D = world.Landmark.place(root,Lookout,world.ground(shelter_at),-.68,.48)
	shelter.name = "FalconLedgeShelter"
	_slope_plants(world,root,eave_approach,"FalconLedgeVerge",15.7)

static func _weathered_stone(palette: Color,relief: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/princess/assets/estate_cave_stone.gdshader")
	paint.set_shader_parameter("stone_grain",preload("res://games/cultivation/assets/yunling_limestone.webp"))
	paint.set_shader_parameter("palette",palette)
	paint.set_shader_parameter("wall",relief)
	return paint

static func _waterfront(world,root: Node3D) -> void:
	var north := Atlas.position_of(28)
	var side := pixel(652.4,238.0)
	var bank: Vector3 = world.ground(side)
	world.Landmark.place(root,Lookout,bank,.65,.68)
	var arch_point := pixel(638.0,240.0)
	var arch_base: Vector3 = world.ground(arch_point)
	if Atlas.water_kind(arch_point)!=Atlas.WATER_NONE:
		arch_base.y=maxf(arch_base.y,Atlas.water_level(arch_point)+.35)
	var lake_arch: Node3D = world.Landmark.place(root,RockArch,arch_base-Vector3.UP*.25,1.88,.76)
	lake_arch.name = "AlpineLakeStoneArch"
	var lake_stone := _weathered_stone(Color("8293a0"),.58)
	for part: MeshInstance3D in lake_arch.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count(): part.set_surface_override_material(i,lake_stone)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.create_trimesh_collision()
	world._placard(root,"高山草甸湖",world.ground(north+Vector2(4,8))+Vector3.UP*2.32,Color("fff3dd"),32.0)
	world._place_lantern(side+Vector2(2.5,-.3),true)
	_slope_plants(world,root,tarn+Vector2(0,-13),"TarnMarginalFerns",29.0)
	_slope_plants(world,root,tarn+Vector2(23,20),"TarnSouthVerge",21.0)
	_slope_plants(world,root,tarn+Vector2(-36,13),"TarnWestVerge",19.0)

static func _redstone(world,root: Node3D) -> void:
	var location := pixel(931.15,351.8)
	var base: Vector3 = world.ground(location)
	var arch: Node3D = world.Landmark.place(root,RockArch,base-Vector3.UP*.6,.31,1.43)
	arch.name = "RedstoneWindArch"
	var palettes := [Color("bd805c"),Color("ac7055"),Color("97654e"),Color("c28d6a")]
	for part: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i,_weathered_stone(palettes[i%4],.78))
		part.create_trimesh_collision()
	var hut_at := pixel(943.0,350.0)
	var hut: Node3D = world.Landmark.place(root,Hut,world.ground(hut_at)-Vector3.UP*.06,.48,.65)
	hut.name = "RedstoneCanyonWayhouse"
	_slope_plants(world,root,hut_at,"RedstoneCanyonVerge",20.0)

static func _cloud_basin(root: Node3D) -> void:
	var at := pixel(824,176)
	for i in 3:
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(468.0+i*37.0,147.0+i*25.5)
		var deck := MeshInstance3D.new()
		deck.name = "SaddleCloudLayer%d" % i
		deck.mesh = sheet
		deck.position = Vector3(at.x-22.1*i,105.0+i*5.9,at.y+4.8*i)
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		deck.visibility_range_end = 1150.0
		deck.visibility_range_end_margin = 50.0
		var mist := ShaderMaterial.new()
		mist.shader = preload("res://games/princess/assets/estate_highland_clouds.gdshader")
		mist.set_shader_parameter("density",.83-.15*i)
		mist.set_shader_parameter("offset",float(i)*3.17)
		deck.material_override = mist
		root.add_child(deck)

static func _cloud_arch(world,root: Node3D) -> void:
	var at := pixel(806.0,209.0)
	var base: Vector3 = world.ground(at)
	var arch: Node3D = world.Landmark.place(root,RockArch,base-Vector3.UP*.5,1.88,.95)
	arch.name = "CloudSaddleDistantArch"
	var pale_stone := _weathered_stone(Color("8196a4"),.52)
	for part: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count(): part.set_surface_override_material(i,pale_stone)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.create_trimesh_collision()

static func _autumn_ridge(world,root: Node3D) -> void:
	var site: Array = Layout.data.branches[5]
	var groves: Array[Transform3D] = []
	for i in 5:
		var start := pixel(site[i][0],site[i][1])
		var end := pixel(site[i+1][0],site[i+1][1])
		var across := start.direction_to(end).orthogonal()
		for j in 6:
			var side := -1.0 if j%2==0 else 1.0
			var at := start.lerp(end,(j+.38)/6.0)+across*side*(10.5+float((j*7+i)%9)*2.3)
			if Atlas.road_at(at)>.12 or Atlas.water_kind(at)!=Atlas.WATER_NONE or world.Geo.floor_normal(at).y<.77: continue
			var base: Vector3 = world.ground(at)
			var size := .78+.094*float((i*7+j)%8)
			groves.append(Transform3D(Basis(Vector3.UP,i*1.7+j*.95).scaled(Vector3.ONE*size),base-Vector3.UP*.06))
	Kit._batch(world,root,Maple,"AutumnRidgeMaples",groves,610.0)

static func _fence(world,root: Node3D,panels: Array[Transform3D],first: Vector2,last: Vector2,n: int,height: float) -> void:
	for i in n:
		var a: Vector3 = world.ground(first.lerp(last,float(i)/n))
		var b: Vector3 = world.ground(first.lerp(last,float(i+1)/n))
		panels.append(Kit._module(a,b,3.0))
		var body: StaticBody3D = world.solid(root,(a+b)*.5+Vector3.UP*height*.42,Vector3(a.distance_to(b),height,.31))
		body.rotation.y = atan2(a.z-b.z,b.x-a.x)

static func _slope_plants(world,root: Node3D,center: Vector2,label: String,radius := 28.0) -> void:
	var ferns: Array[Transform3D] = []
	var meadow: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var boulders: Array[Transform3D] = []
	for i in 103:
		var angle := float(i)*2.399
		var at := center+Vector2.from_angle(angle)*(radius*sqrt(float(i+6)/109.0))
		if Atlas.road_at(at)>.22 or Atlas.water_kind(at)!=Atlas.WATER_NONE: continue
		if world.Geo.floor_normal(at).y<.76: continue
		var y: Vector3 = world.ground(at)
		var frame := Basis(Vector3.UP,angle)
		if i%17==0:
			var scale := 1.0+(i%3)*.60
			boulders.append(Transform3D(frame.scaled(Vector3.ONE*scale),y-Vector3.UP*(.08+.16*scale)))
		elif i%6==0:
			ferns.append(Transform3D(frame.scaled(Vector3.ONE*(.74+(i%4)*.19)),y))
		elif i%4==0:
			meadow.append(Transform3D(frame.scaled(Vector3.ONE*(.86+(i%6)*.16)),y))
		else:
			grass.append(Transform3D(frame.scaled(Vector3.ONE*(.91+(i%5)*.18)),y))
	Kit._batch(world,root,Fern,label,ferns,160.0)
	world.Field.batch(root,world.Field.Model.GRASS,grass,int(abs(hash(label)))%3,148.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,meadow,int(abs(hash(label)))%3,142.0)
	world.Field.batch(root,world.Field.Model.STONES,boulders,int(abs(hash(label)))%3,235.0)




