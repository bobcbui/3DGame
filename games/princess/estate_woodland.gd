extends RefCounted
## The landmark clearings are dressed at game scale over the continuous atlas.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_woodland_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const Oak := preload("res://games/princess/assets/atlas_woodland_ancient_oak.glb")
const Birch := preload("res://games/princess/assets/atlas_woodland_birch.glb")
const Boulder := preload("res://games/princess/assets/atlas_woodland_erratic.glb")
const Fallen := preload("res://games/princess/assets/atlas_woodland_fallen_bough.glb")
const Windmill := preload("res://games/princess/assets/atlas_woodland_windmill.glb")
const Sails := preload("res://games/princess/assets/atlas_woodland_windmill_sails.glb")
const Lantern := preload("res://games/princess/assets/atlas_woodland_lantern.glb")
const Mist := preload("res://games/princess/assets/estate_highland_clouds.gdshader")
const Puddle := preload("res://games/princess/assets/estate_woodland_puddle.gdshader")
const Bark := preload("res://games/princess/assets/estate_woodland_bark.gdshader")
const Stone := preload("res://games/princess/assets/estate_ruin_stone.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")

static var _locations := _places()
static var _sites: Array[Vector2] = _sites_by_id()
static var _groves := [Vector3(112,391,.58),Vector3(162,471,.77),Vector3(282,421,.72),Vector3(345,490,.74),Vector3(295,340,.68)]
static var _bounds := Rect2(pixel(21,262),Vector2(489,352)*Atlas.METRES_PER_PIXEL)
var sails: Node3D
var mist: Array[ShaderMaterial] = []
var _haze_left := 0.0
var _stone := ShaderMaterial.new()
var _oak_bark := ShaderMaterial.new()
var _birch_bark := ShaderMaterial.new()

static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id in range(1,11): result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func _sites_by_id() -> Array[Vector2]:
	var result: Array[Vector2] = []
	result.assign(_places().values())
	return result

static func pins() -> Dictionary:
	return _locations.duplicate()

static func name_at(at: Vector2) -> String:
	if not _bounds.has_point(at): return ""
	for title: String in _locations:
		if at.distance_squared_to(_locations[title])<30.0*30.0: return title
	return ""

static func set_glade(at: Vector2) -> bool:
	if not _bounds.has_point(at): return false
	for site in _sites:
		if at.distance_squared_to(site)<22.0*22.0: return true
	return false

static func spring_canopy(at: Vector2) -> float:
	if not _bounds.has_point(at): return 0.0
	var p := Atlas.to_pixel(at)
	var density := 0.0
	for grove: Vector3 in _groves:
		var distance := p.distance_squared_to(Vector2(grove.x,grove.y))
		density = maxf(density,(1.0-smoothstep(17.0*17.0,47.0*47.0,distance))*grove.z)
	return density

static func routes() -> Array[Array]:
	var paths: Array[Array] = []
	for data: Array in Plan.data.routes:
		var path: Array[Vector2] = []
		for row: Array in data[2]: path.append(pixel(row[0],row[1]))
		paths.append(path)
	return paths

func build(world) -> void:
	var forest := Node3D.new()
	forest.name = "AtlasWoodland"
	world.outside.add_child(forest)
	_stone.shader = Stone
	_stone.set_shader_parameter("limestone",Grain)
	_stone.set_shader_parameter("pigment",Color("949f93"))
	_stone.set_shader_parameter("moss",.78)
	_oak_bark.shader = Bark
	_birch_bark.shader = Bark
	_birch_bark.set_shader_parameter("silver_birch",true)
	var corner := _bounds.position
	var end := _bounds.end
	world.stream.ground_material.set_shader_parameter("woodland_bounds",Vector4(corner.x,corner.y,end.x,end.y))
	for id in range(1,11):
		var plot := Node3D.new()
		plot.name = "Woodland%d" % id
		forest.add_child(plot)
		var at := Atlas.position_of(id)
		match id:
			1: _bluebells(world,plot,at)
			2: _birch_fork(world,plot,at)
			3: _old_oak(world,plot,at)
			4: _pasture(world,plot,at)
			5: _mossy_path(world,plot,at)
			6: _mist_edge(world,plot,at)
			7: _fern_walk(world,plot,at)
			8: _windmill(world,plot,at)
			9: _maple_steps(world,plot,at)
			10: _wet_pines(world,plot,at)
		if id!=7: _sign(world,plot,Atlas.source_point(id).name,at+_sign_gap(id))
		_understory(world,plot,id,at)
	for path: Array in routes():
		world.protected_paths.append({"line":path,"clearance":1.45,"reason":"请给林间步道留出通行空间"})

func step(delta: float,observer: Vector3,hour: float) -> void:
	if is_instance_valid(sails) and sails.global_position.distance_squared_to(observer)<330.0*330.0:
		sails.rotation.z = fposmod(sails.rotation.z-delta*.23,TAU)
	_haze_left -= delta
	if _haze_left>0.0: return
	_haze_left = .45
	var dawn := 1.0-smoothstep(1.55,3.35,absf(hour-6.3))
	for i in mist.size(): mist[i].set_shader_parameter("density",(.10+dawn*.36)*(.91-float(i)*.17))

func _sign_gap(id: int) -> Vector2:
	return [Vector2(-3.25,2.1),Vector2(3.8,-3.1),Vector2(-3.2,2.1),Vector2(2.7,-3.1),Vector2(-5.0,.5),
		Vector2(-3.8,3.1),Vector2.ZERO,Vector2(1.7,4.2),Vector2(3.5,-4.2),Vector2(1.3,4.1)][id-1]

func _sign(world,root: Node3D,title: String,at: Vector2) -> void:
	var base: Vector3 = world.ground(at)
	world.Landmark.place(root,Uplands.Mark,base+.02*Vector3.UP,.24,.91)
	var caption: Label3D = world._placard(root,title,base+Vector3.UP*2.60,Color("fff0cc"),31.0)
	caption.pixel_size = .0065

func _bluebells(world,root: Node3D,at: Vector2) -> void:
	_rock(world,root,at+Vector2(-9.8,-7.0),-.21,Vector3(1.22,2.24,.89),"WindwardStandingStone")
	_rock(world,root,at+Vector2(-12.5,-5.42),.64,Vector3(.89,.49,1.21),"StandingStoneFoot")
	_shelter(world,root,at+Vector2(18.3,-13.4),-1.02,.88,false)
	_flower_field(world,root,at+Vector2(-7.5,3.1),Vector2(14.5,12.1),2,288,180.0)
	_flower_field(world,root,at+Vector2(9.3,-4.6),Vector2(10.7,9.4),2,213,180.0)

func _birch_fork(world,root: Node3D,at: Vector2) -> void:
	var rock := pixel(155.9,468.0)
	_rock(world,root,rock,.54,Vector3(2.0,1.4,1.91),"ForkErratic")
	for row: Vector4 in [Vector4(-7.9,4.8,.24,1.42),Vector4(-4.6,-7.1,1.28,1.32),Vector4(1.8,-9.2,3.1,1.30),
		Vector4(6.3,2.6,1.6,1.45),Vector4(12.1,-8.0,3.64,1.27),Vector4(14.7,6.2,5.4,1.2)]:
		_tree(world,root,Birch,at+Vector2(row.x,row.y),row.z,row.w,.29)
	var grove: Array[Transform3D] = []
	for i in 25:
		var angle := float(i)*2.4
		var point := at+Vector2.from_angle(angle)*(19.0+float(i%11)*2.31)
		if not _free_ground(world,point,.78) or point.distance_to(rock)<9.5: continue
		var base: Vector3 = world.ground(point)
		grove.append(_stance(base,angle,Vector3.ONE*(.83+float(i%6)*.088)))
	Kit._batch(world,root,Birch,"WhiteBirchStand",grove,315.0)
	_lantern(world,root,at+Vector2(-4.4,-2.2),.6)

func _old_oak(world,root: Node3D,at: Vector2) -> void:
	var old := _tree(world,root,Oak,at+Vector2(6.9,-4.3),2.31,1.32,1.36)
	old.name = "AncientOak"
	for x in [4.8,10.6,14.8]: _rock(world,root,at+Vector2(x,1.8+sin(x)*3.3),x,Vector3(.62,.39,.68),"OakRootStone")
	_shelter(world,root,at+Vector2(-10.6,4.8),.18,.82,true)
	_flower_field(world,root,at+Vector2(5.9,-6.8),Vector2(14.8,13.9),0,224,142.0)

func _pasture(world,root: Node3D,at: Vector2) -> void:
	var pasture := at+Vector2(15.4,-25.9)
	_shelter(world,root,pasture+Vector2(8.5,-9.5),.18,1.21,true)
	var rails: Array[Transform3D] = []
	var front := at+Vector2(0,-11.0)
	for line: Array in [[front+Vector2(-8.1,3.1),front+Vector2(-3.9,0)],
		[front+Vector2(4.2,0),front+Vector2(32.1,-.9)],[front+Vector2(32.1,-.9),front+Vector2(39.7,-21.4)],
		[front+Vector2(39.7,-21.4),front+Vector2(34.4,-39.1)],[front+Vector2(34.4,-39.1),front+Vector2(8.0,-43.5)]]:
		_fence(world,root,rails,line[0],line[1],.91)
	Kit._batch(world,root,Kit.TimberRail,"PastureSplitRails",rails,360.0)
	for gap in [-4.15,4.15]:
		_rock(world,root,front+Vector2(gap,.09),.28,Vector3(.37,.34,.33),"PastureGateHingeStone")
	_lantern(world,root,front+Vector2(4.18,-1.0),1.48)
	_flower_field(world,root,pasture,Vector2(21.2,18.3),0,248,175.0)

func _mossy_path(world,root: Node3D,at: Vector2) -> void:
	for row: Vector4 in [Vector4(-9.4,-3.5,1.21,1.33),Vector4(4.16,-7.83,-1.52,1.29),Vector4(-11.06,5.8,.7,.86),
		Vector4(5.75,6.1,-.51,1.09),Vector4(12.1,1.62,2.27,1.22)]:
		_rock(world,root,at+Vector2(row.x,row.y),row.z,Vector3(row.w,row.w,.87*row.w),"MossyErratic")
	_shelter(world,root,at+Vector2(21.1,3.9),2.16,.79,false)
	_lantern(world,root,at+Vector2(-4.79,3.19),1.0)

func _mist_edge(world,root: Node3D,at: Vector2) -> void:
	_shelter(world,root,at+Vector2(-10.2,-7.9),.46,1.06,false)
	var rails: Array[Transform3D] = []
	_fence(world,root,rails,at+Vector2(4.8,-7.1),at+Vector2(18.8,-21.9),.86)
	_fence(world,root,rails,at+Vector2(18.8,-21.9),at+Vector2(27.5,-24.5),.86)
	Kit._batch(world,root,Kit.TimberRail,"ForestBoundaryFence",rails,290.0)
	for i in 3:
		var low := at+Vector2(17.0+i*29.7,-42.6-i*10.4)
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(81+i*12,36.0+i*10.0)
		var layer := MeshInstance3D.new()
		layer.name = "MorningMist%d" % i
		layer.mesh = sheet
		layer.position = world.ground(low)+Vector3.UP*(1.8+i*.99)
		layer.rotation.y = .33
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.visibility_range_end = 360.0
		var material := ShaderMaterial.new()
		material.shader = Mist
		material.set_shader_parameter("density",.20)
		material.set_shader_parameter("offset",i*3.87)
		layer.material_override = material
		root.add_child(layer)
		mist.append(material)
	_flower_field(world,root,at+Vector2(-1.3,-10.0),Vector2(13.9,15.2),2,122,130.0)

func _fern_walk(world,root: Node3D,at: Vector2) -> void:
	var deck := Atlas.deck_at(at)
	if not is_finite(deck): return
	var log_at := Vector3(at.x+2.25,deck+.10,at.y-.22)
	var fallen: Node3D = world.Landmark.place(root,Fallen,log_at,PI*.5,1.03)
	fallen.name = "FallenFernValleyOak"
	_dress_bark(fallen)
	# The lower trunk is on the bank and the branching crown clears the path.
	for endpoint in [-6.05,5.26]:
		var end := fallen.to_global(Vector3(endpoint,0,0))
		var p := Vector2(end.x,end.z)
		var foot: Vector3 = world.ground(p)
		world.solid(root,foot+Vector3.UP*.25,Vector3(1.15,.50,1.15))
	for bank: Vector2 in [Vector2(10.8,12.6),Vector2(-12.9,-9.2),Vector2(-9.4,9.95)]:
		_rock(world,root,at+bank,bank.angle(),Vector3(1.48,.71,1.22),"FernCreekBankStone")
	_sign(world,root,"蕨谷栈道",at+Vector2(16.0,4.3))

func _windmill(world,root: Node3D,at: Vector2) -> void:
	var side := pixel(420.25,552.80)
	var base: Vector3 = world.ground(side)
	var body: Node3D = world.Landmark.place(root,Windmill,base-.08*Vector3.UP,-.45,1.25)
	body.name = "WhiteFlowerWindmill"
	world._finish_stone(body)
	world.lighting.bind_windows(body)
	world.solid(body,Vector3(0,2.37,0),Vector3(3.92,4.9,4.12))
	world.solid(body,Vector3(5.29,1.12,-1.95),Vector3(1.61,2.42,1.59))
	var axle := Node3D.new()
	axle.name = "WindmillAxle"
	axle.position = Vector3(0,5.16,2.84)
	body.add_child(axle)
	sails = world.Landmark.place(axle,Sails,Vector3.ZERO)
	sails.rotation.z = .29
	_flower_field(world,root,at+Vector2(7.8,-7.4),Vector2(23.4,18.7),0,652,180.0)
	_flower_field(world,root,at+Vector2(-8.7,9.2),Vector2(17.2,16.0),0,405,170.0)
	_flower_field(world,root,at+Vector2(-2.4,-11.9),Vector2(10.7,8.4),0,555,132.0,1.32)
	_flower_field(world,root,at+Vector2(6.6,9.4),Vector2(14.0,5.9),0,421,128.0,1.27)
	var rails: Array[Transform3D] = []
	_fence(world,root,rails,side+Vector2(9.4,-7.9),side+Vector2(13.2,4.1),.78)
	Kit._batch(world,root,Kit.TimberRail,"WindmillYardFence",rails,260.0)
	_lantern(world,root,at+Vector2(2.95,-4.2),-.88)

func _maple_steps(world,root: Node3D,at: Vector2) -> void:
	var treads: Array[Transform3D] = []
	var approach := pixel(294,350)
	var line := at.direction_to(approach)
	for i in 27:
		var point := at.lerp(approach,(float(i)+.27)/27.0)
		var base: Vector3 = world.ground(point)
		var facing := Basis(Vector3.UP,atan2(line.x,line.y))
		treads.append(Transform3D(facing.scaled(Vector3(1.02,.77,1.47)),base+Vector3.UP*.056))
	Kit._batch(world,root,Uplands.Steps,"MapleStairTreads",treads,290.0)
	(root.get_node("MapleStairTreads") as MultiMeshInstance3D).material_override = _stone
	var trees: Array[Transform3D] = []
	for i in 38:
		var theta := float(i)*2.399963
		var point := at+Vector2.from_angle(theta)*(8.0+float(i%13)*2.12)
		if not _free_ground(world,point,.71): continue
		var base: Vector3 = world.ground(point)
		trees.append(_stance(base,theta,Vector3.ONE*(1.00+float(i%6)*.131)))
	Kit._batch(world,root,Uplands.Maple,"CopperMapleGrove",trees,465.0)
	_rock(world,root,at+Vector2(-9.2,10.2),-.51,Vector3(1.65,1.19,1.29),"MapleStairRock")
	_lantern(world,root,at+Vector2(3.1,2.6),1.61)

func _wet_pines(world,root: Node3D,at: Vector2) -> void:
	var pines: Array[Transform3D] = []
	for i in 43:
		var theta := float(i)*2.399963
		var point := at+Vector2.from_angle(theta)*(9.0+float(i%16)*2.43)
		if not _free_ground(world,point,.75): continue
		pines.append(_stance(world.ground(point),theta,Vector3.ONE*(1.15+float(i%7)*.127)))
	world.Field.batch(root,world.Field.Model.PINE,pines,2,475.0)
	var quartz := ShaderMaterial.new()
	quartz.shader = Puddle
	quartz.set_shader_parameter("daylight",world.lighting.sky_material.get_shader_parameter("daylight"))
	world.lighting.water_materials.append(quartz)
	for row: Vector4 in [Vector4(-6.6,2.0,1.06,1.64),Vector4(-2.8,-1.14,1.63,2.37),Vector4(3.5,1.7,1.24,1.43),Vector4(8.0,.8,1.19,2.13),Vector4(12.82,-1.34,1.23,1.92)]:
		_puddle(world,root,at+Vector2(row.x,row.y),Vector2(row.z,row.w),quartz)
	_lantern(world,root,at+Vector2(-3.9,4.6),-.50)

func _puddle(world,root: Node3D,at: Vector2,width: Vector2,paint: ShaderMaterial) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Vector3 = world.ground(at)
	for row in 4:
		for col in 4:
			for corner in [0,1,2,1,3,2]:
				var uv := Vector2(float(col+corner%2),float(row+(corner>>1)))*.25
				var point := at+(uv*2.0-Vector2.ONE)*width
				tool.set_uv(uv)
				tool.add_vertex(world.ground(point)-base+Vector3.UP*.034)
	tool.generate_normals()
	var sheet := MeshInstance3D.new()
	sheet.name = "PineTrailPuddle"
	sheet.mesh = tool.commit()
	sheet.position = base
	sheet.material_override = paint
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.visibility_range_end = 96.0
	root.add_child(sheet)

func _understory(world,root: Node3D,id: int,at: Vector2) -> void:
	var stones: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 367183+id*3889
	var count := 440 if id in [3,5,7] else 295
	for i in count:
		var theta := rng.randf_range(0,TAU)
		var radius := sqrt(rng.randf())*(33.1 if id==8 else 25.9)
		var p := at+Vector2.from_angle(theta)*radius
		if not _free_ground(world,p,.65): continue
		var base: Vector3 = world.ground(p)
		var size := rng.randf_range(.69,1.51)
		if i%19==0:
			stones.append(_stance(base-Vector3.UP*.10,theta,Vector3(1.17,.64,1.00)*size))
		elif i%5==0 or (id==7 and i%2==0):
			ferns.append(_stance(base,theta,Vector3.ONE*(size*(1.31 if id==7 else .91))))
		else:
			grass.append(_stance(base,theta,Vector3(size,1.16*size,size)))
	world.Field.batch(root,world.Field.Model.GRASS,grass,0,166.0)
	world.Field.batch(root,world.Field.Model.STONES,stones,2,215.0)
	Kit._batch(world,root,Uplands.Fern,"WoodlandUnderstoryFerns",ferns,160.0)

func _flower_field(world,root: Node3D,at: Vector2,radii: Vector2,tint: int,count: int,reach: float,bloom_scale := 1.0) -> void:
	var flowers: Array[Transform3D] = []
	for i in count:
		var theta := float(i)*2.399963
		var point := at+Vector2.from_angle(theta)*radii*sqrt(float(i+1)/float(count))
		if not _free_ground(world,point,.69): continue
		var patch := sin(point.x*.79)*.55+sin(point.y*.71)*.45
		if patch<-.56: continue
		var size := (.78+float(i%12)*.061)*bloom_scale
		flowers.append(_stance(world.ground(point),theta,Vector3.ONE*size))
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,tint,reach)

func _fence(world,root: Node3D,items: Array[Transform3D],a: Vector2,b: Vector2,height: float) -> void:
	Uplands._fence(world,root,items,a,b,maxi(1,roundi(a.distance_to(b)/3.0)),height)

func _shelter(world,root: Node3D,at: Vector2,yaw: float,scale: float,closed: bool) -> void:
	var building: Node3D = world.Landmark.place(root,Uplands.Hut if closed else Uplands.Lookout,world.ground(at),yaw,scale)
	building.name = "CedarFieldShelter"
	if closed:
		world.solid(building,Vector3(0,1.42,0),Vector3(8.9,2.91,6.15))
	else:
		for x in [-2.92,2.92]:
			for z in [-1.84,1.84]: world.solid(building,Vector3(x,1.8,z),Vector3(.48,3.6,.48))
	_lantern(world,root,at+Vector2(0,3.83),yaw)

func _lantern(world,root: Node3D,at: Vector2,yaw: float) -> void:
	for shift: Vector2 in [Vector2.ZERO,Vector2(-2.7,1.53),Vector2(3.1,-1.46),Vector2(1.2,4.2),Vector2(-1.4,-4.15)]:
		var point := at+shift
		if not _free_ground(world,point,.72): continue
		var lamp: Node3D = world.Landmark.place(root,Lantern,world.ground(point),yaw,1.03)
		world.lighting.register_lantern(lamp)
		(lamp.get_node("LanternSocket") as Node3D).position = Vector3(.84,2.08,0)
		world._fixed_lamps.append(point)
		world.solid(lamp,Vector3(0,1.42,0),Vector3(.21,2.85,.21))
		return

func _rock(world,root: Node3D,at: Vector2,yaw: float,scale: Vector3,title: String) -> void:
	var anchor: Vector3 = world.ground(at)
	var rock: Node3D = world.Landmark.place(root,Boulder,anchor-Vector3.UP*.18,yaw)
	rock.name = title
	rock.scale = scale
	var paint := _stone.duplicate() as ShaderMaterial
	paint.set_shader_parameter("base_height",anchor.y)
	for part: MeshInstance3D in rock.find_children("*","MeshInstance3D",true,false):
		part.material_override = paint
		part.visibility_range_end = 500.0
	world.solid(rock,Vector3(0,1.10,0),Vector3(3.06,2.95,2.56))

func _tree(world,root: Node3D,asset: PackedScene,at: Vector2,yaw: float,scale: float,trunk: float) -> Node3D:
	var plant: Node3D = world.Landmark.place(root,asset,world.ground(at)-Vector3.UP*.11,yaw,scale)
	for part: MeshInstance3D in plant.find_children("*","MeshInstance3D",true,false): part.visibility_range_end = 460.0
	_dress_bark(plant)
	world.solid(plant,Vector3(0,1.7,0),Vector3(trunk*1.65,3.4,trunk*1.65))
	return plant

func _dress_bark(tree: Node3D) -> void:
	for part: MeshInstance3D in tree.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var finish := part.get_active_material(i)
			if finish.resource_name.begins_with("Deep oak furrows"):
				part.set_surface_override_material(i,_oak_bark)
			elif finish.resource_name.begins_with("Paper birch bark") and not finish.resource_name.ends_with("4"):
				part.set_surface_override_material(i,_birch_bark)

func _stance(at: Vector3,yaw: float,scale: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled(scale),at)

func _free_ground(world,p: Vector2,incline: float) -> bool:
	return Atlas.road_at(p)<.14 and Atlas.water_kind(p)==Atlas.WATER_NONE and not is_finite(Atlas.deck_at(p,1.2)) \
		and world.Geo.floor_normal(p).y>incline
