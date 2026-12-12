extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Quays := preload("res://games/princess/estate_moon_quays.gd")
const Headland := preload("res://games/princess/estate_moon_headland.gd")
const Walkway := preload("res://games/princess/estate_market_scenery.gd")
const Ochre := preload("res://games/princess/assets/atlas_lantern_lane_ochre_house.glb")
const Sage := preload("res://games/princess/assets/atlas_lantern_lane_sage_house.glb")
const BankHouse := preload("res://games/princess/assets/atlas_moonbridge_bank_house.glb")
const EavesHouse := preload("res://games/princess/assets/atlas_moonbridge_west_eaves.glb")
const StairCottage := preload("res://games/princess/assets/atlas_moonbridge_stair_cottage.glb")
const ArcadeInn := preload("res://games/princess/assets/atlas_moonbridge_arcade_inn.glb")
const LinenHouse := preload("res://games/princess/assets/atlas_moonbridge_linen_house.glb")
const TerraceOak := preload("res://games/princess/assets/atlas_moonbridge_terrace_oak.glb")
const TerraceVines := preload("res://games/princess/assets/atlas_moonbridge_terrace_vines.glb")
const Well := preload("res://games/princess/assets/atlas_lantern_lane_roofed_well.glb")
const Verge := preload("res://games/princess/assets/atlas_lantern_lane_stone_verge.glb")
const Hydrangea := preload("res://games/princess/assets/atlas_moonbridge_canal_hydrangeas.glb")
const Oak := preload("res://games/princess/assets/atlas_reading_court_shade_oak.glb")
const MarketOak := preload("res://games/princess/assets/atlas_lantern_lane_oak.glb")
const Lavender := preload("res://games/princess/assets/atlas_inn_lavender_bed.glb")
const Lantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const MoonLantern := preload("res://games/princess/assets/atlas_moonbridge_hanging_lantern.glb")
const Cargo := preload("res://games/princess/assets/atlas_warehouse_courtyard_cargo.glb")
const Paving := preload("res://games/princess/assets/estate_court_paving.gdshader")
const Stone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Timber := preload("res://games/princess/assets/estate_facade_timber.gdshader")
const Bark := preload("res://games/princess/assets/estate_woodland_bark.gdshader")
const OakLeaves := preload("res://games/princess/assets/estate_moon_oak.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")


static func build(world,parent: Node3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = Paving
	paint.set_shader_parameter("aggregate",Grain)
	paint.set_shader_parameter("block_size",Vector2(1.01,.78))
	paint.set_shader_parameter("stone_tint",Vector3(.84,.97,1.12))
	paint.set_shader_parameter("weathering",.80)
	paint.set_shader_parameter("relief_strength",.015)
	var market := Node3D.new()
	market.name = "LanternMarketLane"
	parent.add_child(market)
	_market(world,market,paint)
	var crossing := Node3D.new()
	crossing.name = "MoonBridgeNeighborhood"
	parent.add_child(crossing)
	_neighborhood(world,crossing)


static func _market(world,root: Node3D,paving: ShaderMaterial) -> void:
	var lane := PackedVector2Array()
	for row: Array in Plan.Layout.data.night_market.lane:
		lane.append(Plan.town_point(row))
	var flagstone := paving.duplicate() as ShaderMaterial
	flagstone.set_shader_parameter("stone_tint",Vector3(.69,.89,1.20))
	flagstone.set_shader_parameter("block_size",Vector2(.92,.71))
	flagstone.set_shader_parameter("relief_strength",.017)
	flagstone.set_shader_parameter("weathering",.94)
	_paved_walk(world,root,lane,3.28,flagstone,"CurvedFlagstonesOfLanternLane")
	var left := _house(world,root,Ochre,"OchreAwningGrocer",Plan.town+Vector2(-4.61,-6.55),.057,1.0)
	world.solid(left,Vector3(-1.42,.49,3.67),Vector3(3.47,1.03,.64))
	_lamp(world,root,left.to_global(Vector3(-2.52,3.11,3.92)))
	var right := _house(world,root,Sage,"SageAwningDryGoodsShop",Plan.town+Vector2(-5.27,7.51),PI-.06,1.0)
	world.solid(right,Vector3(1.43,.49,3.67),Vector3(3.47,1.03,.64))
	_lamp(world,root,right.to_global(Vector3(-.34,3.10,3.98)))
	var back := _house(world,root,BankHouse,"SlateHouseAtTheBendingLane",Plan.town+Vector2(9.73,-6.66),-.095,.95)
	_lamp(world,root,back.to_global(Vector3(.96,2.72,3.72)))
	var uphill := _house(world,root,BankHouse,"HouseBehindTheWell",Plan.town+Vector2(15.61,18.08),PI+.21,.91)
	_lamp(world,root,uphill.to_global(Vector3(1.05,2.70,3.67)))
	var spot := Plan.town_point(Plan.Layout.data.night_market.well)
	var well := _model(world,root,Well,"RoofedWellAtTheBend",world.ground(spot),-.69,1.22)
	var solid := StaticBody3D.new()
	solid.position = Vector3.UP*.44
	well.add_child(solid)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 1.20
	cylinder.height = .88
	shape.shape = cylinder
	solid.add_child(shape)
	_tree(world,root,Plan.town+Vector2(11.82,7.91),.39,1.13,MarketOak)
	_tree(world,root,Plan.town+Vector2(-10.40,6.02),.98,.89,MarketOak)
	_tree(world,root,Plan.town+Vector2(3.70,-4.25),1.04,.77,MarketOak)
	_market_verges(world,root)


static func _market_verges(world,root: Node3D) -> void:
	var placements: Array[Transform3D] = []
	for site: Vector4 in [Vector4(-14.41,-3.04,-.38,1.08),Vector4(-14.02,3.68,.28,.91),
		Vector4(-10.46,-4.20,-.15,.95),Vector4(1.06,-3.07,.51,1.09),Vector4(5.81,-2.13,-.04,.94),
		Vector4(4.19,5.13,1.29,.69),Vector4(6.08,6.82,.15,.74),Vector4(7.84,5.82,1.14,.68),
		Vector4(12.63,6.48,-.36,.90),Vector4(17.65,7.68,.31,1.31),Vector4(24.12,9.16,.32,.86)]:
		var at := Plan.town+Vector2(site.x,site.y)
		var foot: Vector3 = world.ground(at)
		var up: Vector3 = world.Geo.floor_normal(at)
		var heading := Vector3(cos(site.z),0,-sin(site.z))
		var along := (heading-up*heading.dot(up)).normalized()
		var frame := Basis(along,up,along.cross(up)).scaled(Vector3.ONE*site.w)
		placements.append(Transform3D(frame,foot-Vector3.UP*.06))
	Kit._batch(world,root,Verge,"PaleStoneCurbsAndWildflowers",placements,150.0)


static func _neighborhood(world,root: Node3D) -> void:
	var origin := Plan.moon_street
	var layout: Dictionary = Plan.Layout.data.moon_street
	Quays.build(world,root,origin,layout)
	var quay_lamps := _bridge_houses(world,root,origin,layout.east_steps[0],layout.east_awning)
	for row: Vector4 in [Vector4(-32.45,-15.01,.44,.91),Vector4(24.70,-12.35,-.28,.92),
		Vector4(37.16,-18.38,-.25,.91)]:
		var at := origin+Vector2(row.x,row.y)
		var house := _house(world,root,BankHouse,"SlateAndTimberHouseOnTheCanal",at,row.z,row.w)
		_lamp(world,root,house.to_global(Vector3(1.05,2.60,3.79)),true)
		_lamp(world,root,house.to_global(Vector3(-2.76,2.85,3.75)),true)
	world.stream.atlas_water.set_shader_parameter("east_quay_lamps",quay_lamps)
	world.stream.atlas_water.set_shader_parameter("east_quay_lamp_count",quay_lamps.size())
	_tree(world,root,origin+Vector2(-17.41,-15.62),.58,1.05)
	_tree(world,root,origin+Vector2(-15.08,-12.79),1.05,1.02,MarketOak)
	_tree(world,root,origin+Vector2(15.84,-9.72),.17,1.07)
	_tree(world,root,origin+Vector2(25.09,29.70),.91,.94)
	for site: Vector4 in [Vector4(12.30,-5.70,-.24,.99),Vector4(7.65,-8.94,1.85,.82),
		Vector4(17.90,-2.36,.96,.76),Vector4(-13.32,-18.72,-.51,.96)]:
		_tree(world,root,origin+Vector2(site.x,site.y),site.z,site.w,MarketOak)
	_beds(world,root,origin,[Vector3(-24.92,-7.67,1.03),Vector3(-24.98,5.05,-.51),
		Vector3(-30.27,12.32,-.43),Vector3(15.1,7.27,.21),Vector3(20.99,10.24,.25)])
	for row: Vector3 in [Vector3(-23.20,-5.86,.76),Vector3(17.56,22.90,.62)]:
		var cargo := _model(world,root,Cargo,"CratedGoodsByTheCanalHouse",
			world.ground(origin+Vector2(row.x,row.y)),.27,row.z)
		world.solid(cargo,Vector3.UP*.37,Vector3(1.77,.77,.91))
	_hydrangeas(world,root,origin)
	Headland.build(world,root,origin,layout)


static func _bridge_houses(world,root: Node3D,origin: Vector2,east_landing: Array,awning: Array) -> PackedVector3Array:
	var west := _model(world,root,EavesHouse,"LongSlateEavesOnTheWestBank",
		world.ground(origin+Vector2(-17.33,-10.46)),.12,1.0)
	world.solid(west,Vector3.UP*2.38,Vector3(8.16,4.76,6.20))
	world.solid(west,Vector3.UP*6.39,Vector3(8.48,3.26,6.66))
	world.solid(west,Vector3(1.27,.56,3.85),Vector3(.93,1.12,.94))
	world.solid(west,Vector3(.09,.365,3.88),Vector3(.77,.73,.65))
	var path_lamp := _lamp(world,root,west.to_global(Vector3(1.67,4.00,4.53)),true,1.14)
	_warm_facade(world,west,"WestWindowAndEaveLamplight",Vector3(1.65,3.32,4.47),2.17)
	world.lighting.add_moonbridge_spot(root,"WestAwningCastLantern",path_lamp+Vector3(.06,-.065,.20),
		world.ground(origin+Vector2(-19.06,-2.88)),9.6,48.0,2.12,true)
	var cottage := _raised_cottage(world,root,origin)
	var east := _model(world,root,ArcadeInn,"VaultedInnAboveTheCanalLanding",
		Vector3(origin.x+east_landing[0]+3.63,east_landing[2],origin.y+east_landing[1]+.19),-PI*.5,1.0)
	world.solid(east,Vector3(-1.89,-1.30,-.73),Vector3(14.09,2.60,6.42))
	for side: Vector3 in [Vector3(-7.085,3.59,1.05),Vector3(-3.725,3.13,0),Vector3(3.70,3.08,0)]:
		world.solid(east,Vector3(side.x,-1.34,.23-side.z*.5),Vector3(side.y,2.68,7.47-side.z))
		world.solid(east,Vector3(side.x,2.75,-side.z*.5),Vector3(side.y,5.50,7.30-side.z))
	world.solid(east,Vector3(0,2.75,.46),Vector3(4.36,5.50,.40))
	world.solid(east,Vector3(-1.87,7.23,0),Vector3(14.23,3.49,7.98))
	var wing: StaticBody3D = world.solid(east,Vector3(7.30,2.77,.29),Vector3(4.62,11.80,7.72))
	wing.name = "RiversideWingCollision"
	_arcade_threshold(east)
	var front_lamp := _lamp(world,root,east.to_global(Vector3(-4.21,3.81,4.36)),true,1.08)
	var inner_lamp := _lamp(world,root,east.to_global(Vector3(1.53,3.02,1.16)),true)
	_warm_facade(world,east,"InnFacadeLamplight",Vector3(.87,3.39,4.93),2.34)
	_warm_facade(world,east,"InnDoorLamplight",Vector3(-4.21,3.25,4.79),2.94)
	world.lighting.add_moonbridge_spot(east,"LanternAboveTheCanalSteps",front_lamp,
		east.to_global(Vector3(-1.09,-.39,5.36)),9.3,50.0,1.92)
	var shop := _model(world,root,LinenHouse,"LinenCanopyHouseOnTheEastBank",
		world.ground(origin+Vector2(awning[0],awning[1]))+Vector3.UP*1.15,float(awning[2]),1.0)
	world.solid(shop,Vector3.UP*3.67,Vector3(6.77,7.35,5.54))
	for x in [-2.73,2.73]:
		world.solid(shop,Vector3(x,2.465,5.27),Vector3(.20,4.93,.21))
	_shop_veranda(world,shop)
	var shop_lamp := _lamp(world,root,shop.to_global(Vector3(-1.91,3.23,3.77)),true)
	_warm_facade(world,shop,"CanopyLamplight",Vector3(-1.91,2.68,4.16),2.53)
	var finishes: Dictionary[String,ShaderMaterial] = {}
	for house in [west,cottage,east,shop]:
		_dress_facade(house,finishes)
	return PackedVector3Array([front_lamp,inner_lamp,shop_lamp])


static func _dress_facade(model: Node3D,finishes: Dictionary[String,ShaderMaterial]) -> void:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var surface := part.mesh.surface_get_material(i) as StandardMaterial3D
			if surface == null: continue
			var title := surface.resource_name
			var timber := title in ["Dark adzed oak","Oiled dock cedar","Weathered oak endgrain"]
			var masonry := title.begins_with("Blue-gray hand dressed market stone") or title.begins_with("Canal limestone bridge ashlar")
			if not (timber or masonry): continue
			if not finishes.has(title):
				var finish := ShaderMaterial.new()
				finish.shader = Timber if timber else Stone
				finish.set_shader_parameter("pigment",surface.albedo_color)
				if timber:
					finish.set_shader_parameter("grain_map",Grain)
				else:
					finish.set_shader_parameter("aggregate",Grain)
					finish.set_shader_parameter("joints",false)
				finishes[title] = finish
			part.set_surface_override_material(i,finishes[title])


static func _warm_facade(world,house: Node3D,title: String,at: Vector3,energy: float) -> void:
	var light := OmniLight3D.new()
	light.name = title
	light.position = at
	light.light_color = Color("ffb476")
	light.omni_range = 8.45
	light.omni_attenuation = 1.49
	light.distance_fade_enabled = true
	light.distance_fade_begin = 74.0
	light.distance_fade_length = 18.0
	house.add_child(light)
	world.lighting.register_facade_light(light,energy)


static func _arcade_threshold(inn: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var right := Vector3.RIGHT*2.06
	var outer := Vector3(0,-.47,4.70)
	var sill := Vector3(0,Quays.PAVING_LIFT+.011,3.65)
	var interior := Vector3(0,.013,2.37)
	var stair := Vector3.RIGHT*Plan.MOON_STAIR_HALF_WIDTH
	Kit._quad(tool,outer+stair,outer-stair,sill+right,sill-right)
	Kit._quad(tool,sill+right,sill-right,interior+right,interior-right)
	Walkway._walkable(inn,tool,"ArcadeThresholdWalkingSurface")
	var insert := MeshInstance3D.new()
	insert.name = "DressedStoneThresholdFromTheCanalStairs"
	insert.mesh = tool.commit()
	var stone := ShaderMaterial.new()
	stone.shader = Stone
	stone.set_shader_parameter("aggregate",Grain)
	stone.set_shader_parameter("pigment",Color("a1aab2"))
	insert.material_override = stone
	inn.add_child(insert)


static func _shop_veranda(world,shop: Node3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = Stone
	paint.set_shader_parameter("aggregate",Grain)
	paint.set_shader_parameter("pigment",Color("a0a9ad"))
	var base := BoxMesh.new()
	base.size = Vector3(6.34,1.48,2.91)
	var landing := MeshInstance3D.new()
	landing.name = "MerchantVerandaAboveTheQuay"
	landing.mesh = base
	landing.material_override = paint
	landing.position = Vector3(0,-.74,4.11)
	shop.add_child(landing)
	world.solid(shop,landing.position,base.size)
	var top := Vector3(0,.02,5.51)
	var foot := shop.to_global(Vector3(0,0,8.08))
	var bottom: Vector3 = shop.to_local(world.ground(Vector2(foot.x,foot.z)))+Vector3.UP*.03
	var right := Vector3.RIGHT*1.19
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit._quad(tool,top+right,top-right,bottom+right,bottom-right)
	Walkway._walkable(shop,tool,"MerchantVerandaWalkingSurface")
	var treads: Array[Transform3D] = []
	for i in 7:
		var start := top.lerp(bottom,float(i)/7.0)
		var end := top.lerp(bottom,float(i+1)/7.0)
		var center := (start+end)*.5
		var height := maxf(.18,start.y-bottom.y+.12)
		center.y = start.y-height*.5
		var size := Vector3(2.38,height,end.z-start.z+.016)
		treads.append(Transform3D(Basis.IDENTITY.scaled(size),center))
	world.Field.batch_mesh(shop,"MerchantVerandaStoneSteps",BoxMesh.new(),treads,165.0,paint)


static func _raised_cottage(world,root: Node3D,origin: Vector2) -> Node3D:
	var court := Node3D.new()
	court.name = "WestCottageStoneTerrace"
	court.position = Vector3(origin.x,0,origin.y)
	root.add_child(court)
	var stone := ShaderMaterial.new()
	stone.shader = Stone
	stone.set_shader_parameter("aggregate",Grain)
	stone.set_shader_parameter("pigment",Color("a5adb2"))
	var center := Vector3(-8.40,7.17,-11.81)
	var span := Vector2(10.05,8.32)
	var bottom := 2.39
	var height := center.y-bottom
	var block := BoxMesh.new()
	block.size = Vector3(span.x,height,span.y)
	var footing := MeshInstance3D.new()
	footing.mesh = block
	footing.position = center-Vector3.UP*height*.5
	footing.material_override = stone
	court.add_child(footing)
	world.solid(court,footing.position,block.size)
	var courses: Array[Transform3D] = []
	for face in 4:
		var basis := Basis(Vector3.UP,float(face)*PI*.5)
		var width := span.x if face%2==0 else span.y
		var depth := span.y if face%2==0 else span.x
		var brick := width/10.0
		for course in 10:
			for column in 11:
				var left := maxf(-width*.5,(column-.50*(course%2))*brick-width*.5)
				var right := minf(width*.5,(column+1-.50*(course%2))*brick-width*.5)
				if right-left<.08: continue
				var p := center+basis*Vector3((left+right)*.5,-height+(course+.50)*height/10.0,depth*.5+.028)
				courses.append(Transform3D(basis.scaled_local(Vector3(right-left-.023,height*.094,.14)),p))
	world.Field.batch_mesh(court,"DressedRetainingCourses",BoxMesh.new(),courses,185.0,stone)
	var cottage := _model(world,root,StairCottage,"SteppedCottageAboveMoonBridge",
		Vector3(origin.x-7.10,center.y,origin.y-11.53),-.12,1.0)
	world.solid(cottage,Vector3.UP*2.085,Vector3(5.88,4.17,4.80))
	_lamp(world,root,cottage.to_global(Vector3(-.26,2.62,2.91)),true)
	var flowerbeds: Array[Transform3D] = []
	for x in [-11.05,-8.95,-7.61,-6.58]:
		flowerbeds.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.63),Vector3(x,center.y,-8.07)))
	Kit._batch(world,court,Hydrangea,"HydrangeasOnTheRaisedTerrace",flowerbeds,155.0)
	_terrace_growth(world,root,court,origin,center.y)
	_cottage_stairs(world,court,origin,stone,center.y)
	return cottage


static func _terrace_growth(world,root: Node3D,court: Node3D,origin: Vector2,height: float) -> void:
	var oak := _model(world,root,TerraceOak,"OakOverTheWestCottageStair",
		Vector3(origin.x-10.70,height-.025,origin.y-10.01),-.39,1.07)
	var bark := ShaderMaterial.new()
	bark.shader = Bark
	bark.set_shader_parameter("oak_tint",Vector3(1.19,1.21,1.27))
	bark.set_shader_parameter("oak_fill",.19)
	var leaves := ShaderMaterial.new()
	leaves.shader = OakLeaves
	for part: MeshInstance3D in oak.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var title := part.mesh.surface_get_material(i).resource_name
			if title.begins_with("Deep oak furrows"):
				part.set_surface_override_material(i,bark)
			if title == "Moonbridge oak foliage":
				part.set_surface_override_material(i,leaves)
	world.solid(oak,Vector3(.025,.78,.11),Vector3(.78,1.63,.84))
	world.solid(oak,Vector3(.29,2.05,.49),Vector3(.72,1.04,.82))
	var vines: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY,Vector3(-9.54,height,-7.52)),
		Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.78),Vector3(-6.83,height,-7.53))]
	Kit._batch(world,court,TerraceVines,"IvyHangingOverTheStairTerrace",vines,135.0)


static func _cottage_stairs(world,court: Node3D,origin: Vector2,stone: ShaderMaterial,top: float) -> void:
	var foot := Vector2(-16.10,-5.47)
	var crest := Vector2(-12.96,-7.49)
	var end := Vector2(-12.25,-7.94)
	var low := Vector3(foot.x,world.Geo.floor_at(origin+foot)+.04,foot.y)
	var high := Vector3(crest.x,top,crest.y)
	var land := Vector3(end.x,top,end.y)
	var heading := (high-low)*Vector3(1,0,1)
	var normal := Vector3(heading.z,0,-heading.x).normalized()
	var side := normal*.85
	var yaw := atan2(-heading.z,heading.x)
	var treads: Array[Transform3D] = []
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit._quad(tool,low-side,low+side,high-side,high+side)
	Kit._quad(tool,high-side,high+side,land-side,land+side)
	Walkway._walkable(court,tool,"WestCottageStairWalkingSurface")
	for index in 11:
		var alpha := float(index+1)/11.0
		var p := low.lerp(high,alpha-1.0/22.0)
		var y := lerpf(low.y,high.y,alpha)-.026
		var rise := y-3.31
		p.y = 3.31+rise*.5
		treads.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(heading.length()/11+.018,rise,1.70)),p))
	var join := high.lerp(land,.5)-Vector3.UP*.15
	treads.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(land.distance_to(high)+.04,.30,1.70)),join))
	world.Field.batch_mesh(court,"WestCottageRisingStoneTreads",BoxMesh.new(),treads,170.0,stone)
	var grass: Array[Transform3D] = []
	for slot: Vector3 in [Vector3(-.04,-.91,.82),Vector3(.03,-.98,.77),Vector3(.18,-.93,.67),
		Vector3(.05,.94,.73),Vector3(.12,1.02,.69),Vector3(.24,1.00,.60)]:
		var point := low.lerp(high,slot.x)+normal*slot.y
		point.y = world.Geo.floor_at(origin+Vector2(point.x,point.z))+.039
		grass.append(Transform3D(Basis(Vector3.UP,slot.y*2.03).scaled(Vector3(slot.z,.38,slot.z)),point))
	world.Field.batch(court,world.Field.Model.GRASS,grass,2,68.0)


static func _hydrangeas(world,root: Node3D,origin: Vector2) -> void:
	var bushes: Array[Transform3D] = []
	for site: Vector4 in [Vector4(-16.73,-6.44,-.25,.68),Vector4(-18.96,-7.21,1.18,.94),
		Vector4(-24.36,-10.33,.49,.73),Vector4(-21.14,2.75,-.47,.81),Vector4(-27.21,7.71,.82,.76),
		Vector4(-24.08,-2.93,-.14,1.22),Vector4(-22.64,-3.24,.73,.87),
		Vector4(15.05,11.25,-.26,.91),Vector4(15.02,16.95,-1.89,.81),Vector4(19.78,-3.93,1.83,.82),
		Vector4(13.76,21.75,-1.31,.72),Vector4(14.25,26.71,.60,.84),Vector4(14.59,33.03,-.54,.71)]:
		var at := origin+Vector2(site.x,site.y)
		var foot: Vector3 = world.ground(at)
		bushes.append(Transform3D(Basis(Vector3.UP,site.z).scaled(Vector3.ONE*site.w),foot-Vector3.UP*.02))
	Kit._batch(world,root,Hydrangea,"BlueAndLavenderCanalHydrangeas",bushes,165.0)


static func _paved_walk(world,root: Node3D,route: PackedVector2Array,width: float,paint: ShaderMaterial,title: String) -> void:
	var samples := PackedVector2Array([route[0]])
	for i in range(1,route.size()):
		var count := maxi(1,ceili(route[i-1].distance_to(route[i])/1.05))
		for j in range(1,count+1):
			samples.append(route[i-1].lerp(route[i],float(j)/count))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var anchor: Vector3 = world.ground(samples[0])
	var before := PackedVector3Array()
	for i in samples.size():
		var direction := samples[maxi(i-1,0)].direction_to(samples[mini(i+1,samples.size()-1)])
		var curb := Vector2(direction.y,-direction.x)*width
		var section := PackedVector3Array()
		for j in 8:
			var p := samples[i]+curb*lerpf(-1.0,1.0,float(j)/7.0)
			section.append(world.ground(p)+Vector3.UP*.038-anchor)
		for j in range(1,before.size()):
			Kit._quad(tool,before[j-1],before[j],section[j-1],section[j])
		before = section
	tool.generate_normals()
	var path := MeshInstance3D.new()
	path.name = title
	path.mesh = tool.commit()
	path.material_override = paint
	path.position = anchor
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(path)


static func _beds(world,root: Node3D,origin: Vector2,sites: Array[Vector3]) -> void:
	var placements: Array[Transform3D] = []
	for row: Vector3 in sites:
		var at: Vector3 = world.ground(origin+Vector2(row.x,row.y))
		var size := Vector3.ONE*.79
		placements.append(Transform3D(Basis(Vector3.UP,row.z).scaled(size),at))
		var edge: StaticBody3D = world.solid(root,at+Vector3.UP*.13,Vector3(2.85,.34,1.45)*size)
		edge.rotation.y = row.z
	Kit._batch(world,root,Lavender,"GroupedFlowersAndPaleStoneTroughs",placements,199.0,true)


static func _house(world,root: Node3D,asset: PackedScene,title: String,at: Vector2,yaw: float,scale: float) -> Node3D:
	var house := _model(world,root,asset,title,world.ground(at),yaw,maxf(world.Landmark.TOWN_SCALE,scale))
	var size := Vector3(7.65,5.51,6.20) if asset==BankHouse else Vector3(8.0,5.50,6.60)
	world.solid(house,Vector3.UP*2.64,size)
	return house


static func _tree(world,root: Node3D,at: Vector2,yaw: float,scale: float,asset: PackedScene = Oak) -> void:
	var tree := _model(world,root,asset,"CourtyardOak",world.ground(at),yaw,scale)
	world.solid(tree,Vector3.UP*1.19,Vector3(.68,2.38,.66))


static func _model(world,root: Node3D,asset: PackedScene,title: String,at: Vector3,yaw: float,scale: float) -> Node3D:
	var model: Node3D = world.Landmark.place(root,asset,at,yaw,scale)
	model.name = title
	world._finish_stone(model,true)
	world.lighting.bind_windows(model)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 368.0
	return model


static func _lamp(world,root: Node3D,point: Vector3,moonbridge := false,size := 1.0) -> Vector3:
	var asset := MoonLantern if moonbridge else Lantern
	var lamp: Node3D = world.Landmark.place(root,asset,point,0.0,size)
	world.lighting.register_lantern(lamp,false,moonbridge)
	var socket := lamp.get_node("LanternSocket") as Node3D
	socket.position.y = -.617 if moonbridge else -.57
	return socket.global_position
