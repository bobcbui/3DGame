extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Terrace := preload("res://games/princess/estate_market_scenery.gd")
const Inn := preload("res://games/princess/assets/atlas_inn_courtyard_house.glb")
const Gate := preload("res://games/princess/assets/atlas_inn_ivy_gate.glb")
const Gallery := preload("res://games/princess/assets/atlas_inn_oak_gallery.glb")
const FlowerBed := preload("res://games/princess/assets/atlas_inn_lavender_bed.glb")
const Warehouse := preload("res://games/princess/assets/atlas_warehouse_waterside_arcade.glb")
const Cargo := preload("res://games/princess/assets/atlas_warehouse_courtyard_cargo.glb")
const Hoist := preload("res://games/princess/assets/atlas_warehouse_quay_hoist.glb")
const Lantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const Oak := preload("res://games/princess/assets/atlas_reading_court_shade_oak.glb")
const Windmill := preload("res://games/princess/assets/atlas_woodland_windmill.glb")
const Sails := preload("res://games/princess/assets/atlas_woodland_windmill_sails.glb")
const Ruins := preload("res://games/princess/assets/atlas_ruin_three_arches.glb")
const Boat := preload("res://games/princess/assets/atlas_lake_ferry.glb")
const Paving := preload("res://games/princess/assets/estate_court_paving.gdshader")
const Stone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")
const Water := preload("res://games/princess/assets/estate_river_current.gdshader")

var _sails: Node3D


func build(world,parent: Node3D) -> void:
	var paving := ShaderMaterial.new()
	paving.shader = Paving
	paving.set_shader_parameter("aggregate",Grain)
	paving.set_shader_parameter("block_size",Vector2(.96,.80))
	var court := Node3D.new()
	court.name = "LanternInnCourtyard"
	parent.add_child(court)
	_inn_court(world,court,paving)
	var quay := Node3D.new()
	quay.name = "HarborWarehouseQuay"
	parent.add_child(quay)
	_warehouse(world,quay,paving)


func step(delta: float,observer: Vector3) -> void:
	if is_instance_valid(_sails) and _sails.global_position.distance_squared_to(observer)<260.0*260.0:
		_sails.rotation.z = fposmod(_sails.rotation.z-delta*.22,TAU)


func _inn_court(world,root: Node3D,paving: ShaderMaterial) -> void:
	var court := Plan.inn_site("yard")
	_yard_paving(world,root,paving,court)
	var gate := _model(world,root,Gate,"IvyEntryVault",world.ground(Plan.inn_site("gate")),PI*.5)
	for side: float in [-1.0,1.0]:
		world.solid(gate,Vector3(side*3.30,1.32,0),Vector3(.88,2.86,1.30))
		var foot := gate.to_global(Vector3(side*3.83,0,-1.09))
		world._place_lantern(Vector2(foot.x,foot.z),true)
	var house := _model(world,root,Inn,"LanternInnWithOakPorch",world.ground(Plan.inn_site("inn")),-.43)
	world.solid(house,Vector3.UP*2.83,Vector3(10.10,6.53,7.70))
	for side: float in [-1.0,1.0]:
		var post := -.43+side*1.52
		world.solid(house,Vector3(post,1.58,4.68),Vector3(.53,3.17,.54))
		_lamp(world,root,house.to_global(Vector3(post+side*.48,3.10,4.72)))
	_lamp(world,root,house.to_global(Vector3(-.43,3.53,4.95)))
	_inn_steps(world,house)
	var gallery := _model(world,root,Gallery,"FourBayCoveredOakGallery",world.ground(Plan.inn_site("gallery")),PI)
	for x: float in [-10.15,-5.08,0.0,5.08,10.15]:
		for z: float in [-1.69,1.66]:
			world.solid(gallery,Vector3(x,1.67,z),Vector3(.48,3.31,.47))
	world.solid(gallery,Vector3(0,.56,-1.71),Vector3(20.19,1.12,.20))
	for x: float in [-7.63,-2.54,2.54,7.63]:
		world.solid(gallery,Vector3(x,.40,-.91),Vector3(3.38,.78,.68))
		_lamp(world,root,gallery.to_global(Vector3(x,3.12,1.18)))
	var shade_tree := _model(world,root,Oak,"OakAtTheOpenEndOfTheYard",
		world.ground(Plan.town+Vector2(57.85,31.45)),.73,.79)
	world.solid(shade_tree,Vector3.UP*1.12,Vector3(.70,2.28,.72))
	var flowers: Array[Transform3D] = []
	for row: Vector3 in [Vector3(30.91,22.85,1.47),Vector3(31.26,30.18,1.52),Vector3(40.29,20.90,.08),
		Vector3(50.11,21.41,-.09),Vector3(54.59,33.87,-.17),Vector3(57.69,30.55,1.21)]:
		var at := Plan.town+Vector2(row.x,row.y)
		var base: Vector3 = world.ground(at)
		flowers.append(Transform3D(Basis(Vector3.UP,row.z),base))
		var barrier: StaticBody3D = world.solid(root,base+Vector3.UP*.15,Vector3(2.91,.38,1.48))
		barrier.rotation.y = row.z
	Kit._batch(world,root,FlowerBed,"BlueFlowersAndLavenderAlongTheYard",flowers,172.0,true)
	for p: Vector2 in [Vector2(38.64,33.65),Vector2(55.5,34.33)]:
		var cargo := _model(world,root,Cargo,"SuppliesBesideTheInnGallery",world.ground(Plan.town+p),.23,.78)
		world.solid(cargo,Vector3.UP*.39,Vector3(1.76,.82,1.00))


func _yard_paving(world,root: Node3D,paving: ShaderMaterial,at: Vector2) -> void:
	var anchor: Vector3 = world.ground(at)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		for i in 23:
			var u := -13.49+float(i)*1.18
			var v := -5.91+float(j)*.94
			var p := at+Vector2(u,v)
			var h := Vector3.UP*.044-anchor
			Kit._quad(tool,world.ground(p)+h,world.ground(p+Vector2(1.18,0))+h,
				world.ground(p+Vector2(0,.94))+h,world.ground(p+Vector2(1.18,.94))+h)
	var mesh := _skin(root,tool,"WalkableCourtyardFlagstones",paving)
	mesh.position = anchor


func _inn_steps(world,house: Node3D) -> void:
	var profile := PackedVector2Array([Vector2(5.88,-.08),Vector2(5.57,.188),Vector2(5.16,.384),
		Vector2(4.76,.574),Vector2(3.93,.571)])
	var floor := SurfaceTool.new()
	floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,profile.size()):
		var a := profile[i-1]
		var b := profile[i]
		Kit._quad(floor,Vector3(-1.84,a.y,a.x),Vector3(.98,a.y,a.x),
			Vector3(-1.84,b.y,b.x),Vector3(.98,b.y,b.x))
	Terrace._walkable(house,floor,"WalkOnTheInnPorch")


func _warehouse(world,root: Node3D,paving: ShaderMaterial) -> void:
	var quay: Array = Plan.Layout.data.warehouse.quay
	var at := Plan.town_point(quay)
	var anchor := Vector3(at.x,quay[2],at.y)
	var length := float(Plan.Layout.data.warehouse.length)
	var width := float(Plan.Layout.data.warehouse.half_width)
	var arcade := _model(world,root,Warehouse,"SixOpenWatersideArches",anchor,PI*.5)
	world.solid(arcade,Vector3(0,2.03,-3.24),Vector3(length,4.17,.44))
	for i in 7:
		var along := -length*.5+float(i)*5.8
		world.solid(arcade,Vector3(along,1.32,3.21),Vector3(.82,2.69,1.09))
	for side: float in [-1.0,1.0]:
		world.solid(arcade,Vector3(-17.13,1.20,side*3.25),Vector3(.80,2.45,.61))
	_quay_surface(world,root,anchor,length,width,paving)
	for i in 6:
		var local_x := (float(i)-2.5)*5.80
		_lamp(world,root,arcade.to_global(Vector3(local_x,4.67,-.19)))
		if i%2==0:
			_lamp(world,root,arcade.to_global(Vector3(local_x+.96,3.41,-2.95)))
	var freight: Array[Transform3D] = []
	for row: Vector3 in [Vector3(-12.07,0,-2.22),Vector3(-6.26,0,-2.39),Vector3(6.48,0,-2.24),
		Vector3(12.97,0,-2.25),Vector3(15.5,0,2.50)]:
		var point := arcade.to_global(row)
		var turn := .17*cos(row.x*1.32)+PI*.5
		freight.append(Transform3D(Basis(Vector3.UP,turn),point))
		var collider: StaticBody3D = world.solid(root,point+Vector3.UP*.42,Vector3(1.80,.87,.90))
		collider.rotation.y = turn
	Kit._batch(world,root,Cargo,"CratedGoodsAlongTheWall",freight,216.0)
	_quay_edge(world,root,anchor,length,width)
	_landing_fingers(world,root,anchor,width)
	var hoist_point := Plan.town+Vector2(118.03,33.38)
	var crane := _model(world,root,Hoist,"OldQuayLiftingHoist",world.ground(hoist_point),PI*.5,1.05)
	world.solid(crane,Vector3.UP*1.31,Vector3(1.90,2.65,1.62))
	var ferry_point := Plan.town+Vector2(129.8,10.12)
	var ferry_y: float = Plan.Atlas.water_level(ferry_point)
	_model(world,root,Boat,"LakeTenderBesideTheLoadingArcade",Vector3(ferry_point.x,ferry_y,ferry_point.y),0,.67)
	_windmill_across_water(world,root)


func _quay_surface(world,root: Node3D,anchor: Vector3,length: float,width: float,paving: ShaderMaterial) -> void:
	var deck := Node3D.new()
	deck.name = "ContinuousQuaysidePaving"
	deck.position = anchor
	root.add_child(deck)
	var floor := SurfaceTool.new()
	floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := length*.5
	Kit._quad(floor,Vector3(-width,0,-half),Vector3(width,0,-half),Vector3(-width,0,half),Vector3(width,0,half))
	for side: float in [-1.0,1.0]:
		for i in 8:
			var left := lerpf(-width,width,float(i)/8.0)
			var right := lerpf(-width,width,float(i+1)/8.0)
			var outside := side*(half+3.27)
			var a := Vector3(left,0,side*half)
			var b := Vector3(right,0,side*half)
			var c := Vector3(left,world.Geo.floor_at(Vector2(anchor.x+left,anchor.z+outside))-anchor.y-.09,outside)
			var d := Vector3(right,world.Geo.floor_at(Vector2(anchor.x+right,anchor.z+outside))-anchor.y-.09,outside)
			if side>0: Kit._quad(floor,a,b,c,d)
			else: Kit._quad(floor,c,d,a,b)
	_skin(deck,floor,"PaleLoadingArcadeStones",paving)
	Terrace._walkable(deck,floor,"WalkingSurfaceFromTheRoadToTheQuay")


func _quay_edge(world,root: Node3D,anchor: Vector3,length: float,width: float) -> void:
	var finish := ShaderMaterial.new()
	finish.shader = Stone
	finish.set_shader_parameter("aggregate",Grain)
	finish.set_shader_parameter("pigment",Color("b5aea0"))
	var blocks: Array[Transform3D] = []
	for i in 28:
		var z := anchor.z-length*.50+(float(i)+.50)*length/28.0
		for layer in 5:
			var y := anchor.y-2.45+(float(layer)+.5)*.57
			var x := anchor.x+width+.06*cos(layer*1.23+i*.7)
			blocks.append(Transform3D(Basis.from_scale(Vector3(1.07,.557,length/28.0-.025)),Vector3(x,y,z)))
		blocks.append(Transform3D(Basis.from_scale(Vector3(.91,.16,length/28.0-.012)),
			Vector3(anchor.x+width,anchor.y+.36,z)))
	world.Field.batch_mesh(root,"CoursedLimestoneQuayWall",BoxMesh.new(),blocks,235.0,finish)
	world.solid(root,anchor+Vector3(width,.19,0),Vector3(.72,.48,length))
	for z: float in [-12.32,-1.52,9.24,14.35]:
		var post := anchor+Vector3(width,.56,z)
		world._timber(post,Vector3(.26,.59,.29),Color("64503e"))
	var basin: Array = Plan.Layout.data.warehouse.basin
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := Vector2(anchor.x+width+.24,anchor.z-19.40)
	var anchor_strip := Vector3(offset.x,basin[2],offset.y)
	for j in 41:
		for i in 6:
			for corner: int in [0,1,2,1,3,2]:
				var uv := Vector2(float(i+corner%2)/6.0,float(j+(corner>>1))/41.0)
				strip.set_uv(uv)
				strip.set_uv2(Vector2.ZERO)
				var depth := 1.17+2.62*uv.x+.35*sin(uv.y*24.1)
				strip.add_vertex(Vector3(depth,.043,uv.y*39.0))
	var current := ShaderMaterial.new()
	current.shader = Water
	Plan.Atlas.bind_water_field(current)
	world.lighting.water_materials.append(current)
	var rim := MeshInstance3D.new()
	rim.name = "WaterlineAlongTheStoneLoadingQuay"
	rim.mesh = strip.commit()
	rim.material_override = current
	rim.position = anchor_strip
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.visibility_range_end = 160.0
	root.add_child(rim)


func _landing_fingers(world,root: Node3D,anchor: Vector3,width: float) -> void:
	var boards := SurfaceTool.new()
	boards.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := anchor+Vector3(width+.09,-1.18,0)
	for center: float in [-7.99,11.60]:
		var half_width := 1.06
		var a := Vector3(0,0,center-half_width)
		var b := a+Vector3.BACK*half_width*2.0
		var reach := 5.85
		Kit._quad(boards,b,a,b+Vector3.RIGHT*reach,a+Vector3.RIGHT*reach,0,reach,half_width*2.0)
		var p := start+(a+b)*.5
		world.solid(root,p+Vector3(reach*.5,-.119,0),Vector3(reach,.234,half_width*2.0))
		for side: float in [-1.0,1.0]:
			for x: float in [1.78,5.68]:
				var top := p+Vector3(x,.38,side*.99)
				var depth: float = top.y-world.Geo.floor_at(Vector2(top.x,top.z))+.22
				world._timber(top-Vector3.UP*depth*.50,Vector3(.21,depth,.23),Color("6d5540"))
	_skin(root,boards,"OakLoadingFingersAboveTheInlet",Kit._deck_paint(false)).position = start


func _windmill_across_water(world,root: Node3D) -> void:
	var at := Plan.warehouse_site("windmill")
	var headland := Plan.town+Vector2(182.4,34.90)
	world.stream.ground_material.set_shader_parameter("harbor_headland",Vector4(headland.x,headland.y,35.1,24.7))
	var mill := _model(world,root,Windmill,"HeadlandWindmillBeyondTheBay",world.ground(at),-PI*.5,1.08)
	world.solid(mill,Vector3.UP*2.38,Vector3(3.92,4.90,4.12))
	world.solid(mill,Vector3(5.29,1.12,-1.95),Vector3(1.61,2.42,1.59))
	var axle := Node3D.new()
	axle.position = Vector3(0,5.16,2.84)
	mill.add_child(axle)
	_sails = world.Landmark.place(axle,Sails,Vector3.ZERO)
	_sails.name = "SailsOverTheHarbor"
	_sails.rotation.z = .29
	var ridge := Plan.warehouse_site("ruins")
	var base: Vector3 = world.ground(ridge)
	var span := Vector2(.063,-.998)
	for station: float in [-10.55,-3.51,3.51,10.55]:
		base.y = minf(base.y,world.Geo.floor_at(ridge+span*station))
	var relic := _model(world,root,Ruins,"WeatheredAqueductAlongTheHeadland",base-Vector3.UP*.16,1.51,.64)
	for part: MeshInstance3D in relic.find_children("*","MeshInstance3D",true,false):
		part.create_trimesh_collision()


func _skin(parent: Node3D,tool: SurfaceTool,title: String,paint: Material) -> MeshInstance3D:
	tool.generate_normals()
	var skin := MeshInstance3D.new()
	skin.name = title
	skin.mesh = tool.commit()
	skin.material_override = paint
	parent.add_child(skin)
	return skin


func _model(world,root: Node3D,asset: PackedScene,title: String,at: Vector3,yaw: float,size := 1.0) -> Node3D:
	var node: Node3D = world.Landmark.place(root,asset,at,yaw,size)
	node.name = title
	world._finish_stone(node,true)
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end = 415.0
	return node


func _lamp(world,root: Node3D,point: Vector3) -> void:
	var lamp: Node3D = world.Landmark.place(root,Lantern,point)
	world.lighting.register_lantern(lamp)
	(lamp.get_node("LanternSocket") as Node3D).position.y = -.57
